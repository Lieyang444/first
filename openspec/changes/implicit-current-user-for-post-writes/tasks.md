# Tasks — implicit-current-user-for-post-writes

状态：**在途。§0 与 §1 已完成（红灯见 §1.4 逐字留档），§2 起未做。** 本清单按 `AGENTS.md` 规则 3 排序：§1 是失败测试，必须先实跑看到它红、并记下红的理由，才允许进 §2 的实现。§3 的验收单核心是"既有 wire 断言零修改全绿"——那批断言（`PostApiHttpTest`、`PostViewKeySetTest`）本次 MUST NOT 改动，它们改了就不是重构而是改契约。

## §0 前置

- [x] 0.1 记录实施前基线（2026-12-17 实测，`src/` 未改时采集）：`make test` 退出码 `MAKE_TEST_EXIT=0`；后端 surefire 汇总 `classes=65 tests=676 failures=0 errors=0 skipped=0`；前端 `Test Files 32 passed (32)` / `Tests 322 passed (322)`。`npx openspec validate --all --strict` 为 `Totals: 21 passed, 2 failed (23 items)`，两条失败逐字为 `spec/task` 的 `⚠ [WARNING] requirements[0]: Requirement text is very long (>500 characters)` 与 `spec/toolchain` 的 `⚠ [WARNING] requirements[2]: Requirement text is very long (>500 characters)`，均为 HEAD 侧既有项、与本单元无关，收尾时按"仍是这两条、总数不变"比对而非误判为回归。
- [x] 0.2 复核规格保持判定：逐条比对 `openspec/specs/posts/spec.md` 的 11 条 Requirement，无一条规定身份判定发生的层次（它们只规定状态码、错误体形状、判定顺序与视图键集）。依据句为 `:93`「凭据不可用的五种成因 SHALL 合流为同一个 401」——它钉的是**合流结果**而不是**判定位置**，故本单元是规格保持重构，posts 规格零修改、无 MODIFIED 条目。

## §1 先写失败测试（RED）

- [x] 1.1 新增 `backend/src/test/java/com/example/app/post/PostCurrentUserHttpTest.java`，`@SpringBootTest(RANDOM_PORT)` + JDK `HttpClient`（沿用仓内范式，不引 MockMvc）。用例一：不带 `Authorization` 头 POST `/api/posts` → 401，且响应体**键序**为 `["error","detail"]`、`error` 值为 `UNAUTHENTICATED`。落地时另把 `detail` 钉成**逐字**等于「缺少或无效的访问令牌」（既有 `PostApiHttpTest` 只断言 `isNotBlank`）：本单元要把这段文案从服务层搬到解析器，逐字等值才能挡住"两处各写一份、日后各自漂移"。
- [x] 1.2 用例二（fail-closed）**按实况收敛为单上下文**：本类刻意**不注册任何认证桩**，于是默认配置（无 `auth.code.secret`）下 `AccessTokenSubjectResolver` 的实现 bean 整个缺席，正是"接缝未装配"这一成因，也是既有测试唯一没覆盖的那一支（`PostApiHttpTest` 一旦注册 `StubResolver` 就绕过了它）。另一半"接缝已装配但令牌解析不到"由 `PostApiHttpTest:227-235` 的 `tok-unknown` 用例钉住，且该类本次 MUST NOT 改动——因此**不再新建第二个测试上下文**（原计划的恒空 resolver 变体与既有断言完全同判据，重复覆盖只会让改一处要改两处）。本类另把"缺头 + 四种不可用凭据形状 × POST/PUT/DELETE"共 15 条响应的**逐字节相同**钉成一条断言，这比逐字段比较更能挡住"新路径与旧路径各造一份错误体"这类漂移。
- [x] 1.3 用例三（签名判据）：反射断言 `PostController` 的 `create`/`update`/`delete` 参数类型简单名集合含 `CurrentUser` 且恰一枚、除 `@PathVariable` 外无裸 `String` 参数、无 `@RequestHeader` 参数；`list`/`detail` **不**含 `CurrentUser`。**实现口径**：按简单名字符串断言而不是 `CurrentUser.class`——后者在改造前会让整个测试源码树编译失败、把 676 个用例一起拖红且没有定位信息；用简单名则文件编译通过、断言打印实际参数表。
- [x] 1.4 实跑并记录失败（命令：`mvn -B -f backend/pom.xml test -Dtest=PostCurrentUserHttpTest -Dsurefire.failIfNoSpecifiedTests=false`，即注册命令 `make test` 里那条 `mvn -B -f backend/pom.xml test` 的定点执行；加 `failIfNoSpecifiedTests=false` 是为了"无匹配"不冒成假绿）：`Tests run: 7, Failures: 1, Errors: 0, Skipped: 0`。红灯逐字：

  ```
  [ERROR] com.example.app.post.PostCurrentUserHttpTest.writeHandlers_declareCurrentUserAndNoCredentialHeader
  java.lang.AssertionError:
  [create(...) 应声明一个 CurrentUser 参数来表达"该端点需要登录"]
  Expecting ListN:
    ["CreatePostRequest", "String"]
  to contain:
    ["CurrentUser"]
  but could not find the following element(s):
    ["CurrentUser"]
      at PostCurrentUserHttpTest.writeHandlers_declareCurrentUserAndNoCredentialHeader(PostCurrentUserHttpTest.java:223)
  ```

  **红灯构成的如实说明（不是把判据写松，而是重构本来的形状）**：本单元是行为保持重构，改造前后 wire 上可观测的行为相同，所以 1.1/1.2 那 6 条 wire 守卫是**到达即绿**的回归网（它们钉的正是今天已成立的事实，若今天全红反倒说明改造顺带改了行为）。真正的红灯只有 1.3 这条签名判据——它钉的是"新结构"，对旧结构必然红。中途另有两条**测试自身缺陷**已当场修掉、不留痕于判据：`"""` 文本块与 `%s"` 连写成 `""""` 触发 `unclosed string literal`（编译期即暴露）；`new ArrayList<>(List.of((String) null))` 抛 `NullPointerException`（`List.of` 不收 null）。

