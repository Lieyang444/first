# shellcheck shell=bash
# devrun-common.sh — 启停脚本的共享层，被 dev-up.sh / dev-down.sh 以 source 引入。
# 不单独执行，因此无独立 Makefile target；命令面见 make dev-up / make dev-down。
# 失败排查线索：状态与日志一律在 $DEVRUN_ROOT/.run/（backend.log / frontend.log / *.pid / state.env）。
#
# 设计约束（勿放宽，它们是幂等性的来源）：
# - 只管理本脚本自己拉起并记录过 PID 的进程。陌生进程占用端口时报错退出，绝不代杀，
#   除非调用方显式给出 --force（见 dev-down.sh）。
# - PID 存活必须同时校验命令行含本项目特征（project_marker），防 PID 复用误杀无关进程。
# - 状态目录可用 DEVRUN_STATE_DIR 覆盖、仓库根可用 DEVRUN_ROOT 覆盖，供单元测试注入 fixture。

# 仓库根：由本文件自身位置推得（source 时 BASH_SOURCE[0] 即本文件路径），可被 DEVRUN_ROOT 覆盖。
: "${DEVRUN_ROOT:=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# 启动方式由 dev-up 探测后写入 state.env，也便于 dev-down 与人工复核实际跑的是哪种：
BACKEND_MODE="unknown"    # jar（boot jar）| classes（离线 classpath 直跑）
: "${FRONTEND_MODE:=dev}" # dev（next dev，缺省）| start（next start，需先 make build）；--build 或外部环境变量切换
# SPRING_PROFILE 刻意不在这里给默认值：dev-up 用 ${SPRING_PROFILE-dev} 兜默认，好让外部环境变量能生效。
# 进程命令行特征串：PID 存活之外还要命中它，才认定"是本脚本拉起的那个进程"。
BACKEND_MARKER="com.example.app"   # classes 形态命中主类全名；jar 形态 -jar 路径含 backend-*.jar，故两者都含此片段

# ---- 输出：固定三档，便于测试 grep，也便于人在失败时一眼定位 ----
devrun_init() { # devrun_init <标签，如 dev-up>
  DEVRUN_TAG="[$1]"; DEVRUN_WARNS=0
  mkdir -p "$RUN_DIR"
}
ok()   { printf '%s OK    %s\n' "$DEVRUN_TAG" "$*"; }
warn() { printf '%s WARN  %s\n' "$DEVRUN_TAG" "$*" >&2; DEVRUN_WARNS=$((DEVRUN_WARNS + 1)); }
DEVRUN_WARNS=0
fail() { printf '%s FAIL  %s\n' "$DEVRUN_TAG" "$*" >&2; }
die()  { fail "$*"; exit 1; }

# 失败必须可行动：把日志尾巴直接打出来，省掉"再去 cat 日志"这一步。
tail_log() { # tail_log <日志路径> [行数]
  local f="$1" n="${2:-15}"
  if [ -s "$f" ]; then
    printf '%s 末 %s 行日志（%s）：\n' "$DEVRUN_TAG" "$n" "$f" >&2
    tail -n "$n" "$f" >&2 2>/dev/null || true
  else
    printf '%s 日志为空（%s）：进程可能根本没起来，检查启动命令是否报错在 stderr\n' "$DEVRUN_TAG" "$f" >&2
  fi
}
ROOT="$DEVRUN_ROOT"
RUN_DIR="${DEVRUN_STATE_DIR:-$ROOT/.run}"
BACKEND_DIR="$ROOT/backend"
FRONTEND_DIR="$ROOT/frontend"

