#!/usr/bin/env bash
# dev-up.sh — 一键启动后端 + 前端（被 make dev-up 调用；停止见 scripts/dev-down.sh）
#
# 适用环境：Linux / macOS，bash 4+；被管进程两个——Spring Boot（java）与 Next.js（node）。
# 启动动作：后端优先跑 boot jar，无 jar 时回退 `java -cp target/classes:<离线 classpath>`（cwd 必须是
#           backend/，否则 application-dev.yml 里 ../scripts/seed_homepage.sql 的相对路径解析不到）；
#           前端跑 next dev（--build 走 next start），并自动注入 APP_ORIGIN / BACKEND_URL。
# 幂等口径：两个服务都已 running → 原样报"已在运行"并退 0，不重复拉起；只有一个在跑 → 只补缺的那个。
# 失败排查：$DEVRUN_ROOT/.run/backend.log 与 .run/frontend.log（失败自动 tail 末 15 行）；
#           端口冲突会直接打印占用者与建议命令，本脚本绝不代杀陌生进程。
#
# 用法：bash scripts/dev-up.sh [选项]        （等价 make dev-up）
#   --backend-port N    后端端口，默认 8080（= application.yml 的 server.port）
#   --frontend-port N   前端端口，默认 3000
#   --profile NAME      Spring profile，默认 dev（灌 ../scripts/seed_homepage.sql）；传 '' 则不指定
#   --build             前端用 next start（需先 make build 产出 .next/）；缺省 next dev
#   -h, --help          显示本用法
# 环境变量：BACKEND_PORT / FRONTEND_PORT / DEVRUN_ROOT / DEVRUN_STATE_DIR / BACKEND_JAR /
#           DEVRUN_READY_TIMEOUT（就绪等待秒，默认 90）/ DEVRUN_PROBE（测试注入端口探测）
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
DEVRUN_ROOT="${DEVRUN_ROOT:-$(cd "$SCRIPT_DIR/.." && pwd)}"
# shellcheck source=devrun-common.sh
. "$SCRIPT_DIR/devrun-common.sh"
# 缺省灌 dev profile（首页榜单要有种子数据）；显式 --profile '' 或外部环境变量可关掉。
SPRING_PROFILE="${SPRING_PROFILE-dev}"
# 本地凭据：仓库根 .env 存在就整体导出（Spring Boot 不读 .env 文件，只能在这里注入）。
# 这是凭据进进程的唯一入口——入库文件里只有 ${SPRING_DATASOURCE_*} 占位符，没有口令字面量。
# 外部环境变量优先：.env 只补位，不覆盖调用方显式给出的值。
if [ -f "$DEVRUN_ROOT/.env" ]; then
  while IFS= read -r _kv; do
    case "$_kv" in ''|'#'*) continue ;; esac
    _k="${_kv%%=*}"
    if [ -z "${!_k:-}" ]; then export "$_kv"; fi
  done < "$DEVRUN_ROOT/.env"
  unset _kv _k
fi

usage() {
  cat <<'USAGE'
用法：bash scripts/dev-up.sh [--backend-port N] [--frontend-port N] [--profile NAME] [--build] [-h]
      等价命令：make dev-up（停止：make dev-down）
  --backend-port N   后端端口，默认 8080
  --frontend-port N  前端端口，默认 3000
  --profile NAME     Spring profile，默认 dev（灌首页种子数据）；传 '' 表示不指定
  --build            前端改用 next start（需先 make build 产出 .next/）
  -h, --help         本帮助
状态与日志：<repo>/.run/{backend,frontend}.{pid,log} 与 .run/state.env（已在 .gitignore 内）
USAGE
}

