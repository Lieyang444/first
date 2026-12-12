# scripts/ — 工具脚本

`Makefile` 是命令面（是什么），本目录是实现层（怎么做）。

- 每个脚本顶部注释：用途、被哪个 target 调用、失败时的排查线索。
- bash 脚本一律 `set -euo pipefail` 起步（doctor.sh 因需自报缺失项用 `set -u`），可 `chmod +x` 且不依赖交互。
- 新脚本必须同时：在 `Makefile` 有 target、在 `harness/commands.md` 有登记——三处缺一视为未完成。
- 这里的改动同属产品代码纪律：走 change、配测试（参考示例 `add-health-check`）。

现有脚本：`doctor.sh`（骨架完整性体检，`make doctor`）。
