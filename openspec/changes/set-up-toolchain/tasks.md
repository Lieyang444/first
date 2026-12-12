# Tasks — set-up-toolchain

实施纪律：TDD（先失败测试后实现）；网络受阻时按 design.md 第 5 条降级并如实标注。

## 1. 后端骨架（TDD）

- [ ] 1.1 `backend/pom.xml`：parent `spring-boot-starter-parent:4.2.0`，依赖 `spring-boot-starter-webmvc` + `spring-boot-starter-test`，`maven.compiler.release=21`
- [ ] 1.2 RED：写 `HelloControllerTest`（直接 new 控制器断言 message 非空）并运行 `mvn -f backend/pom.xml test` 观察编译失败
- [ ] 1.3 GREEN：`Application.java` + `HelloController.java`（GET /api/hello）+ `application.yml`（port 8080），跑测试至绿
- [ ] 1.4 补 `@SpringBootTest` 上下文冒烟测试，跑绿（若 Boot 4 配置有差异按报错修正，不改断言）
- [ ] 1.5 网络可用时实测 `spring-boot-starter-webmvc-test`：可行则将控制器测试升级为 MockMvc 切片；不可行记录原因

## 2. 前端骨架

- [ ] 2.1 `frontend/package.json`（vue ^3.5、vite ^8、@vitejs/plugin-vue、vitest ^4）+ `vite.config.js`（/api → localhost:8080 代理）+ `index.html`
- [ ] 2.2 RED：`src/__tests__/api.test.js`——mock fetch 断言 `fetchHello()` 返回 message、拒绝时抛错；`npm test` 观察失败
- [ ] 2.3 GREEN：`src/api.js`（fetchHello）+ `App.vue`（渲染 message / 后端不可用错误态）+ `main.js`，跑测试至绿
- [ ] 2.4 `npm run build` 产出 dist/ 成功

## 3. 命令面接线

- [ ] 3.1 `Makefile`：setup/build/lint/typecheck/test 委派双端；新增 `dev-backend`、`dev-frontend` target
- [ ] 3.2 `harness/commands.md` 登记新 target；移除 TODO 语义
- [ ] 3.3 `harness/environment.md` 填实：JDK 21+、Maven ≥3.9、Node ≥20.19、已装版本表
- [ ] 4 处文档：`openspec/project.md` 技术栈段、`src/README.md` 与 `tests/README.md` 标注被 backend/frontend 取代、`tasks/backlog.md` 移除本项

## 4. 端到端验证（对照两个 capability 的 6 个 Scenario 逐条留证据）

- [ ] 4.1 后端：`make test` 绿（贴输出）
- [ ] 4.2 前端：install/test/build 三连绿（贴输出）
- [ ] 4.3 `make dev-backend` + `curl :8080/api/hello` → 200 JSON（Scenario: 请求成功）
- [ ] 4.4 前端 dev 起 + `curl :5173/api/hello` 经代理 → 200（Scenario: 联调/代理贯通）；仅前端时 `/api` 返回 5xx 代理错误（Scenario: 降级）
- [ ] 4.5 verification-before-completion 逐 Scenario 对账 → 交用户评审 → 归档
