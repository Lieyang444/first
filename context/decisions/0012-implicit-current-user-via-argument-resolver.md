# 0012 - 当前用户由 HandlerMethodArgumentResolver 注入，认人一步前移出服务层

- 状态：accepted
- 日期：2026-12-17
- 关联：单元 implicit-current-user-for-post-writes（`openspec/changes/implicit-current-user-for-post-writes/`，规格保持型重构，`openspec/specs/posts/spec.md` 的 11 条 Requirement 零修改）；实现见 `backend/src/main/java/com/example/app/post/CurrentUser.java`、`CurrentUserArgumentResolver.java`、`PostConfig.java`（新增 `postCurrentUserArgumentResolver` 与 `postWebMvcConfigurer` 两个 bean）；上游决策 `TECH_SELECTION.md` B4（不自写 Bearer 认证过滤器）、`AuthSecurityConfig.java:29-37`（写端点也在 `permitAll` 清单里）；前置 ADR-0008（错误体形状）、ADR-0009（错误 DTO 不在认证域预置）

摘要：写端点"需要登录"这件事，从"controller 收一个 `@RequestHeader(required = false) String authorization` 再交给服务层判"改成"controller 声明一个 `CurrentUser` 参数，由自定义 `HandlerMethodArgumentResolver` 负责认出人或抛 401"。选它的实质理由不是优雅，而是**同一个判定在帖子里只该有一处**：评论、投票、收藏三张写路径接着要建，若沿用旧形状，每个新 controller 都得把"拆 Bearer、查接缝、缺席即拒"抄一遍，而抄漏一次的症状是 200 而不是报错。本单元是重构不是改契约——四种错误体形状、五个端点、判定顺序（401 先于 404 先于 403）全部不变，既有 wire 断言 `PostApiHttpTest`/`PostViewKeySetTest` 零修改。

## 背景

改造前认人发生在 `PostService.requireCaller`：controller 把 `Authorization` 以 `required = false` 收下原样传下去，服务层拆前缀、查 `Optional<AccessTokenSubjectResolver>`（受 `@ConditionalOnProperty(auth.code.secret)` 约束，默认配置下整颗缺席）、任一环节失败抛 `PostAccessDeniedException(UNAUTHENTICATED)`。这个形状能工作，但有三个问题。一是自描述性错位：读到 `create(request, String authorization)` 无法判断那个 `String` 是凭据还是别的字符串，只有翻到服务层第 180 行才知道；改成 `CurrentUser` 之后，参数类型本身就是"该端点需要登录"的声明，签名不可伪造。二是复制面：认证是横切关注点却落在领域服务里，`PostService` 因此依赖 `com.example.app.auth.AccessTokenSubjectResolver`，而它本该只依赖自己域的仓储与规则。三是即将放大：engagement 三资源若沿用旧形状，同样的判定要出现在四个服务里。

关键约束来自 B4：本仓刻意不自写 Bearer 认证过滤器，所以 `AuthSecurityConfig` 的链里没有认证环节，`SecurityContextHolder` 在 controller 里读到的是 `anonymousUser`。这条实测事实直接否决了"用 Spring Security 的 `@AuthenticationPrincipal`"这一最主流的写法。

## 决策

我们决定新增 `record CurrentUser(long userId)` 作为写端点的第三个参数类型，并由 `CurrentUserArgumentResolver` 填充：`supportsParameter` 要求参数类型恰为 `CurrentUser` **且未标 `@RequestHeader`**（后者是防将来有人拿 `@RequestHeader CurrentUser` 绕过解析）；`resolveArgument` 拆 `Bearer`、经注入的 `Optional<AccessTokenSubjectResolver>` 解析，头缺失、前缀不符、令牌值为空、接缝缺席、令牌不存活五种成因一律抛 `PostAccessDeniedException(Reason.UNAUTHENTICATED, "缺少或无效的访问令牌")`，该文案定为 `CurrentUserArgumentResolver` 内的单一常量。注册走 `WebMvcConfigurer#addArgumentResolvers`（追加，MUST NOT 用 `setArgumentResolvers` 覆盖内置解析器）。`PostService` 的三个写方法随之去掉 `String authorization` 形参并删除 `requireCaller`/`bearerToken`/`unauthenticated` 三个私有方法，认证域依赖一并解除。异常侧顺手收拢出 `PostException` 与 `PostExceptionWithId`（把 64 码点 id 回显上限从 `PostApiAdvice` 上移为 `truncatedPostId()`），**四个具体异常类型与四种错误体形状不动**。

