---
description: 后端（backend/ 子模块，Java + Spring Boot）新增或修改 capability 包时的分层、依赖注入、DTO 出参形状、异常与错误映射、配置装配、测试骨架约定。写 backend/src 下任何 Java 前读此文。
alwaysApply: false
enabled: true
---

# backend-conventions — 后端代码约定

适用范围：`backend/src/main/java/com/example/app/**`、`backend/src/test/java/**`。下文形如 `task/TaskViews.java:21` 的证据路径省略前缀 `backend/src/main/java/com/example/app/`（测试证据省略 `backend/src/test/java/com/example/app/`）。
命名/注释/Git/测试 AAA 等通用条目见 `context/conventions.md`，本文不重复，只写后端特有且**代码里已实际成型**的模式。

## 0. 先校正三个常见误解

写新模块前先看这段，否则会把不存在的模式"照着自己的习惯补上"：

- **没有 JPA**。全仓 0 个 `@Entity`/`@PrePersist`/`@MappedSuperclass`，`pom.xml` 只有 `spring-boot-starter-jdbc` + `spring-boot-starter-flyway` + h2/mysql-connector。持久层是 `JdbcTemplate` + 手写 RowMapper，见 `.codebuddy/rules/database-conventions.md`。
- **没有统一响应信封**。没有 `BaseResponse`、没有全局 `@RestControllerAdvice`、没有 `code/data/traceId` 外壳。成功体就是资源本身。见 `.codebuddy/rules/api-conventions.md`。
- **没有 `Region`/`Slot` 抽象层**。只有 `ranking` 域的 `RecommendSlot` 领域对象与 `Notice.slot='field'|'block'` 字面量，不是通用区域模型。

## 1. 包与文件族

- 按 **capability 分包**，不用按技术分层分包：现有 `ai` / `auth` / `ranking` / `task` 四个域包，根包 `com.example.app` 只放 `Application`、`HelloController`、`HelloResponse`。
- 新域 = 新建 `com.example.app.<capability>` 包，域内文件族按已成型命名登记（照 `task` 域抄，它最干净）：

| 角色 | 命名 | 例 |
| --- | --- | --- |
| HTTP 入口 | `<Name>Controller` | `TaskController` |
| 域内错误映射 | `<Name>ApiAdvice` | `TaskApiAdvice` |
| 用例与校验 | `<Name>Service` | `TaskService` |
| 出站端口 | `<Name>Repository` / `<Name>Port` | `TaskRepository`、`EmailSenderPort` |
| 端口实现 | `Jdbc<Name>Repository` / `Logging<Name>` | `JdbcUserAccountRepository`、`LoggingEmailSender` |
| 对外形状 | `<Name>Views`（内嵌 record）或 `<Name>Dtos` | `TaskViews.TaskView`、`AuthDtos.UserPublic` |
| 错误形状 | `<Name>Error` / `<Name>FieldErrors` / `<Name>Gone` | `RankingError`、`TaskGone` |
| 装配 | `<Name>Config` / `<Name>RuntimeConfig` | `RankingConfig`、`AuthRuntimeConfig` |

- 新增域必须同时新建测试包 `com/example/app/<capability>/`（镜像结构）；跨域的架构守卫放 `guard/`，其夹具放 `guardfixture/`（这两个包是守卫测试的固定位置）。

## 2. 依赖注入与装配

- **构造器注入 + `final` 字段**，手写构造。全仓 `@Autowired` 0 处，不要引入字段注入或 `@Autowired` 构造。
- Bean 暴露两种并存，按"是否需要配置属性 / 条件装配"选：`@Service`/`@Component` stereotype（`AssistantService`、`RankingService`、`RecommendAdminService`、`RankingScheduler`、`TaskService` 共 5 个）；显式 `@Bean` 配置类（27 处 `@Bean`，集中在 5 个 `@Configuration`）。
- **依赖配置属性或需要条件装配的 bean 走显式 `@Bean`**：auth 全套刻意不加 `@Service`/`@Component`（`AuthenticationService.java:19`、`RegistrationCleanupTask.java:20` 的类注都写明"装配宿主在配置类"），否则条件挂不上、属性注入不进来。
- 有运行期前提的 bean 必须**成对挂条件**，否则会把无关的 `@SpringBootTest` 整体装配弄炸：

```50:51:backend/src/main/java/com/example/app/auth/AuthController.java
@ConditionalOnWebApplication(type = ConditionalOnWebApplication.Type.SERVLET)
@ConditionalOnProperty(prefix = "auth.code", name = "secret")
```

- 涉及"现在几点"的判定走**注入的 `Clock`**，不调 `Instant.now()`（`AuthRuntimeConfig`、`RankingConfig` 给 bean，7 个类注入）。

### 2.1 事务边界（新增写路径前必读）