# 端口默认值：与 application.yml 的 server.port 和 .env.local.example 的 APP_ORIGIN 保持一致。
# 赋默认值之前先记下"调用方本次有没有显式给端口"：赋完值就无从区分 3000 是人指定的还是兜底来的，
# 而 ports_from_state 要靠这个信息决定 state.env 能不能覆盖它（显式指令必须赢过上一轮的记忆）。
BACKEND_PORT_EXPLICIT="${BACKEND_PORT:-}"
FRONTEND_PORT_EXPLICIT="${FRONTEND_PORT:-}"
BACKEND_PORT="${BACKEND_PORT:-8080}"
FRONTEND_PORT="${FRONTEND_PORT:-3000}"
BACKEND_PID_FILE="$RUN_DIR/backend.pid"
FRONTEND_PID_FILE="$RUN_DIR/frontend.pid"
BACKEND_LOG="$RUN_DIR/backend.log"
FRONTEND_LOG="$RUN_DIR/frontend.log"
STATE_FILE="$RUN_DIR/state.env"
BACKEND_MARKER_FILE="$RUN_DIR/backend.marker"
FRONTEND_MARKER_FILE="$RUN_DIR/frontend.marker"
# 特征串缺省值：marker 文件缺失（老状态目录/手工放的文件）时用它兜底。
# 前端用绝对路径下的 node_modules，比裸 "next" 更难撞上无关进程。
BACKEND_MARKER_DEFAULT="com.example.app"
FRONTEND_MARKER_DEFAULT="$FRONTEND_DIR/node_modules"

# ---- 端口探测 ----
# 端口探测顺序 ss → lsof，两者都缺时判为 UNKNOWN（退 2）而不是假装空闲：
# 误判空闲会让 dev-up 起在冲突端口上、把 EADDRINUSE 埋进日志里，比当场报错更难查。
# 单元测试用 DEVRUN_PROBE=<函数名> 注入确定结果，因此测试不碰真实网络与端口。
port_probe() { # port_probe <端口>；stdout=占用/UNKNOWN 说明；退 0 空闲 / 1 占用 / 2 无法判定
  if [ -n "${DEVRUN_PROBE:-}" ]; then "$DEVRUN_PROBE" "$1"; return $?; fi
  local p="$1" raw
  if command -v ss >/dev/null 2>&1; then
    if raw="$(ss -ltn 2>/dev/null)"; then
      if printf '%s\n' "$raw" | grep -qE "[:.]$p[[:space:]]"; then
        printf '监听者：%s' "$(port_owner "$p")"
        return 1
      fi
      return 0
    fi
  fi
  if command -v lsof >/dev/null 2>&1; then
    if lsof -nP -iTCP:"$p" -sTCP:LISTEN >/dev/null 2>&1; then
      printf '监听者：%s' "$(port_owner "$p")"
      return 1
    fi
    return 0
  fi
  printf '本机没有 ss 也没有 lsof，无法判断端口 %s 是否空闲\n' "$p"
  return 2
}

# ---- 进程归属与状态 ----
# 只认"本脚本记下的 PID 且命令行命中特征串"的进程。PID 会被复用，光看 kill -0 会把无关进程当自己人杀。
read_pid() { # read_pid <pid文件>；stdout=pid，无记录则空
  local f="$1"
  [ -s "$f" ] || return 0
  head -1 "$f" | tr -dc '0-9' || true
}

read_marker() { # read_marker <特征文件> <缺省特征>
  if [ -s "$1" ]; then head -1 "$1"; else printf '%s' "$2"; fi
}

pid_cmdline() { # pid_cmdline <pid>；stdout=命令行，取不到则空
  local pid="$1" cmd=""
  if [ -r "/proc/$pid/cmdline" ]; then cmd="$(tr '\0' ' ' < "/proc/$pid/cmdline" 2>/dev/null || true)"; fi
  [ -n "$cmd" ] || cmd="$(ps -o args= -p "$pid" 2>/dev/null || true)"
  printf '%s' "$cmd"
}

# 三态是幂等性的基础：running 就别重复启动，stale 就明确说"状态陈旧"而不是静悄悄放过。
svc_state() { # svc_state <pid文件> <特征串>；stdout=running|stale|stopped
  local pid cmd
  pid="$(read_pid "$1")"
  if [ -z "$pid" ]; then printf 'stopped'; return 0; fi
  if ! kill -0 "$pid" 2>/dev/null; then printf 'stale'; return 0; fi
  cmd="$(pid_cmdline "$pid")"
  if [ -z "$cmd" ]; then printf 'stale'; return 0; fi   # 看不到命令行就不认，交给人判断，绝不代杀
  case "$cmd" in
    *"$2"*) printf 'running' ;;
    *) printf 'stale' ;;
  esac
  return 0
}

