# scripts/ — 工具脚本

`Makefile` 是命令面（是什么），本目录是实现层（怎么做）。

- 每个脚本顶部注释：用途、被哪个 target 调用、失败时的排查线索。
- bash 脚本一律 `set -euo pipefail` 起步（doctor.sh 因需自报缺失项用 `set -u`），可 `chmod +x` 且不依赖交互。
- 新脚本必须同时：在 `Makefile` 有 target、在 `harness/commands.md` 有登记——三处缺一视为未完成。
- 这里的改动同属产品代码纪律：走 change、配测试（参考示例 `add-health-check`）。

现有脚本：

- `doctor.sh` — 骨架完整性体检（`make doctor`）。
- `healthcheck.sh` — 结构 + 命令面 + 在途变更四件套探针（`make healthcheck`）。
- `dev-up.sh` — 一键后台启动前后端（`make dev-up`；额外参数走 `ARGS`，如 `ARGS="--backend-port 8081"`）。
- `dev-down.sh` — 一键关闭 `dev-up.sh` 拉起的前后端（`make dev-down`；只在 `ARGS=--force` 时才处理非本脚本记录的占用进程）。
  端口默认取自 `.run/state.env` 里 `dev-up` 实际绑定的值，所以 `ARGS="--frontend-port 3100"` 起的服务，直接 `make dev-down` 就停得对；
  显式的 `FRONTEND_PORT=…` 环境变量优先于记录值（用于手工收尾另一台端口上的残留）。优先级写在 `devrun-common.sh` 的 `ports_from_state`。
- `e2e.sh` — 前端 Playwright E2E 入口（`make e2e`；基址与生产/开发模式取自 `.run/state.env`，只跑用例，不起停服务）。
- `devrun-common.sh` — 上面三个脚本的共享层（端口探测、PID 归属校验、就绪轮询、状态读写），**只被 source，无 target**。
- `seed_homepage.sql` — 首页榜单种子数据，由后端 `dev` profile 通过 `spring.sql.init.data-locations` 灌入。

启停脚本的测试是 `tests/unit/test_devrun.sh`：它用 `DEVRUN_STATE_DIR` 换状态目录、`DEVRUN_PROBE` 换端口探测器，
因此不依赖真实服务、不 sleep——新增启停逻辑时请保持这两条注入点，否则测试会变成联网/抢端口的不稳定用例。

## 跨命令常驻的前提（沙箱与 CI 里最容易踩的一条）

`dev-up.sh` 用 `nohup` 起服务：人在交互终端里 `make dev-up` 之后关掉终端，服务照常在（SIGHUP 被挡掉）。
但若执行环境按 **PID namespace / 容器** 回收——命令一结束整个 namespace 连进程一起销毁（agent 沙箱、
部分 CI runner 就是这种）——`nohup` 与 `setsid` 都挡不住：实测 `dev-up` 报两个端口就绪后，
下一条命令里端口已同时为空、日志无任何退出记录。这类环境里要让服务跨命令常驻，
只能把 `make dev-up` 挂到宿主提供的**受管后台任务**上（该任务存活期间服务存活，用完先停任务再 `make dev-down`），
而不是指望脚本自己脱离。曾据此给 `launch` 加过 `setsid`，实测无效（namespace 照样回收），
且为此多套的一层 `bash -c` 会让 pid 记录重新变脆，已撤销——见 `tests/unit/test_devrun.sh` 的 T19。

