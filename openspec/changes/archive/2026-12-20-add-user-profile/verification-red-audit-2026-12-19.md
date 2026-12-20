# 验证报告：add-user-profile §1「先写失败测试（RED）」证据完整性复核

审计人：qa-red-audit（本工位只做证据复核，未改任何 `src/`、样式、配置，未写 `openspec/specs/`）
留档时间：2026-12-20
判据来源：`tasks.md` §1.1–§1.8 字面要求 + `AGENTS.md` 规则 3（未记录红不得进 §2）+ `harness/guardrails.md:9`（逐字留档）

## 结论

**部分放行（有条件）**——§1 的判据面（写了什么断言）完整可核，后端 §1.2/§1.3/§1.4/§1.5 的 RED 留档**足以追溯背书**；但 §1.1 / §1.6 / §1.7 三条存在**真实留档缺口**（§1.7 最重：RED 一次输出都没落盘），§1.8 的覆盖面声明与自身内容不符，台账在「MySQL 侧是否实跑」上**自相矛盾且归因失实**。

一句话理由：**断言没有放宽、判据没有少写，缺的是"当时确实红过"的可核对痕迹**——因此问题不在实现质量，在证据归档纪律；不拦截实现，拦截以「§1 已完整留档」的口径进归档。

**重要前提修正（须 lead 知情）**：下发口径说「只有 §1.6 勾了、`backend/.../userprofile/` 尚不存在」。磁盘现值是 `tasks.md` **34 项 `[x]` / 1 项 `[ ]`（仅 `:59` §6.4）**、`backend/src/main/java/com/example/app/userprofile/` 已存在、`tasks/sessions/2026-12-19-add-user-profile.md` 已写到 §30（153 KB）。**§2–§6 已实施并收口**，§1 早已不是"能否开工"的闸门，本审计的实际命题是**红证据的追溯充分性**，go/no-go 只对**归档**有效。

## §1 逐条证据核对表

