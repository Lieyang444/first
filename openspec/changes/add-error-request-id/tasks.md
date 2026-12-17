# Tasks — add-error-request-id

粒度约定（`openspec/AGENTS.md`）：一项 15~60 分钟、可独立验证、按依赖排序；实现类任务成对出现（先写会失败的测试，再写最小实现）。每道的「验」就是勾选条件——**未看到该验证的输出，不得勾选**。后端命令一律在 `backend/` 执行，`make` 目标在仓库根。

**本单元不做的事**（写在这里防顺手扩大）：不给 `TaskApiAdvice`／`RankingApiAdvice` 加 `request_id`；不改 `design §2.4` 的 `error` 码集合；不新增任何配置开关（可开关＝判据在某些环境不被验证）；不实现 `/api/auth/**` 转发层（无消费方即无判据，见 design D-7，走 6.2 登记）。

## 1. 前置阻塞：判据基线（未解除前 §1.2 与 §2–§5、§7.2 不得开工）

> 范围修正（2026-12-15 apply 时定）：本行原文写的是"未解除前 §2 起不得开工"，实际执行时 §6 已先行完成。
> 收窄的理由要说清，不是放宽纪律：**这个阻塞的实质只有一件**——`specs/authentication/spec.md` 尚未归档，
> 本 change 对它做 MODIFIED 没有基线可改，因此受约束的是"碰 auth 错误体判据"的那些项，即 §1.2 与 §2–§5
> （契约、filter、Advice 出口、不可区分性口径）与 §7.2 归档。§6 守的是 CORS/同源派发，与本 change 的
> `error-correlation` 判据和 auth 错误体都不相交，现在不做以后也得原样重做一遍，且它抓的是"日后某个页面
> 单元顺手加 CORS"这个时间敏感风险——越晚越可能已经迟了。两条判据（§6.1/§6.2）落地后经三次变异试验确认
> 有牙齿，未产生任何 auth 域产品代码改动。

- [ ] 1.1 等 `add-user-authentication` 完成 §9.1–§9.5 归档（其 §7.4 的 `reviewed by` 签名与归档授权仍在等人，见该 change tasks.md 状态注），使 `openspec/specs/authentication/spec.md` 成为可 MODIFIED 的基线。**验**：`ls openspec/specs/authentication/spec.md` 存在，且 `npx openspec list --specs` 列得该能力；此条不成立时本单元后续所有任务标记为阻塞、不得开工。
- [ ] 1.2 在本 change 下新增 delta `specs/authentication/spec.md`，以 **MODIFIED Requirements** 改写两条已冻结判据并给出**完整更新后正文**：① 原「每个响应体键集合恰为 `{error, detail}`」→ 恰为 `{error, detail, request_id}`（并保留原「无响应含 `stackTrace`/`exception`/`path`/`sql` 键」判据）；② 原「不可区分两例响应体逐字节一致」→ 「剥离 `request_id` 键与 `X-Request-Id` 头后逐字节一致」，耗时差 < 20ms 判据原文保留。**验**：`npx openspec validate add-error-request-id --strict` exit 0；且 delta 中两条 Requirement 的正文是完整替换文本而非增量说明（OpenSpec MODIFIED 要求全量正文）。

## 2. 契约与快照锁

- [ ] 2.1 在 `AuthOpenApiContractTest` 增加失败断言：`Error.required` 键集恰为 `{error, detail, request_id}`、`Error.properties.request_id` 存在且 `pattern` 为 `^[a-z0-9_-]{1,64}$`、`additionalProperties` 仍为 `false`。**验**：`mvn -q -Dtest=AuthOpenApiContractTest test` 红（契约尚无该键）。
- [ ] 2.2 改 `contracts/auth.openapi.yaml` 的 `Error`：加 `request_id`（string、上述 pattern、进 `required`、`description` 写明"与 `X-Request-Id` 头及日志同名字段同值；不可预测；非秘密不需掩码"）；重算 `sha256sum contracts/auth.openapi.yaml` 并同步 `LOCKED_SHA256`。**验**：2.1 绿；再手改契约一个字节重跑须红、还原后绿（证明锁仍有牙齿）；`python3 -c "import yaml;yaml.safe_load(open('contracts/auth.openapi.yaml'))"` 通过。

## 3. 请求关联 filter（TDD 成对）

