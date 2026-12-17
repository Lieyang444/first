# Proposal

## Why

写侧三条端点（POST/PUT/DELETE）今天把调用者身份表达成一个 `String authorization` 参数：控制层用 `@RequestHeader(name = AUTHORIZATION, required = false)` 收下来原样下传，由 `PostService.requireCaller` 拆 `Bearer ` 前缀再问 `AccessTokenSubjectResolver`（`PostController.java:57-59/70-72/78-80`、`PostService.java:182-201`）。这个形状有三个实测代价：身份是"一坨还没拆的头"而不是一个值，所以每个写用例都要自己知道怎么拆、拆失败算什么；"认人"这一步发生在服务层方法体内部，`posts` 规格规定的 401→404→403 判定顺序（`openspec/specs/posts/spec.md:91-113`）靠代码书写顺序维持，没有机器保证；评论/投票/收藏三个子资源即将落地（backlog `add-post-engagement`），照现状它们会各自再抄一遍拆头与 fail-closed 逻辑，把一个承重口径复制成四份。

第二个动因是一处真实重复：`PostNotFoundException` 与 `PostConflictException` 各自持有 `String postId` 字段与访问器，`PostApiAdvice.truncate`（`:78-84`，64 码点上限）在两形之间共用却住在 advice 里，导致"错误体怎么回显路径 id"这条领域事实同时存在于两处。

## What Changes

- 新增 `CurrentUser`（`record CurrentUser(long userId)`）与 `CurrentUserArgumentResolver`：写侧端点签名改为接收 `CurrentUser`，不再出现 `Authorization` 头字符串。解析发生在参数解析阶段，严格早于 handler 方法体。
- 解析失败抛 post 域既有的 `PostAccessDeniedException(Reason.UNAUTHENTICATED)`，由 `PostApiAdvice` 现成的 handler 映射成 401。错误体键集、键序、`error`/`detail` 文案逐字节不变，`PostViewKeySetTest` 与 `PostApiHttpTest` 的相关断言 MUST NOT 修改。
- `PostService` 三个写方法的 `String authorization` 形参移除，`requireCaller`/`bearerToken` 上移到解析器；接缝缺席仍 fail-closed 成 401。
- 新增 `PostException` 抽象上游与 `PostExceptionWithId` 一层，把 `postId` 与 64 码点截断从 advice 收拢到异常侧；四个具体异常类型全部保留（不塌成带判别字段的单类，理由见 design D-2）。
- 范围明确排除三件事：不做跨域集中 advice（与在途 `add-error-request-id` 的"全仓统一是另一件事"声明相冲）、不拆 `PostController`、不给 advice 加"必须显式 `@Order`"守卫判据（登记 backlog，避免本单元变成跨域重构）。

## Capabilities

### New Capabilities

- `current-user-resolution`：HTTP 层如何得到"这次请求是谁"——在参数解析阶段解析为类型化调用者值、失败即 fail-closed 交域内 advice 映射、且不得借助 `SecurityContextHolder` 或自写认证过滤器。这是评论/投票/收藏三个子资源共同要复用的横切行为，单列能力以免每个域各写一遍拆头逻辑。

### Modified Capabilities

无。逐条核对 `openspec/specs/posts/spec.md` 的 11 条 Requirement 后确认本变更为**规格保持的重构**：其中 `:91` 那条只规定五种凭据成因合流为同一个 401 与判定顺序，未规定判定发生在哪一层，因此层次下移不触发 MODIFIED。

## Impact

- 后端 main：`backend/src/main/java/com/example/app/post/` 新增 `CurrentUser`、`CurrentUserArgumentResolver`、一个 `WebMvcConfigurer` 注册点、`PostException`/`PostExceptionWithId`；改 `PostController`（三处签名）、`PostService`（三处签名 + 删两个私有方法）、四个异常类（改继承）、`PostApiAdvice`（删 `truncate`，改用异常侧访问器）。
- 后端 test：新增 `PostCurrentUserHttpTest`；`PostServiceTest` 因服务层签名变化需同步（属同一次改型，不是新判据）；`PostApiHttpTest`/`PostViewKeySetTest` 的 wire 断言零修改——它们全绿才是本单元的验收单。
- 仓内零先例件：`WebMvcConfigurer`/`HandlerMethodArgumentResolver` 在 `backend/src/main` 下 grep 命中 0，故按 `AGENTS.md` 规则 7 落 ADR-0012，须写明与 `TECH_SELECTION.md` B4「不自写认证过滤器」及 `AuthSecurityConfig.java:29-37` 在册决策点的关系。
- 不受影响：`AuthSecurityConfig` 的 permitAll 清单（写端点仍由链放行、由本机制拒）、`AuthApiAdvice` 及其在册豁免、四份契约字节、前端全部代码（前端继续发 `Authorization` 头，改造对其透明）、`add-post-engagement` 的表设计。
- 在册阻塞照实登记：帖子域实现整体未入库（`tasks/backlog.md` 的 `land-posts-domain-code-after-auth-unit`，因 `PostService` 编译期依赖未入库的 `com.example.app.auth.AccessTokenSubjectResolver`），本单元新解析器同样依赖它——实施与验证可在工树完成，提交须与该条一并结算。
