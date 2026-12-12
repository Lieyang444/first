# 环境与可复现性

## 当前（骨架阶段）必备

| 工具 | 最低版本 | 用途 | 校验方式 |
| --- | --- | --- | --- |
| git | 2.30 | 版本控制、worktree 隔离开发 | `make doctor` |
| make | 3.81 | 命令面入口 | `make doctor` |
| bash | 4+ | scripts/ 下的工具脚本 | `make doctor` |

## 可选（增强体验）

| 工具 | 版本要求 | 用途 |
| --- | --- | --- |
| Node.js | ≥ 22.20 | 运行 OpenSpec CLI（`npm i -g @fission-ai/openspec`，提供 `/openspec-*` 命令与自动校验） |

## 待落地（技术栈未定）

技术栈确定后（作为第一个 change：`set-up-toolchain`），本文件需补充：

1. 语言运行时与包管理器及其**版本锁定文件**（如 `package.json` + lockfile、`pyproject.toml` 等）——锁定文件必须入库，AI 不得手工编辑。
2. `make setup` 的真实实现：一条命令从零到可测试状态。
3. 外部服务依赖（数据库、API mock 等）的本地替代方案；AI 会话默认不连生产环境。
4. 环境变量清单：新增 `.env.example` 条目必须伴随一次文档更新。

## 复现验收标准

新克隆 + `make setup` + `make verify` 全绿，视为环境可复现。任何一步失败都算 harness 缺陷，应开 change 修复，而不是口头绕过。
