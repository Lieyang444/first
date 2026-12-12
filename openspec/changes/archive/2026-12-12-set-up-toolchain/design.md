# design — set-up-toolchain

## 版本选型（2026-12-12 经 Maven Central / npm registry 实测）

| 项 | 取值 | 依据 |
| --- | --- | --- |
| Spring Boot | 4.2.0（parent） | Central 当前 release；4.x 自 2025-11 起为现行大版本线 |
| Web starter | `spring-boot-starter-webmvc` | Boot 4 按模块拆分后的正式坐标（Central 有 4.2.0）；旧坐标 `spring-boot-starter-web` 虽同在，选用规范新名 |
| Java 编译目标 | `maven.compiler.release=21`（LTS） | 高于 Boot 4 基线（17），本机 JDK 27 可交叉编译 |
| Maven | ≥ 3.9（本机 3.10.2） | Boot 4 要求 |
| Vue / Vite | 3.5.47 / 8.4.2（caret 范围） | npm registry 实测 latest |
| 前端测试 | Vitest ^5（5.1.2） | npm registry 实测 latest；peer 支持 Vite 8 |

## 关键决策

1. **双独立项目并列（用户选定）**：`backend/` 纯 Maven、`frontend/` 纯 npm，无父 POM、无 frontend-maven-plugin。聚合发生在 harness 层：Makefile target 按前缀委派（`-C backend mvn ...`、`-C frontend npm ...`），命令面对 AI 仍是单一入口。
2. **dev 联调用 Vite proxy 而非后端 CORS**：`vite.config.js` 将 `/api` 代理到 `http://localhost:8080`，浏览器同源，后端零 CORS 配置；生产集成留待独立 change。
3. **后端测试分层降险**：a) 控制器纯单元测试（直接 new，无 Spring 上下文）——Boot 4 下必然可编译；b) `@SpringBootTest` 上下文冒烟测试。Web 切片注解（`@WebMvcTest`）依赖的 `spring-boot-starter-webmvc-test` 坐标未验证，若实施时网络可用则实测后决定是否补用，不预设。
4. **工程坐标**：groupId `com.example`，artifactId `backend`，根包 `com.example.app`。
5. **网络受阻降级路径**：scaffold 与文档照常提交；构建/测试类 task 保持未勾选，验证记录写明"待用户在非沙箱环境执行：`cd backend && mvn test`、`cd frontend && npm install && npm test`"。

## 目录形态

```text
backend/
├── pom.xml
└── src
    ├── main/java/com/example/app/{Application.java, HelloController.java}
    ├── main/resources/application.yml          # server.port=8080
    └── test/java/com/example/app/HelloControllerTest.java (+上下文冒烟)
frontend/
├── package.json  vite.config.js  index.html
└── src/{main.js, App.vue, api.js, __tests__/api.test.js}
```

## 回滚

单提交 revert；两目录整体删除，无数据迁移。
