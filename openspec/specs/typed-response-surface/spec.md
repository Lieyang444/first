# typed-response-surface Specification

## Purpose

规定后端所有 HTTP 出参（含 `@RestControllerAdvice` 的错误体）在 **Java 类型层面**必须说出其形状：出参 SHALL 是具名视图类型，SHALL NOT 是 `Map`/`String`/`Object` 或领域对象；视图与领域对象 SHALL 分离；且这条约束 SHALL 由一道全仓架构守卫机器看护，而非靠评审偏好。本能力只约束"用什么类型说"，不改变"说了什么"——wire 逐字节不变是本能力的硬前置。它同时是 C1（后端经 springdoc 暴露 OpenAPI）的类型层前置：出参推不出结构，契约生成必然退化。

## Requirements

### Requirement: 全部 HTTP 出参为具名视图类型且有全仓架构守卫

后端每个 `@RestController` 的每个 handler 方法，其解包后的载荷类型（剥 `ResponseEntity` 与 `List`/`Collection`，**不剥 `Map`**）SHALL 属于按包登记的具名视图类型白名单；`Map`、`String`、`Object` 或领域对象作载荷类型 SHALL 判违规。三个 `@RestControllerAdvice` 的每个 `@ExceptionHandler` 同样受该约束，**在册豁免项除外**（当前唯一在册豁免为 `AuthApiAdvice`，其出处见本规格末条 Requirement）。无体响应（`Void`/204）不受约束。该判定 SHALL 由一道扫描注解的架构守卫测试得出，SHALL NOT 依赖人工维护的端点清单。

#### Scenario: 新增端点用 Map 或 String 返回即判红

- **WHEN** 有人在任一 `@RestController` 上新增一个返回 `Map<…>`、`String` 或 `Object` 载荷的 handler
- **THEN** 架构守卫测试失败，失败信息指出该 handler 的声明类、方法名与违规载荷类型
- **AND** 把它改成白名单内的具名视图类型（或同时扩充白名单并同步契约）后转绿

#### Scenario: 当前全仓出参全部合规

- **WHEN** 对改造后的后端跑该守卫
- **THEN** 逐个具名断言扫描到的生产 `@RestController`（实测为 7 个：`HelloController`、`ai.AssistantController`、`auth.AuthController`、`auth.AuthAdminController`、`ranking.HomeController`、`ranking.RecommendAdminController`、`task.TaskController`），而不只是断言数量不少于 7——少扫两个类的空转在数量判据下照样绿
- **AND** 断言全部 handler 与三个 advice 的 `@ExceptionHandler` 违规集合为空，其中在册豁免项按「豁免清单本身可审计」那条 Scenario 的口径放行

#### Scenario: 守卫自身有效性自证

- **WHEN** 对一个刻意写坏的测试夹具 handler（返回 `Map<String,Object>` 载荷）跑同一判定函数
- **THEN** 判定返回该夹具的载荷 `Class` 与对应违规理由枚举（SHALL NOT 以违规文本子串比对——夹具方法名可能含类型简名，子串断言等于没断言）
- **AND** 夹具类住生产扫描包之外的 fixture 根包，且守卫另断言该 fixture 根包下不存在业务类，使按包排除不成为逃逸通道

#### Scenario: 豁免清单本身可审计、不可静默扩大

- **WHEN** 守卫遇到在册豁免的 advice
- **THEN** 该 advice 的 handler SHALL 仍被扫描发现、再按在册豁免清单放行，SHALL NOT 由扫描静默跳过或以包级排除、注释形式豁免
- **AND** 清单每一项 SHALL 点名 advice 类并写明移交对象的变更 id 与移交理由
- **AND** 断言豁免集合恰为在册的那一个类：有人新增豁免而未同步登记移交出处时守卫判红

### Requirement: 视图类型与领域对象分离

对外视图 SHALL 定义在每域独立的视图持有类中，SHALL NOT 复用领域/仓储对象作为出参载荷；领域对象 SHALL NOT 出现在任何 handler 的载荷类型上。视图到 wire 的构造点 SHALL 唯一。

#### Scenario: task 域出参不再是领域对象

- **WHEN** 检查 `GET /api/tasks`、`GET /api/tasks/{taskId}`、`POST /api/tasks`、`PATCH /api/tasks/{taskId}` 的出参类型
- **THEN** 载荷类型为视图类型而非 `Task`，且 `Task` 不出现在任何 handler 签名上
- **AND** 仓储与服务层继续使用 `Task`，其字段与校验行为不变

#### Scenario: 枚举 wire 值不由序列化器决定

- **WHEN** 视图承载一个对外取值封闭的枚举字段
- **THEN** 该字段在视图中的类型为 `String` 且取值由显式映射得出，SHALL NOT 押在"有没有给枚举加 `@JsonValue`"之上

### Requirement: 类型化改造不改变任何已上线响应字节

本能力引入的类型化改造 SHALL 保持全部端点的响应体字节、键集合、键序、null 输出与响应头不变。**一处口径校正**：两个 advice 错误体的成员序由 record 首次确定，SHALL NOT 表述为"成员序保持不变"（细节见下方 Scenario「错误体序的口径校正」）。改造之前 SHALL 先建立逐字节的 characterization 锁（固定输入下的完整响应体、恰键集与 `Content-Type`），该锁 SHALL 在旧实现上通过、在改造后仍通过，并 SHALL 经一次人为扰动证明其会判红。既有三道锁（两份契约的 SHA-256 常量、前端从 Java 源码提取常量的跨语言复核）SHALL 一字不动地保持通过。

#### Scenario: 字节锁先于改造存在且有牙齿

