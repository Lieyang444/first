# conventions.md — 编码与协作约定

技术栈落地前的通用约定；栈确定后在此追加工具可强制的细则（能进 linter 配置的进配置，不靠自觉）。

> **本文件的边界**：只留跨栈、跨层通用的条目（命名 / 注释 / 错误处理 / Git / 测试组织 / 语言）。
> "某一层的代码实际怎么写"已按层拆到 `.codebuddy/rules/*-conventions.md` 五个规则文件（backend / api / database / frontend / styling，索引见 `AGENTS.md`）：它们从代码取证、写成可执行约束，并各自登记「已知偏离」。
> 新增约定时先判断归属：属于某一层就写进那一层的规则文件，确实跨层才写进本文件——同一件事不要在两处各写一遍。下方"数据库与迁移"节是 `database-conventions.md` 的精简版，要细化时改后者。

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
- 缺省数据源是 MySQL 8（本地 `wanderchina` 库，`utf8mb4`），测试跑在 H2（`application-h2.yml` + surefire 注入 `spring.profiles.active=h2`，H2 因而是 `test` scope）。H2 的 `MODE=MySQL` 比真 MySQL 宽松，所以"测试全绿"不等于迁移能跑：新迁移要在真 MySQL 上空库跑一次 `spring-boot:run` 复验（实测例：`TEXT` 列的 `DEFAULT ''` 只有写成 `DEFAULT ('')` 两边都收）。
- 数据源口令只由 `SPRING_DATASOURCE_PASSWORD` 提供，`application.yml` 里不给兜底默认值；本地真值放仓库根 `.env`（已 gitignore，`make dev-up` 自动加载），入库的只有 `.env.example` 占位符。缺凭据由 `DataSourceCredentialsGuard` 在启动期拦下——占位符未解析时 Spring Boot 不会报错，而是把 `${...}` 原样当口令发出去。
- 应用只持有**一个连接池，且必须指向可写主库**：经 MySQL Router 就连读写端点（默认 6446），绝不连只读端点（默认 6447）或直连从库。理由不是"怕报错"，而是这种错**不报错**——schema 由复制到位时 Flyway 无 DDL 可做、应用照常启动、读接口照常 200，只有第一个写请求才以 MySQL 1290 失败， hence `DataSourceTopologyGuard` 在 bean 初始化期探明节点身份（`@@hostname/@@port/@@server_id/@@read_only/@@super_read_only`，同时打一行 INFO 供经 Router 时确认落点）并在只读时拒绝启动。读流量分发是 Router 的职责，应用侧不自建读池：自建就要自己处理读己之写，而当前用例（发布后立刻读列表/榜单）全部要求读己之写。池参数按 Router 语义设（连接被钉在后端、切换时由 Router 拆，故 `keepalive-time`/`max-lifetime` 见 `application.yml`，注意这些键直绑 `HikariConfig` 的 `long` 毫秒值，不认 `10m` 这类 Duration 写法）。该取舍（含"不自建读池、不给读路径加 `@Transactional(readOnly=true)`"两条否决）已定为 ADR-0010，重开需先读它的备选表与重新评估信号。
- SQL 关键字大写、标识符小写 snake_case。注意存量表名单复数不一致（`posts` 对 `spot`/`guide`）系规格 §4 原文所致，域单元接管时统一，勿在新表上扩散。

## 语言与语气

文档中文、代码英文；文档风格：短句、表格优先、每个目录一份不超过 100 行的 README。
