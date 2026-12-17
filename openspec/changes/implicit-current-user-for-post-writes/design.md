# Design — implicit-current-user-for-post-writes

## D-1 载体选自定义 `HandlerMethodArgumentResolver`

要把"调用者是谁"变成参数而不是头字符串，官方机制是 `WebMvcConfigurer#addArgumentResolvers` 注册自定义解析器。可靠性有两个来源，都是框架事实而非经验判断：`RequestMappingHandlerAdapter.getDefaultArgumentResolvers()` 的注册顺序是"注解型内置 → 类型型内置 → 自定义 → catch-all"，所以带 `@RequestHeader` 的参数必定被内置 `RequestHeaderMethodArgumentResolver` 命中（本解析器抢不走，也不需要抢），而**没有任何注解的自定义类型**会先被本解析器的 `supportsParameter` 命中——因为 `PrincipalMethodArgumentResolver` 与兜底的 `RequestParamMethodArgumentResolver(true)`、`ServletModelAttributeMethodProcessor(true)` 全在 catch-all、位置更靠后。

决定这条改造成本收益的第二个事实是异常传播路径：参数解析发生在 handler 执行内部，解析器抛出的异常就是"handler execution 期间抛出的异常"，由 `DispatcherServlet` 交给同一批 advice bean、同一套选择规则。因此解析失败时抛 post 域既有的 `PostAccessDeniedException(UNAUTHENTICATED)`，就能原样复用现有 401 的 handler、形状与文案——`PostViewKeySetTest` 的键序锁一行都不用改。这是本单元能做到"规格保持"的技术前提：如果异常落不到域内 advice，错误体就会退回容器默认形状，那是一次真实的 BREAKING。

顺带收益：解析严格早于方法体，`posts` 规格 `:91-113` 规定的 401→404→403 顺序从"靠服务层代码书写顺序维持"升级为"由框架执行顺序保证"。

## D-2 否决 `SecurityContextHolder` 与自建 `ThreadLocal`

`SecurityContextHolder` 看起来是"隐式当前用户"的标准答案，在本仓它是错的。Spring Security 默认用 `MODE_THREADLOCAL` 存上下文、并由 `SecurityContextHolderFilter` 在 `finally` 里 `clearContext()`，但前提是链里有过滤器把认证信息放进去。本仓的事实是：`AuthSecurityConfig.java:29-37` 是一段留给人工 review 的在册决策——令牌是随机不透明串加会话表，Spring Security 无内建机制接进链，要做到必须自写认证过滤器，而 `TECH_SELECTION.md` B4 明令"不自写认证过滤器"；所以链把 `/api/auth/**` 与帖子写端点整体 `permitAll`，凭据校验落在服务层。结论是从 `SecurityContextHolder` 读到的不是当前用户，而是 `AnonymousAuthenticationFilter` 填入的匿名令牌（principal 是字符串 `anonymousUser`、权限 `ROLE_ANONYMOUS`）。更危险的是 `SecurityContextHolder.getContext()` 永不返回 null，"判空再用"这种写法会静默地把所有人当未登录，或把 `anonymousUser` 当用户 id 用。

自建 `ThreadLocal` 同样否决：框架的清理只覆盖过滤器所在线程，业务侧自建的请求级 ThreadLocal 在线程池复用下没有可靠的清理点，一旦漏清就是身份串号；而它换来的是一个不可静态追踪的隐式全局状态，比现在的一根头参数更难审。

## D-3 异常基类：做薄，且只承载 postId

真实重复只有一处：`PostNotFoundException` 与 `PostConflictException` 各持一份 `String postId` 与访问器，而 64 码点截断住在 `PostApiAdvice.truncate`（`:78-84`）。所以基类的价值边界就是这一件事：`PostExceptionWithId` 持 `postId` 并提供 `truncatedPostId()`，让"错误体怎么回显路径 id"只有一处定义。`PostException` 作为它的上游，只为让"这是 post 域的业务失败"成为一个可判定的类型事实。

明确否决两个更激进的方案。塌成一个带判别字段的单类：`@ExceptionHandler` 的分派依赖异常类型的编译期匹配（官方规则是在一个 advice 的多个 handler 之间优先根异常匹配），塌型后分派退化为 handler 方法体里的 `switch`，新增失败种类而漏加分支不再报错、只会走进 `default`；而现状的表现是它落到容器默认错误体、被 `ResponseSurfaceArchitectureTest` 判红。合并错误体：四种形状各有在册理由（`PostNotFoundException` 类注写明四种成因在 404 合流以免泄露"这个 id 是一篇未发布文章"；`PostConflictException` 类注论证了异常类型与出参 record 必须是两个类型，否则 `stackTrace` 会跟出去），且键集与键序被 `PostViewKeySetTest` 铺在四个出参形状与四种失败形状上锁死。

同样明确否决跨域基类（如 `common.AppException`）。`AuthenticationService` 有 13 处 `@Transactional(noRollbackFor = AuthFailedException.class)`（`:90/163/241/295/388/438/534/614/707/780/835/861/916`），`noRollbackFor` 按异常类型匹配，给 `AuthFailedException` 换父类会静默改变登录失败计数在抛错前写入能否存活——那处论证只写在类注里，不会在评审时出现在任何人眼前。

## D-4 范围排除与移交

三条本可以顺手做、但判定为越界的改动：跨域集中 advice（`add-error-request-id/proposal.md` 自述范围「明确收窄为 auth 域……全仓统一是另一件事」，且四个包级 advice 都不写 `@Order`，官方只保证"取第一个有匹配 handler 的 advice"、异常具体性只在单个 advice 内部比较、并列时无 tie-break 契约，加一个全局 advice 会让哪套 wire 生效取决于 bean 发现顺序）；拆 `PostController`（`basePackages` 限定的是 controller 所在包，拆出去的类若不在 post 包内会静默失配、错误体退回容器默认形状，且类注 `:22-27` 那段承重论证要复制两份）；advice 的 `@Order` 守卫判据（属跨域纪律，登记 backlog）。三条均按"登记不做"处理，判据与触发条件写进 tasks §3.3。

## D-5 承重事实：改造后 401 有两个抛出点

`PostAccessDeniedException(UNAUTHENTICATED)` 的成因点从 `PostService` 迁到解析器后，同一个异常在两个地方产生（解析器与——未来可能有的——服务层归属判定以外的路径）。这不是缺陷，但要求两处文案逐字相同，否则同一个 401 会随走哪条路径而给出不同 `detail`。实施时把该文案定为包内单一常量，由解析器与 `PostService` 共用；`PostApiAdvice.onDenied` 的方法注须写明这一点。