## §2 最小实现（GREEN）

- [x] 2.1 新增 `CurrentUser`（`record CurrentUser(long userId)`，public，因 controller 与 resolver 同包但类型要对 MVC 反射可见）。类注写明：声明该参数即声明"该端点需要登录"，它替代的是原先 `Authorization` 头参数的自描述性；并写明"只有 userId、不放令牌/角色/会话 id"的理由，以及它 MUST NOT 进出参白名单。
- [x] 2.2 新增 `CurrentUserArgumentResolver`：`supportsParameter` 要求参数类型恰为 `CurrentUser` 且未标 `@RequestHeader`；`resolveArgument` 从 `NativeWebRequest` 取 `Authorization`、拆 `Bearer`、持 `Optional<AccessTokenSubjectResolver>`（fail-closed 口径从 `PostService` 原样搬来），三处失败一律抛 `PostAccessDeniedException.unauthenticated()`。**文案单一常量落地方式**：常量放在 `PostAccessDeniedException.UNAUTHENTICATED_MESSAGE` 并配一个 `unauthenticated()` 工厂，而不是放在解析器里——成因枚举、文案、状态码分岔同处一个文件，调用方没有能力把文案写歪。类注含框架事实两条：解析器抛的异常走同一条 `HandlerExceptionResolver` 链因而不产生第二种 401 形状；自定义解析器排在注解型内置之后、兜底型之前。
- [x] 2.2a **（实施中新增）配套单元测试 `CurrentUserArgumentResolverTest`**：`PostServiceTest`「认调用者（401）」四条用例的判据在此一一对应续命，另补 wire 够不到的 `supportsParameter` 匹配面（含"已标 `@RequestHeader` 的 `CurrentUser` 参数不归它管"）与"有效令牌 → 正确 userId"。红灯逐字为 16 条 `cannot find symbol`（`CurrentUserArgumentResolver` / `CurrentUser` 尚不存在，编译期即红），随后实现转绿。**这是 §1.4 之后补写的第二处红灯，写在该类的实现之前。**
- [x] 2.3 注册点落在 `PostConfig`：`@Bean CurrentUserArgumentResolver`（在此把 `ObjectProvider` 转成 `Optional`，把"接缝缺席"变成值）+ `@Bean WebMvcConfigurer`，经 `addArgumentResolvers` **追加**。刻意不让 `PostConfig` 自己 `implements WebMvcConfigurer`：该接口被 MVC 特殊对待（回调时机、代理方式），把这种语义引进域装配文件会让"哪个端口还没有实现"这件一眼可见的事变得不再一眼可见。
- [x] 2.4 改 `PostController`：`create`/`update`/`delete` 去掉 `@RequestHeader` 参数、改收 `CurrentUser`，删掉 `HttpHeaders`/`RequestHeader` 两个 import；类注那段"写侧多一个 `Authorization` 参数"改写成"写侧多一个 `CurrentUser` 参数，且该声明本身就是凭据要求——认不出人时方法体压根不执行，所以不存在'忘了判凭据'这条路"。
- [x] 2.5 改 `PostService`：三个写方法收 `CurrentUser`，删除 `requireCaller`/`bearerToken`/`unauthenticated` 与 `BEARER_PREFIX`、`subjects` 字段、构造参数（连带 `PostConfig` 的 `ObjectProvider` 注入点）；类注第 1 条判定顺序改成"认人本身已不在这里做，但顺序仍成立且仍承重，只是执行位置前移一层"。`PostServiceTest` 随之改型（`OWNER`/`OTHER` 两个 `CurrentUser` 常量替掉令牌字符串，构造点两处，退役四条认人用例并就地写下继任者指针）。**判据净变化：676 → 687（+7 HTTP +8 resolver −4 退役）。**
- [x] 2.6 异常侧收拢：新增 `public abstract class PostException extends RuntimeException` 与 `public abstract class PostExceptionWithId extends PostException`（持 `postId` 与 `truncatedPostId()`，64 码点上限从 `PostApiAdvice.MAX_POST_ID_ECHO_CODE_POINTS` 迁来，实测该常量全仓无测试引用）；`PostNotFoundException`/`PostConflictException` 改继承后者（`postId()` 由基类提供，签名不变），`PostFieldException`/`PostAccessDeniedException` 改继承前者；`PostApiAdvice` 删私有 `truncate` 改用 `error.truncatedPostId()`。**四个具体类型与四种错误体形状一个都没动**（30 条 `PostApiHttpTest` + 9 条 `PostViewKeySetTest` 零修改全绿）。父类不是纯装饰：`PostService.conflictOrGone` 的返回类型由 `RuntimeException` 收紧为 `PostExceptionWithId`，编译期就有消费点。
- [x] 2.7 复核 `ResponseSurfaceArchitectureTest` **零改动且全绿（12/12）**：该守卫只读处理器方法的**返回载荷**（实测扫描逻辑仅 `method.getGenericReturnType()` 一处，第 632 行），入参类型不在其扫描面，因此 `CurrentUser` 无需也未进 `ALLOWED_BY_PACKAGE`；`EXEMPT`（恰一 advice）与 `NESTED_MAP_EXEMPTIONS`（恰两组件）两条断言均未受影响。

