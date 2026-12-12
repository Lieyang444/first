# architecture.md — 架构总览（活文档）

> 只描述**已实现**的系统形态；在途设计放 `openspec/changes/<id>/design.md`。每次变更归档时同步更新本页。

## 系统形态

骨架阶段，无产品代码。当前唯一运行形态是 bash 工具链：

```text
AGENTS.md ──读取──▶ AI 编码工具（外部）
    │
    ├─▶ Makefile ──调用──▶ scripts/*（doctor.sh 等）
    ├─▶ openspec/（纯文档状态机：changes → specs → archive）
    ├─▶ superpowers/skills/（流程文档，由工具加载或路由表引用）
    └─▶ context/、tasks/（读写文档状态）
```

## 组件清单

| 组件 | 位置 | 职责 | 对应规格 |
| --- | --- | --- | --- |
| doctor | `scripts/doctor.sh` | 骨架完整性体检 | 未成文（骨架自检，不入 capability） |
| 命令面 | `Makefile` | 所有操作的唯一入口 | `harness/commands.md` |
| health-check | 未实现 | 一键健康探针 | `openspec/changes/add-health-check/`（在途） |

## 数据/控制流约定

（首个真实功能归档后，在此补：入口点、核心数据结构、模块依赖方向、外部依赖清单。）

## 更新规则

- 新模块归档 → 加一行组件清单 + 必要时补依赖图。
- 本页出现"计划/应该/准备"字样即违规——那是 change 的语言。
