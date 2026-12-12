# Tasks — set-up-toolchain

实施纪律：TDD（先失败测试后实现）；网络受阻时按 design.md 第 5 条降级并如实标注。

## 1. 后端骨架（TDD）

- [x] 1.1 `backend/pom.xml`：parent `spring-boot-starter-parent:4.2.0`，依赖 `spring-boot-starter-webmvc` + `spring-boot-starter-test`，`maven.compiler.release=21`
- [x] 1.2 RED：写 `HelloControllerTest`（直接 new 控制器断言 message 非空）并运行 `mvn -f backend/pom.xml test` 观察编译失败（cannot find symbol HelloController）
- [x] 1.3 GREEN：`Application.java` + `HelloController.java`（GET /api/hello）+ `application.yml`（port 8080），跑测试至绿
- [x] 1.4 补 `@SpringBootTest` 上下文冒烟测试，跑绿（Boot 4 + webmvc starter 装配正常，启动 1.6s）
- [x] 1.5 实测 `spring-boot-starter-webmvc-test:4.2.0` 坐标存在；但 Boot 4 切片注解包名不确定，改以 `@SpringBootTest(RANDOM_PORT)` + JDK HttpClient 写真实 HTTP 测试（`HelloApiHttpTest`，验证 200/Content-Type/JSON），覆盖优于切片且升级最稳

## 2. 前端骨架

- [x] 2.1 `frontend/package.json`（vue ^3.5.47、vite ^8.4.2、@vitejs/plugin-vue ^6.1.1、vitest ^5.1.2）+ `vite.config.js`（/api → localhost:8080 代理）+ `index.html`（版本均经 `npm view` 实测存在）
- [x] 2.2 RED：`src/__tests__/api.test.js`——mock fetch 断言 `fetchHello()` 返回 message、拒绝时抛错；`npm test` 观察失败（Cannot find module '../api.js'）
- [x] 2.3 GREEN：`src/api.js`（fetchHello）+ `App.vue`（渲染 message / 后端不可用错误态）+ `main.js`，跑测试至绿（3 passed）
- [x] 2.4 `npm run build` 产出 dist/ 成功（vite build 生成 index.html + assets）

## 3. 命令面接线

- [x] 3.1 `Makefile`：setup/build/lint/typecheck/test 委派双端；新增 `dev-backend`、`dev-frontend` target
- [x] 3.2 `harness/commands.md` 登记新 target；移除 TODO 语义
- [x] 3.3 `harness/environment.md` 填实：JDK 21+、Maven ≥3.9、Node ≥20.19、已装版本表
- [x] 3.4 4 处文档：`openspec/project.md` 技术栈段、`src/README.md` 与 `tests/README.md` 标注被 backend/frontend 取代、`tasks/backlog.md` 移除本项

## 4. 端到端验证（对照两个 capability 的 6 个 Scenario 逐条留证据）

- [x] 4.1 后端：`make test` 绿——最终验证 `make verify` 输出 `Tests run: 3, Failures: 0, Errors: 0` + BUILD SUCCESS
- [x] 4.2 前端：install/test/build 三连绿——`vitest run` 输出 `Test Files 1 passed / Tests 3 passed (3)`
- [x] 4.3 `make dev-backend` + `curl :8080/api/hello` → 200 application/json `{"message":"Hello from Spring Boot 4.2 backend"}`（Scenario: 请求成功）
- [x] 4.4 双端同起时 `curl :5173/api/hello` 经代理 → 200 同 body（Scenario: 代理贯通）；仅前端起时 `:5173/api/hello` → 502（Scenario: 降级，页面展示错误态文案）
- [x] 4.5 verification-before-completion 逐 Scenario 对账（6/6 Scenario 有证据）→ 用户评审批准归档 → 归档完成（delta 合并入 specs/，目录移入 archive/2026-12-12-set-up-toolchain）