- **事务只住 service 方法**。主源码里唯一持有 `@Transactional` 的类是 `AuthenticationService`：16 个方法级注解（13 个 `noRollbackFor = AuthFailedException.class` + 1 个 `readOnly = true` + 2 个裸注解），类级注解 0 处。Repository 一律不加事务——多语句动作由调用方包住（`UserAccountRepository.java:16` 类注写明"事务归调用方"）。新模块照此，不要在 `Jdbc*` 仓储上补 `@Transactional`。
- **认证写方法一律 `noRollbackFor = AuthFailedException.class`**：校验失败要抛异常映射状态码，但审计行必须留下；默认回滚会把刚写的审计一起抹掉。完整理由见 `AuthenticationService.java:28` 类注，首个用例 `AuthenticationService.java:90`。
- **跨全表的扫描方法刻意不加事务**（`findStaleRegistrationIds`，理由 `AuthenticationService.java:976-979`）：包进事务等于按隔离级别锁住全部未验证行整个扫描时长，而它对下一行的写入毫无帮助。它只交出一组 id，"交出去的瞬间就可能已过期"，所以**调用方必须逐行复查**。
- **逐行作业单元自带事务且返回 `boolean` 而非抛错**（`expireStaleRegistration`，`AuthenticationService.java:1001`）：方法自己重读那一行，条件不符就零写入返回 `false`（连审计也不留）。缺了这道复查，扫描中途的验证会被随后的清扫静默抹掉，而测试全绿。
- **循环必须住在另一个 bean 里**（`RegistrationCleanupTask`），不能搬回 service：Spring 事务是代理织入的，**自调用不过代理**，循环若写在 service 内自调那个事务方法，每次迭代共享同一事务边界，"软删已提交、审计没落"或"这一行审计失败连带回滚前一百行"都成为生产可达的中间态，而单元层怎么测都是绿的。跨 bean 调用必然穿代理，逐行事务是结构白送的——这是该循环不能搬回去的全部理由（`RegistrationCleanupTask.java:12-18`）。

## 3. 入参与出参（B5：DTO 与 Entity 分离）

- 出参一律是**具名 record**，且必须落在 `<Name>Views` 内嵌类或 `<Name>Dtos` 里；领域对象直接当出参是违例（守卫会红）。
- 每个 `<Name>Views` 提供**唯一静态映射点** `from(Domain)`；刻意不提供反向映射、不提供 `fromList`（列表映射写在调用点），保持"这里只有一对一映射"一眼可见。见 `task/TaskViews.java:21-62`。
- 视图字段顺序 = 规格属性总表的字面顺序；这条顺序由 `<Name>KeySetTest` 的"有序恰等"断言锁住，改顺序会当场红。
- 可为 `null` 的字段**不要**加 `@JsonInclude(NON_NULL)`——规格里"可为 null"意味着客户端有权无条件读该键。
- 出参里的枚举要序列化成 `String`（`TaskViews.TaskView.priority` 存 `String`，映射点吐 `name()`）；领域枚举出现在载荷里就是 B5 违例。
- 入参：`@RequestBody` 用具名请求 record（`CreateTaskRequest`）；**需要区分"字段没出现"与"字段显式为 null"时**用 `JsonNode` 承载并在注释里写明理由（`TaskController.java:55-59`）。

## 4. 错误映射

- 每个域自己的 `<Name>ApiAdvice`，**必须用 `basePackages` 限定作用域**，不得写全局 advice：

```22:22:backend/src/main/java/com/example/app/task/TaskApiAdvice.java
@RestControllerAdvice(basePackages = "com.example.app.task")
```

- **状态码 × 错误码的单一出处是域内枚举**，不是 advice。auth 域的范式是 `AuthIssue`（10 个枚举常量各带 `status()` + `detail()`），advice 只剩"读 `issue.status()` 建响应"一步。把状态码写在 advice 里会造出"service 判状态、advice 再判一次码"的两处口径。
- 需要"同形拒绝"的场景（未知邮箱/已删除邮箱、验证码三态）只有把文案做成**枚举常量**才谈得上一致，不要散在抛出点。
- 校验**手写**在 `<Name>Rules`/`Service` 里，抛 `<Name>FieldException`；全仓无 `@Valid`/`@Validated`、无 starter-validation（ADR-0003），不要顺手引入。
- 错误体键序必须确定：用 record（`RankingError`、`TaskFieldErrors`、`TaskGone`）。**不要用 `Map.of` 构造错误体**——其迭代序带每次 JVM 启动重取的随机盐，实测同一份代码两次运行给出相反成员序（证据见 `RankingErrorKeySetTest` 类注）。

## 5. 响应面守卫（改出参前必读）

`backend/src/test/java/com/example/app/guard/ResponseSurfaceArchitectureTest.java` 是出参面的机器闸门，共 12 个用例。新增出参类型时的正确动作是**登记**，不是放宽判据：

