# decisions/ — 架构决策记录（ADR）

记录**有争议或有成本的技术选择**及其理由。append-only：决策被推翻时新增一条 ADR 并将旧条目标为 superseded，不改历史。

## 何时写 ADR

- change 的 design.md 中出现"备选比较"→ 值得升格为 ADR（design.md 会随归档进 archive，ADR 留在手边）
- 两个规格冲突的仲裁结果
- 引入/排除一个依赖、选定技术栈、定一条影响所有人的约定

不值得写：无争议的常规实现。ADR 通胀与文档漂移一样是负债。

## 格式与编号

- 文件名 `NNNN-<kebab-title>.md`，四位递增，模板见 `0000-template.md`。
- 状态：`proposed | accepted | superseded by NNNN`。
- 标题写决定本身（`0002-use-sqlite-for-storage`），摘要 2~3 句让没上下文的人 30 秒内知道发生了什么。