- **WHEN** 在改造前的实现上运行新增的字节锁测试
- **THEN** 它通过；随后人为调整任一视图的组件声明顺序并复跑，它必须失败
- **AND** 恢复顺序后通过，且全过程不留任何实现改动

#### Scenario: 错误体序的口径校正

- **WHEN** 复核两个 `@RestControllerAdvice` 错误体的"键序不变"主张
- **THEN** 按实现真值：改造前用 `Map.of`，迭代序带每 JVM 随机盐（`ImmutableCollections.SALT32L`），同一份代码跨进程实得相反序，即这两个体**从未有过可保持的旧序**；改用具名 record 是它们史上第一次获得确定成员序
- **AND** "键序不变"对这两个体只能读作"钉序之后才谈得上不变"，SHALL NOT 表述为"成员序保持不变"；三条读接口与管理端之所以可逐字节锁，是因为它们当年用 `LinkedHashMap` 插入序

#### Scenario: 契约锁与前端镜像不受影响

- **WHEN** 改造完成后运行 `make verify`
- **THEN** 两份 `contracts/*.openapi.yaml` 的实测 SHA-256 与库内两处 `LOCKED_SHA256` 常量仍然一致，且这两个测试文件未被编辑
- **AND** 前端 `content/top-spots.ts` 的 zod 镜像与其契约镜像测试原样全绿，无任何前端文件被修改

#### Scenario: 榜单静默清空这条失效方向被类型层拦住

- **WHEN** 有人把榜单视图中标注为字符串的实体标识字段（如 `spot_id`）改成数值类型
- **THEN** 字节锁使其在合并前失败，SHALL NOT 出现"测试全绿而前端整榜被静默丢弃"的结果。实测归属：把 `spot_id` 由 `String` 改 `long`（能编译、能启动）后 `RankingWireGoldenTest` 判红 3 条（差异 `"spot_id":"11"` vs `"spot_id":11`），而恰键集守卫 4 例全绿——它只断键名、对键名不变只变类型结构性无感；故原文"编译或字节锁或恰键集守卫"的三选一在实测中**只有字节锁这条生效**，不得把恰键集守卫写成这道防线

### Requirement: 榜单缓存承载值对象且命中路径仍零数据库查询

榜单缓存 SHALL 以类型化的榜单值对象为缓存值（SHALL NOT 缓存"预序列化响应体字符串后在命中时反解"），序列化点 SHALL 唯一。缓存命中路径 SHALL 仍不产生任何数据库查询。缓存端口签名变化引致的测试替身改动 SHALL 只发生在方法签名层，既有断言、期望值与验证次数 SHALL NOT 被修改以使测试通过。

#### Scenario: 命中不查库

- **WHEN** 同一 `limit` 连续两次请求 `GET /api/home/top-spots`，第二次响应头为 `X-Cache: HIT`
- **THEN** 候选仓储端口在两次请求中合计被调用恰好一次

#### Scenario: 缓存故障仍穿透可用并打点

- **WHEN** 缓存实现的读写抛异常时请求榜单
- **THEN** 响应仍为 200 且内容正确，且告警端口收到恰好一次 `cache_error` 打点

### Requirement: wire 字段拼写由恰键集守卫看护且不得改全局命名策略

每个新增视图类型 SHALL 在序列化后产生与所属契约 `properties` **完全相等**的键集合（无多余、无缺失），该断言 SHALL 先于视图实现存在。字段拼写 SHALL 以显式逐字段标注表达，SHALL NOT 依赖命名策略对数字边界字段（如 `views_7d`）的推导结果。SHALL NOT 修改全局 JSON 命名策略或全局包含策略配置——那会连带改掉其他能力域的既有契约。

#### Scenario: 注解未生效会被立刻抓到

- **WHEN** 某视图的拼写标注被漏掉（本仓实测另一种形态"从错误的 Jackson 包导入且编译通过"不可复现：`tools.jackson.databind.annotation` 包内无 `JsonProperty`，能编译的错包陷阱是 `@JsonNaming`，本能力四视图未用它）
- **THEN** 恰键集断言立即失败并列出"契约有而实现无"与"实现有而契约无"两组键名

#### Scenario: 全局配置未被顺手改动

- **WHEN** 检查 `application.yml` 与后端任何配置类
- **THEN** 不存在 `spring.jackson.*` 的命名策略或包含策略设置，也不存在定制的 `ObjectMapper` Bean

### Requirement: 类型化改造零新增依赖、零新增对外 HTTP 面

本能力 SHALL NOT 引入新的 Maven 或 npm 依赖，SHALL NOT 新增任何对外 HTTP 端点（含接口文档端点），SHALL NOT 新增请求处理链上的过滤器或拦截器。错误体具名化在本能力的覆盖范围 SHALL 如实登记为**部分达成**：未完成的那一个域的归属与移交对象 SHALL 在待办登记处写明，SHALL NOT 以"已完成"表述覆盖。已覆盖的 ai 域也 SHALL 按真值写窄其边界：`AssistantApiAdvice` 只有**一个** `@ExceptionHandler`，覆盖面恰为"未启用 → 503"这一条分支；该域其它路径的 404、非 GET 方法的 405、模型调用故障的 500 仍落 Spring 默认五键体（缺口归 backlog `notice-advice-gap-non-auth-domains`），SHALL NOT 表述为"ai 域错误体已统一"。

#### Scenario: 依赖与对外面不变

- **WHEN** 改造完成后比对 `backend/pom.xml` 与 `frontend/package.json`
- **THEN** 两者无任何变更；且不存在新增的文档端点或过滤器注册

#### Scenario: 未覆盖项有出处可查

- **WHEN** 查阅待办登记处
- **THEN** 存在一条登记，写明 auth 域错误体记录件的移交对象变更 id 与移交理由