- `ALLOWED_BY_PACKAGE`：**按 handler 的声明包**给出参白名单。新域（如 `orders`）默认落空集合——不显式登记就出不了参。跨域借用别域的现成 DTO 会被判红。
- `SCALAR`：`String` / `Object` 作载荷即违规（判在禁用清单，排在白名单之前，加白名单救不了）。
- `FORBIDDEN`：5 件 auth 凭据类型 + `Task` / `TaskPriority` / `RecommendSlot` 三个领域对象逐个点名禁用。
- `EXEMPT`：登记式豁免，键是**全限定类名字符串**，值带移交的 change id 与理由。禁止用包级排除或注释形式豁免；且守卫有反向断言"豁免不再咬住东西时本身判红"，欠账结清后要记得删条目。
- `NESTED_MAP_EXEMPTIONS`：白名单 record 的某件组件确实是开放键 `Map<String,String>` 时，按 `(record, 组件名)` 登记；口径是"键与值都恰为 String"才放行。
- 违反 `harness/guardrails.md:8` 的动作：为了让守卫变绿而放宽判据。红名单是验收单，红名单要逐域转绿。

## 6. 测试骨架

- HTTP 端到端：`@SpringBootTest(webEnvironment = RANDOM_PORT)` + **JDK `HttpClient`**（不用 MockMvc/TestRestTemplate 的另两套写法），命名 `<Name>ApiHttpTest` / `<Name>HttpTest`。
- 守卫类测试后缀族各有职责，新判据要配**突变靶**（证明这条判据真能红）与**反向断言**（证明靶没被架空）：`*ArchitectureTest`（形状）、`*KeySetTest`（键集合与顺序）、`*GoldenTest`（线上一致性）、`*GuardTest`/`*GuardRuntimeTest`。
- 时间用 `MutableClock`（`backend/src/test/java/com/example/app/auth/MutableClock.java`），不用 `Thread.sleep`。
- 套件基线：主源码 92 个类 / 测试源码 64 个文件，`make test` 全绿是提交前提。

## 7. 已知偏离（不是范式，别照抄，也别顺手"统一"掉）

- 类可见性无规律：`AuthController`、`AuthAdminController`、`HomeController`、`RecommendAdminController`、`AuthApiAdvice` 五个是包级私有，其余是 `public`。新类按所在域邻居写即可，**不要**为"统一"去改存量（会让守卫的 FQN 键断言意外红）。
- 错误体构造三制并存：record（`RankingError`/`TaskFieldErrors`/`TaskGone`）、常量（`AuthIssue.detail()`）、`LinkedHashMap`（`AuthApiAdvice:86-92`，唯一在册豁免，移交 `add-error-request-id`）。
- snake_case 三条路径并存：逐字段 `@JsonProperty`（`ranking/RankingViews`）、类上 `@JsonNaming(SnakeCaseStrategy)`（`auth/AuthDtos`）、组件名本就是单词小写故不挂注解（`ai/AssistantReply`）。选哪条由该域契约的键名决定。
- **Jackson 半包名陷阱（Spring Boot 4 / Jackson 3）**：`JsonNode`、`@JsonNaming`、`PropertyNamingStrategies` 在 `tools.jackson.*`，`@JsonProperty` 仍在 `com.fasterxml.jackson.annotation`。**从 `com.fasterxml` 导入 `@JsonNaming` 会编译通过但静默不生效**——序列化键名悄悄变回 camelCase，测试才暴露（`ranking/RankingViews.java:29-31`）。写 import 前先看同域邻居。
- 状态码两套写法：`task`/`ranking` 用 `ResponseEntity`，`auth` 用 `@ResponseStatus`（10 处，只在 201/202/204 这类无体端点）。新域按其契约风格选一套，同一域内不混。
- `SELECT *` 3 处（`ranking/JdbcRecommendSlotRepository.java:44,53,59`）；主流是显式列清单（`JdbcUserAccountRepository.java:37` 的 `COLUMNS` 常量）。新代码写显式列。
- `InMemoryTaskRepository` 带 `@Repository`（`task/InMemoryTaskRepository.java:13`），与"显式 `@Bean` 暴露"的主流相反。它是 ADR-0002 的历史端口实现，别把它当范式推广。

## 8. 引用而非重写

- 出参形状规格的权威：`openspec/specs/typed-response-surface/spec.md`（含 `String`/`Object` 违例、白名单按包、豁免可审计三条 Requirement）。
- 手工校验的决定：`context/decisions/0003-validate-task-fields-by-hand-without-starter.md`。
- 任务存储留在端口后面：`context/decisions/0002-keep-task-storage-behind-a-repository-port.md`。
- 视图入缓存与 auth 错误 DTO 推迟：`context/decisions/0009-store-typed-views-in-ranking-cache-and-defer-auth-error-dto.md`。
- 技术栈硬约束（B5 DTO/Entity 分离等）：`TECH_SELECTION.md`。
- 分层形态：`context/architecture.md`。
- 原则类（YAGNI/DRY/TDD）与流程类（propose→apply→archive）规则见 `AGENTS.md`，本文只写"技术约定类"，不重述。
