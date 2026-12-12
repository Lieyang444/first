# 命令注册表

AI 助手只运行下表中的命令。需要新能力时：先在本表登记语义，再实现到 `Makefile`/`scripts/`。命令的实际定义以根目录 `Makefile` 为准，本表解释"何时用、预期什么"。

| 命令 | 用途 | 何时运行 | 预期输出 |
| --- | --- | --- | --- |
| `make help` | 列出全部命令 | 忘了有什么时 | target 列表 |
| `make setup` | 安装依赖、初始化环境 | 会话开始发现依赖缺失；幂等 | 成功无交互提示 |
| `make doctor` | 环境与目录结构体检 | 报错疑似环境问题时；接手他人工作时 | 逐项 OK/MISSING |
| `make lint` | 静态检查 | 每次编辑后的快速回路 | 无告警退出码 0 |
| `make format` | 自动格式化 | lint 报格式问题 | 文件被就地修正 |
| `make typecheck` | 类型检查 | 改动涉及类型边界 | 无错误 |
| `make test` | 单元测试（快速回路） | RED-GREEN 循环中高频运行 | 全绿；失败含定位信息 |
| `make test-integration` | 集成测试 | 提交前、归档前 | 全绿 |
| `make verify` | lint+typecheck+test 全量 | 宣称完成前、归档前、提交 PR 前 | 全绿，输出作为验收证据 |
| `make changes` | 列出在途 openspec 变更 | 会话引导阶段 | change id 列表 |
| `openspec validate <id>`（可选 CLI） | 校验变更文档结构 | propose 之后、apply 之前 | 结构合法 |
| `openspec archive <id>`（可选 CLI） | 归档已完成变更 | verify 通过后 | delta 合入 specs/，目录入 archive/ |

## 约定

- 任何 target 都必须在**非交互**模式下可运行（AI 无法回答提问）。
- 失败输出必须可行动：指明失败位置与建议动作。
- 新增命令的判定标准：会被流程用到（写进了某个技能、spec 或文档），而不是"顺手有用"。