# 温和退出优先：TERM → 轮询确认端口进程真的没了 → 超宽限期才 KILL。
# 只有确认 pid 就是组长时才按整组发信号——对着一个普通进程发 -pgid 会误伤同组里的无关进程。
_is_group_leader() { # _is_group_leader <pid>
  local pgid
  pgid="$(ps -o pgid= -p "$1" 2>/dev/null | tr -d ' ')"
  [ -n "$pgid" ] && [ "$pgid" = "$1" ]
}

# 僵尸态进程的 kill -0 仍返回成功，会让优雅等待白等满宽限期，所以"还活着"要排除 Z 态。
_is_alive() { # _is_alive <pid>
  local st
  kill -0 "$1" 2>/dev/null || return 1
  st="$(ps -o stat= -p "$1" 2>/dev/null | tr -d ' ')"
  case "$st" in (Z*) return 1 ;; esac
  return 0
}

# 组长看整组还有没有活口：服务的监听进程往往是组长的子进程，组长退了不等于监听进程退了。
_tree_alive() { # _tree_alive <pid>
  if _is_group_leader "$1"; then
    kill -0 -- "-$1" 2>/dev/null || return 1
    return 0
  fi
  _is_alive "$1"
}

stop_pid() { # stop_pid <pid> [宽限秒]；退 0 已自行退出 / 1 靠强杀才退
  local pid="$1" grace="${2:-${DEVRUN_STOP_GRACE:-10}}" waited=0 target="$1"
  if _is_group_leader "$pid"; then target="-$pid"; fi
  kill -TERM "$target" 2>/dev/null || kill -TERM "$pid" 2>/dev/null || true
  while _tree_alive "$pid"; do
    if [ "$waited" -ge "$grace" ]; then
      kill -KILL "$target" 2>/dev/null || kill -KILL "$pid" 2>/dev/null || true
      return 1
    fi
    sleep 1
    waited=$((waited + 1))
  done
  return 0
}

# 归属信息拿不到不影响"被占用"的判定，只影响提示的可读性，所以失败退化为 unknown。
port_owner() { # port_owner <端口>；stdout 归属描述（可能为 unknown）
  local p="$1" o=""
  command -v ss >/dev/null 2>&1 && o="$(ss -ltnpH "sport = :$p" 2>/dev/null | grep -o 'users:.*' | head -1 || true)"
  [ -z "$o" ] && command -v lsof >/dev/null 2>&1 \
    && o="$(lsof -nP -iTCP:"$p" -sTCP:LISTEN -Fpc 2>/dev/null | tr '\n' ' ' || true)"
  [ -n "$o" ] || o="未知（可能权限不足或进程不在本进程可见域）；可用 sudo ss -ltnp 或 fuser -n tcp $p 查"
  printf '%s' "$o"
}

port_pids() { # port_pids <端口>；stdout=持有该端口的 pid 列表（空格分隔，可能为空）
  local p="$1" out=""
  command -v lsof >/dev/null 2>&1 \
    && out="$(lsof -t -nP -iTCP:"$p" -sTCP:LISTEN 2>/dev/null | sort -u | tr '\n' ' ' || true)"
  [ -n "${out// /}" ] || { command -v ss >/dev/null 2>&1 \
    && out="$(ss -ltnpH "sport = :$p" 2>/dev/null | grep -oE 'pid=[0-9]+' | cut -d= -f2 | sort -u | tr '\n' ' ' || true)"; }
  printf '%s' "${out% }"
}

proc_cwd() { # proc_cwd <pid>；进程工作目录（读不到则空）
  readlink "/proc/$1/cwd" 2>/dev/null || true
}

