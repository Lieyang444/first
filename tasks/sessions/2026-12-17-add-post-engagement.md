# checkpoint — add-post-engagement — 2026-12-17 08:20（三资源已交付并全绿；V4 迁移**未在活库跑过**；一处 BFF 转发缺陷新发现）

- 位置：`openspec/changes/add-post-engagement/tasks.md` 的 §0–§3 与 §4.1–§4.3 全部完成并实测绿灯；§4.4（ADR-0013）、§4.5（backlog）、§4.6（本文件）、§4.7（提交状态）由本轮文字收尾承担。**规格未 MODIFIED**：`openspec/specs/posts/spec.md` 的 11 条 Requirement 零修改，本单元只新增 `openspec/changes/add-post-engagement/specs/post-engagement/spec.md`。
- 状态：**功能完成、全仓闸门绿、未提交**（受 `land-posts-domain-code-after-auth-unit` 阻塞，且未获提交授权）。
- 一句话结论：投票/收藏/评论八条端点 + 三块前端组件全部落地，后端 **836** 条、前端 **374** 条全绿，`make verify` 退出码 0、`make healthcheck` 0 WARN 0 FAIL。**两个必须带走的事实**：① V4 迁移至今**只有 H2 证据**，活库 `wanderchina` 的 flyway 历史停在 3，MySQL 侧从未跑过（详见 §4）；② 交付中发现一处**在册规范缺陷**（BFF 未转发 `content-type`，违反 `api-conventions` §6），本单元未修、已入 backlog（详见 §6）。

## 1. 交付清单（按 tasks 条目对号）

后端（全部落在既有 `com.example.app.post` 包内，**未新建 `engagement` 包**）：`V4__post_engagement_tables.sql`（`post_comment`/`post_vote`/`post_bookmark`，2.1）；`OptionalCurrentUser` + `OptionalCurrentUserArgumentResolver`（2.2，复用 `CurrentUserArgumentResolver` 内那个静态抽取方法，注册进 `PostConfig` 那**一个** `WebMvcConfigurer`）；`PostAuthorDirectory` + `JdbcPostAuthorDirectory`（2.3，只读端口、唯一批量方法 `labelsOf`）；`VoteChoice` + 投票域四件（2.4）；收藏域四件（2.5）；`PostComment`/`PostCommentRules`/`PostCommentRepository`/`JdbcPostCommentRepository`/`PostCommentService`/`PostCommentController`/`CommentNotFoundException`（2.6）；`EngagementViews` + `CommentViews` + `CommentGone` + `PostApiAdvice` 新增 handler（2.7，**同一个 advice 类**）；`PostExceptionWithId` 访问器改名 `resourceId()`/`truncatedResourceId()`（wire 键 `postId` 不变）。分页信封与出参键集按 §2.7b 的 lead 裁决落定：列表信封 `{items,page,size,total}`，`CommentView` = `{id,authorLabel,content,createdAt,deleted,canDelete,replyCount,replies}`，**不含 `postId`/`parentId`**，全部 camelCase。

前端：`src/lib/api/engagement.ts`、`src/lib/bff-forward.ts`（共享转发助手）、5 条 BFF 路由（`vote`/`bookmark`/`comments`/`comments/[commentId]`/`comments/[commentId]/replies`）、六件组件（`vote-buttons.tsx` 156 行、`bookmark-button.tsx` 102 行、`comment-section.tsx` 217 行、`comment-list.tsx` 73 行、`comment-item.tsx` 186 行、`comment-input.tsx` 99 行）加 `engagement-failure.ts`/`use-access-token.ts` 两个助手，详情页挂载在 `frontend/src/app/(posts)/posts/[id]/page.tsx:119-123`（正文之后，顺序投票 → 收藏 → 评论）。

守卫侧只按清单自己注释的增长方式追加（2.9/1.6）：`ResponseSurfaceArchitectureTest.ALLOWED_BY_PACKAGE` 的 post 条目 +5 件、`FORBIDDEN` +2 件，`NESTED_MAP_EXEMPTIONS` 与两条"豁免面恰为 N 件"断言**一字未动**。

## 2. §1.8 红灯原文（第一手证据，留档 `/tmp/red-engagement.txt`）

服务层红灯是**编译级**而非断言级——测试先写、被引用类型还不存在，surefire 直接拒绝编译（`PostCommentServiceTest.java:57/58`）：

```
[ERROR] .../PostCommentServiceTest.java:[57,13] cannot find symbol
  symbol:   class PostCommentService
[ERROR] .../PostCommentServiceTest.java:[58,13] cannot find symbol
  symbol:   class PostCommentService
```