need_value() { # need_value <选项名> <剩余参数个数>；缺值就报错退 2，不让 shift 静默炸
  if [ "$2" -lt 2 ]; then
    printf '[dev-up] FAIL  %s 缺少取值（--profile 可以显式传 '\'''\'' 表示不指定）\n\n' "$1" >&2
    usage >&2
    exit 2
  fi
}
while [ $# -gt 0 ]; do
  case "$1" in
    --backend-port)  need_value "$1" $#; BACKEND_PORT="$2";  shift 2 ;;
    --frontend-port) need_value "$1" $#; FRONTEND_PORT="$2"; shift 2 ;;
    --profile)       need_value "$1" $#; SPRING_PROFILE="$2"; shift 2 ;;
    --build)         FRONTEND_MODE="start"; shift ;;
    -h|--help)       usage; exit 0 ;;
    *) printf '[dev-up] FAIL  未知参数：%s\n\n' "$1" >&2; usage >&2; exit 2 ;;
  esac
done
devrun_init dev-up
for p in "$BACKEND_PORT" "$FRONTEND_PORT"; do
  case "$p" in (*[!0-9]*|'') printf '[dev-up] FAIL  端口必须是纯数字，收到：%s\n' "$p" >&2; exit 2 ;; esac
done
BACKEND_URL_PROBE="http://127.0.0.1:$BACKEND_PORT/api/hello"
FRONTEND_URL_PROBE="http://127.0.0.1:$FRONTEND_PORT/"
# 端口必须作为程序参数交给进程：Spring Boot 只认 --server.port，不传就永远绑
# application.yml 的 8080，而探针探的是 $BACKEND_PORT——实测这会让 dev-up 在
# 8080 被别的进程占用时"启动失败 + 探针超时"，--backend-port 形同无效。
SPRING_ARGS=("--server.port=$BACKEND_PORT")
[ -n "$SPRING_PROFILE" ] && SPRING_ARGS+=("--spring.profiles.active=$SPRING_PROFILE")

# 端口只在"要启动"时才检查：已 running 的服务自己就占着端口，检查它等于自己撞自己。
require_port_free() { # require_port_free <名称> <端口>
  local name="$1" p="$2" msg="" ret=0
  msg="$(port_probe "$p")" || ret=$?
  case "$ret" in
    0) ok "$name 目标端口 $p 空闲" ;;
    1) fail "$name 需要的端口 $p 已被占用。$msg"
       printf '%s       处理：若是本项目遗留实例 → make dev-down；否则先确认归属再释放（sudo ss -ltnp / fuser -n tcp %s）\n' \
              "$DEVRUN_TAG" "$p" >&2
       return 1 ;;
    *) fail "$name 无法判断端口 $p 是否空闲：$msg"
       printf '%s       处理：装上 iproute2（ss）或 lsof 后重试——本脚本不猜端口空闲，宁可不启动\n' "$DEVRUN_TAG" >&2
       return 1 ;;
  esac
  return 0
}

# boot jar 里的 BOOT-INF/classes/application.yml 是"打包那一刻"的副本：改了
# backend/src/main/resources/application.yml 却不重新 make build，跑起来读到的仍是旧配置，
# 而启动日志看起来完全正常 —— 这种"配置怎么没生效"最难自查，所以选 jar 前先比一次内容。
# 判据只能是内容比对：Maven 可重现构建把 jar 条目时间统一归零成 02-01 00:00，
# 拿 mtime 比源码必然得出相反结论（实测）。比较全程离线，不联网、不重建。
# 覆盖面仅限这一个配置文件：它不判断 Java 代码是否陈旧（那需要构建指纹，已列 Out of Scope），
# 所以文案只说"内嵌配置"，不写成"构建物过时"。
warn_if_jar_config_stale() { # warn_if_jar_config_stale <jar>；任何取不到内容的情况都降级跳过，绝不让 dev-up 失败
  local jar="$1" src="$BACKEND_DIR/src/main/resources/application.yml" tmp
  [ -f "$src" ] || return 0
  if ! command -v unzip >/dev/null 2>&1; then
    warn "本机缺 unzip，跳过 boot jar 内嵌配置新鲜度检查（配置改动后请自行确认已 make build）"
    return 0
  fi
  tmp="$(mktemp 2>/dev/null)" || return 0
  # 必须落临时文件再 cmp：用 $(unzip -p) 会吃掉结尾换行，内容一致也会被判成不一致（噪声 WARN）。
  if ! unzip -p "$jar" BOOT-INF/classes/application.yml > "$tmp" 2>/dev/null; then
    rm -f "$tmp"
    warn "boot jar 里读不到 BOOT-INF/classes/application.yml（不是 boot jar？），跳过内嵌配置新鲜度检查"
    return 0
  fi
  if cmp -s "$tmp" "$src"; then rm -f "$tmp"; return 0; fi
  rm -f "$tmp"
  warn "boot jar 内嵌配置落后于源码：jar 里的 BOOT-INF/classes/application.yml 与 backend/src/main/resources/application.yml 不一致，配置改动不会生效，先 make build 再重启"
  printf '%s       说明：本检查只比对该配置文件，不判断 Java 代码是否陈旧\n' "$DEVRUN_TAG"
  return 0
}

# 后端启动命令解析：boot jar 优先（自带依赖，最接近生产），退化到离线 classpath 直跑。
# 不用 `mvn spring-boot:run`：jar 自带依赖、最接近生产，classpath 直跑也省掉每次 Maven 进程重新解析
# （该插件 MUST 带 -o，否则联网解析在无网络环境直接失败，见 application-dev.yml 注释）。
resolve_backend() {
  local jar="" cpfile="$BACKEND_DIR/target/classpath.txt"
  if [ -n "${BACKEND_JAR:-}" ]; then
    [ -f "$BACKEND_JAR" ] || { fail "BACKEND_JAR 指向的文件不存在：$BACKEND_JAR"; return 1; }
    jar="$BACKEND_JAR"
  else
    jar="$(ls -1t "$BACKEND_DIR"/target/backend-*.jar 2>/dev/null | grep -v '\.original$' | head -1 || true)"
  fi
  if [ -n "$jar" ]; then
    BACKEND_MODE="jar"; BACKEND_MARKER="$(basename "$jar")"
    BACKEND_CMD=(java -jar "$jar")
    ok "后端启动方式：boot jar（$BACKEND_MARKER）"
    warn_if_jar_config_stale "$jar"
    return 0
  fi
  if [ ! -d "$BACKEND_DIR/target/classes" ]; then
    fail "后端无可用的 jar，也没有 target/classes"
    printf '%s       处理：make build（出 jar）或 make setup && make typecheck（出 classes）后重试\n' "$DEVRUN_TAG" >&2
    return 1
  fi
  if [ ! -s "$cpfile" ]; then
    warn "缺 target/classpath.txt，用 mvn -o 离线生成（约 5s）"
    ( cd "$BACKEND_DIR" && mvn -o -B -q dependency:build-classpath \
        -Dmdep.outputFile=target/classpath.txt -DincludeScope=runtime ) \
      || { fail "离线生成 classpath 失败（本地仓库不完整？）：改跑 make build 产出 boot jar 后重试"; return 1; }
  fi
  BACKEND_MODE="classes"; BACKEND_MARKER="$BACKEND_MARKER_DEFAULT"
  BACKEND_CMD=(java -cp "target/classes:$(cat "$cpfile")" com.example.app.Application)
  ok "后端启动方式：target/classes + 离线 classpath（无 boot jar）"
  return 0
}

# 统一的后台拉起：清空旧日志 → 记 PID → 记命令行特征（供 dev-down 复核归属）→ setsid 脱离启动它的那条命令。
launch() { # launch <pid文件> <命令行特征> <日志> <cwd> <命令...>；marker 文件按 pid 文件名推导
  local pidfile="$1" marker="$2" log="$3" cwd="$4"; shift 4
  : > "$log"
  printf '%s\n' "$marker" > "${pidfile%.pid}.marker"
  # 两个细节都不能省，否则记进 pid 文件的是"壳"而不是服务：
  #   exec   —— 后台任务写 `cd x && cmd &` 时，$! 是那个子 shell，真服务是它的子进程；
  #             exec 让子 shell 被服务进程本身替换，pid 才对得上（实测 java 曾差 1）。
  #   set -m —— 让后台任务自成进程组、$! 即组长。服务普遍是 env/npx 包装 + java/next-server
  #             监听两级，只杀组长会留下监听进程占着端口，dev-down 就得靠人工 --force。
  # 刻意不加 setsid：实测它只让服务自成新会话（sid==pid），却并不能让服务活过"整条命令结束"
  # ——在按 PID namespace/容器回收执行环境里（沙箱、部分 CI runner），命令退出时整个 namespace
  # 连同服务一起销毁，nohup 与 setsid 都挡不住（实测两端口在下一条命令里同时为空）。
  # 真要跨命令常驻，只能把 dev-up 挂到宿主提供的受管后台任务上，详见 scripts/README.md。
  ( set -m; cd "$cwd" && exec nohup "$@" >>"$log" 2>&1 & echo $! > "$pidfile" )
}

start_backend() {
  local st; st="$(svc_state "$BACKEND_PID_FILE" "$(read_marker "$BACKEND_MARKER_FILE" "$BACKEND_MARKER_DEFAULT")")"
  if [ "$st" = "running" ]; then
    ok "后端已在运行：pid $(read_pid "$BACKEND_PID_FILE")，端口 $BACKEND_PORT —— 不重复启动"
    return 0
  fi
  if [ "$st" = "stale" ]; then warn "backend.pid 陈旧（进程已退出或 PID 被复用），按未启动处理"; fi
  require_port_free "后端" "$BACKEND_PORT" || return 1
  resolve_backend || return 1
  launch "$BACKEND_PID_FILE" "$BACKEND_MARKER" "$BACKEND_LOG" "$BACKEND_DIR" \
         "${BACKEND_CMD[@]}" ${SPRING_ARGS[@]+"${SPRING_ARGS[@]}"}
  ok "后端已拉起：pid $(read_pid "$BACKEND_PID_FILE")（cwd=backend/，profile=${SPRING_PROFILE:-<未指定>}）"
}

start_frontend() {
  local st; st="$(svc_state "$FRONTEND_PID_FILE" "$(read_marker "$FRONTEND_MARKER_FILE" "$FRONTEND_MARKER_DEFAULT")")"
  if [ "$st" = "running" ]; then
    ok "前端已在运行：pid $(read_pid "$FRONTEND_PID_FILE")，端口 $FRONTEND_PORT —— 不重复启动"
    return 0
  fi
  if [ "$st" = "stale" ]; then warn "frontend.pid 陈旧（进程已退出或 PID 被复用），按未启动处理"; fi
  require_port_free "前端" "$FRONTEND_PORT" || return 1
  [ -d "$FRONTEND_DIR/node_modules" ] \
    || { fail "前端缺 node_modules"; printf '%s       处理：make setup（幂等，只装依赖）\n' "$DEVRUN_TAG" >&2; return 1; }
  if [ "$FRONTEND_MODE" = "start" ] && [ ! -d "$FRONTEND_DIR/.next" ]; then
    fail "--build 模式需要 .next/，但它不存在"
    printf '%s       处理：make build 后重试，或去掉 --build 用 next dev\n' "$DEVRUN_TAG" >&2
    return 1
  fi
  # APP_ORIGIN / BACKEND_URL 必须显式注入：frontend/.env.local.example 写明"非 3000 端口不改 APP_ORIGIN
  # 会让榜单区块拿到空数据只剩骨架"。把端口两个参数拼成一对，是这里唯一不能省的防呆。
  FRONTEND_CMD=(env "APP_ORIGIN=http://localhost:$FRONTEND_PORT" "BACKEND_URL=http://localhost:$BACKEND_PORT"
                npx next "${FRONTEND_MODE}" -p "$FRONTEND_PORT")
  launch "$FRONTEND_PID_FILE" "$FRONTEND_MARKER_DEFAULT" "$FRONTEND_LOG" "$FRONTEND_DIR" "${FRONTEND_CMD[@]}"
  ok "前端已拉起：pid $(read_pid "$FRONTEND_PID_FILE")（next ${FRONTEND_MODE}）"
}

# ---- 主流程：先拉起（互相独立，谁失败不连累另一个）→ 再统一等就绪 → 全部就绪才写 state ----
BE_OK=1; FE_OK=1
start_backend  || BE_OK=0
start_frontend || FE_OK=0
# 已 running 的服务也探一次：让"重复执行 dev-up"顺带变成一次健康检查，而不是只看 pid 文件。
if [ "$BE_OK" = 1 ] && ! wait_ready "后端" "$(read_pid "$BACKEND_PID_FILE")" "$BACKEND_URL_PROBE" "$BACKEND_LOG"; then
  BE_OK=0
fi
if [ "$FE_OK" = 1 ] && ! wait_ready "前端" "$(read_pid "$FRONTEND_PID_FILE")" "$FRONTEND_URL_PROBE" "$FRONTEND_LOG"; then
  FE_OK=0
fi

if [ "$BE_OK" = 1 ] && [ "$FE_OK" = 1 ]; then
  save_state
  printf '%s ----\n' "$DEVRUN_TAG"
  ok "后端 http://localhost:$BACKEND_PORT/api/hello（方式 $(state_get BACKEND_MODE "$BACKEND_MODE")）  日志 $BACKEND_LOG"
  ok "前端 http://localhost:$FRONTEND_PORT/（方式 next $(state_get FRONTEND_MODE "$FRONTEND_MODE")）  日志 $FRONTEND_LOG"
  printf '%s 停止：make dev-down（可重复执行；无状态时直接报"未在运行"）\n' "$DEVRUN_TAG"
  if [ "$DEVRUN_WARNS" -gt 0 ]; then printf '%s 另有 %s 条 WARN，不影响本次启动\n' "$DEVRUN_TAG" "$DEVRUN_WARNS"; fi
  exit 0
fi

fail "启动未完全成功（后端 %s / 前端 %s）：修好后直接重跑本脚本，已起来的部分会被识别为\"已在运行\"" \
     "$([ "$BE_OK" = 1 ] && echo OK || echo FAIL)" "$([ "$FE_OK" = 1 ] && echo OK || echo FAIL)"
printf '%s 状态目录：%s（pid / 日志 / state.env）\n' "$DEVRUN_TAG" "$RUN_DIR" >&2
exit 1
