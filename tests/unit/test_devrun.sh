#!/usr/bin/env bash
# test_devrun.sh — 启停脚本单元测试（TDD；无真实服务、无 sleep、无共享可变状态）
# 运行：bash tests/unit/test_devrun.sh（退出码 0 = 全部通过）
# 隔离手法：DEVRUN_STATE_DIR 指向 mktemp 目录（不碰仓库 .run/）、DEVRUN_PROBE 指向 fixture 里的
# 假探测脚本（不碰真实端口）、DEVRUN_READY_TIMEOUT=0（就绪等待走失败分支且不会 sleep）。
set -u
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
UP="$ROOT/scripts/dev-up.sh"
DOWN="$ROOT/scripts/dev-down.sh"
COMMON="$ROOT/scripts/devrun-common.sh"

pass=0; fail=0
report() { # report <描述> <断言结果 0/非0>
  if [ "$2" -eq 0 ]; then printf 'PASS %s\n' "$1"; pass=$((pass+1))
  else printf 'FAIL %s\n' "$1"; fail=$((fail+1)); fi
}
fixture() { # 造一个带三种假端口探测器的状态目录（空闲 / 占用 / 无法判定）
  local f; f="$(mktemp -d)"
  printf '#!/usr/bin/env bash\necho "监听者：测试注入 users:(\\"fake\\",pid=99999)"\nexit 1\n' > "$f/probe_busy"
  printf '#!/usr/bin/env bash\nexit 0\n' > "$f/probe_free"
  printf '#!/usr/bin/env bash\necho "本机没有 ss 也没有 lsof，无法判断"\nexit 2\n' > "$f/probe_unknown"
  chmod +x "$f/probe_busy" "$f/probe_free" "$f/probe_unknown"
  echo "$f"
}
# 端口刻意用高位未占用端口：即使探测被绕过也不会撞上真在监听的服务，--force 分支同样反查不到 PID。
run_up()   { DEVRUN_STATE_DIR="$FIX" DEVRUN_READY_TIMEOUT=0 DEVRUN_PROBE="$1" \
             BACKEND_PORT=59801 FRONTEND_PORT=59802 bash "$UP" "${@:2}" 2>&1; }
run_down() { DEVRUN_STATE_DIR="$FIX" DEVRUN_PROBE="$1" \
             BACKEND_PORT=59801 FRONTEND_PORT=59802 bash "$DOWN" "${@:2}" 2>&1; }

# T1：三个脚本语法合法（共享层被 source，不单独执行也要能解析）
bash -n "$COMMON" && bash -n "$UP" && bash -n "$DOWN"
report "T1 三脚本 bash -n 通过" $?

# T2：无状态时 dev-down 报"未在运行"并退 0（幂等基线）
FIX="$(fixture)"; out="$(run_down "$FIX/probe_free")"; code=$?
printf '%s' "$out" | grep -q '未在运行' && [ $code -eq 0 ] && [ -d "$FIX" ]
report "T2 无状态 dev-down 退 0 且提示未在运行" $?

# T3：连续两次 dev-down 结果一致（重复执行安全）
FIX="$(fixture)"; run_down "$FIX/probe_free" >/dev/null; c1=$?
out="$(run_down "$FIX/probe_free")"; c2=$?
[ "$c1" -eq 0 ] && [ "$c2" -eq 0 ] && printf '%s' "$out" | grep -q '未在运行'
report "T3 dev-down 重复执行仍退 0" $?

# T4：pid 记录指向已不存在的进程（stale）→ 只清状态、不动进程、退 0
FIX="$(fixture)"; echo 999999 > "$FIX/backend.pid"; echo 999998 > "$FIX/frontend.pid"
out="$(run_down "$FIX/probe_free")"; code=$?
[ $code -eq 0 ] && printf '%s' "$out" | grep -q 'WARN' && printf '%s' "$out" | grep -q '只清理状态' \
  && [ ! -f "$FIX/backend.pid" ] && [ ! -f "$FIX/frontend.pid" ]
report "T4 陈旧 pid（PID 已退出/被复用）只清状态且退 0" $?

