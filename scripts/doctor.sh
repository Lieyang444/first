#!/usr/bin/env bash
# doctor.sh — 骨架完整性体检（被 make doctor 调用）
# 检查三大理念的目录约定是否完好；技术栈落地后在此追加工具链检查。
set -u
# DOCTOR_ROOT 仅供测试 fixture 覆盖（change: add-health-check）；缺省仍为仓库根。
ROOT="${DOCTOR_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
ok=0; bad=0

check() {  # check <描述> <路径>
  if [ -e "$ROOT/$2" ]; then
    printf '  OK      %-46s %s\n' "$1" "$2"; ok=$((ok+1))
  else
    printf '  MISSING %-46s %s\n' "$1" "$2"; bad=$((bad+1))
  fi
}

echo "Harness:"
check "agent 入口"        AGENTS.md
check "命令面"            Makefile
check "命令注册表"        harness/commands.md
check "反馈回路定义"      harness/feedback-loops.md
check "护栏"              harness/guardrails.md
echo "OpenSpec:"
check "项目约定"          openspec/project.md
check "规格书写规范"      openspec/AGENTS.md
check "当前真相目录"      openspec/specs
check "在途变更目录"      openspec/changes
check "归档目录"          openspec/changes/archive
echo "Superpowers:"
check "技能库"            superpowers/skills
check "入口技能"          superpowers/skills/brainstorming/SKILL.md
echo "Context & Tasks:"
check "架构总览"          context/architecture.md
check "ADR 目录"          context/decisions
check "待办收口"          tasks/backlog.md
check "会话检查点目录"    tasks/sessions

echo
echo "doctor: $ok OK, $bad missing"
[ "$bad" -eq 0 ] || exit 1
