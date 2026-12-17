# openspec/specs/ — 当前真相

存放**已实现能力**的稳态规格：每个 capability 一个目录，内含固定文件名 `spec.md`。格式规范见 `../AGENTS.md`。

```text
specs/
├── README.md            # 本文件
└── <capability>/        # 名词 kebab-case，如 health-check/
    └── spec.md
```

## 铁律

1. 本目录**只能由归档动作写入/修改**——任何 change 的 delta 在归档时合并进来。人和 AI 都不在这里直接起草新规格（那是 `changes/` 的工作）。
2. 内容必须与代码实际行为一致：规格说谎比没有规格更糟。verify 阶段发现漂移，要么改代码要么开新 change，不允许放任。
3. capability 划分对齐代码模块边界（见 `../project.md`），一个能力一份规格，避免一个 spec 横跨多模块。

当前规格：`toolchain/`、`demo-api/`（2026-12-12 归档 set-up-toolchain）、`task/`（2026-12-12 归档 add-task-management）、`health-check/`（2026-12-12 归档 add-health-check）、`styling/`（2026-12-13 归档 frontend-styling-stack）、`ai-assistant/`（2026-12-13 归档 add-spring-ai）、`homepage-hero/`（2026-12-13 归档 add-homepage-hero，同批 demo-api 挂载路径 MODIFIED 合入）、`homepage-ai-entry/`（2026-12-13 归档 add-homepage-ai-entry）、`homepage-feature-nav/`（2026-12-13 归档 add-homepage-feature-nav）、`homepage-data-aggregation/`（2026-12-13 归档 add-homepage-data-aggregation，后端首个真实持久化能力；同批 TECH_SELECTION B3 经该 change 按 §0 流程改判 MySQL 8.0 + Flyway，见 ADR-0007）、`homepage-top-spots/`（2026-12-13 归档 add-homepage-top-spots，首页第一个真实取数区块：薄 BFF + 区块级 Suspense；副作用是首页由静态预渲染转为动态，见该规格 Purpose 与归档件 D-2）、`homepage-site-chrome/`（2026-12-13 归档 add-homepage-site-chrome，全站顶栏/页脚外框 + 链接单源 + 锚点偏移 + 令牌化动效；挂在根布局故影响所有路由，同批 `homepage-hero` 的 clamp 兜底口径按该单元改判为"行数按构建期长度上限充分给定"）、`homepage-trust/`（2026-12-13 归档 redesign-homepage-overseas-market，使用流程分区 + 带可追溯 source 的社会证明；本次补登——该 capability 的 spec.md 早已在 `specs/`，原清单漏登，见 `tasks/sessions/2026-12-15-explore-next-unit.md:60`）；`typed-response-surface/`（2026-12-16 归档 add-typed-controller-responses，后端 HTTP 出参类型层：具名视图 record + 全仓架构守卫 + 榜单 wire 字节锁；两份契约 SHA 与前端零漂移，措辞按实现真值校正两处——错误体成员序是 record 带来的首次确定性而非"保持不变"、ai advice 只覆盖 503 一条分支）。`toolchain/` 于 2026-12-16 二次合入（归档 fix-dev-script-false-signals）：新增「本地启停命令如实报告实际效果」Requirement，把 `make dev-up`/`dev-down` 的输出措辞与退出码钉在端口复核／HTTP 探活事实之上；合入时措辞按实现真值校正两处——端口状态无法判定时按"未停止"处理（FAIL + 非 0 + 不清状态），而非沿用原稿"降级为 WARN 后继续"；jar 新鲜度检查则刻意保留"无法执行时降级为不拦截启动的 WARN"，因其是附加观测项而非状态宣称。`posts/`（2026-12-17 归档 add-posts-management，**追溯性补建**：产品代码 2026-12-16 已交付并经验证，四件套缺失一事当日登记为 backlog `backfill-add-posts-management-change`，本轮补齐四件套并同日归档）：全站第一个带作者归属的读写能力——公开侧只出已发布文章（草稿在读侧并入 404）、认证侧三条写端点按"先认人再认行最后认归属"判定（401→404→403 顺序承重）、PUT 是整体替换（省略可选字段即清空，但省略 `status` 是"状态不变"）、`publishedAt` 只在状态真翻转时刷新、前端两条薄 BFF 逐字节透传且不自造语义。**合入时按实现真值校正一处会入库的假判据**：状态字段非法在请求侧是应用层校验失败冒 400 `{errors:{status:…}}`，而 `PostStatus.fromWire` 的 `IllegalArgumentException`（冒 500）只覆盖"有人绕过应用直接改库"这条路径，两者不可混写。**须同时读该归档件的偏差登记（design D-9/D-10）**：`contracts/posts.openapi.yaml` 与实现有四处错位（PUT 未声明 400、`PostInput.description` 把省略 `status` 写成按 published 处理、该契约无 SHA-256 锁、集合端点 BFF 未特判 204），且本单元代码因编译期硬依赖在途的 `add-user-authentication` 而**尚未落库**——本规格与真实存在并通过验证的代码一致，但那部分代码此刻不在 HEAD 的树里。

## 待归档登记（delta 已 apply 且实现已验证，归档动作未执行）

以下 capability 的规格仍在 `openspec/changes/<id>/specs/` 的 delta 中，**尚未**合入 `openspec/specs/<capability>/spec.md`；本清单如实标注该状态，不伪装成已归档的稳态规格（`../AGENTS.md` 铁律 1、"只描述已实现"口径）。归档动作执行时，把 delta 合入稳态 spec 并将本条上移进上面的"当前规格"清单。

- `user-facing-notices/`（来源：`openspec/changes/add-friendly-user-notices/`；2026-12-15 人以 `apply` 批准，2026-12-16 收口 `make verify` 全绿；用户面提示的三段式结构、语气、呈现位置、可访问性与单源所有权。稳态 spec.md 待归档动作合入）。