# T5（安全边界）：端口被占用 → dev-up 拒绝启动、退 1、不写 pid，并给出可行动提示
FIX="$(fixture)"; out="$(run_up "$FIX/probe_busy")"; code=$?
[ $code -eq 1 ] && printf '%s' "$out" | grep -q '已被占用' && printf '%s' "$out" | grep -q '处理' \
  && [ ! -f "$FIX/backend.pid" ] && [ ! -f "$FIX/frontend.pid" ]
report "T5 端口占用时拒绝启动且不留半成品状态" $?

# T6（不猜端口）：探测不出结果（UNKNOWN）也必须失败，而不是"当它空闲"继续拉起
FIX="$(fixture)"; out="$(run_up "$FIX/probe_unknown")"; code=$?
[ $code -eq 1 ] && printf '%s' "$out" | grep -q '无法判断端口'
report "T6 端口无法判定时不启动" $?

# T7：进程已停但端口仍被陌生进程占用 → 默认失败，并把 --force 这条路告诉人
FIX="$(fixture)"; echo 999999 > "$FIX/backend.pid"
out="$(run_down "$FIX/probe_busy")"; code=$?
[ $code -eq 1 ] && printf '%s' "$out" | grep -q '仍被占用' && printf '%s' "$out" | grep -q -- '--force'
report "T7 端口未释放时默认失败并提示 --force" $?

# T8：--force 但反查不到持有进程（权限/可见域不足）→ 明确失败交回人工，绝不静默成功
FIX="$(fixture)"; echo 999999 > "$FIX/backend.pid"
out="$(run_down "$FIX/probe_busy" --force)"; code=$?
[ $code -eq 1 ] && printf '%s' "$out" | grep -q '定位不到'
report "T8 --force 定位不到进程时失败而非假装成功" $?

# T9（仓库纪律）：三处登记缺一即视为未完成 —— scripts/ + Makefile target + harness/commands.md
grep -q '^dev-up:' "$ROOT/Makefile" && grep -q '^dev-down:' "$ROOT/Makefile" \
  && make -C "$ROOT" -n dev-up >/dev/null 2>&1 && make -C "$ROOT" -n dev-down >/dev/null 2>&1 \
  && grep -q 'dev-up' "$ROOT/harness/commands.md" && grep -q 'dev-down' "$ROOT/harness/commands.md" \
  && grep -q 'dev-up.sh' "$ROOT/scripts/README.md" && grep -q 'dev-down.sh' "$ROOT/scripts/README.md"
report "T9 三处登记齐备（scripts/Makefile/commands.md）" $?

# T10：运行期状态目录 .run/ 必须被忽略，否则 pid/日志会污染工作树
grep -qE '^\.run/?$' "$ROOT/.gitignore"
report "T10 .gitignore 忽略 .run/" $?

# T11（回归）：端口必须落到子进程参数上。曾经 BACKEND_PORT 只用于探针与提示，
# Spring Boot 仍绑 application.yml 的 8080 → 8080 被占时"启动失败 + 探针超时"，--backend-port 形同无效。
# 手法：把 java/npx 换成只把 argv 写盘的桩（不真起 JVM、不真起 next），因此无网络、无 sleep。
# 两个桩各写各的文件：同一次 dev-up 会先后拉起后端与前端，共用一个文件会互相覆盖。
FIX="$(fixture)"; mkdir -p "$FIX/bin"
printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$@" > "$JAVA_ARGS_FILE"\n' > "$FIX/bin/java"
printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$@" > "$NPX_ARGS_FILE"\nexit 0\n' > "$FIX/bin/npx"
chmod +x "$FIX/bin/java" "$FIX/bin/npx"; : > "$FIX/fake.jar"
JAVA_ARGS_FILE="$FIX/backend.args" NPX_ARGS_FILE="$FIX/frontend.args" BACKEND_JAR="$FIX/fake.jar" \
  PATH="$FIX/bin:$PATH" DEVRUN_STATE_DIR="$FIX" DEVRUN_READY_TIMEOUT=0 DEVRUN_PROBE="$FIX/probe_free" \
  BACKEND_PORT=59801 FRONTEND_PORT=59802 bash "$UP" >/dev/null 2>&1
grep -q -- '--server.port=59801' "$FIX/backend.args"
report "T11 后端收到 --server.port（端口传给进程而非只给探针）" $?

