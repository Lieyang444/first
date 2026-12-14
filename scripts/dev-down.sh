#!/usr/bin/env bash
# dev-down.sh — 一键关闭 make dev-up 拉起的前后端（被 make dev-down 调用）
#
# 清理动作（严格按序，每步可核对）：按 pid 文件定位进程 → 复核命令行归属（防 PID 复用）→
#   TERM 优雅退出（宽限默认 10s，超时才 KILL）→ 复核端口已释放 → 删 pid/marker/state（日志保留作现场）。
# 关于"保存状态"：后端跑内嵌 H2 内存库，数据随 JVM 退出销毁，没有需要落盘或导出的状态；
#   下次 make dev-up 由 dev profile 重新灌 scripts/seed_homepage.sql。因此关闭前不做 dump，也不丢手工数据。
# 幂等口径：没有任何状态记录 → 报"未在运行"并退 0；进程已不在但 pid 文件还留着 → 清状态后退 0。重复执行安全。
# 安全边界：只终止"本脚本记过 PID 且命令行命中项目特征"的进程。若端口仍被陌生进程占用，默认报错退 1，
#   要连它一起停必须显式 --force——宁可停下让人确认，也不误杀同事的服务。
#
# 用法：bash scripts/dev-down.sh [--force] [-h]      （等价 make dev-down）
#   --force     端口仍被非本脚本记录的进程占用时，允许按端口定位并终止它
#   -h, --help  显示本用法
# 环境变量：BACKEND_PORT / FRONTEND_PORT / DEVRUN_ROOT / DEVRUN_STATE_DIR /
#           DEVRUN_STOP_GRACE（TERM 宽限秒，默认 10）/ DEVRUN_PROBE（测试注入端口探测）
#   不给端口时默认取 .run/state.env 里 dev-up 记下的真实端口，所以 make dev-up ARGS="--frontend-port 3100"
#   之后直接 make dev-down 就能停对，不需要重复传端口（显式环境变量仍可覆盖，用于手工收尾别处的残留）。
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
DEVRUN_ROOT="${DEVRUN_ROOT:-$(cd "$SCRIPT_DIR/.." && pwd)}"
# shellcheck source=devrun-common.sh
. "$SCRIPT_DIR/devrun-common.sh"