| 编号 | 判据要点 | 结果 | 证据（命令 + 关键输出） |
| --- | --- | --- | --- |
| 1.1 | 四表可建 / `user_id` 重复键 / `uk_user_profile_handle` / `user_interest` 复合主键幂等 / 日志表回读 / 种子 24–36 且二级带 `parent_id`；**同时真跑一次 MySQL 侧** | **部分达标**：六项判据 14 条用例全覆盖、MySQL 侧确有实跑的独立复证已取到；但**该类的 RED 从未在"V11 缺席"形态下被观测**，且 MySQL 那次**无客户端留档日志** | `grep -n "void .*() {" .../ProfileSchemaMigrationTest.java` → 14 条，六项逐落（`allFourTablesAndTheirKeyColumnsExist:117`/`oneUserHasExactlyOneProfileRow:161`/`handleIsUniqueButManyUsersMayHaveNoHandle:172`/`userInterestCompositeKeyRejectsTheSamePairTwice:247`/`nicknameChangeLogAcceptsAndReturnsAnAppendRow:270`/`dictionarySeedIsSeededLayeredAndInsideTheAgreedRange:292`）；`grep -n "^import" … \| grep com.example` → **(零 com.example import)**；binlog 复证见下节 |
| 1.2 | `ProfileHttpTest` 判据覆盖：401 体键序、`ProfileView` 键集钉死、码点边界、409 `HANDLE_TAKEN` 大写归一、兴趣幂等与「单次 ≤5」、429 带 `Retry-After`、`ProfilePublicView` 键集、404 `{error, handle}` 截断、`/api/interest-tags` **裸数组 `isArray()`** 且元素同形与父名排序 | **达标** | 21 处 `@Test` 全部在册（`ProfileHttpTest.java:173-558`），实跑 `Tests run: 20, Failures: 0, Errors: 0`；合取反例已排除：`:518 assertThat(body.isArray())` 是**单独断言**，不写成「有 items 或本身是数组」；红→绿轨迹逐字见 checkpoint §25「`ProfileHttpTest` 七条」含原文异常 |
| 1.3 | 一条匿名 `GET /api/users/{handle}` 期望 200，专抓安全链漏放行（漏写症状是**空体 403**） | **达标** | `ProfileHttpTest#anonymousVisitorReadsAPublicProfileWithABody:173`，`mvn -B -f backend/pom.xml test` → `Tests run: 20, Failures: 0` |
| 1.4 | `CurrentUserReaderTest` 锁五种成因合流且只一处定义；`ProfileServiceTest` 走仓内内存假仓储覆盖降级链三级 / rename 窗口 / handle 归一 / 兴趣整批替换 | **达标** | surefire：`CurrentUserReaderTest` **10**、`ProfileServiceTest` **36**，均 `Failures: 0, Errors: 0`；红面在 §22（`CurrentUserReaderTest:195` `ObjectAssert<String>` 无 `endsWith`）与 §25 第 10 条（`List.of` 拒 null），两条都是**改数据不改断言**修口 |
| 1.5 | `ALLOWED_BY_PACKAGE` 增 `com.example.app.userprofile` 出参、`FORBIDDEN` 增域对象；**MUST NOT 动任何「豁免面恰为 N 件」断言与 `NESTED_MAP_EXEMPTIONS`** | **达标（本变更归属），但同文件有跨变更漂移须处置** — 详见重点项 (b) | `git diff` 正面：`+ Map.entry("com.example.app.userprofile", Set.of(...))`、`+ UserProfile.class, NicknameChange.class, InterestTagOption.class`、注释 `+// add-user-profile §1.5 登记`；反向：Advice 级 `:558-559 assertThat(EXEMPT.keySet()).containsExactly("com.example.app.auth.AuthApiAdvice")` **不在任何 diff hunk 内**（未动）；但 `:602-603` 组件级被 1→2 放宽，出处 id 是 `post-module-crud` |
| 1.6 | 409→字段级定位 `handle`；401→身份分支；空体 403→通用失败 + 断言实现侧打日志；Spring 五键默认体→通用失败不解析；`PROFILE_CONTRACT_CODES` 与契约枚举**差集测试**（禁手抄第二份码表） | **部分达标**：五判据全在册、逐条红因与 `6 failed\|36 passed → 5\|37 → 2\|40 → 0\|42` 轨迹已写；但**任何地方都找不到那几次跑的原始 vitest 输出** | `npx vitest run src/__tests__/notice-normalize.test.ts` → `Tests 44 passed (44)`（今日口径与 tasks.md 的「44/44 全绿」一致）；`grep -l "notice-normalize" *.log` 只命中 `fe-full-20261220.log`、`make-verify-6.log`，两份都是 `✓ src/__tests__/notice-normalize.test.ts (44 tests)` 的**绿态**；`grep -l "6 failed" *.log` → 无 |
| 1.7 | 未登录断门禁且**不发**私有请求、首帧不闪门禁；**链路不通断 `backend_unavailable` 而非门禁（本单元最容易漏的假达标点）**；空态邀请语气且排序/哨兵/分页随空集合缺席；部分缺失整段缺席不补 0；写侧禁用/label 切换/400 只标 `aria-invalid` 且 `aria-describedby` 指 `notice-for-<field>`/502 保留输入/成功无提示 | **部分达标（缺口最重）**：用例在册且今日全绿，**RED 一次输出都没归档过** | `npm test -- profile` → `Test Files 7 passed (7) / Tests 67 passed (67)`；`backend_unavailable` 确实在册：`profile-load-notice.test.tsx:120-125`「S1 502 体经真分岔后是 `backend_unavailable` 档…门禁零出现」+ 反向 S2、另见 `me-page.test.tsx:206`；但 `grep -l "Failed to resolve import" *.log` → **(none)**、`grep -c "backend_unavailable" *.log` → **(none)** ——**全仓 `/root/workspaces/test1/` 无任何 §1.7 红态日志** |
| 1.8 | **实跑并贴出 §1.1–§1.7 全部失败输出与失败原因**；未记录不得进 §2 | **部分达标（只覆盖后端编译面，且覆盖面声明自相矛盾）** | `profile-red-evidence-1.8.log:19` 写「涉及的**三个**测试源」并列 3 个文件；`grep -o -E "(ProfileServiceTest\|CurrentUserReaderTest\|ProfileHttpTest\|ResponseSurfaceArchitectureTest\|ProfileSchemaMigrationTest)" profile-red-evidence-1.8.log \| sort \| uniq -c` → **实际出现 4 个源**（含表头未列的 `ProfileHttpTest` 34 处），`ProfileSchemaMigrationTest` **0 处** |

