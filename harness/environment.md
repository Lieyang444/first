# 环境与可复现性

## 必备工具链（set-up-toolchain 落地后）

| 工具 | 最低版本 | 本机版本 | 用途 | 校验方式 |
| --- | --- | --- | --- | --- |
| git | 2.30 | 2.53.0 | 版本控制 | `make doctor` |
| JDK | 25（编译目标 release=25，TECH_SELECTION B2；编译/运行经 JDK 27 实测） | 27.0.1 | 后端运行时 | `make doctor` |
| Maven | 3.9 | 3.10.2 | 后端构建 | `make doctor` |
| Node.js | 20.9（Next.js 16 engines 要求） | 26.15.0 | 前端构建/测试 | `make doctor` |
| npm | 10+ | 12.2.3 | 前端包管理 | `make doctor` |
| make / bash | 3.81 / 4+ | — | 命令面 | `make doctor` |

## 版本锁定策略

- **后端**：依赖版本由 `backend/pom.xml` 的 parent（Spring Boot 4.2.0 BOM）统一管理，业务坐标不写显式版本；升级 = 改 parent 版本 = 一个独立 change。
- **前端**：`frontend/package.json`（caret 范围）+ `frontend/package-lock.json`（精确锁定，**必须入库**，人和 AI 不得手工编辑）。
- 两端互不引用：任何一端升级不得触碰另一端文件（toolchain spec 已立为要求）。

## 外部服务

无。后端当前不依赖数据库/网络服务；需要引入时按护栏规则走 change 并提供本地替代（如 Testcontainers/内存库）。

## 复现验收标准

新克隆 + `make setup` + `make verify` 全绿 = 可复现。任一步失败按 harness 缺陷开 change 修复，不允许口头绕过。