usage() {
  cat <<'USAGE'
用法：bash scripts/dev-down.sh [--force] [-h]
      等价命令：make dev-down（启动：make dev-up；经 make 传参数写 make dev-down ARGS=--force）
  --force     端口被非本脚本记录的进程占用时，按端口定位并终止它
  -h, --help  本帮助
默认只终止 .run/*.pid 记录过、且命令行命中项目特征的进程；幂等，可反复执行。
USAGE
}

FORCE=0
while [ $# -gt 0 ]; do
  case "$1" in
    --force)   FORCE=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) printf '[dev-down] FAIL  未知参数：%s\n\n' "$1" >&2; usage >&2; exit 2 ;;
  esac
done
devrun_init dev-down
# 端口取自 dev-up 记下的真实端口（除非本次显式给了环境变量）：服务可以起在非默认端口上，
# 拿默认端口去复核会一边漏停服务、一边打印"端口已释放"。详见 devrun-common.sh 的 ports_from_state。
ports_from_state

# 兜底：只在 --force 下使用，按端口反查持有者。拿不到 PID 就明确失败，绝不"大概 kill 一下"。
kill_by_port() { # kill_by_port <名称> <端口>
  local name="$1" p="$2" pids pid
  pids="$(port_pids "$p")"
  if [ -z "$pids" ]; then
    fail "--force 也定位不到端口 $p 的持有进程（权限不足，或它不在本进程的可见域）"
    printf '%s       处理：在宿主终端执行 sudo ss -ltnp 或 sudo fuser -k -n tcp %s\n' "$DEVRUN_TAG" "$p" >&2
    return 1
  fi
  warn "$name 端口 $p 被非本脚本记录的进程持有（pid：${pids// /,}），按 --force 处理"
  local pid
  for pid in $pids; do stop_pid "$pid"; done
  if port_probe "$p" >/dev/null; then ok "$name 端口 $p 已释放"; return 0; fi
  fail "--force 之后端口 $p 仍被占用，需要人工处理"
  return 1
}

# 单个服务的停止：running 才动进程，stale 只清状态，stopped 直接放过——这三条分支就是幂等的全部来源。
stop_service() { # stop_service <名称> <pid文件> <marker文件> <默认特征> <端口> <本项目目录>
  local name="$1" pidfile="$2" markerfile="$3" defmarker="$4" port="$5" srvdir="$6"
  local marker pid st ours ret=0 msg=""
  marker="$(read_marker "$markerfile" "$defmarker")"
  st="$(svc_state "$pidfile" "$marker")"
  pid="$(read_pid "$pidfile")"
  case "$st" in
    stopped)
      # 没有 pid 记录 ≠ 端口空闲：上一轮 dev-up 中途失败、或 pid 文件被清过，服务可能仍在监听。
      # 无凭据就擅杀陌生进程不可接受，所以这条兜底只在 --force 下走端口反查；否则维持原口径。
      if [ "$FORCE" != 1 ]; then ok "$name 未在运行（没有 pid 记录）"; return 0; fi
      warn "$name 没有 pid 记录，但按 --force 继续复核端口 $port" ;;
    stale)
      # pid 记录失效有两种情形：进程真没了；或者启动器（npx / npm exec / 包装 shell）自己退出，
      # 把真服务进程孤儿化了——后者端口仍被本项目进程占着，此时按 pid 不敢动（PID 可能已被复用），
      # 但可以用"端口归属 + 工作目录"把它认回来，认得回就正常停止，认不回才交回人工。
      ours="$(attributable_pids "$port" "$srvdir")"
      if [ -n "$ours" ]; then
        warn "$name 的 pid 记录已失效，但端口 $port 上的进程工作目录属本项目，确认是我的进程（pid ${ours// /,}）后停止"
        for pid in $ours; do stop_pid "$pid"; done
      else
        warn "$name 的 pid 记录对不上本项目进程（进程已退出或 PID 已被复用），只清理状态、不动任何进程"
      fi
      rm -f "$pidfile" "$markerfile" ;;
    running)
      printf '%s 正在停止 %s（pid %s）…\n' "$DEVRUN_TAG" "$name" "$pid"
      if stop_pid "$pid"; then ok "$name 已优雅退出（pid $pid）"
      else warn "$name 在 ${DEVRUN_STOP_GRACE:-10}s 内未响应 TERM，已发 KILL"; fi
      rm -f "$pidfile" "$markerfile" ;;
  esac
  # 端口复核：next/ Spring Boot 都可能留下子进程占端口，"进程没了"不等于"端口空了"。
  msg="$(port_probe "$port")" || ret=$?
  case "$ret" in
    0) ok "$name 端口 $port 已释放"; return 0 ;;
    2) warn "$name 端口 $port 无法确认（本机缺 ss/lsof）"; return 0 ;;
  esac
  if [ "$FORCE" = 1 ]; then
    # kill_by_port 自己会打成功或失败的原因，这里只负责把结论变成退出码，不重复输出。
    if kill_by_port "$name" "$port"; then return 0; fi
    return 1
  fi
  fail "$name 进程已停，但端口 $port 仍被占用。$msg"
  printf '%s       处理：确认那是本项目遗留进程 → make dev-down ARGS=--force；否则先查归属（sudo ss -ltnp / fuser -n tcp %s）\n' \
         "$DEVRUN_TAG" "$port" >&2
  return 1
}

# 先前端后后端：反序会让前端在关闭窗口里对已消失的后端刷一串 ECONNREFUSED，噪声盖住真信息。
RC=0
stop_service "前端" "$FRONTEND_PID_FILE" "$FRONTEND_MARKER_FILE" "$FRONTEND_MARKER_DEFAULT" "$FRONTEND_PORT" "$FRONTEND_DIR" || RC=1
stop_service "后端" "$BACKEND_PID_FILE"  "$BACKEND_MARKER_FILE"  "$BACKEND_MARKER_DEFAULT"  "$BACKEND_PORT"  "$BACKEND_DIR"  || RC=1

# 两个 pid 记录都没了、且没有任何一边停失败，才算"全部停止"，此时才清 state.env。
# RC 必须参与判定：stale 分支会自己删 pid 文件，于是"端口仍被占用而失败"也会满足"两个 pid 文件都没了"，
# 那时把 state.env 一起删掉，就等于抹掉真实端口的记录——下一轮 dev-down 退回默认 3000 复核，
# 把同一个谎报成功再演一遍，而人已经查过一次、不会再查。留着状态才谈得上"方便下次复核"。
if [ ! -f "$BACKEND_PID_FILE" ] && [ ! -f "$FRONTEND_PID_FILE" ] && [ "$RC" = 0 ]; then
  clear_run_state
  printf '%s ----\n' "$DEVRUN_TAG"
  ok "已全部停止，状态已清理（$RUN_DIR）；日志保留：$(basename "$BACKEND_LOG") / $(basename "$FRONTEND_LOG")"
  printf '%s 数据说明：后端内嵌 H2 内存库随进程退出销毁，下次 make dev-up 会按 dev profile 重新灌 scripts/seed_homepage.sql\n' "$DEVRUN_TAG"
  if [ "$DEVRUN_WARNS" -gt 0 ]; then printf '%s 另有 %s 条 WARN，均不阻塞关闭\n' "$DEVRUN_TAG" "$DEVRUN_WARNS"; fi
fi
exit "$RC"