## 四个重点核查项结论

### (a) §1.1 MySQL 侧：确实实跑过，但**台账两个方向各说了一半**，且归因失实

**结论：MySQL 侧实跑过——因此「仅 H2 实测」这个在册口径是错的；但它同时不等于「双向已验」，而当前代码里还硬钉着一句"MySQL 侧未实跑"。**

我用**不依赖起库**的旁证独立复证了 checkpoint §14 的声明（backlog 明记 3307 已被用户在会话内关停且 MUST NOT 重启，**我没有重启它**，只做只读 binlog 取证）：

```
mysqlbinlog --base64-output=decode-rows -vv /tmp/wanderchina-datadir/binlog.000006
#  CREATE DATABASE wanderchina_v11_verify CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci
#  4 张 V11 表的 CREATE TABLE；interest_tag INSERT ×32；user_profile ×5；
#  nickname_change_log ×2；user_interest ×1；末尾 DROP DATABASE
#  时间戳 #261219  8:09:22 … 8:36:57
```

`/tmp/mysql3307.log` 同一窗口内报 `mysqld 8.4.13-0ubuntu0.26.04.1` 在 3307 监听，与之吻合。解码全文已归档：`/root/workspaces/test1/qa-audit-mysql-binlog000006.log`。

三条必须并读的结论：

1. **§14 的「MySQL 侧已验，不是仅 H2」有独立物证支持**，`V11__user_profile.sql` 零方言改动跑通、种子 32 行、两条 `handle IS NULL` 共存、`ERROR 1062` 两类、毫秒精度 `887000/446000` 都可信。
2. **§27:470 与 §30-3:608 却把口径倒回成「维持『仅 H2 实测』… V11 只有 H2 证据」**，并把它归给 ADR-0014。实测该归因不成立：`grep -c "仅 H2" context/decisions/0014-*.md` → **0**，`grep -c "MySQL 侧" context/decisions/0014-*.md` → **0**。ADR 内文根本没登记过这句话，无从"同源"。
3. **代码里还钉着一句已过期的自我陈述**：`ProfileSchemaMigrationTest.java:50` 类注写「**MySQL 侧：本轮仅 H2 实测。**本仓无可用的活 MySQL 实例」，`:389` 运行时打印 `"…本轮 MySQL 侧未实跑（仅 H2 实测，见类注）"`。这句与 §14、与 binlog 都冲突。

**审计口径**：能声称的是「V11 曾在真 MySQL 8.4.13 上做过**一次性手工实测**并留下叙述 + binlog 复证」；**不能**声称「MySQL 侧有回归保护」——工作树里没有任何自动化 MySQL 断言，那条探针 `theProbeRunsOnH2InMysqlModeAndSaysSo` 恰恰正向断 `product == "H2"`。复验需重新取得起库授权。

### (b) §1.5：本变更**没有**动豁免面断言——但同一份未提交 diff 里有人动了

**本变更归属面（干净）**：`git diff` 只有三处，全是追加——`ALLOWED_BY_PACKAGE` 由 `Map.of` 改 `Map.ofEntries` 并 `+ Map.entry("com.example.app.userprofile", Set.of(ProfileViews.ProfileView, ProfilePublicView, InterestTagView, ProfileError, ProfileNotFound, ProfileFieldErrors))`；`FORBIDDEN` `+ UserProfile.class, NicknameChange.class, InterestTagOption.class`；注释 `+// add-user-profile §1.5 登记`。Advice 级那条闭合计断言 `:558-559`（`theExemptionSurfaceIsExactlyTheRegisteredAdvice`，`containsExactly("com.example.app.auth.AuthApiAdvice")`）**不出现在任何 hunk 里**，即零改动。该文件自身还留了一句本变更加的正向声明：`+ * …NESTED_MAP_EXEMPTIONS 与那条「豁免面恰为 N 件」的断言。`（声明未触碰）。

