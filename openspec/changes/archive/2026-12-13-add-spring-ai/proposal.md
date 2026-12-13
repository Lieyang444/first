# add-spring-ai

状态：archived（2026-12-13 归档；2026-12-12 apply，经用户指令批准实施）

## Why

用户要求后端确认并落地 "Spring Boot + Spring AI + Java + Maven" 技术栈。核查结果：Java 21、Maven、Spring Boot 4.2.0 均已就位，**Spring AI 缺失**（pom 仅 webmvc + test 两个 starter）。Spring AI 2.1.0 于 2026-11-20 GA，官方兼容线恰为 Boot 4.2.x（2.0.x→4.1、1.1.x→3.5），与本仓 B1 约束（Boot ≥4.2）对齐，是引入的最佳时点。TECH_SELECTION.md 原无 AI 层条款，按第 0 节须经 openspec 变更 + ADR 补记（见 ADR-0005，同步新增 B6 约束）。

## What Changes

- `backend/pom.xml`：引入 `spring-ai-bom:2.1.0`（dependencyManagement）+ `spring-ai-starter-model-openai`（默认 provider，OpenAI 兼容端点覆盖面最广；切 Ollama 只换 starter 坐标）。
- `application.yml`：`spring.ai.model.chat: none` 为缺省——未注入 API key 时上下文照常启动，构建与测试**永不触网**；生产经 `SPRING_AI_MODEL_CHAT=openai` + `SPRING_AI_OPENAI_API_KEY` 环境变量启用。
- 新增 `com.example.app.ai` 包：`AssistantService`（ChatClient 装配探测）+ `AssistantController` 提供 `GET /api/assistant/ping`——启用时回模型应答，未启用时 503 `{error:"助手未启用"}`（可区分降级，对齐 demo-api 的降级哲学）。

## Impact

- 仅 `backend/` 子模块：pom + application.yml + 新增 2 个主类 + 1 个测试类；`openspec/specs/` 新增 capability `ai-assistant`。
- 新增依赖：spring-ai-bom + openai starter（护栏 7 的备选比较见 design.md D-2 / ADR-0005）。
- 前端、Makefile、命令面零改动；既有 task/demo-api 规格与测试不动。
- 文档同步：TECH_SELECTION.md 新增 B6、AGENTS.md 子模块表、project.md、commands.md 技术栈行。

## Out of Scope

- 具体 AI 业务功能（对话记忆、工具调用、RAG、MCP）——本变更只交付"标准接线 + 探活端点"。
- B2 的 Java 25 基线（现为 release=21，欠账另行处理）；B3 Postgres、B4 Security 不借道引入。
- provider 多路（ollama/anthropic 并存）与模型评测。