# 归因凭"端口归属 + 工作目录"，不凭命令行：next 会把进程标题改写成
# "next-server (vX.Y)"，argv 被覆盖后命令行里根本找不到本项目的特征串；
# 而 cwd 是启动时继承的，改不掉，也足以区分"是不是这个项目的进程"。
attributable_pids() { # attributable_pids <端口> <本项目目录>；stdout=确属该目录的 pid 列表
  local p="$1" dir="$2" pid cwd out=""
  for pid in $(port_pids "$p"); do
    cwd="$(proc_cwd "$pid")"
    case "$cwd" in
      "$dir"|"$dir"/*) out="$out $pid" ;;
    esac
  done
  printf '%s' "${out# }"
}

# ---- 就绪轮询 ----
# 后端就绪探针用 /api/hello（HelloController，不依赖 DB；后端没有 /api/health，别用）。
# curl 必须带 --noproxy '*'：本环境代理会接管对 127.0.0.1 的请求（仓库既有约定）。
# DEVRUN_READY_TIMEOUT=0 → 首轮即判失败且不 sleep，单测靠它走失败分支（测试不许 sleep）。
http_ready() { # http_ready <url>；退 0 = 已就绪
  curl -sS --noproxy '*' -o /dev/null --max-time 3 "$1" 2>/dev/null
}

wait_ready() { # wait_ready <名称> <pid> <url> <日志>
  local name="$1" pid="$2" url="$3" log="$4" waited=0
  local timeout="${DEVRUN_READY_TIMEOUT:-90}" step="${DEVRUN_READY_INTERVAL:-1}"
  while :; do
    if http_ready "$url"; then ok "$name 就绪：$url（等待 ${waited}s）"; return 0; fi
    if ! kill -0 "$pid" 2>/dev/null; then
      fail "$name 进程中途退出（pid $pid），没到就绪态"
      tail_log "$log"
      return 1
    fi
    if [ "$waited" -ge "$timeout" ]; then
      fail "$name 在 ${timeout}s 内未就绪：$url"
      tail_log "$log"
      return 1
    fi
    sleep "$step"
    waited=$((waited + step))
  done
}

# ---- 状态记录 ----
# 这里"保存状态"只到"记下本次启停参数"为止：dev profile 连真实 MySQL（不再是内嵌 H2），数据本来就在
# 库服务器上，没有应用侧需要落盘或导出的持久状态；每次启动再由 dev profile 重灌 ../scripts/seed_homepage.sql。
save_state() {
  { printf 'BACKEND_PORT=%s\n' "$BACKEND_PORT"
    printf 'FRONTEND_PORT=%s\n' "$FRONTEND_PORT"
    printf 'BACKEND_MODE=%s\n' "$BACKEND_MODE"
    printf 'FRONTEND_MODE=%s\n' "$FRONTEND_MODE"
    printf 'SPRING_PROFILE=%s\n' "${SPRING_PROFILE:-}"
    printf 'STARTED_AT=%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  } > "$STATE_FILE"
}

# 读取上次记录的某个键。刻意不 source state.env：source 会把上次的端口盖掉用户本次的 --*-port。
state_get() { # state_get <键> <缺省值>
  local v=""
  if [ -s "$STATE_FILE" ]; then v="$(grep -m1 "^$1=" "$STATE_FILE" 2>/dev/null | cut -d= -f2- || true)"; fi
  if [ -n "$v" ]; then printf '%s' "$v"; else printf '%s' "$2"; fi
}

# 把端口对齐到 dev-up 实际绑定的端口，优先级写死：本次显式给的环境变量 > state.env 记的真实端口 > 默认值。
# dev-down 必须调它。dev-up 支持 --frontend-port，服务可以完全不在 3000；曾经 dev-down 只看默认端口，
# 于是自定义端口下 stale 分支按 3000 反查必然认不回，脚本一边把服务留在原地跑着、
# 一边打印"端口 3000 已释放"和"已全部停止"——谎报成功比报错坏，因为人不会再查第二遍。
# dev-up 刻意不调：它是端口的决定者，若也继承上一轮的值，人就换不了端口了。
ports_from_state() {
  [ -f "$STATE_FILE" ] || return 0
  if [ -z "$BACKEND_PORT_EXPLICIT" ];  then BACKEND_PORT="$(state_get BACKEND_PORT "$BACKEND_PORT")"; fi
  if [ -z "$FRONTEND_PORT_EXPLICIT" ]; then FRONTEND_PORT="$(state_get FRONTEND_PORT "$FRONTEND_PORT")"; fi
}

# 只删状态文件，不动日志：日志是排查现场，清掉就等于把证据扔了。
clear_run_state() {
  rm -f "$BACKEND_PID_FILE" "$FRONTEND_PID_FILE" "$STATE_FILE" \
        "$BACKEND_MARKER_FILE" "$FRONTEND_MARKER_FILE"
}