**但同文件工作树 diff 里确有对 §1.5 MUST NOT 的违反**，须 lead 处置：

```
-                .as("组件层豁免面恰为一件组件；新增必须先登记移交出处与理由")
-                .containsExactly(new Component(TaskFieldErrors.class, "errors"));
+                .as("组件层豁免面恰为这两件组件；新增必须先登记移交出处与理由")
+                .containsExactlyInAnyOrder(new Component(TaskFieldErrors.class, "errors"),
+                        new Component(PostFieldErrors.class, "errors"));
```

归属证据：新豁免件的移交 id 写的是 **`post-module-crud`**，`PostFieldErrors` 落在 `backend/src/main/java/com/example/app/post/PostFieldErrors.java:15`（`post/` 整目录在 `git status` 里是未跟踪 WIP），`post-module-crud` 既不在 `openspec/changes/` 活跃列表也不在 `archive/`，其字面出处只在 `openspec/changes/archive/2026-12-17-add-posts-management/{tasks,proposal}.md`。

**因此：§1.5 的 MUST NOT 就 add-user-profile 而言成立，但"成立"目前只能靠代码注释里的移交 id 佐证——`git diff` 无法按变更切分这个文件（两个变更共享同一份未提交 diff）。** 这是一条真实的取证性风险，不是本变更的违例。

### (c) §1.7 的 `backend_unavailable`：用例**在册且方向正确**，但红从未被观测

假达标点本身**没有被漏掉**：`frontend/src/__tests__/profile-load-notice.test.tsx:120-125` 有正向 S1（502 体经真分岔后落 `backend_unavailable` 档、门禁零出现）与反向 S2，另 `me-page.test.tsx:206` 复核一次，`npm test -- profile` 今日 `67 passed`。

缺口在另一半：**这条从未有过失败输出**。`grep -l "Failed to resolve import" *.log` → `(none)`，`grep -c "backend_unavailable" *.log` → `(none)`。测试文件头注释自陈「RED 的当前形态：运行时 `Failed to resolve import …`」，但没有一次实跑把它落盘。对一条被 tasks.md 亲自标注为「本单元最容易漏的假达标点」的判据，**只有绿态证据 = 无法排除它一开始就是绿的**（判据是否真能失败，未经证伪）。

### (d) §1.8 覆盖的是 §1.1–§1.7 的**一个子集**，且子集边界被写错

§1.8 要的是「§1.1–§1.7 全部失败输出与失败原因」。实际交付的 `profile-red-evidence-1.8.log` 只覆盖**后端 testCompile 编译面**：

- **覆盖到**：§1.2（`ProfileHttpTest`，但表头漏列）、§1.4（`ProfileServiceTest` + `CurrentUserReaderTest`）、§1.5（`ResponseSurfaceArchitectureTest` 的 4 个测试源）。
- **没覆盖**：§1.1（结构性不可能——该类零 `com.example.*` import，压根不在编译失败面里；而 testCompile 一断，surefire「一条用例都不产出」，见 §22）、§1.3（`ProfileHttpTest` 内但在表头之外）、§1.6（vitest 面，属前端，从未进该日志）、§1.7（同上）。
- **两处自相矛盾**：表头 `:19` 说「三个测试源」而正文出现 4 个；归因段说「§1.1–§1.7 的新增类型尚不存在」，这句对 §1.1 不成立。