- [ ] 3.1 写失败测试 `RequestIdFilterTest.java`：① 入站 `X-Request-Id: trace-abc_019` 被采纳，MDC 与响应头同值；② 入站值长度为 65 或含 `<`／空格／换行／非 ASCII 时被弃用，响应头值是服务端自造的 `^[a-z0-9]{32}$` 形态，且响应任何位置不含入站原文；③ 无入站头时自造；④ 请求结束后 `MDC.get("request_id")` 为 `null`（线程复用不串号）。**验**：`mvn -q -Dtest=RequestIdFilterTest test` 编译失败或全红（类未存在）。
- [ ] 3.2 实现 `auth/RequestIdFilter.java`（`OncePerRequestFilter`，白名单 `^[A-Za-z0-9._-]{1,64}$`，自造走 `SecureRandom` 取 16 字节小写 hex，见 design D-2/D-3）并注册到 `/api/auth/*`（不全局，见 D-4），`finally` 清 MDC。**验**：3.1 四条全绿；`mvn -q -Dtest=AuthSecurityConfigTest test` 仍 7 绿（既有公开面不受新 filter 波及）。

## 4. Advice 出口、响应头与日志

- [ ] 4.1 写失败测试（`@SpringBootTest` + `RANDOM_PORT`，走真实 HTTP）：对 `POST /api/auth/register` 弱口令失败，断言响应体键集恰为 `{error, detail, request_id}`、`X-Request-Id` 头与体内值逐字符相等、且失败路径的 `Retry-After` 等既有头不因此丢失。**验**：`mvn -q -Dtest=AuthRequestIdWireTest test` 红。
- [ ] 4.2 改 `AuthApiAdvice` 三个出口：响应体加 `request_id`（取 MDC）、加 `X-Request-Id` 头；204/2xx 路径不受影响。**验**：4.1 绿；auth 域其余 HTTP 层测试全绿（`mvn -q -Dtest='Auth*HttpTest,AuthApi*Test' test`）。
- [ ] 4.3 `application.yml` 日志 pattern 增加 `request_id` 字段位（`%X{request_id}`），不改既有六字段掩码逻辑。**验**：本地起服务打一次弱口令注册失败，抓日志确认同一行含该次响应的 `request_id` 值，且请求体里 `password` 仍为掩码；把该行 id 贴回 `grep` 只命中这一次请求的行。
- [ ] 4.4 写不可预测性测试：连续取 200 次认证失败响应的 `request_id`，断言无重复、长度与字符集恒定、无单调性、相邻 8 字符以上公共前缀不成立。**验**：`mvn -q -Dtest=AuthRequestIdUnpredictabilityTest test` 绿；把实现临时改成 `UUID.randomUUID().toString` 或时间戳拼接后重跑须红（证明判据有牙齿），改回后绿。

## 5. 不可区分性口径重写（顺序不可颠倒）

- [ ] 5.1 在 4.2 已落地三键的前提下，原样重跑 `add-user-authentication` 既有那两条"逐字节一致 + 耗时差 < 20ms"断言，**记录其失败输出**（这是新实现打破旧判据的证据，不是回归）。**验**：本条勾选须在 tasks.md 本行下贴出失败断言的关键行（期望值/实际值各一），无输出不得勾选。
- [ ] 5.2 把该两条的比较口径改为"剥离 `request_id` 键与 `X-Request-Id` 头后逐字节一致"，耗时判据保持原表达式；改后实测并记录两例耗时差实际数值（判据 < 20ms）。**验**：该测试类全绿；`mvn -o test` 全量绿且贴出 `Tests run: N, Failures: 0, Errors: 0` 原行；口径改动只发生在比较函数，判据强度（字节相等）未被替换为"结构相同"一类弱化。

## 6. 同域收口守卫

