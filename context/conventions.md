# conventions.md — 编码与协作约定

技术栈落地前的通用约定；栈确定后在此追加工具可强制的细则（能进 linter 配置的进配置，不靠自觉）。

## 命名

- 目录/文件：kebab-case，英文；`spec.md`、`SKILL.md`、`README.md` 等约定文件名除外。
- 代码标识符：跟随语言惯例（JS/TS camelCase，Python snake_case，类型 PascalCase）。
- 测试名 = 行为陈述：`test_missing_required_dir_exits_1`，读名知 Scenario。
- 布尔用 `is_/has_/can_` 前缀；函数动词开头；常量全大写下划线。

## 注释与文档

- 注释解释**为什么**，不复述代码在做什么。
- 公共接口（导出函数/类）写文档注释：一句话职责 + 参数约束 + 失败模式。
- 临时标记：`TODO(change-id): 内容`，禁止无主 TODO。

## 错误处理

- 快速失败：非法输入在入口断言，不留到深处炸。
- 错误信息三要素：出了什么、涉及什么（路径/键名）、建议动作。
- 不吞异常；确要忽略显式命名（`_ = err` 并注释原因）。

## Git

- 提交：Conventional Commits，`type(scope): subject`，scope 用 capability/change 短名；subject ≤ 72 字符、祈使句。
- 分支：`main` 常驻绿灯；实施用 `feat/<change-id>`、`fix/<change-id>`；周期短、小步提交。
- 一个 change 一个 PR/合并批次；PR 描述引用 `openspec/changes/<id>/`。
- 禁止：force push 共享分支、改写已推送历史、`--no-verify` 跳钩子。

## 测试

- 位置镜像结构：`src/foo/bar.ts` ↔ `tests/unit/foo/test_bar.*`；跨模块进 `tests/integration/`。
- AAA（Arrange-Act-Assert）三段分明；无 `sleep` 硬等待；无跨测试共享可变状态。

## 数据库与迁移（MySQL 8.0）

要点抄录自工作区级 MySQL 8.0 表规范调研；该调研在 repo 之外，不作为 repo 内文档的引用目标，以本节为准（ADR-0007）。只登记已实际落到迁移脚本与测试里的条目。

- 时间列统一 `DATETIME(3)`（不用 `TIMESTAMP`：避开 2038 与隐式时区转换），默认值 `NOT NULL DEFAULT CURRENT_TIMESTAMP(3)`。写路径不依赖 `ON UPDATE CURRENT_TIMESTAMP(3)`——`updated_at` 由应用显式写入，MySQL 与 H2 行为才必然一致。
- 布尔列写 `BOOLEAN`，语义即 MySQL 的 signed `TINYINT(1)`；不用 `BIT`，不用 0/1 魔法数代替布尔。
- 索引用独立语句 `CREATE INDEX idx_<table>_<cols>` / `CREATE UNIQUE INDEX uk_<table>_<cols>`，不写建表内联 `KEY`（H2 无内联 KEY 语法，独立语句两引擎等价）。
- 主键 `BIGINT AUTO_INCREMENT`；有天然幂等键的表（如日聚合结果表）直接用复合主键，不额外造自增列。
- 省略 `ENGINE` / `CHARSET` 子句：MySQL 8.0 默认 InnoDB + utf8mb4 即项目规范，H2 不认这两个子句。
- 跨域引用不建库级外键（被引用表所有权未落主），完整性由应用层存在性校验 + `idx_` 支撑；域单元接管该表后如需硬约束另开 change 加。
- 迁移脚本 `V<n>__<snake_case>.sql`，只增不改（改已发布脚本内容会破坏 Flyway checksum 校验）；同一份脚本须在 MySQL 与 H2 `MODE=MySQL` 下都可执行，确实无法统一时才拆 `db/migration/common/` + 方言目录（ADR-0007）。
- SQL 关键字大写、标识符小写 snake_case。注意存量表名单复数不一致（`posts` 对 `spot`/`guide`）系规格 §4 原文所致，域单元接管时统一，勿在新表上扩散。

## 语言与语气

文档中文、代码英文；文档风格：短句、表格优先、每个目录一份不超过 100 行的 README。
