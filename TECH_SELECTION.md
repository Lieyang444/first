# TECH_SELECTION.md — 技术选型约束（规范）

状态：生效 | 定稿日期：2026-12-12
决策模型：团队有 Spring Boot 经验充足的主力成员；主负载是对存量仓库的增量修改；面向线上可持续运行与迭代（非一次性 8 周 MVP）。
论证全文与 41 条参考文献见工作区文档 `research_report_react_team_mvp_stack.md` 及后续"存量增量 + 经验团队"场景复评。

## 0 适用范围（先读）

- 本文件约束**目标产品**的前端与后端代码及其工具链、部署方式。
- 本文件**不改变**本仓库（my-first-project）现行骨架栈（Vue 3 + Vite + Spring Boot webmvc）；若要按本文件改造本仓库，须另走 openspec 变更并记 ADR。
- 所有"禁止"条款只能经 openspec 变更（含技术负责人批准）解除。

## 1 前端约束

### F1 主框架：Next.js 16（App Router）

- 适用范围：产品前端全部代码。
- 约束条件：Next.js ≥ 16.5.1（16 线 LTS 至 2027-10）；TypeScript 严格模式；新页面一律 App Router。
- 理由：React/TS 生态 AI 语料最厚（Stack Overflow 2026 "Used for AI"：TS 30.4%）；Web-Bench 六个模型上 React 通过率全部 ≥ Vue（极值 65% 对 30%）；LTS 线保证安全补丁窗口。

### F2 禁止项：Pages Router、Vue/Nuxt

- 适用范围：前端新代码与依赖选型。
- 约束条件：不新增 Pages Router 页面；不引入 Vue 3 / Nuxt；不混入依赖第二框架的组件库。
- 理由：Pages Router 官方定位已是 legacy 维护路径；Nuxt 对 React 团队意味着约 50% 重写成本（hooks→composables，Monterail 2026-11 自认），双心智模型造成双重维护与 AI 语料稀释。

### F3 AI 纠偏机制（强制启用）

- 适用范围：前端仓库根与 AI 编码会话。
- 约束条件：仓库根维护 AGENTS.md；依赖的 npm 包内置文档随包发布（现代包自带 llms/bundled docs）；必要时安装 vercel-labs 官方 skills。三者构成"文档纠偏闭环"，缺任一项不得宣称 AI 编码工作流就绪。
- 理由：Vercel 官方研究显示该机制把 AI 任务通过率从 skill 方案的最高 79% 提升到 100%；Next.js 版本迭代快，AI 先验知识滞后是主要错误源。

### F4 类型闭环：由 OpenAPI 生成客户端（见 C2）

- 适用范围：前端所有后端接口调用。
- 约束条件：只允许调用 CI 生成的类型化客户端；禁止手写接口类型或裸 fetch 拼 URL。
- 理由：前后端分离后类型系统不跨语言，契约生成是唯一防漂移手段（Java 静态类型恰能在编译期拦 AI 的字段对齐错误，此优势经 C1/C2 传导给前端）。

### F5 样式栈：Tailwind CSS v4 + shadcn/ui（Radix base）

- 适用范围：前端全部页面样式与公共 UI 组件。
- 约束条件：样式仅用 Tailwind CSS ≥ 4.3（CSS-first：`@import "tailwindcss"` + `@tailwindcss/postcss`，无 tailwind.config.js）；公共组件经 shadcn CLI（v4.x）**Radix base**（组合 API `asChild`）生成至 `src/components/ui/` 并按本地源码维护，更新走 CLI `add --diff`，禁止手工复制外部源码；主题用 shadcn 语义 token（globals.css `:root/.dark` CSS 变量 + `@theme inline`），业务代码禁止硬编码色值；禁止混入其他样式方案（运行时 CSS-in-JS、MUI/AntD 等自带样式组件库）。
- 理由：homepage 6 单元规格均以该栈为技术前提（`asChild` 包 `next/link`、语义 token `primary`/`secondary`、Tailwind 渐变类名）；shadcn 复制源码入仓，无运行时、无版本锁定，token 全本地可改；AI 语料最厚，与 F1/F3 的"文档纠偏闭环"契合；CLI 默认 base 自 2026-07 起是 Base UI（`render={}` API），与规格 `asChild` 语义冲突，故钉 Radix。经 frontend-styling-stack 变更 + ADR-0006 引入（2026-12-13）。

## 2 后端约束

### B1 框架：Spring Boot 4.2.x

