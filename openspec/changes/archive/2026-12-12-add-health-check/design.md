# design — add-health-check

## 方案概述

`scripts/healthcheck.sh` 编排三组检查，逐组复用/包装现有能力：

1. 结构检查：直接调用 `scripts/doctor.sh`，解析其 MISSING 计数。
2. 命令面检查：`make -n <target>` 干跑核对 `commands.md` 注册的 target 均存在。
3. 变更完整性检查：遍历 `openspec/changes/*/`（排除 archive），要求 proposal.md 与 tasks.md 存在且非空，delta spec 至少含一个 `### Requirement:`。

输出统一为 `OK/WARN/FAIL <检查名> <细节>` 行 + 汇总行；退出码：全 OK 为 0，有 FAIL 为 1（WARN 不阻塞）。

## 关键决策

- **bash 实现**而非 Node/Python：零依赖、与技术栈解耦，符合骨架阶段现状。备选"等栈定了用主语言写"被否——健康检查恰恰要在栈确定之前可用。
- **WARN 不阻塞**：命令面 dry-run 在 target 为 TODO 占位时会告警，属骨架期常态，不应挡住开工。
- **不解析 YAML/frontmatter**：保持脚本朴素，格式校验交给可选的 openspec CLI。

## 回滚

revert 对应提交即可；本能力无状态、无迁移。