**结构性根因值得单独登记**：§1 这批后端测试是一个整体，只要 `ProfileServiceTest`/`ProfileHttpTest`/`CurrentUserReaderTest` 任一引用缺失类型，整个 module 的 test 源就编译不过，surefire 零产出 → **§1.1 那类"运行时才红"的判据在 §1 阶段物理上无法产出可归档的红**。台账没有登记这条结构性后果（§16 只登记了 §4.1/§4.2 的规则 3 偏离）。替代证据是 §22 末段：`V11__user_profile.sql` 因 `ProfileSchemaMigrationTest#oneUserHasExactlyOneProfileRow` 要求 `DuplicateKeyException` 而补上表级 `PRIMARY KEY (user_id)`——红以"驱动了迁移回改"的形式留下了后果，但没留下现场。

## 命令面闸门

| 命令 | 结果 | 说明 |
| --- | --- | --- |
| `npx --no-install openspec validate add-user-profile --strict` | **PASS** exit 0 | `Change 'add-user-profile' is valid` |
| `npx openspec validate --all --strict` | 29 passed / 3 failed (32) | 三条失败均为在册既有：`spec/task`、`spec/toolchain` 长文本告警 + `change/add-spots-list-page` 无 delta；与 checkpoint §17/§21 逐字一致 |
| `bash scripts/healthcheck.sh` | exit 0，`1 WARN, 0 FAIL` | 唯一 WARN 即 `变更 add-spots-list-page 无 delta spec`，非本变更；`add-user-profile` 报 `OK 四件套齐备` |
| `mvn -B -f backend/pom.xml test` | **PASS** exit 0，`Tests run: 1211, Failures: 0, Errors: 0, Skipped: 3`，`BUILD SUCCESS` | 本审计实跑（`qa-audit-mvn-full.log`），与 §27 归档四数逐字相同；3 条 Skipped 是 `RedisRankingCacheTest`（`redis.it` 缺失），非本变更引入 |
| `make contract-check` | **PASS** exit 0，`Tests run: 52, Failures: 0, Errors: 0, Skipped: 0`，`BUILD SUCCESS` | 本审计实跑（`qa-audit-contract-check.log`）；含 `ProfileOpenApiContractTest` 7 绿 |
| `npm test -- profile` | **PASS** exit 0，`Test Files 7 passed (7) / Tests 67 passed (67)` | `qa-audit-fe-profile.log` |
| `npx vitest run src/__tests__/notice-normalize.test.ts` | **PASS**，`Tests 44 passed (44)` | 印证 tasks §1.6 的「现 44/44 全绿」今日仍成立 |
| `make healthcheck` | **0 FAIL / 1 WARN** | §6.4 要「0 WARN 0 FAIL」，该 WARN 由 `add-spots-list-page` 持有，本工位不可达成（§17 已登记） |

## 缺陷清单

| 编号 | 严重度 | 复现步骤 | 期望 | 实际 | 责任角色 |
| --- | --- | --- | --- | --- | --- |
| D-1 | 中 | `cd /root/workspaces/test1 && grep -l "Failed to resolve import" *.log; grep -c "backend_unavailable" *.log` | §1.7 每条判据有一次可归档的红态输出 | 全仓零命中，仅有绿态（`✓ profile-load-notice.test.tsx (6 tests)`）→ 「最容易漏的假达标点」的**可失败性未被证伪** | fe（补 RED 复演留档，可用 `git stash` 反证） |
| D-2 | 低-中 | `grep -l "6 failed" *.log` | §1.6 的 `6 failed\|36 passed → 5\|37 → 2\|40 → 0\|42` 至少一份原始 vitest 输出落盘 | 轨迹只在 checkpoint §13 叙述，无原始日志 | fe |
| D-3 | 低（结构性） | `grep -n "^import" ProfileSchemaMigrationTest.java \| grep com.example` → 零命中 | §1.1 在 V11 缺席时的一次红态 | 该形态红物理上无法产出（模块 testCompile 被同批测试打断，surefire 零产出）；此结构性后果**台账未登记** | be 登记 / pm 裁决规则 3 在"整批 RED 同 commit"下的适用边界 |
| D-4 | 中 | `sed -n '19,23p' profile-red-evidence-1.8.log` 对照 `uniq -c` 结果 | §1.8 留档声明覆盖面 = 实际覆盖面 | 表头「三个测试源」漏 `ProfileHttpTest`；归因句「§1.1–§1.7 的新增类型尚不存在」对 §1.1 不成立；表头还称"三个"而正文出现 4 个 | be |
| D-5 | 中-高（可核验性） | `grep -c "仅 H2" context/decisions/0014-*.md` → 0 | MySQL 侧口径全链一致且有出处 | §14「已验，不是仅 H2」 vs §27:470 / §30-3:608「维持仅 H2 实测…V11 只有 H2 证据」直接冲突，且后者归因给 ADR-0014 而 ADR 内文 0 命中 | be（台账归口）+ pm（口径裁决） |
| D-6 | 中 | `sed -n '50,51p;389p' ProfileSchemaMigrationTest.java` | 代码内引擎陈述与台账一致 | 类注 `:50` 与运行打印 `:389` 仍硬编码「本轮 MySQL 侧未实跑／本仓无可用的活 MySQL 实例」，与 §14 + binlog 冲突 | be（改陈述，不改 `isEqualTo("H2")` 判据） |
| D-7 | 中（跨变更） | `git diff -U2 -- …/ResponseSurfaceArchitectureTest.java` 见 `:602-603` | 「豁免面恰为 N 件」断言与 `NESTED_MAP_EXEMPTIONS` 未被本变更触碰 | 本变更确实未触碰（移交 id 是 `post-module-crud`、出处在 `archive/2026-12-17-add-posts-management`），但**两变更共享同一份未提交 diff，git 无法按变更切分**，该"成立"目前只靠注释自陈 | lead（分线提交）；posts 工作流（豁免放宽的正当性自证） |

