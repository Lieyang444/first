# context/ — 上下文管理

AI 会话的上下文窗口是最稀缺资源。本目录是**跨会话共享记忆**的存放地：不随会话结束而消失的项目知识都在这里，且按"加载成本"分层。

## 分层与加载策略

| 层 | 内容 | 加载时机 |
| --- | --- | --- |
| L1 入口 | `AGENTS.md` | 每个会话必读（很小） |
| L2 共识 | `openspec/project.md` + 在途变更四件套 | 每个会话应读；只读当前 change 相关的 spec |
| L3 参考 | `context/architecture.md`、`context/conventions.md`、`harness/*` | 按需——改动触及哪块读哪块 |
| L4 历史 | `context/decisions/`、`openspec/changes/archive/`、`tasks/sessions/` | 几乎不整读；只在"为什么当初…"和接续工作时查 |

**纪律**：宁可不加载也不要预防性满加载。会话引导阶段的标准动作 = L1 + L2（当前 change）+ 与被碰模块相关的 L3 片段。

## 什么进 context/，什么不进

- 架构形态变了 → 更新 `architecture.md`（归档动作的一部分，防文档漂移）
- 有争议的技术选择定了 → 写 ADR（记"为什么"，append-only）
- 人人都该遵守的编码习惯 → 进 `conventions.md`
- 属于某个功能的行为承诺 → 那是规格，去 `openspec/`
- 只与会话执行相关（做到哪了、下一步）→ `tasks/sessions/` 检查点

## 漂移控制

`architecture.md` 与代码不一致时，以代码为准并立即开小 change 修文档——文档说谎比没有文档危害大。判断法：AI 按文档行事会撞墙吗？会 → 文档是负债，修它。