- 适用范围：产品后端全部代码与新服务。
- 约束条件：以 Spring Boot ≥ 4.2.0（2026-11-19 发布，OSS 支持至 2027-12-31）起建；禁止新代码采用 4.0（OSS 2026-12-31 到期，CVE 将无公开修复）或 4.1（OSS 至 2027-07-31，少一个升级周期）。
- 理由：团队 Spring Boot 经验充足，starter/auto-configuration 范式多年稳定；4.2 是当前 OSS 支持最久的 4.x 线。

### B2 语言与运行时：Java 25 LTS + 虚拟线程

- 适用范围：后端 JDK 与 JVM 配置。
- 约束条件：统一 Java 25（LTS，Boot 4.x 最低 Java 17，但基线取 25）；启用虚拟线程（`spring.threads.virtual.enabled=true`）；默认 JVM 容器镜像。GraalVM native 不启用，列为延期评估项（触发条件：规模化的冷启动或内存瓶颈；届时收益参考约 80-136MB / 50-100ms）。
- 理由：LTS 线匹配长期运行；虚拟线程以近零成本提升 IO 并发；native 构建增加反射配置与 CI 复杂度，现阶段不值得默认承担。

### B3 数据层：MySQL 8.0 + Flyway + Spring 管理栈

- 适用范围：后端持久化与 schema 变更。
- 约束条件：主库 MySQL 8.0，连接参数全走环境变量；dev/test 用 H2 内嵌 `MODE=MySQL` 双形态（同一套迁移脚本双向兼容，方言分裂时才拆 `db/migration/common` + 方言目录）。schema 变更走版本化迁移脚本，工具定为 Flyway（Boot 4.2 BOM 管理版本）。数据访问层：引入 ORM 时取 Boot 管理的 Spring Data JPA（Hibernate 7.4 线），不自选其他 ORM；聚合读模型、多表 join 与批写路径允许 `JdbcTemplate`/`NamedParameterJdbcTemplate` 直写 SQL——JdbcTemplate 不是 ORM，不触"不自选其他 ORM"条款（措辞裁决见 ADR-0007）。表规范要点（`DATETIME(3)`、`BOOLEAN` ≡ signed `TINYINT(1)`、`idx_`/`uk_` 显式命名）见 `context/conventions.md`。
- 理由：原 PostgreSQL 初选经 `add-homepage-data-aggregation` 变更（2026-12-13）按 §0 流程解除，记 `ADR-0007`——输入规格 DDL 为 MySQL 方言、`openspec/homepage/README.md` 钉"后端单元遵循项目 MySQL/迁移规范"、工作区级 MySQL 8.0 表规范调研晚于本文定稿，三者一致指向 MySQL。迁移工具与 ORM 版本仍取 Boot 管理，以免陷入依赖仲裁与升级断层。

### B4 认证与安全：Spring Security 7

- 适用范围：后端全部对外端点。
- 约束条件：统一 Spring Security 7（Boot 4.x 管理的同代线）；前端只持有会话/令牌，不自行实现鉴权逻辑。
- 理由：与 Boot 同代演进（Security 7.0 与 Boot 4.0 同日到期即是代际绑定的例证）；AI 生成的安全配置必须由有经验成员 review 后方可合入。

### B5 上下文工程：分层规约文件（强制）

- 适用范围：后端仓库根与 AI 编码会话。
- 约束条件：仓库内维护分层规约文件（Controller/Service/Repository 分层、命名、DTO 与 Entity 分离、异常处理、测试布局），每次 AI 任务必须随提示提供。
- 理由：A/B 证据显示规约文件把 AI 在 Spring 仓库的一次通过率从 16-73% 提到 92-95%（代价 token +47-61%）——Spring 的 AI 短板是语料问题而非框架问题，可由规约工程弥补。

### B6 AI 层：Spring AI 2.1.x，BOM 管理，缺省关闭装配

- 适用范围：后端全部模型调用与 AI 依赖。
- 约束条件：只用 `org.springframework.ai:spring-ai-bom` 管理版本（2.1.x 线，官方要求 Boot 4.2.x，与 B1 同线）；provider 仅经 model starter 引入（默认 openai 兼容端点，切换只换坐标）；`spring.ai.model.*` 全部 7 个选择属性（chat/decision/embedding/image/moderation/audio.speech/audio.transcription，除 chat 外均默认装配）缺省 `none`，构建与 CI 不得依赖模型密钥或外网；新增 AI 业务功能须另开 change。
- 理由：Spring AI 兼容矩阵按 Boot 大版本硬分线（2.1→4.2 / 2.0→4.1 / 1.1→3.5），跨线为字节码级不兼容；Spring 官方抽象与 Boot 同代演进，免自配胶水。经 add-spring-ai 变更 + ADR-0005 引入（2026-12-12）。