## Action Items（按优先级）

1. **D-1**：`profile-load-notice.test.tsx` / `me-page.test.tsx` 各做一次 RED 复演并留档（`git stash` 掉 `components/profile/profile-failure.ts` 的 502 分岔，跑 `npm test -- profile` 看 `backend_unavailable` 那条**确实变红**，再 stash pop），日志按 `profile-red-1.7-replay.log` 落 `/root/workspaces/test1/`。
2. **D-5 / D-6**：台账 MySQL 口径三处归一（§14 / §27:470 / §30-3:608），删除对 ADR-0014 的失实归因；代码类注与 `:389` 打印串改成与 §14 一致的事实。**不动** `isEqualTo("H2")` 与 `INFORMATION_SCHEMA.SETTINGS` 判据。
3. **D-4**：`profile-red-evidence-1.8.log` 表头补 `ProfileHttpTest`、修正 §1.1 归因句；或直接在 checkpoint §22 追加勘误（§22 正文已经写的是「四个测试源」，只有整理稿表头落后）。
4. **D-3**：checkpoint 追加一节，登记"§1 整批后端测试同 commit 导致运行时型红（§1.1）无法在 §1 阶段产出"这一结构性后果，并把 §22 末段的「V11 补 `PRIMARY KEY (user_id)`」指认为 §1.1 的后果型替代证据。
5. **D-7**：`ResponseSurfaceArchitectureTest.java` 的分线提交方案由 lead 定；提交前 `add-user-profile` 不得声称「守卫文件已可审计归属」。
6. **D-2**：§1.6 补一份原始 vitest 红态留档（成本高、价值中等——逐条红因与两条偏离已写清，可接受仅登记）。

## 遗留与风险

- **MySQL V11 复验不可做**：3307 已被用户在会话内关停且明确 MUST NOT 重启，复验须重新取得起库授权。本审计只做只读 binlog 取证，未起库、未改 `src/`。
- **§6.4 是本变更唯一未勾项，且它的拦截理由不归本变更**：`make healthcheck` 的 1 WARN 由 `add-spots-list-page` 的「无 delta spec」持有，本工位不可达成（§17 在册）。**归档闸门的卡点在 §6.4，不在 §1。**
- **未做视觉/体验判定**：`ux` 范围，本审计不覆盖 §5 的三张页面质感。
- **§1.7 若不做 D-1 复演，其结论上限是「用例在册且绿」而不是「判据可失败」**。这是本报告里唯一一条会影响"§1 是否可称已完整"的实质缺口。