# T12：前端同理 —— next 必须收到 -p <FRONTEND_PORT>，否则 APP_ORIGIN 与真实端口会错位。
grep -q -- '-p' "$FIX/frontend.args" && grep -q '59802' "$FIX/frontend.args" \
  && grep -q 'dev' "$FIX/frontend.args"
report "T12 前端收到 next dev -p <FRONTEND_PORT>" $?

# T13：命令行 --backend-port 必须覆盖环境变量默认值，且覆盖后的值要落到进程参数上。
FIX2="$(mktemp -d)"
JAVA_ARGS_FILE="$FIX2/backend.args" NPX_ARGS_FILE="$FIX2/frontend.args" BACKEND_JAR="$FIX/fake.jar" \
  PATH="$FIX/bin:$PATH" DEVRUN_STATE_DIR="$FIX2" DEVRUN_READY_TIMEOUT=0 DEVRUN_PROBE="$FIX/probe_free" \
  BACKEND_PORT=59801 FRONTEND_PORT=59802 bash "$UP" --backend-port 59811 >/dev/null 2>&1
grep -q -- '--server.port=59811' "$FIX2/backend.args" && ! grep -q -- '--server.port=59801' "$FIX2/backend.args"
report "T13 --backend-port 覆盖默认值并同样传给进程" $?

# T14（回归）：记进 pid 文件的必须是服务进程本身，并且它得是进程组组长 —— 这两条一起，
# dev-down 才能按整组收干净。曾经 `cd x && cmd &` 记的是那层子 shell 的 pid（实测比真进程小 1），
# 真监听进程留在被记进程的组外 → dev-down 停不掉、端口不释放、只能要人手工 --force。
# 桩自己把「自身 pid + 自身 pgid」写盘，与 pid 文件对账：全程不碰端口、不 sleep。
FIX="$(fixture)"; mkdir -p "$FIX/bin"
printf '#!/usr/bin/env bash\nprintf "%%s %%s\\n" "$$" "$(ps -o pgid= -p $$ 2>/dev/null | tr -d " ")" > "$SELF_BACKEND"\n' > "$FIX/bin/java"
printf '#!/usr/bin/env bash\nprintf "%%s %%s\\n" "$$" "$(ps -o pgid= -p $$ 2>/dev/null | tr -d " ")" > "$SELF_FRONTEND"\nexit 0\n' > "$FIX/bin/npx"
chmod +x "$FIX/bin/java" "$FIX/bin/npx"; : > "$FIX/fake.jar"
SELF_BACKEND="$FIX/be.self" SELF_FRONTEND="$FIX/fe.self" BACKEND_JAR="$FIX/fake.jar" \
  PATH="$FIX/bin:$PATH" DEVRUN_STATE_DIR="$FIX" DEVRUN_READY_TIMEOUT=0 DEVRUN_PROBE="$FIX/probe_free" \
  BACKEND_PORT=59801 FRONTEND_PORT=59802 bash "$UP" >/dev/null 2>&1
b_self="$(cut -d' ' -f1 < "$FIX/be.self")"; b_pgid="$(cut -d' ' -f2 < "$FIX/be.self")"
f_self="$(cut -d' ' -f1 < "$FIX/fe.self")"
[ -n "$b_self" ] && [ "$b_self" = "$(cat "$FIX/backend.pid")" ] && [ "$b_pgid" = "$b_self" ] \
  && [ -n "$f_self" ] && [ "$f_self" = "$(cat "$FIX/frontend.pid")" ]
report "T14 pid 记的是服务进程本身且为组长（dev-down 能按组停）" $?

