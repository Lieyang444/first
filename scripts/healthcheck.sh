#!/usr/bin/env bash
# healthcheck.sh — 一键健康探针（change: add-health-check，被 make healthcheck 调用）
# 三段检查：目录结构（复用 doctor.sh）→ 命令面 target 存在性 → 在途变更四件套。
# 语义：FAIL 阻塞（退出码 1），WARN 不阻塞（骨架期可容忍状态，退出码保持 0）。
# HEALTHCHECK_ROOT 供测试 fixture 覆盖，缺省为仓库根。
set -u
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT="${HEALTHCHECK_ROOT:-$(cd "$SCRIPT_DIR/.." && pwd)}"
fails=0; warns=0

# 1. 结构检查：doctor.sh 逐项输出 OK/MISSING，其失败在探针层计为 1 个 FAIL
echo "== 结构检查（doctor） =="
DOCTOR_ROOT="$ROOT" bash "$SCRIPT_DIR/doctor.sh" || { fails=$((fails+1)); }

# 2. 命令面检查：注册 target 必须存在（make -n 可解析）；缺失记 WARN 不阻塞
echo "== 命令面检查 =="
for t in setup doctor test build dev-backend dev-frontend verify changes contract-check contract-doc; do
  if make -C "$ROOT" -n "$t" >/dev/null 2>&1; then
    printf '  OK      %-46s target %s\n' "命令面就绪" "$t"
  else
    printf '  WARN    %-46s target %s\n' "target 缺失或占位" "$t"; warns=$((warns+1))
  fi
done

# 3. 在途变更四件套：proposal.md 与 tasks.md 必须存在且非空；delta spec 必须含 Requirement
echo "== 在途变更检查 =="
for d in "$ROOT/openspec/changes"/*/; do
  [ -d "$d" ] || continue
  name="$(basename "$d")"
  [ "$name" = "archive" ] && continue
  broken=0
  for f in proposal.md tasks.md; do
    if [ ! -s "$d/$f" ]; then
      printf '  FAIL    %-46s 缺 %s\n' "变更 $name" "$f"; broken=1
    fi
  done
  if [ -z "$(find "$d/specs" -name 'spec.md' 2>/dev/null)" ]; then
    printf '  WARN    %-46s 无 delta spec\n' "变更 $name"; warns=$((warns+1))
  elif ! grep -rq '### Requirement:' "$d/specs"; then
    printf '  FAIL    %-46s delta 缺 Requirement\n' "变更 $name"; broken=1
  fi
  if [ "$broken" -eq 0 ]; then
    printf '  OK      %-46s 四件套齐备\n' "变更 $name"
  else
    fails=$((fails+1))
  fi
done

echo
echo "healthcheck: $warns WARN, $fails FAIL"
[ "$fails" -eq 0 ] || exit 1