## §3 验证与收尾

- [x] 3.1 后端全量：`mvn -B -f backend/pom.xml test` → `Tests run: 687, Failures: 0, Errors: 0, Skipped: 0` / `BUILD SUCCESS`（基线 676 → 687）。**"既有 wire 断言零修改"的取证方式需更正**：`git diff --stat` 在这里给不出证据——帖子域整体尚未入库（`git status` 显示 `?? src/main/java/com/example/app/post/`、`?? src/test/java/com/example/app/post/`，见 backlog `land-posts-domain-code-after-auth-unit`），未跟踪文件不进 diff。改用 mtime 取证：`PostApiHttpTest.java` 停在 `2026-12-16 11:44`、`PostViewKeySetTest.java` 停在 `2026-12-16 11:47`（均早于本会话第一个改动 `2026-12-17 04:04`），而本会话动过的 9 个文件时间戳全部落在 `04:04`–`04:16` 区间。
- [x] 3.2 已落 `context/decisions/0012-implicit-current-user-via-argument-resolver.md`（2026-12-17）：六个备选逐个给结论，其中否决 `SecurityContextHolder`（本仓链内无认证过滤器，`getContext()` 永不 null 且读到 `anonymousUser`，失败模式是静默的）、否决自建 `ThreadLocal`（线程池复用下无可靠清理点，漏一次 `remove()` 就把上一请求身份泄漏给下一请求）、否决跨域异常基类（`AuthenticationService` 有 13 处 `@Transactional(noRollbackFor = AuthFailedException.class)`，换父类会静默改变登录失败计数能否在回滚中存活）。关联行写明 `TECH_SELECTION.md` B4 与 `AuthSecurityConfig.java:29-37`，并记下列选方案的重新评估触发信号（B4 被推翻、或出现非 MVC 入口需要当前用户）。
- [x] 3.3 已登记两条到 `tasks/backlog.md` 帖子域段：`guard-advice-ordering-and-scoping`（advice 必须显式 `@Order` + 必须类型安全限定作用域；含"并列同序 tie-break 无官方契约，守卫只能判是否显式声明"与"`basePackages` 限定的是 controller 所在包"两条实施陷阱）与 `engagement-reuse-post-package-and-current-user`（三资源 MUST NOT 新建 `engagement` 包，理由锁定在 `ResponseSurfaceArchitectureTest.java:487-491` 那条恰为两件的豁免面断言，落地即销）。
- [ ] 3.4 `make healthcheck` 与 `npx openspec validate implicit-current-user-for-post-writes --strict` 归零；写 `tasks/sessions/` 检查点，须含 §1.4 的红灯原文与 §3.1 的绿灯数字对照。
- [ ] 3.5 提交状态照实登记：本单元代码与帖子域其余代码同样受 `land-posts-domain-code-after-auth-unit` 阻塞，未经用户授权不提交。