# T15（能力 + 安全边界）：pid 记录失效时，只能凭「端口归属 + 工作目录」认回自己的进程；
# 目录对不上必须认不回 —— 否则 stale 分支会把别的项目的 next/java 当自己的杀掉。
# 手法：source 共享层后覆盖 port_pids（不碰真实端口）；再用 fifo 当同步点起一个真实活进程，
# 其 cwd 落在 <fixture>/srv/sub，于是「前缀匹配」「精确匹配」「无关目录」三种判定都能断言，且全程不 sleep。
# （fifo 的读端 open 会阻塞到子进程 open 写端，而那时它的 pid 与 cwd 都已就位，故无需轮询等待。）
FIX="$(fixture)"; mkdir -p "$FIX/srv/sub" "$FIX/other"; mkfifo "$FIX/sync"
( cd "$FIX/srv/sub" && printf '%s\n' "$BASHPID" > "$FIX/child" && exec 9>"$FIX/sync" && exec sleep 300 ) &
exec 8<"$FIX/sync"
read -r CPID < "$FIX/child"
attr() { bash -uc "source '$COMMON'; port_pids() { printf '%s' '$CPID'; }; attributable_pids 59900 '$1'"; }
[ -n "$CPID" ] && [ "$(attr "$FIX/srv")" = "$CPID" ] && [ "$(attr "$FIX/srv/sub")" = "$CPID" ] \
  && [ -z "$(attr "$FIX/other")" ]
report "T15 归因凭 cwd：本项目的认得回，别的项目的认不回" $?
kill "$CPID" 2>/dev/null; exec 8<&- 2>/dev/null; wait 2>/dev/null

# T16（仓库纪律）：新入口 e2e 同样要三处登记 + --help 可自省（缺任一处，新人就找不到或跑不起来）。
E2E="$ROOT/scripts/e2e.sh"
[ -x "$E2E" ] && grep -q '^e2e:' "$ROOT/Makefile" && make -C "$ROOT" -n e2e >/dev/null 2>&1 \
  && grep -q 'make e2e' "$ROOT/harness/commands.md" && grep -q 'e2e.sh' "$ROOT/scripts/README.md" \
  && DEVRUN_STATE_DIR="$(mktemp -d)" bash "$E2E" --help >/dev/null 2>&1
report "T16 e2e 三处登记齐备且 --help 退 0" $?

# T17（不猜端口）：没有 state.env 时必须失败并指向 make dev-up，而不是退回默认 3000 去测一个无关服务。
FIX="$(fixture)"; out="$(DEVRUN_STATE_DIR="$FIX" bash "$E2E" 2>&1)"; code=$?
[ $code -ne 0 ] && printf '%s' "$out" | grep -q 'make dev-up' && ! printf '%s' "$out" | grep -q 'Running '
report "T17 无 state.env 时 e2e 失败并指向 make dev-up" $?

# T18（前置检查可行动）：显式 --frontend-url 指向不通地址 → 探活失败即止，并给出复核日志的下一步；
# 端口用高位未占用端口，connect 立刻被拒，不产生等待。
out="$(DEVRUN_STATE_DIR="$(mktemp -d)" bash "$E2E" --frontend-url http://127.0.0.1:59899 2>&1)"; code=$?
[ $code -ne 0 ] && printf '%s' "$out" | grep -q '没响应' && printf '%s' "$out" | grep -q 'frontend.log'
report "T18 --frontend-url 探活失败即止且给出可行动提示" $?

# T19（反向守卫）：不得用 setsid 冒充"跨命令常驻"。加过 setsid 又撤掉的实测结论：
# 它确实让服务自成新会话（sid==pid），但服务照样活不过"整条命令结束"——在按 PID namespace/
# 容器回收的执行环境里（沙箱、部分 CI runner），命令退出时 namespace 连服务一起销毁，
# nohup 与 setsid 都挡不住（实测两个端口在下一条命令里同时为空）。为它多套一层 bash -c
# 只会让 pid 记录重新变脆（复合命令的子 shell 不是组长 → setsid 多 fork → 记成壳）。
# 故这里钉住"不引入 setsid"，真正的跨命令常驻办法写在 scripts/README.md。
! { grep -vE '^[[:space:]]*#' "$ROOT/scripts/dev-up.sh" | grep -q 'setsid'; }
report "T19 dev-up 不引入 setsid（撤掉理由：跨不过 namespace 回收，只让 pid 记录变脆）" $?

