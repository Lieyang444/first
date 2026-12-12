# Makefile — Harness 统一命令面
# AI 助手只应运行本文件注册的 target（见 harness/commands.md）。
# 技术栈确定后（change: set-up-toolchain），把占位实现替换为真实命令，
# 并保持 target 名称不变，以免破坏已写好的流程与文档。

.DEFAULT_GOAL := help
SHELL := /bin/bash

.PHONY: help setup doctor lint format typecheck test test-unit test-integration verify changes archive

help: ## 列出所有可用命令
	@grep -E '^[a-zA-Z_-]+:.*?## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  %-18s %s\n", $$1, $$2}'

setup: ## 安装依赖、准备本地环境（幂等，可重复执行）
	@echo "[TODO] 技术栈未定：见 harness/environment.md，落地后替换本 target"

doctor: ## 环境体检：依赖版本、必需工具、目录结构完整性
	@echo "[doctor] git: $$(git --version 2>/dev/null || echo 'MISSING')"
	@echo "[doctor] node: $$(node --version 2>/dev/null || echo 'not installed (optional)')"
	@bash scripts/doctor.sh

lint: ## 静态检查（不修改文件）
	@echo "[TODO] 接入 linter 后替换"

format: ## 自动格式化
	@echo "[TODO] 接入 formatter 后替换"

typecheck: ## 类型检查
	@echo "[TODO] 技术栈落地后替换"

test-unit: ## 快速反馈回路：单元测试（目标 < 30s）
	@echo "[TODO] 接入测试框架后替换"

test-integration: ## 集成测试
	@echo "[TODO] 接入测试框架后替换"

test: test-unit ## 默认测试 = 单元测试

verify: lint typecheck test ## 完整验证：收尾/归档前必须通过（见 harness/feedback-loops.md）

changes: ## 列出在途 openspec 变更
	@ls -1 openspec/changes/ 2>/dev/null | grep -Ev '^(archive|README\.md)$$' || echo "(no active changes)"
