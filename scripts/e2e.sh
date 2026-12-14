#!/usr/bin/env bash
# e2e.sh — 前端 E2E（Playwright）统一入口：只做「前置检查 + 端口/模式注入 + 跑用例」。
# 用法：make e2e [ARGS="--prod --frontend-url http://localhost:3000 -- homepage-hero"]
#
# 刻意不管理服务生命周期：服务的起停由 make dev-up / make dev-down 独占。
# 若这里再自己拉一份 next，就会同时存在两份服务、端口归属混乱，且 dev-down 认不到那份进程
# ——正是本仓刚修过的 stale-pid 缺陷的成因。所以「服务没起来」在这里是可行动的错误，不是自动补救。
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/devrun-common.sh"   # 复用 state_get / http_ready / RUN_DIR，避免第二套端口与探测实现

usage() {
  cat <<'HELP'
e2e.sh — 前端 E2E（Playwright）入口；被测服务需先由 make dev-up 拉起。

参数：
  --prod                按生产产物判据跑（等价 E2E_PROD=1）。
                        不给时按 .run/state.env 的 FRONTEND_MODE 自动判定：start=生产，dev=开发。
  --frontend-url <url>  显式基址，用于测非 dev-up 拉起的服务（此时端口/模式不再自动推断）。
  -h|--help             显示本帮助。
  -- <参数>             其后全部原样透传给 npx playwright test。
                        例：make e2e ARGS="-- -g 定稿标题"

基址与模式默认取自 .run/state.env（由 make dev-up 写入），
所以 make dev-up ARGS="--frontend-port 3100" 之后跑 make e2e 不需要重复传端口。
HELP
}

FORCE_PROD=0; BASE=""
declare -a REST=()
while [ $# -gt 0 ]; do
  case "$1" in
    --prod)         FORCE_PROD=1; shift ;;
    --frontend-url) [ $# -ge 2 ] || die "--frontend-url 缺少参数"; BASE="$2"; shift 2 ;;
    -h|--help)      usage; exit 0 ;;
    --)             shift; while [ $# -gt 0 ]; do REST+=("$1"); shift; done ;;
    *)              printf '[e2e] FAIL  未知参数：%s\n\n' "$1" >&2; usage >&2; exit 2 ;;
  esac
done
devrun_init e2e

# ---- 基址：显式 --frontend-url 优先，否则取 dev-up 记下的真实端口（不硬编码 3000）----
FROM_STATE=0
if [ -n "$BASE" ]; then
  warn "使用显式基址 $BASE，跳过 .run/state.env 推断"
elif [ -f "$STATE_FILE" ]; then
  FROM_STATE=1
  ports_from_state   # 与 dev-down 同一套端口来源（显式环境变量 > state.env > 默认），不另写一份
  BASE="http://127.0.0.1:$FRONTEND_PORT"
else
  die "没有 $STATE_FILE，无从确定被测服务地址。先 make dev-up（要跑生产判据：make build && make dev-up ARGS=\"--build\"），或用 --frontend-url 指向已在跑的服务"
fi

# ---- 模式：生产判据只能钉在真产物上，依据是服务实际跑的方式，而不是调用方凭记忆声明 ----
if [ "$FORCE_PROD" = 1 ]; then
  E2E_PROD=1; ok "按生产产物判据跑（--prod 显式指定）"
elif [ "$FROM_STATE" = 1 ] && [ "$(state_get FRONTEND_MODE dev)" = "start" ]; then
  E2E_PROD=1; ok "被测服务是 next start 产物（取自 state.env），按生产判据跑"
else
  E2E_PROD=0
  warn "被测服务按 next dev 处理：Scenario「构建产物携带性能标记」会跳过（dev 的 HTML 不带 fetchpriority，实测确认）。要跑全量：make build && make dev-up ARGS=\"--build\""
fi

# ---- 前置检查：按「最常失败先报」排序，每条都给出可直接执行的下一步 ----
http_ready "$BASE" || die "被测服务没响应：$BASE。复核 .run/frontend.log；确认已 make dev-up（服务生命周期不由本脚本管理）"
[ -f "$FRONTEND_DIR/node_modules/@playwright/test/cli.js" ] || die \
  "缺少 @playwright/test。安装：cd frontend && npm i -D @playwright/test && npx playwright install chromium"
if ! ls "${PLAYWRIGHT_BROWSERS_PATH:-$HOME/.cache/ms-playwright}"/chromium* >/dev/null 2>&1; then
  die "本机没有 Playwright 的 chromium 浏览器。安装：cd frontend && npx playwright install chromium（内网可加 PLAYWRIGHT_DOWNLOAD_HOST=https://cdn.npmmirror.com/binaries/playwright）"
fi

export E2E_BASE_URL="$BASE" E2E_PROD
printf '%s ----\n' "$DEVRUN_TAG"
printf '%s 被测 %s（生产判据=%s，产物报告 .run/playwright-report/）\n' "$DEVRUN_TAG" "$BASE" "$E2E_PROD"

cd "$FRONTEND_DIR"
RC=0
npx playwright test ${REST[@]+"${REST[@]}"} || RC=$?
if [ "$RC" -ne 0 ]; then
  fail "E2E 未通过（退出码 $RC）。HTML 报告：$RUN_DIR/playwright-report/index.html；trace/截图：$RUN_DIR/playwright-artifacts/"
fi
exit "$RC"