# T20（回归）：dev-down 查的端口必须是 dev-up 记在 state.env 里的真实端口。
# 曾经 dev-down 只认环境变量与默认值，而 dev-up 支持 --frontend-port：服务不在 3000 时，
# stale 分支按 3000 反查必然认不回，脚本一边把服务留在原地跑着、一边打印"端口 3000 已释放"
# 和"已全部停止"。手法：探测脚本按端口分流（只有记录端口报占用），于是"输出里出现的端口"
# 就是它实际查过的端口；全程不碰真实端口、不 sleep。
FIX="$(fixture)"
cat > "$FIX/probe_by_port" <<'PROBE'
#!/usr/bin/env bash
if [ "$1" = "${BUSY_PORT:-}" ]; then printf '监听者：users:(("x",pid=99999))\n'; exit 1; fi
exit 0
PROBE
chmod +x "$FIX/probe_by_port"
printf 'BACKEND_PORT=59821\nFRONTEND_PORT=59822\n' > "$FIX/state.env"
echo 999999 > "$FIX/backend.pid"; echo 999998 > "$FIX/frontend.pid"
out="$(BUSY_PORT=59822 DEVRUN_STATE_DIR="$FIX" DEVRUN_PROBE="$FIX/probe_by_port" bash "$DOWN" 2>&1)"; code=$?
[ $code -eq 1 ] && printf '%s' "$out" | grep -q '端口 59822 仍被占用' && ! printf '%s' "$out" | grep -q '端口 3000'
report "T20 dev-down 按 state.env 记录的端口复核（不查默认 3000）" $?

# T21：端口对齐后正常路径要报对端口——两句话都出现记录端口、都不出现默认端口，才算没有谎报。
echo 999999 > "$FIX/backend.pid"; echo 999998 > "$FIX/frontend.pid"
out="$(DEVRUN_STATE_DIR="$FIX" DEVRUN_PROBE="$FIX/probe_free" bash "$DOWN" 2>&1)"; code=$?
[ $code -eq 0 ] && printf '%s' "$out" | grep -q '端口 59821 已释放' && printf '%s' "$out" | grep -q '端口 59822 已释放' \
  && ! printf '%s' "$out" | grep -qE '端口 (3000|8080)'
report "T21 释放提示报的是真实端口" $?

# T22（优先级）：本次显式给的环境变量必须赢过 state.env，否则人就无法手工收尾另一台端口上的残留。
# 记录端口 59822 故意设为"占用"：若 state.env 仍赢，dev-down 会失败；显式值赢则它查 59831（空闲）退 0。
echo 999999 > "$FIX/backend.pid"; echo 999998 > "$FIX/frontend.pid"
out="$(BUSY_PORT=59822 FRONTEND_PORT=59831 BACKEND_PORT=59832 \
       DEVRUN_STATE_DIR="$FIX" DEVRUN_PROBE="$FIX/probe_by_port" bash "$DOWN" 2>&1)"; code=$?
[ $code -eq 0 ] && ! printf '%s' "$out" | grep -q '59822'
report "T22 显式环境变量端口优先于 state.env 的记录值" $?

# T23（回归）：停不干净时 state.env 必须留着。曾经清理条件只看"两个 pid 文件都不在了"，
# 而 stale 分支自己就会删 pid 文件 —— 端口仍被占用而失败的那一轮，会把真实端口记录一起删掉，
# 下一轮 dev-down 退回默认端口复核，把同一个谎报成功再演一遍。
FIX3="$(fixture)"; printf 'BACKEND_PORT=59841\nFRONTEND_PORT=59842\n' > "$FIX3/state.env"
echo 999999 > "$FIX3/backend.pid"; echo 999998 > "$FIX3/frontend.pid"
out="$(BUSY_PORT=59841 DEVRUN_STATE_DIR="$FIX3" DEVRUN_PROBE="$FIX/probe_by_port" bash "$DOWN" 2>&1)"; code=$?
[ $code -eq 1 ] && [ -f "$FIX3/state.env" ] && grep -q 'FRONTEND_PORT=59842' "$FIX3/state.env"
report "T23 停止失败时保留 state.env（真实端口不能跟着一起丢）" $?

# ---- fix-dev-script-false-signals：谎报成功与陈旧构建物（TDD 先红后绿）----

