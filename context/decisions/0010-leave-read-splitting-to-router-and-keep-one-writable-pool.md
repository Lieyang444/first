# 0010 - 读分流交给 MySQL Router，应用保持单池只连可写端点

- 状态：accepted
- 日期：2026-12-16
- 关联：ADR-0007（MySQL/Flyway/JdbcTemplate 栈）；落地见 `backend/src/main/java/com/example/app/DataSourceTopologyGuard.java`、`backend/src/main/resources/application.yml`（`spring.datasource.hikari`）、`context/conventions.md` 数据源段；过程记录 `tasks/sessions/2026-12-16-datasource-credentials-from-env.md`

摘要：应用只持有一个连接池，且必须指向可写主库（经 Router 就连读写端点，默认 6446）；读流量分流是 Router 的职责，应用侧不自建读池、也不给读路径加 `@Transactional(readOnly=true)`。这条在 2026-12-16 由用户裁决定下，此前作为建议登记。

## 背景

主机侧声明数据库做了主从复制 + 读写分离 + MySQL Router（系统级读写分离），要求项目自检并适配。检测结果是否定的：Router 与 ProxySQL/MaxScale/HAProxy 均未安装，6446/6447/6448/6449 与 33060/33061 均无监听，无 `/etc/mysqlrouter/`，共享实例的数据目录下没有 Router 必需的 `mysql_innodb_cluster_metadata`，有 binlog 但零个 relay log，`mysqld.cnf` 的 `server-id` 仍是注释态。即本机既无可连的 Router，也没有已配成的副本，而 Router 本体在本环境装不了（无网络）。

为让"适配"可被真实验证，改为一主一从承载（3307 主 + 自建 3308 从，复制状态 `Replica_IO_Running/SQL_Running: Yes`、`Seconds_Behind_Source: 0`）。落在这套拓扑上才暴露出真正的分叉：**连到只读节点不产生任何启动期信号**。把 URL 指向 `super_read_only=ON` 的从库，实测 `HikariPool-1 Start completed` → Flyway `Current version of schema wanderchina: 3`（schema 是复制来的，无 DDL 可做）→ `Started Application in 4.526 seconds` → `GET /api/posts` **200**，只有第一个写请求才以 `ERROR 1290 ... --super-read-only` 失败。也就是说错误配置会静默降级成"能读不能写"的在线实例，故障推迟到用户写入时才出现。

约束条件：读路径的用例（发布后立刻读列表、热度榜单）**全部要求读己之写**；零新增依赖；`make verify` 墙钟预算；测试跑在 H2 不能连真 MySQL。

## 决策

我们决定应用保持**单个连接池、只连可写节点**，读分流不下沉到应用：新增 `DataSourceTopologyGuard` 在 bean 初始化期探明落点身份（`@@hostname/@@port/@@server_id/@@read_only/@@super_read_only`，打一行 INFO 供经 Router 时确认落点），只读则拒绝启动并点名 6446/6447；判据取"是否可写"而非 `server_id` 这类静态身份，因为经 Router 后背后实例会变，可写性是唯一稳定可观测的事实。池参数按 Router 语义设（`keepalive-time` 300000 / `idle-timeout` 600000 / `max-lifetime` 900000 毫秒），让连接周期性换血以适应 Router 在拓扑变化时直接拆连接的行为。守卫刻意不加开关，对齐 `AuthProperties` 无 bypass 的先例。

## 备选方案

| 方案 | 优点 | 缺点 | 结论 |
| --- | --- | --- | --- |
| A（选定）单池连 Router 读写端点 + 启动期可写性守卫 | 读己之写天然成立；无新依赖、无新心智模型；错配在启动期即失败；经 Router 时落点可观测 | 读吞吐受限于单节点；Router 的只读端点 6447 暂无消费方 | 选 |
| B 应用侧双池（写池 + 读池） | 真正吃到读扩展 | 必须自处读己之写（会话粘滞或延迟容忍），而当前用例无一可容忍；多一份池配置与失败模式 | 否 |
| C 保持单池但给读路径加 `@Transactional(readOnly=true)` | 改动最小，Connector/J 会译成 `SET SESSION TRANSACTION READ ONLY` 供 Router 分流 | 读语义照样可能落到延迟副本，"发布后立刻读"读到旧数据；用最小改动换来产品行为回退 | 否 |
| D 直连主库、不等 Router | 立即可用 | 绕开系统级读写分离这一前提，主库故障切换时应用失联；把运维拓扑写死进应用 | 否（但本机无 Router 时作为验证载体临时使用，见后果） |

## 后果

- 正面：错误端点从"静默只读降级"变成启动期 `IllegalStateException`；端到端负向实测 `exit=1`、`Started Application` 命中 0、1290 不再暴露给用户；端到端正向（指 3307）探测行 `port=3307 server_id=1` + Flyway v3 + `GET /api/posts` 200，并验证主库写入 → 应用立刻读到 → 2 秒内从库回放 → 从库直写被 1290 拒。后端 `mvn -o -B test` 676 绿（含 4 条守卫单测：H2 跳过 / 只读必拒 / 可写放行 / 仅 `read_only` 也拒）。
- 代价（明确承认的取舍）：读吞吐不随副本数扩展，Router 的 6447 目前无人使用；若主库读压力上升，扩展要改架构而不是改配置。
- 未来什么信号出现时应重新评估：出现实测的读延迟或主库 QPS 瓶颈数据；新增可容忍 N 秒延迟的读场景（导出、报表、历史浏览）；Router 部署到位且 6447 可连——届时先加探测确认落点，再按场景粒度决定是否局部引入只读路径，而非全局切换。
- 本环境偏差（如实登记）：Router 本体无法安装，故被验证的是"应用对只读节点的判定"，不是 Router 的路由行为；一主一从是本机临时基础设施，从库的 `super_read_only` 由运行时 `SET GLOBAL` 设置、进程重启即失效。
