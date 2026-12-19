# contracts/ —— 对外 HTTP 契约

本目录是**对外 wire 形状的事实源**：键名、必填集、状态码、错误码枚举以这里的 `*.openapi.yaml` 为准。
行为语义（什么条件下返回什么）的事实源仍在 `openspec/`，两者不是同一层——契约只描述"字节长什么样"。

```
contracts/
  *.openapi.yaml      事实源，人工编辑，全部进 contract.lock
  auth.api-spec.md     认证域的派生规范视图（derived view，非规范出处，见其文件头）
  contract.lock        文件名 → sha256 清单，`sha256sum -c` 可直接校验
  index.md             生成物，禁止手改
  README.md            本文件（规则说明，不受锁保护：它不是 wire 事实源）
```

## 版本基线：`3.0.3`

每份契约的顶层 `openapi` 字段必须是 `3.0.3`，由 `OpenApiDocumentSetTest` 逐档断言，写成 `3.1.0` 直接判红。
它不一定在第 1 行——`attractions`/`city`/`posts` 三份前面有说明性注释块，`openapi:` 分别落在第 42/6/9 行。

钉在 3.0.3 而不升 3.1 的理由（design D-9）：升 3.1 要把 `home-ranking.openapi.yaml` 的三处
`nullable: true` 改写成 type 数组——语义等价但字节一变即触发锁；且 3.1 的 schema 方言与本仓
手写风格分叉，会留下"同仓两版本"的解析歧义。基线是**可执行断言**而不是口头约定：新增文件误写
版本会被版本守卫当场拦下，而不是等评审看出来。

## 变更四步（不可跳步）

1. **先改规格，再改契约**：先改 `openspec/` 里的行为，再改对应 `contracts/*.openapi.yaml` 的 wire，
   两者同一个 PR。只有契约动、规格不动的改动，等于偷偷改承诺。
2. **同步锁**：`sha256sum contracts/<file>` 取新值 → 写进 `contract.lock`；该文件若另有 Java
   `LOCKED_SHA256` 常量，一并改。`cd contracts && sha256sum -c contract.lock` 是独立复核手段
   （因此锁文件刻意**不含注释行**——`#` 会让 `-c` 报 improperly formatted）。
3. **重新生成并复跑**：`make contract-doc && make contract-check`。新增端点必须同时新增契约条目，
   否则覆盖面守卫直接判红。
4. **字节变更 = 需要 diff 评审**：PR 描述须写明改了哪个 operation、为什么、影响哪些消费方
   （前端镜像常量 / 转发层 / e2e）。锁的语义不是"挡住改动"，而是"改动必须显形"。

## 所有权与 wire 真值所在

契约文件由谁写，不等于谁可以单方面改它——下表最后一列才是"改错了会被谁抓"的地方。

| 契约文件 | 所属变更 / capability | wire 真值的机器锁 |
| --- | --- | --- |
| `attractions.openapi.yaml` | `add-attractions-module` | `AttractionWireGoldenTest` 五份逐字节金样（改键名必须同步金样） |
| `auth.openapi.yaml` | `add-user-authentication` | `AuthOpenApiContractTest`、`AuthErrorBodyKeyContractTest`（现场解析契约，不抄键名） |
| `city.openapi.yaml` | `add-city-module` | `CityViewKeySetTest` 有序恰等 + `CityError`、`CityOpenApiContractTest` |
| `home-ranking.openapi.yaml` | `add-homepage-data-aggregation`（已归档，稳态规格 `openspec/specs/homepage-data-aggregation`） | `ranking/OpenApiContractTest` |
| `posts.openapi.yaml` | `add-post-engagement` + `add-post-list-stats-and-pagination` | `PostViewKeySetTest`、`PostApiHttpTest`；前端镜像比对在 `posts-contract.test.ts` |

## 锁的三段互证

同一份契约有三套锁，各锁一个方向，任一环节单独分叉都会被抓到：