# T24（谎报回归）：没有 pid 记录 ≠ 端口空闲。曾经 stopped 分支直接报"未在运行"并退 0、
# 全程不复核端口，于是上一轮 dev-up 中途失败或 pid 文件被清过的时候，服务还在监听
# 却被宣布"已全部停止"。报错会让人停下，谎报成功会让人带着假前提继续走。
FIX="$(fixture)"; out="$(run_down "$FIX/probe_busy")"; code=$?
[ $code -ne 0 ] && ! printf '%s' "$out" | grep -q '已全部停止' && printf '%s' "$out" | grep -q '仍被占用' \
  && ! printf '%s' "$out" | grep -q '未在运行'
report "T24 无 pid 记录但端口被占时不得宣布已停止" $?

# T25（谎报的第二步）：第一次失败已经把 pid 文件清掉了，第二次若因"无状态记录"就退 0，
# 同一个谎报会被洗成成功 —— 而人已经查过一次，不会再查。
FIX="$(fixture)"; run_down "$FIX/probe_busy" >/dev/null 2>&1; c1=$?
out="$(run_down "$FIX/probe_busy")"; c2=$?
[ "$c1" -ne 0 ] && [ "$c2" -ne 0 ] && ! printf '%s' "$out" | grep -q '已全部停止'
report "T25 端口未释放时重复执行不会把谎报洗成成功" $?

# T26（句柄不得销毁）：端口仍被占而归属又认不回时，pid 文件是唯一还能安全定位那批进程的
# 句柄（安全边界要求只终止本脚本记过 PID 且命令行命中特征的进程，所以不能按端口盲杀）。
# 删掉它 = 只剩 --force 这条可能误杀他人服务的兜底。端口空闲时才按残留清理（T4 覆盖）。
FIX="$(fixture)"; echo 999999 > "$FIX/backend.pid"; echo 999998 > "$FIX/frontend.pid"
out="$(run_down "$FIX/probe_busy")"; code=$?
[ $code -eq 1 ] && [ -f "$FIX/backend.pid" ] && [ -f "$FIX/frontend.pid" ]
report "T26 端口被占期间保留 pid 句柄（认不回也不删）" $?

# T27（幂等仍要成立）：端口确实空闲时，无 pid 记录就是真的没在跑 —— 退 0、报未在运行、
# 不得因为"补了端口复核"就把正常的重复执行变成失败（防把修复做成过度报错）。
FIX="$(fixture)"; out="$(run_down "$FIX/probe_free")"; code=$?
[ $code -eq 0 ] && printf '%s' "$out" | grep -q '未在运行' && printf '%s' "$out" | grep -q '已全部停止'
report "T27 端口空闲时幂等口径不变（未在运行且退 0）" $?

# jar 新鲜度：判据只能是内容比对 —— Maven 可重现构建把 jar 条目时间归零成 02-01 00:00，
# mtime 比较必然得出相反结论（实测）。构造真 zip 需 zip 命令；不可解析的 jar 必须降级跳过
# 而非失败（启停脚本的可用性优先于检查完备性），该路径由 T11/T13/T14 的空 fake.jar 覆盖。

# T28（配置漂移要出声）：jar 内嵌 application.yml 与源码不一致 → WARN 点名"内嵌配置"落后
# 并建议 make build，但 MUST NOT 阻止启动（选择策略不变，只补可观测性）。
# 桩局限：DEVRUN_READY_TIMEOUT=0 让就绪等待走失败分支，前端桩必然"中途退出"使 dev-up 整体退 1
# （T11/T14 因此都不断言退出码）。故这里用"后端 args 与 pid 已生成"证明启动未被拦截。
FIX="$(fixture)"; mkdir -p "$FIX/bin" "$FIX/cfg/BOOT-INF/classes"
printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$@" > "$JAVA_ARGS_FILE"\n' > "$FIX/bin/java"
printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$@" > "$NPX_ARGS_FILE"\nexit 0\n' > "$FIX/bin/npx"
chmod +x "$FIX/bin/java" "$FIX/bin/npx"
printf 'spring:\n  datasource:\n    url: jdbc:h2:mem:stale\n' > "$FIX/cfg/BOOT-INF/classes/application.yml"
( cd "$FIX/cfg" && zip -qr "$FIX/stale.jar" BOOT-INF )
out="$(JAVA_ARGS_FILE="$FIX/be.args" NPX_ARGS_FILE="$FIX/fe.args" BACKEND_JAR="$FIX/stale.jar" \
       PATH="$FIX/bin:$PATH" DEVRUN_STATE_DIR="$FIX" DEVRUN_READY_TIMEOUT=0 DEVRUN_PROBE="$FIX/probe_free" \
       BACKEND_PORT=59801 FRONTEND_PORT=59802 bash "$UP" 2>&1)"
