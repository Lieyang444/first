# toolchain — delta

## ADDED Requirements

### Requirement: 本地启停命令如实报告实际效果

`make dev-up` 与 `make dev-down` 的输出 SHALL 与其造成的实际效果一致。凡脚本宣称某一状态已经成立（服务已停止、服务已启动、正在使用某一构建物），脚本 MUST 已经复核过支撑该宣称的事实（端口监听状态、HTTP 探活结果、构建物内容）；当该事实无法复核时，脚本 MUST 降级为 WARN 或 FAIL，MUST NOT 输出成功措辞或以退出码 0 结束。

本要求针对的失效模式是**谎报成功**而非报错：报错会让人在原地停下，谎报成功会让人带着假前提继续走。判据只落在"输出与实况一致"，不规定脚本采用何种内部机制达成。

#### Scenario: 端口未释放时不得宣布已停止

- **WHEN** 运行 `make dev-down` 时目标端口（后端 8080 或前端 3000）仍有监听者，无论脚本此时是否持有可用的 pid 记录
- **THEN** 脚本 MUST NOT 输出"已全部停止"或"未在运行"这类表示已停的措辞作为最终结论，且退出码 MUST NOT 为 0；脚本 MUST 指明该端口仍被占用并给出不误杀他人的下一步（查归属，或显式 `--force`）

#### Scenario: 重复执行不得把谎报洗成成功

- **WHEN** 第一次 `make dev-down` 因端口仍被占用而失败后，紧接着第二次运行 `make dev-down`
- **THEN** 第二次执行 MUST 仍复核端口，并因端口仍被占而再次报失败与非 0 退出码；MUST NOT 因"已无状态记录"而报"未在运行"并退 0

#### Scenario: 定位句柄在进程可能存活时不得销毁

- **WHEN** pid 记录中的进程经归属复核（命令行是否命中本项目特征）不能确认属于本项目，而该服务端口仍被占用
- **THEN** 脚本 MUST 保留该 pid 文件不作删除，并 WARN 说明归属无法确认，以保留后续按 pid 安全终止的能力；仅当端口确认空闲（进程确已消失）时，MUST 清理该陈旧状态并继续按幂等成功处理

#### Scenario: 选用 boot jar 前复核其新鲜度

- **WHEN** `make dev-up` 选择以 `backend/target/backend-*.jar` 启动后端
- **THEN** 脚本 MUST 比较该 jar 内嵌的 `BOOT-INF/classes/application.yml` 与 `backend/src/main/resources/application.yml` 的内容，二者不一致时 MUST 打印 WARN 指明构建物内嵌配置落后于源码并建议先 `make build`；比较本身 MUST NOT 联网，MUST NOT 因 jar 与源文件的修改时间差异而作出判定（Maven 可重现构建会把 jar 内条目时间归零，mtime 在本仓库不可用作新鲜度判据）