前端红灯是三条套件因组件不存在而整体解析失败（`0 test` 即一条都没跑到，不是跑到后失败）：

```
 ❯ src/__tests__/bookmark-button.test.tsx (0 test)
 ❯ src/__tests__/comment-section.test.tsx (0 test)
 ❯ src/__tests__/vote-buttons.test.tsx (0 test)
FAIL  src/__tests__/bookmark-button.test.tsx
Error: Failed to resolve import "@/components/posts/bookmark-button" from "src/__tests__/bookmark-button.test.tsx". Does the file exist?
```

**这条偏差必须如实记**：§1.3 的 HTTP 测试（`PostCommentHttpTest`）写在实现**之后**，因此它没有独立红灯，只随同批次得到编译级红灯。AGENTS 规则 3 要求"先看到红"，此处的红是编译失败而非行为失败，属部分达成，MUST NOT 事后声称成完整 TDD。

## 3. 绿灯数字（对照 §0.1 基线）

| 闸门 | §0.1 基线 | 本轮实测 |
|---|---|---|
| `mvn -B -f backend/pom.xml test` | 687 | **`Tests run: 836, Failures: 0, Errors: 0, Skipped: 0` / `BUILD SUCCESS`**（+149） |
| `cd frontend && npm test` | `Test Files 32` / `Tests 322` | **`Test Files 37 passed (37)` / `Tests 374 passed (374)`**（+5 文件 / +52 条；`styling.test.mjs` 那次完整 `next build` 153 s，属正常） |
| `make verify` | — | **exit 0**（前后端串跑，217 s，日志 `/tmp/verify-post-engagement.log`） |
| `make healthcheck` | — | **0 WARN, 0 FAIL**（本单元四件套齐备） |
| `npx openspec validate --all --strict` | 21 passed / 2 failed (23) | **23 passed, 2 failed (25 items)**，items 总数按预期 +1（实为两个单元同时在册各 +1），两条既有失败原样（`spec/task requirements[0]`、`spec/toolchain requirements[2]` 的 `Requirement text is very long (>500 characters)`） |

禁改三文件的 mtime 佐证（本单元第一个改动是 V4 迁移 `2026-12-17 04:35:17`，三条 MUST 早于它，实测全部更早）：`PostApiHttpTest.java` 2026-12-16 11:44:21、`PostViewKeySetTest.java` 2026-12-16 11:47:09、`PostCurrentUserHttpTest.java` 2026-12-17 04:04:31。

## 4. MySQL 活库复验：如实结论是**未做**

`make verify` 与所有后端测试跑的是 H2 2.5.252（`MODE=MySQL`，H2 角色降级后作为运行库），**不是** MySQL。取证：

```
$ mysql -h 127.0.0.1 -P 3307 -uroot -p… -e "SELECT version,description,success FROM wanderchina.flyway_schema_history;"
1 homepage aggregation 1 | 2 user authentication 1 | 3 post module columns 1
$ mysql … -e "… WHERE table_name IN ('post_comment','post_vote','post_bookmark');"
（零行）
```

即 **V4 从未在 MySQL 8.4.13 上执行过**，`ON DUPLICATE KEY UPDATE` 的 MySQL 语义（投票 UPSERT 的唯一写入形态）也没有活库证据。§1.1 要求的"必须真跑一次 MySQL 侧"这一条**未达成**，按 tasks 原文的口径如实登记为"仅 H2 实测，MySQL 侧待活库复验"，MUST NOT 声称双向已验。缺口已入 backlog（见 §6），复验动作很轻：起 3307 → 把 `wanderchina` 的 flyway 推到 4 → 跑一次真实 UPSERT 改票。注意 `value` 这一列在 H2 里是保留字风险区（本单元 spec 行文用 `vote_value` 指代该列），MySQL 侧复验时值得顺手确认建表与读写都不需要反引号。

## 5. 已试败途（下轮必读，避免重跑）