printf '%s' "$out" | grep -q '内嵌配置' && [ -f "$FIX/be.args" ] && [ -f "$FIX/backend.pid" ]
report "T28 jar 内嵌配置落后于源码时 WARN 且仍启动" $?

# T29（不得误报）：jar 内嵌配置与源码逐字节一致时不得出现该 WARN —— 否则每次 dev-up 都喊，
# WARN 会退化成噪声，真正漂移时没人再看。
FIX="$(fixture)"; mkdir -p "$FIX/bin" "$FIX/cfg/BOOT-INF/classes"
printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$@" > "$JAVA_ARGS_FILE"\n' > "$FIX/bin/java"
printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$@" > "$NPX_ARGS_FILE"\nexit 0\n' > "$FIX/bin/npx"
chmod +x "$FIX/bin/java" "$FIX/bin/npx"
cp "$ROOT/backend/src/main/resources/application.yml" "$FIX/cfg/BOOT-INF/classes/application.yml"
( cd "$FIX/cfg" && zip -qr "$FIX/fresh.jar" BOOT-INF )
out="$(JAVA_ARGS_FILE="$FIX/be.args" NPX_ARGS_FILE="$FIX/fe.args" BACKEND_JAR="$FIX/fresh.jar" \
       PATH="$FIX/bin:$PATH" DEVRUN_STATE_DIR="$FIX" DEVRUN_READY_TIMEOUT=0 DEVRUN_PROBE="$FIX/probe_free" \
       BACKEND_PORT=59801 FRONTEND_PORT=59802 bash "$UP" 2>&1)"
[ -f "$FIX/be.args" ] && ! printf '%s' "$out" | grep -q '内嵌配置'
report "T29 配置一致时不产生该 WARN（避免噪声化）" $?

# T30（判据限定）：WARN 文案 MUST 限定在"配置"漂移，MUST NOT 暗示能检出 Java 代码陈旧 ——
# 内容比对只覆盖 application.yml，代码漂移需要构建指纹（已列 Out of Scope）。
grep -qrE '构建物可能过时|jar 可能过时|构建物落后于源码[^，。]' "$ROOT/scripts/" \
  && report "T30 WARN 文案不得暗示覆盖代码漂移" 1 || report "T30 WARN 文案不得暗示覆盖代码漂移" 0

# T31（unknown 不猜，与 dev-up 对称）：本机缺 ss/lsof 时端口状态是「不可知」，不是「空闲」。
# 同一份探测不确定性，T6 里 dev-up 宁可拒绝启动退 1，dev-down 就不能宣布"已全部停止"退 0 ——
# 宽松的一侧恰好落在"声称已停止"这边，等于把测不出来的东西当成停成功了（规格主文禁止）。
FIX="$(fixture)"; out="$(run_down "$FIX/probe_unknown")"; code=$?
[ $code -ne 0 ] && ! printf '%s' "$out" | grep -q '已全部停止' && printf '%s' "$out" | grep -q '无法确认' \
  && ! printf '%s' "$out" | grep -qE '已释放|未在运行'
report "T31 端口无法探测时不宣布全部停止且退非 0" $?

# T32（句柄去留的判据是"确认空闲"）：端口状态不可知时也不得清掉陈旧 pid 记录 ——
# 清了之后下一轮既复核不了端口、也没有 pid 可查，只剩按端口盲杀这一条误杀他人的路。
FIX="$(fixture)"; echo 999999 > "$FIX/backend.pid"; echo 999998 > "$FIX/frontend.pid"
out="$(run_down "$FIX/probe_unknown")"; code=$?
[ $code -ne 0 ] && [ -f "$FIX/backend.pid" ] && [ -f "$FIX/frontend.pid" ] \
  && ! printf '%s' "$out" | grep -q '已全部停止'
report "T32 端口无法探测时保留陈旧 pid 句柄" $?

echo "test_devrun: $pass passed, $fail failed"
[ "$fail" -eq 0 ] || exit 1