## 3 契约与协作约束

### C1 OpenAPI 为唯一接口事实源

- 适用范围：前后端之间全部 HTTP 接口。
- 约束条件：后端经 springdoc 暴露 OpenAPI 规格；接口改动先改规格再改实现；无规格不得合入。
- 理由：跨语言团队唯一的防漂移锚点；与现行"先改 openspec 规格"流程同构。

### C2 前端类型化客户端由 CI 生成

- 适用范围：前端数据层。
- 约束条件：CI 用 openapi-typescript 从 C1 规格生成客户端并入库校验；产物过期即构建失败。
- 理由：各自独立部署仍保持类型闭环，把契约破坏拦在 CI 而非生产。

### C3 第 1 周锁定契约、CI 与预发环境

- 适用范围：项目启动阶段。
- 约束条件：第 1 周完成 C1/C2 全链路（含预发部署）后才开始功能开发。
- 理由：前后端分离在 8 周窗口内节奏略慢于单仓全栈，此成本必须前置偿还，否则中后期被联调阻塞。

## 4 部署约束

### D1 前端：Vercel 首选，Docker standalone 退路

- 适用范围：前端部署。
- 约束条件：首选 Vercel；若须迁离，用 Next.js 16 standalone Docker 输出（约 209-268MB、空闲内存约 50MiB、秒级启动）部署到任意容器平台。
- 理由：Vercel 为 Next.js 原厂商（NuxtLabs 已并入，资源倾斜明确）；standalone 输出使退出成本近零。

### D2 后端：Docker/K8s 常驻服务

- 适用范围：后端部署。
- 约束条件：容器化部署到 Cloud Run / Fly.io / Railway / 自建 K8s 任一常驻运行时；后端按有状态常驻服务设计。
- 理由：线上长期运行需要长任务、WebSocket 与本地缓存等常驻能力；团队对 JVM 运维路径熟悉。

### D3 禁止：Vercel serverless 作长期后端

- 适用范围：后端架构决策。
- 约束条件：不得将业务后端置于 Vercel Functions/Dockerfile.vercel。
- 理由：无状态、单次执行 800s 上限、scale-to-zero；Dockerfile.vercel（2026-06-30 起）仍是 beta 且 JVM 镜像与内存约为 Node 的 2-8 倍。

## 5 生效、翻转与回退条件

### E1 翻转依据（为何后端不选全栈 TS）

- 适用范围：本文件的解释与对外说明。
- 约束条件：引用数据须区分负载场景：存量仓库增量修改（本团队主负载）用 SWE-bench Multilingual Java 53.5% 对 JS/TS 34.9%（Multi-SWE-bench 更悬殊：21.9% 对 2.2%）；绿地 MVP 新写场景则相反（SO 2026 Used-for-AI TS 30.4% 对 Java 14.6%）。不得混用支持对方结论。
- 理由：结论对场景敏感，错引会造成团队误判。

### E2 回退条款（关键例外）

- 适用范围：B 组全部后端约束。
- 约束条件：若 Spring Boot 经验成员的实际投入不足两三成，或该成员一年内流失，则 B 组约束作废，整体回退"全栈 TypeScript"方案（Next.js 全栈 + Prisma 7 或 Drizzle + Auth.js + Vercel），无需另行评审，按本条执行。
- 理由：整个后端选型的成立前提是 Spring 经验在场上；前提消失时继续维持 Java 线只剩成本没有收益。回退是预案而非危机处理。

### E3 巴士系数（bus factor）

- 适用范围：团队与知识管理。
- 约束条件：以 B5 规约、C1 契约与 ADR 文档持续稀释"单人持有后端关键知识"的状态；关键设计决定必须落 `context/decisions/`。
- 理由：Spring 线的核心风险是单人依赖；文档化既是日常质量手段，也是 E2 的触发信号采集器。

## References

1. [Spring Boot support timeline — endoflife.date](https://endoflife.date/spring-boot)
2. [Spring Boot 4.0 EOL and options — OSSeva](https://www.osseva.io/eol/spring-boot-4-0)
3. [Web-Bench（arXiv:2505.07473）](https://arxiv.org/abs/2505.07473)
4. [Monterail：The future of Nuxt（Chopin 访谈）](http://www.monterail.com/blog/the-future-of-nuxt-interview-with-sebastien-chopin)
5. 完整论证与 41 条参考文献：工作区 `research_report_react_team_mvp_stack.md`
