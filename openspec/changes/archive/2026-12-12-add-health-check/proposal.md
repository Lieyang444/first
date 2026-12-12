# add-health-check

状态：propose（示例提案，未实施，待人批准后走 apply 流程）

## Why

骨架阶段没有统一的"项目是否健康"探针：新会话的 AI 助手需要人工判断环境是否就绪、结构是否完整。`make doctor` 目前只检查目录结构（scripts/doctor.sh），需要一个覆盖"目录 + 命令面 + 红灯项"的标准化健康检查能力，作为 `make setup` 之后、开工之前的固定闸门。

## What Changes

新增 capability `health-check`：一条命令 `make healthcheck` 运行 scripts/healthcheck，输出逐项检查结果与总退出码，检查内容包括目录结构完整性（复用 doctor）、Makefile 关键 target 存在性、在途变更四件套完整性。

## Impact

- 新增 specs：`health-check`（ADDED）
- 新增代码：`scripts/healthcheck.sh`、`tests/unit/test_healthcheck.sh`（或技术栈落地后的等价物）
- 修改：根 `Makefile` 增加 `healthcheck` target；`harness/commands.md` 登记
- 风险：无外部依赖，纯本地脚本；回滚 =  revert 提交并撤销本变更目录

## Out of Scope

- 不做 CI 集成（后续独立 change）
- 不检查第三方服务连通性
- 不引入 bash 之外的实现语言（技术栈落地后可在 set-up-toolchain 中重议）
