---
name: writing-skills
description: Use when creating or modifying a skill in superpowers/skills/ - guides naming, frontmatter precision for trigger matching, procedure density, and testing a skill's behavior before committing it.
---

# Writing Skills（技能是可验证的流程产物）

**技能 = 针对一种反复出现场景的强制流程。** 写成"注意事项合集"的技能没有价值；写成"照做就能得到正确结果"的才有。

## 什么时候值得写技能

同一类错误/低效在两次以上会话中发生，且流程可以写成确定性步骤时。一次性教训 → 写进 `context/conventions.md` 一行即可；经验无法步骤化 → 不配叫技能。

## 写作规范

1. **目录**：`superpowers/skills/<name>/SKILL.md`，name 为动宾/动名词 kebab-case（`writing-plans`，不是 `plans`）。
2. **frontmatter 决定触发**：`description` 第三人称、含具体触发语汇（"Use when ..."），列出会激活它的典型情境词。宁可窄而准，不要宽而泛——泛技能会互相抢触发。
3. **正文结构**：铁律（违反即失败的核心原则）→ 编号流程（每步有明确完成判据）→ 细则/红线 → 常见走偏。30~60 行为宜；超长内容拆出参考附件文件，正文只留主干并引用。
4. **写命令不写愿望**："运行 make test 并确认输出含 0 failed" 而不是"确保测试通过"。所有命令必须来自 `harness/commands.md`。
5. **写反例**：技能最有价值的部分常是"常见走偏"一节——把真实踩过的坑写成被禁止的具体行为。

## 提交前行为测试（最小版）

1. 新开会话，输入技能应当触发的典型情境，确认它被加载（自动触发或路由表命中）。
2. 用一个微小案例按技能走完全程：能否不看其他文档只靠 SKILL.md 得到正确结果？
3. 找一个"技能不该被触发"的近邻场景，确认它没有误触发。
4. 任一步失败 → 收紧 description 或补流程判据，重测。

## 红线

- 技能之间不得矛盾（如一个技能允许跳过测试而另一个禁止）；发现矛盾必须消解。
- 不得写允许违反 `harness/guardrails.md` 的技能。
- 修改现有技能视同新建：走行为测试。
