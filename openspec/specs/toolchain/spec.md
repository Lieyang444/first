# toolchain

## Purpose
为开发者（含 AI 助手）提供可复现、非交互的前后端构建命令面，使任何新克隆环境都能用统一命令完成安装、检查、测试、构建与本地联调。

## Requirements
### Requirement: 可复现的前后端构建命令面
系统 SHALL 通过根目录 Makefile 提供覆盖前后端两端的非交互命令（setup/lint/typecheck/test/build/run），使新克隆环境经 `make setup && make build && make test` 达到可运行状态。

#### Scenario: 后端从零到绿灯
- **WHEN** 在装有 JDK 21+ 与 Maven ≥ 3.9 的环境运行 `mvn -f backend/pom.xml test`
- **THEN** Spring Boot 4 应用的全部测试通过，退出码 0

#### Scenario: 前端从零到绿灯
- **WHEN** 在装有 Node ≥ 20.9 的环境依次运行 `npm install`、`npm test`、`npm run build`（于 frontend/）
- **THEN** 测试通过且产出 `.next/` 构建物（Next.js 16 / Turbopack），退出码均为 0

#### Scenario: 一键并行开发
- **WHEN** 运行 `make dev-backend` 与 `make dev-frontend`
- **THEN** 后端监听 8080、前端 Next.js dev server 监听 3000，且前端页面经 `/api`（Route Handler 薄 BFF 服务端转发）可调用到后端接口

### Requirement: 双端版本由各自清单锁定
后端依赖版本 SHALL 由 `backend/pom.xml`（parent 版本 + Boot BOM）管理，前端依赖版本 SHALL 由 `frontend/package.json` + lockfile 管理；两端互不引用，升级各自独立成 change。

#### Scenario: 前端升级不触碰后端
- **WHEN** 仅修改 `frontend/package.json` 中依赖版本并重新 `npm install`
- **THEN** 后端构建与测试不受影响，`mvn -f backend/pom.xml test` 仍为绿灯

### Requirement: 本地启停命令如实报告实际效果

`make dev-up` 与 `make dev-down` 的输出 SHALL 与其造成的实际效果一致。凡脚本宣称某一状态已经成立（服务已停止、服务已在某端口就绪、正在使用某一构建物），脚本 MUST 已经复核过支撑该宣称的事实（端口监听状态、HTTP 探活结果、构建物内容）。判据只落在"输出与实况一致"，不规定脚本采用何种内部机制达成。

本要求针对的失效模式是**谎报成功**而非报错：报错会让人在原地停下，谎报成功会让人带着假前提继续走。

支撑"已停止""已就绪"这类状态宣称的事实**不可复核**时（例如本机缺 `ss`/`lsof`，端口是否空闲无法判定），脚本 MUST 以 FAIL 退出且退出码非 0，MUST NOT 输出成功措辞，也 MUST NOT 清理 pid/marker 状态记录。这条口径与启动侧对齐：同一份探测不确定性在 `make dev-up`（`require_port_free`）里表现为拒绝启动，停止侧 MUST NOT 比启动侧更宽松——宽松的一侧恰好是"声称已停止"那一侧。

构建物**新鲜度**检查是刻意附加的观测项，不参与启停成败判定：当该检查自身无法执行（本机缺 `unzip`、所选 jar 内无该配置条目、临时文件创建失败）时，脚本 MUST 降级为一行 WARN 后继续启动且 MUST NOT 使 `make dev-up` 失败（启停脚本的可用性优先于检查完备性），但 MUST NOT 据此宣称该构建物是新鲜的。

#### Scenario: 端口未释放时不得宣布已停止
- **WHEN** 运行 `make dev-down` 时目标端口（后端 8080 或前端 3000）仍有监听者，无论脚本此时是否持有可用的 pid 记录
- **THEN** 脚本 MUST NOT 输出"已全部停止"或"未在运行"这类表示已停的措辞作为最终结论，且退出码 MUST NOT 为 0；脚本 MUST 指明该端口仍被占用并给出不误杀他人的下一步（查归属，或显式 `--force`）

#### Scenario: 重复执行不得把谎报洗成成功
- **WHEN** 第一次 `make dev-down` 因端口仍被占用而失败后，紧接着第二次运行 `make dev-down`
- **THEN** 第二次执行 MUST 仍复核端口，并因端口仍被占而再次报失败与非 0 退出码；MUST NOT 因"已无状态记录"而报"未在运行"并退 0

#### Scenario: 定位句柄在进程可能存活时不得销毁
- **WHEN** pid 记录中的进程经归属复核（命令行是否命中本项目特征）不能确认属于本项目，而该服务端口仍被占用
- **THEN** 脚本 MUST 保留该 pid 文件不作删除，并 WARN 说明归属无法确认，以保留后续按 pid 安全终止的能力；仅当端口确认空闲（进程确已消失）时，MUST 清理该陈旧状态并继续按幂等成功处理

#### Scenario: 端口状态不可判定时按未停止处理
- **WHEN** `make dev-down` 复核端口时本机缺少可用探测工具（`ss` 与 `lsof` 均不存在），端口是否空闲无法判定
- **THEN** 脚本 MUST 打印 FAIL 并以非 0 退出，MUST NOT 输出"未在运行""已释放""已全部停止"任一措辞，MUST NOT 删除该服务的 pid/marker 记录，并 MUST 给出让检查可执行的处置（装 `iproute2` 或 `lsof` 后重跑）

#### Scenario: 选用 boot jar 前复核其新鲜度
- **WHEN** `make dev-up` 选择以 `backend/target/backend-*.jar` 启动后端
- **THEN** 脚本 MUST 比较该 jar 内嵌的 `BOOT-INF/classes/application.yml` 与 `backend/src/main/resources/application.yml` 的内容，二者不一致时 MUST 打印 WARN 指明构建物内嵌配置落后于源码并建议先 `make build`；该 WARN MUST NOT 拦截启动；比较本身 MUST NOT 联网，MUST NOT 因 jar 与源文件的修改时间差异而作出判定（Maven 可重现构建会把 jar 内条目时间归零，mtime 在本仓库不可用作新鲜度判据）；WARN 措辞 MUST NOT 暗示该检查能判断 Java 代码是否陈旧