1. **`AntPathMatcher` 的 `*` 不跨 `/`**——本单元最贵的一条。`AuthSecurityConfig.POST_ENDPOINT_PATHS` 原本只有 `/api/posts` 与 `/api/posts/*`，四条子资源路径全部落进 `anyRequest().authenticated()`，匿名请求在**链里**就被拒成**空体 403**（不是本域形状），根本走不到 `OptionalCurrentUser` 解析器，于是"公开读缺凭据不得失败"与"401 先于 404"两条判据在链层面就断了、而测试报的是"403 而非 200"这种看起来像业务 bug 的错。修法按**窄口径**逐条补 5 条路径（`*/vote`、`*/bookmark`、`*/comments`、`*/comments/*`、`*/comments/*/replies`），刻意不写 `/api/posts/**`——那会把今后任何新子资源默认放开，违反该文件"忘了写一条规则必须表现为红、不是表现为开放"的纪律。
2. **`queryForObject` 在 0 行时抛 `EmptyResultDataAccessException`**——`JdbcPostVoteRepository.voteOf` 用了它，症状是"已登录用户读一篇没投过票的文章"直接 500。正解是 `org.springframework.dao.support.DataAccessUtils.singleResult`（**注意不是 `org.springframework.jdbc.support`**，后者没有这个类，我第一次就 import 错了包），沿用 `JdbcUserAccountRepository.java:96` 的既有做法。
3. **H2 不认对布尔表达式求和**——计数必须写 `COUNT(CASE WHEN … THEN 1 END)`，不能写 `SUM(vote_value > 0)` 之类；`JdbcPostVoteRepository.java:80-92` 是实测后的形态。
4. **H2 拒裸列名 `value`**（保留字），MySQL 侧不拒——这是两库唯一实测到的语法分歧，处理方式不是加反引号而是把 spec 行文改成列名 `vote_value` 指代、实现里保持单一常量。
5. **surefire `-Dtest` 的分隔符必须是逗号**，空格会静默只跑第一个类，看起来像"另外三个测试类的失败消失了"。
6. **`make verify` 首次以受管后台任务跑时截断在 431 行，且包装子 shell 的退出码恒 0 不可信**。有效绿灯是**前台复跑**那一次（`/tmp/verify-post-engagement.log`，1500 行、`exit 0`）。教训：闸门绿与否只认前台那次退出码。
7. 三个测试文件存在**作者笔误**（写红灯时打错），修的是笔误本身、**未减少任何断言**。

## 6. 新发现的在册缺陷（未修，已入 backlog）

`api-conventions` §6 要求 BFF 原样转发 `content-type`，而本单元落的 5 条 posts 互动路由与共享的 `frontend/src/lib/bff-forward.ts` 都没带这个头。后果：请求体不是合法 JSON 时，Spring 在进控制器前就以 415 预拒，走不到域内 handler，客户端拿到的是 Spring 默认体而不是规格里承诺的域内 400 `{errors:{content:…}}`，且 message 里的字段名显示成 `?`。既有 `posts-bff.test.ts` 的 `init(contentType?)` 有形参但**调用点不传**，所以这条一直没被判据照到。这是"测试形参存在但从未被使用"掩盖规范缺口的实例。

## 7. 其余偏差登记（不改变结论，但下轮别按规格字面找）

`§3.4` 规格列的四件评论组件（`comment-section`/`comment-list`/`comment-item`/`comment-input`）**逐件都在**、粒度未变；实落比规格清单多两件未命名的共用助手——`use-access-token.ts`（把 `readAccessToken()` 的 SSR 安全读取与订阅封成一个 hook）与 `engagement-failure.ts`（把三块组件的错误体归一成一行可读文案），二者不是拆分粒度变化而是共用逻辑抽取，规格未点名、下轮别按规格字面以为只有四件。图标用 `lucide-react` 的 `ThumbsUp/ThumbsDown` 而非规格行文里的 emoji；`engagement-bff.test.ts` 声明了 `@vitest-environment node`（转发层是服务端代码，jsdom 环境会让 `NextRequest` 不可用）；未建 `JdbcPostVoteRepositoryTest`/`JdbcPostBookmarkRepositoryTest` 两个仓储级测试，UPSERT 与改票行为目前由 HTTP 级用例覆盖。

## 8. 下一步与未提交状态

- 帖子域（含本单元）**全部未提交**：规格与契约已入库，实现文件留在工作树，受 `land-posts-domain-code-after-auth-unit` 阻塞（`PostConfig.java:9`/`PostService.java:9` import 未跟踪的 `com.example.app.auth.AccessTokenSubjectResolver`，单独提交会得到一个 HEAD 上编译不过的树）。**未获提交授权，本轮不提交。**
- 已移交项：见 `tasks/backlog.md` 的「帖子互动域（add-post-engagement 移交项）」新节，含活库复验、真实浏览器手验两处登录态可观测行为、BFF `content-type` 缺陷、`posts.reply_count` 恒 0 排序、楼中楼与评论编辑。
- 在途后继单元：`add-post-list-stats-and-pagination`（列表互动统计与游标分页）四件套已建并 `--strict` 通过，后端实施进行中；它**必须**新建 `V5__post_list_stats_pagination_indexes.sql`，且 `commentCount` 是全仓第一条**排除软删**的计数谓词，MUST NOT 复用在册"含软删"的评论计数口径。
