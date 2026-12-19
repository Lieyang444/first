# Makefile — Harness 统一命令面
# AI 助手只应运行本文件注册的 target（见 harness/commands.md）。
# change: set-up-toolchain 已接线——后端 backend/（Maven/Spring Boot），前端 frontend/（Next.js 16 App Router + 薄 BFF）。
# 新增 target 前先问："会被流程用到吗？"并在 harness/commands.md 登记。

.DEFAULT_GOAL := help
SHELL := /bin/bash

.PHONY: help setup doctor healthcheck lint format typecheck test test-unit test-integration build dev-backend dev-frontend dev-up dev-down e2e verify contract-check contract-doc changes

help: ## 列出所有可用命令
	@grep -E '^[a-zA-Z_-]+:.*?## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  %-18s %s\n", $$1, $$2}'

setup: ## 安装双端依赖（幂等：后端解析 Maven 依赖，前端 npm install）
	@mvn -B -q -f backend/pom.xml -DskipTests compile
	@cd frontend && npm install --no-audit --no-fund

doctor: ## 环境体检：依赖版本、必需工具、目录结构完整性
	@echo "[doctor] git:    $$(git --version 2>/dev/null || echo 'MISSING')"
	@echo "[doctor] java:   $$(java -version 2>&1 | head -1 || echo 'MISSING (need JDK 21+)')"
	@echo "[doctor] maven:  $$(mvn -v 2>/dev/null | head -1 || echo 'MISSING (need >=3.9)')"
	@echo "[doctor] node:   $$(node --version 2>/dev/null || echo 'MISSING (need >=20.19)')"
	@bash scripts/doctor.sh

healthcheck: ## 一键健康探针：结构 + 命令面 + 在途变更四件套（setup 后、开工前的固定闸门）
	@bash scripts/healthcheck.sh

lint: ## 静态检查（当前无 linter：见 backlog，接入前恒为直通）
	@echo "[lint] no linter configured yet (planned as a follow-up change)"

format: ## 自动格式化（当前无 formatter：见 backlog）
	@echo "[format] no formatter configured yet (planned as a follow-up change)"

typecheck: ## 类型检查：javac 编译后端（Vitest 在 test 阶段覆盖前端类型面）
	@mvn -B -q -f backend/pom.xml compile

test-unit: ## 快速反馈回路：后端 mvn test + 前端 vitest（合计目标 < 60s）
	@mvn -B -f backend/pom.xml test
	@cd frontend && npm test

test-integration: ## 集成测试（后端 HTTP 端到端已含在 mvn test 内；跨端联调见 dev-* 目标）
	@echo "[test-integration] HelloApiHttpTest already ran in test-unit; no separate suite yet"

test: test-unit ## 默认测试 = 双端全量快速套件

build: ## 构建产物：后端 boot jar（skip tests）+ 前端 .next/（next build）
	@mvn -B -q -f backend/pom.xml -DskipTests package
	@cd frontend && npm run build

dev-backend: ## 启动 Spring Boot（http://localhost:8080，Ctrl-C 停止）
	@mvn -B -f backend/pom.xml spring-boot:run

dev-frontend: ## 启动 Next.js dev server（http://localhost:3000，/api 经薄 BFF 转发 8080）
	@cd frontend && npm run dev

# dev-up/dev-down：后台一键启停（幂等、可重复执行）。额外参数用 ARGS 传，例如 make dev-down ARGS=--force
dev-up: ## 一键后台启动前后端（幂等；pid/日志在 .run/；停止用 make dev-down）
	@bash scripts/dev-up.sh $(ARGS)

dev-down: ## 一键关闭 dev-up 拉起的前后端（幂等；只停本脚本记录过的进程，端口未释放会明确报错）
	@bash scripts/dev-down.sh $(ARGS)

e2e: ## 跑前端 E2E（Playwright；基址/模式取自 .run/state.env，需先 make dev-up；服务不由本 target 起停）
	@bash scripts/e2e.sh $(ARGS)

# verify 刻意不含 e2e：E2E 要有一个正在监听的前端，而 verify 的设计前提是可在全新工作树裸跑
# （无服务、无浏览器）。要连 E2E 一起验：make build && make dev-up ARGS=--build && make e2e。
verify: lint typecheck test ## 完整验证：收尾/归档前必须通过（见 harness/feedback-loops.md）

# contract-check/contract-doc：契约面的快速回路与唯一写盘路径（change: add-openapi-integration，tasks 7.1）。
# 写盘开关走环境变量：surefire fork JVM 一定继承父进程 env，比赌它是否转发 -D 用户属性可靠；
# 两处都置位是为了 -D 那条路也留着（有人直接敲 mvn 命令行时）。
contract-check: ## 只跑契约守卫子集（OpenAPI 文档集/锁清单/总览/各域契约测试/纸面三方对账），不起全量套件
	@mvn -B -f backend/pom.xml test -Dtest='OpenApi*Test,*Contract*Test,*CrossCheckTest' -Dsurefire.failIfNoSpecifiedTests=false

contract-doc: ## 重新生成 contracts/index.md —— 唯一写盘路径；改了任一契约后必须跑，否则 OpenApiIndexTest 判红
	@CONTRACT_WRITE=true mvn -B -f backend/pom.xml test -Dtest=OpenApiIndexTest -Dcontract.write=true -Dsurefire.failIfNoSpecifiedTests=false
	@echo "[contract-doc] 当前 contracts/ 状态（index.md 应有改动或新增加才说明这次真的重生成过）："
	@git status --short -- contracts/ || true

changes: ## 列出在途 openspec 变更
	@ls -1 openspec/changes/ 2>/dev/null | grep -Ev '^(archive|README\.md)$$' || echo "(no active changes)"
