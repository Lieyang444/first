# Backlog

未排期工作项。格式：`- [ ] <一句话> （来源/备注）`。升级为 change 时移入 `openspec/changes/`，此处删除并注明 id。

## 骨架自身

- [ ] `set-up-toolchain`：确定技术栈，落实 Makefile 占位 target、锁定文件、lint/test/format 接线（harness/environment.md 已列要求）
- [ ] `add-health-check`：提案已就绪 → 送人批准后进 apply（openspec/changes/add-health-check/）
- [ ] `add-ci-pipeline`：远端跑 make verify + doctor；主干保护与 PR 模板（护栏的机器强制层）
- [ ] `link-skills-to-tools`：按 superpowers/README.md 建立 .agents/skills 软链并按所用工具验证自动触发
- [ ] `add-agent-instructions-per-tool`：若使用需要专有入口文件的工具（如 .cursor/rules、CLAUDE.md），生成薄壳文件一行指向 AGENTS.md，避免多入口漂移

## 想法池（未成形，进不了上表）

- 为 openspec 归档动作写一键脚本（archive-change.sh：合并 delta + 移目录 + 更新 architecture.md 提醒）
- 技能行为冒烟测试脚本化（writing-skills 的行为测试第 2 步自动化）