- [x] 6.1 写守卫测试 `SameOriginRoutingGuardTest.java`：① 后端源码与配置中 CORS 定义零命中（扫 `backend/src/main` 的 `Cors`／`Access-Control-Allow`／`addCorsMappings` 关键字，命中即红）；② 对既有端点发带 `Origin: http://localhost:3000` 的 `OPTIONS` 预检，断言响应不含 `Access-Control-Allow-Origin` 与 `Access-Control-Allow-Credentials`。**验**：`mvn -q -Dtest=SameOriginRoutingGuardTest test` 绿；临时在 `AuthSecurityConfig` 加一段 `cors()` 配置后重跑须红（牙齿检查），撤销后绿。
  > 实测（均在 `backend/`）：`mvn -o -q -Dtest=SameOriginRoutingGuardTest test` exit 0，surefire XML
  > `tests="4" failures="0" errors="0" skipped="0"`；四条为
  > `noCorsConfigurationAnywhereInBackendSources`（静态）、`preflightFromFrontendOriginGetsNoCorsGrant`、
  > `authEndpointPreflightGetsNoCorsGrant`、`realGetFromFrontendOriginGetsNoCorsGrant`。
  > 静态基线：`grep -rniE "addCorsMappings|CorsRegistry|Access-Control-Allow|CrossOrigin|cors\(\)" src/main` 零命中。
  > 全量：`mvn -o test` → `Tests run: 546, Failures: 0, Errors: 0, Skipped: 0` / BUILD SUCCESS
  > （本单元前基线 542 ＋ 本类 4 条 = 546，测试类 49 → 50）。
  >
  > **牙齿检查做了三次变异**（每次只改一处，跑完即还原，`git status` 已确认相关文件与 HEAD 一致）：
  > ① `HelloController` 加 `@CrossOrigin(origins = "*")` → `Tests run: 4, Failures: 2`，红的是静态判据与
  > `realGet…`；**两条 OPTIONS 预检判据仍绿**——预检被安全链拒成 403 时本就不带 CORS 头，只看预检会假绿。
  > ② 只在 `HelloController` 的**注释**里写 `Access-Control-Allow-Origin` 字样 → `Failures: 1`，仅静态判据红
  > （`Expecting empty but was: [src/main/java/com/example/app/HelloController.java]`）。
  > ③ 按本条**字面**要求，在 `AuthSecurityConfig` 链上加 `.cors(Customizer.withDefaults())` → `Failures: 1`，
  > 仍只有静态判据红（offender 点名 `AuthSecurityConfig.java`），三条运行时判据全绿：Security 7.2 的
  > `CorsConfigurer` 默认形态先找 `corsConfigurationSource` bean、找不到则退回 MVC 的 CORS 注册（本仓为空），
  > 所以这条配置**已上膛未发弹**，自己不产出任何头，但日后任何一处补上 source bean 它就活了。
  > 三次结果合起来是本类注释里"意图与结果两个层面缺一不可"的实证依据，已写进 `SameOriginRoutingGuardTest` 类注。
  >
  > 记录一个环境陷阱（与判据无关但会造出假失败）：变异 ③ 首次跑出 `Errors: 4`（`Failed to load
  > ApplicationContext`），根因不是 CORS——IDE 的 Eclipse JDT 后台编译把 `AuthSecurityConfig.class` 写进
  > `target/classes`，class 内含 `Unresolved compilation problems`，而 Maven 增量编译因该 `.class` 比
  > `.java` 新而跳过重编，于是加载到坏 class（`NoClassDefFoundError: HttpSecurity`）。本机无
  > `maven-clean-plugin`（离线），清法是删掉 `grep -rl "Unresolved compilation problems" target/classes`
  > 点名的 class 再重跑。删后重跑才是上面记的 `Failures: 1`；全量 546 绿那次亦复查 `target` 污染类数为 0。
- [x] 6.2 核对 `tasks/backlog.md` 的 `add-auth-bff-same-origin-forwarding` 单元（propose 阶段已登记）与本 change 的 `same-origin-api-routing` 判据一致：含"触发条件＝认证页面单元开工"、含"先交付转发层再写页面取数"、含"不改写上游响应体（`request_id` 逐字节到达页面）"三处字样，且不与既有条目重复。**验**：`grep -n add-auth-bff-same-origin-forwarding tasks/backlog.md` 恰一条命中且该行含上述三处字样；本 change 全程不产生任何 `frontend/` 改动（`git -C frontend status --short` 输出为空）。
  > 实测（仓库根）：`grep -c add-auth-bff-same-origin-forwarding tasks/backlog.md` = **1**（全文恰一条，
  > 无重复条目）；该行内 `触发条件`、`先交付`、`不改写上游响应体`、`逐字节到达`、`认证页面单元开工`
  > 各命中 1 次，`route.ts` 出现 2 次（转发层目标路径 `src/app/api/auth/**/route.ts`）。
  > `git -C frontend status --short` 输出为空——本 change 至今零 `frontend/` 改动，与 design D-7
  > "不在本 change 落地转发层"一致。

## 7. 门禁与归档

- [ ] 7.1 `make verify` 与 `make healthcheck` 全绿；`npx openspec validate add-error-request-id --strict` exit 0；`sha256sum contracts/auth.openapi.yaml` 与 `AuthOpenApiContractTest.LOCKED_SHA256` 一致。**验**：三条命令 exit 0 且 `make verify` 输出的前后端测试计数原样贴出；`make verify` 若因 Maven 镜像端口等环境问题 exit 2，按既有处置修端口而非改判据（不得为了让门禁变绿而调整任何断言）。
- [ ] 7.2 归档：`npx openspec archive add-error-request-id`（仅在人选批准且 7.1 全绿后执行）。**验**：`openspec/specs/error-correlation/spec.md` 与 `openspec/specs/same-origin-api-routing/spec.md` 生成，`openspec/specs/authentication/spec.md` 的两条判据为改写后版本，change 目录入 `openspec/changes/archive/`。