```
contract.lock  ──比对──▶  实测文件字节        （OpenApiLockManifestTest：改契约不更锁即红）
contract.lock  ──比对──▶  Java LOCKED_SHA256  （同一测试：两套锁分叉即红，并报出常量所在源码路径）
LOCKED_SHA256  ──比对──▶  实测文件字节        （各域 *OpenApiContractTest：锁的是字节，不读锁清单）
```

Java 常量侧的文本**还被前端跨语言复核以正则读源码的方式依赖**（`notice-normalize.test.ts`），
所以修 bug 时只改断言逻辑、不要顺手格式化那一行。

## 生成物禁止手改

`index.md` 由 `ContractIndex` 从文档集推导，`OpenApiIndexTest` 断言"生成结果与盘上文件逐行相等"——
手改的内容会在下一次生成时消失，且在下一次 CI 就红。写盘只有一条路径：`make contract-doc`。
这是 `harness/guardrails.md:11` 第 5 条禁止条款（「手工编辑锁定文件（lockfile、生成代码）」）
在本目录的具体形态。注：`tasks.md` 7.3 原文把这条引作 `guardrails.md:14`，实测该禁止条款在第 11 行。

## 谁在守什么

`backend/src/test/java/com/example/app/contract/`：

- `OpenApiDocumentSetTest` —— 版本基线、`$ref` 可解析、`operationId` 全局唯一、每 operation 响应齐备
- `OpenApiLockManifestTest` —— 锁清单完整性 + 与 Java 常量互证
- `OpenApiEndpointCoverageTest` —— handler mapping ↔ 契约文档集双向覆盖
- `OpenApiIndexTest` —— 总览生成与"过期即红"
- `DesignPaperCrossCheckTest` —— 契约 ↔ `add-user-authentication` design 纸面矩阵 ↔ `AuthIssue` 三方一致
- `ContractLeakageScanTest` —— 扫解析树语义节点的泄露（内部路径/源文件名/类名/异常名/SQL/邮箱/凭据）

快速回路 `make contract-check`（选择器 `OpenApi*Test,*Contract*Test,*CrossCheckTest`）。
**新增契约守卫时须确认类名落得进这个选择器**，否则它只在单跑时生效、CI 路径静默不覆盖。

## 在册缺口（改之前先看这里，别把已知问题当新发现）

- **两份契约解析失败已修（2026-12-19）**：`home-ranking.openapi.yaml`、`posts.openapi.yaml` 曾各有一处
  标量未加引号（plain scalar 里含「冒号 + 空格」），使整份文件进不了任何 YAML 解析器；现已各加一处引号
  （零契约语义变化）并重算锁值（`864af506…` / `50b8a1c5…`），`OpenApiDocumentSetTest.KNOWN_PARSE_DEFECTS`
  随之清空、留作空集棘轮。逐条评审见 `openspec/changes/add-openapi-integration/tasks.md`
  的「基线修订 R-2026-12-19」。
- **23 条运行时端点无契约承诺**：分两组台账在 `OpenApiEndpointCoverageTest`——15 条从未被任何契约声明
  （含 §2 计划补的 task/demo/ai-assistant 三份契约的范围，加 `posts` 域互动/评论面存量）、
  8 条是框架 `BasicErrorController` 的 `/error`（错误派发面，不立契约）。原先另有 12 条因上述解析失败
  扫不到，缺陷修好后这 12 条转入真实比对并全部命中实现、已移出台账（该组保留空集并钉 `hasSize(0)`，
  使「又有契约进不了解析器」立刻显形）。
- **`attractions.openapi.yaml` 的 7 处 description 泄露**：台账在 `ContractLeakageScanTest.REGISTERED_LEAKS`，
  属实现级论证文字，清理需该域作者裁决。
- **`auth` 域 design §2.1 的 `409` 残留**：`POST /api/admin/users/{id}/lock|unlock` 纸面登记 `409`，
  契约与实现都是 `404`（design 自己的 §2.4 已裁决取 404），棘轮在 `DesignPaperCrossCheckTest.REGISTERED_PAPER_DRIFTS`。
- 以上四条的裁决记录与影响面见 `openspec/changes/add-openapi-integration/tasks.md`。