## 备选方案

| 方案 | 优点 | 缺点 | 结论 |
| --- | --- | --- | --- |
| A（选定）自定义 `HandlerMethodArgumentResolver` 注入 `CurrentUser` | 判定只有一处且由框架在进方法体前调用，漏声明参数的后果是编译期/启动期而非静默放行；类型即声明；服务层彻底不依赖认证域 | 引入一个 MVC 层的间接，读 controller 的人要去 resolver 才知道 401 从哪来；自定义解析器的注册位置在内置注解型与类型型之后、catch-all 之前，需理解这条排序才知道为什么 `CurrentUser` 参数不会被内置的按类型解析器抢先认领（它们按 Servlet API 类型匹配，认领不了一个自定义类型） | 选 |
| B `@AuthenticationPrincipal` + Security 上下文 | 框架原生、读者最熟 | 本仓链内无认证过滤器（B4），`getContext()` 永不 null 且读到 `anonymousUser`，会静默把所有人当未登录或把 `anonymousUser` 当用户 id——失败模式是静默的 | 否 |
| C 自建 `ThreadLocal<CurrentUser>` + 拦截器填充 | 不依赖 MVC 参数解析 | 线程池复用下没有可靠的清理点，漏一次 `remove()` 就是把上一个请求的身份泄漏给下一个请求，且这种 bug 只在并发下出现 | 否 |
| D 保持现状（服务层继续收 `String authorization`） | 零改动 | 三个问题原样保留并在 engagement 三资源上放大；"参数是凭据"仍只能靠读实现知道 | 否 |
| E 塌成一个带判别字段的 `PostFailure` 异常 | 异常类更少 | 失去按类型编译期分派，advice 漏分支要走 default 兜底，反而扩大错误面；四个具体类型是本域失败清单的可枚举来源 | 否 |
| F 抽跨域异常基类（含认证域） | 异常层统一 | `AuthenticationService` 有 13 处 `@Transactional(noRollbackFor = AuthFailedException.class)`，换父类会静默改变登录失败计数能否在回滚中存活 | 否 |

## 后果

- 正面：写端点的凭据要求变成签名里的一个类型；`PostService` 不再 import `com.example.app.auth`，帖子域对认证域的编译期依赖从"服务层"收敛到"解析器"这一处 MVC 适配层；engagement 三资源可直接声明 `CurrentUser` 参数复用同一条判定与同一条 401 文案。
- 代价（明确承认的取舍）：401 的抛出点离 controller 变远，读代码要跨一个文件，故 `PostController` 类注与 `CurrentUser` 类注都写明"声明该参数即声明该端点需要登录，失败由解析器抛出"；解析器只在被 `@RequestMapping` 方法引用时生效，若将来出现非 MVC 入口（如定时任务直接调服务），它拿不到 `CurrentUser` 也拿不到 401，须自带身份；`PostServiceTest` 里原 4 条"认调用者"判据（头缺失、头形态非法、接缝缺席、令牌未知）随判据搬家而**退役到解析器层**，由 `CurrentUserArgumentResolverTest` 逐条接手，服务层测试改型属同一次改型而非新增判据。
- 未随本单元实施、已登记移交的项（见 `tasks/backlog.md`）：advice 必须显式 `@Order` 且必须类型安全限定作用域的守卫判据（做了就变成跨域重构）；engagement 三资源 MUST NOT 新建 `engagement` 包（会撞上 `ResponseSurfaceArchitectureTest.java:487-491` "组件层豁免面恰为两件"的断言，等于被迫扩大豁免面）。
- 未来什么信号出现时应重新评估：若 B4 被推翻、链里真的装上 Bearer 认证过滤器，则方案 B 成为正解，本解析器应退化成从 Security 上下文取主体的一层薄适配；或若出现第三类需要当前用户的非 MVC 入口，则应把认人下沉为一个显式的 `CurrentUserReader` 端口而不是继续依赖 MVC 参数解析。
