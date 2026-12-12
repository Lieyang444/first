#!/usr/bin/env bash
# test_healthcheck.sh — health-check 探针单元测试（change: add-health-check，TDD）
# 运行：bash tests/unit/test_healthcheck.sh（退出码 0 = 全部通过）
# 断言均为合取式：被测脚本不存在时各用例自然失败，不会假通过（RED 阶段安全）。
set -u
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
HEALTHCHECK="$ROOT/scripts/healthcheck.sh"

pass=0; fail=0
report() { # report <描述> <断言结果 0/非0>
  if [ "$2" -eq 0 ]; then printf 'PASS %s\n' "$1"; pass=$((pass+1))
  else printf 'FAIL %s\n' "$1"; fail=$((fail+1)); fi
}

# 构造"结构完整 + 命令面齐全 + 一个健康在途变更"的临时仓库根，输出其路径
fixture() {
  local f; f="$(mktemp -d)"
  mkdir -p "$f/harness" "$f/openspec/specs" "$f/openspec/changes/archive" \
           "$f/superpowers/skills/brainstorming" "$f/context/decisions" \
           "$f/tasks/sessions" "$f/scripts"
  touch "$f/AGENTS.md" "$f/harness/commands.md" "$f/harness/feedback-loops.md" \
        "$f/harness/guardrails.md" "$f/openspec/project.md" "$f/openspec/AGENTS.md" \
        "$f/superpowers/skills/brainstorming/SKILL.md" "$f/context/architecture.md" \
        "$f/tasks/backlog.md"
  makefile_all "$f/Makefile"
  mkdir -p "$f/openspec/changes/demo-cap/specs/demo"
  echo '# demo' > "$f/openspec/changes/demo-cap/proposal.md"
  echo '# Tasks — demo' > "$f/openspec/changes/demo-cap/tasks.md"
  echo '### Requirement: demo' > "$f/openspec/changes/demo-cap/specs/demo/spec.md"
  echo "$f"
}
makefile_all() { # 生成含全部命令面 target 的最小 Makefile
  local t; { for t in setup doctor test build dev-backend dev-frontend verify changes; do
    printf '%s:\n\t@echo %s\n' "$t" "$t"; done; } > "$1"
}
run_hc() { HEALTHCHECK_ROOT="$1" bash "$HEALTHCHECK" 2>&1; } # 输出走 stdout，退出码走 $?

# T1（Scenario: 项目健康时通过）：完整 fixture → 退出码 0 且有汇总行
f="$(fixture)"; out="$(run_hc "$f")"; code=$?
[ $code -eq 0 ] && printf '%s' "$out" | grep -q 'healthcheck:'; report "T1 结构完整时退出码 0" $?
rm -rf "$f"

# T2（Scenario: 结构缺失时报错定位）：缺 AGENTS.md → MISSING 行含路径，退出码 1
f="$(fixture)"; rm "$f/AGENTS.md"; out="$(run_hc "$f")"; code=$?
printf '%s' "$out" | grep -q 'MISSING' && printf '%s' "$out" | grep -q 'AGENTS.md' && [ $code -eq 1 ]
report "T2 缺目录/文件时 MISSING + exit 1" $?
rm -rf "$f"

# T3（Scenario: 四件套不完整时报警）：changes/broken 缺 tasks.md → FAIL 行含 change id，退出码 1
f="$(fixture)"; mkdir -p "$f/openspec/changes/broken"; echo '# p' > "$f/openspec/changes/broken/proposal.md"
out="$(run_hc "$f")"; code=$?
printf '%s' "$out" | grep -q 'FAIL' && printf '%s' "$out" | grep -q 'broken' && [ $code -eq 1 ]
report "T3 在途变更缺 tasks.md 时 FAIL + exit 1" $?
rm -rf "$f"

# T4（Scenario: 占位 target 产生 WARN 不失败）：Makefile 缺 dev-frontend → WARN，退出码 0
f="$(fixture)"; { for t in setup doctor test build dev-backend verify changes; do
  printf '%s:\n\t@echo %s\n' "$t" "$t"; done; } > "$f/Makefile"
out="$(run_hc "$f")"; code=$?
printf '%s' "$out" | grep -q 'WARN' && printf '%s' "$out" | grep -q 'dev-frontend' && [ $code -eq 0 ]
report "T4 命令面缺失仅 WARN 且退出码 0" $?
rm -rf "$f"

echo "test_healthcheck: $pass passed, $fail failed"
[ "$fail" -eq 0 ] || exit 1
