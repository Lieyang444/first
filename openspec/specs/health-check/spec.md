# health-check

## Purpose
为开工前提供一键健康闸门：对目录结构、Makefile 命令面与在途变更四件套逐项体检，以退出码表达总体结论，并区分阻塞（FAIL）与可容忍告警（WARN）。

## Requirements

### Requirement: 一键健康探针
系统 SHALL 提供 `make healthcheck` 命令，对目录结构、命令面与在途变更完整性进行逐项检查，并以退出码表达总体结论。

#### Scenario: 项目健康时通过
- **WHEN** 在结构完整、关键文件齐全的仓库上运行 `make healthcheck`
- **THEN** 输出每个检查项的 `OK` 行与汇总行，进程退出码为 0

#### Scenario: 结构缺失时报错定位
- **WHEN** 任一必需目录或文件缺失时运行 `make healthcheck`
- **THEN** 输出至少一行 `FAIL`/`MISSING`，包含缺失项的路径，进程退出码为 1

#### Scenario: 在途变更四件套不完整时报警
- **WHEN** `openspec/changes/` 下存在缺少 `tasks.md` 的变更目录
- **THEN** 输出指明该 change id 的 `FAIL` 行，进程退出码为 1

### Requirement: 非阻塞告警
健康探针 SHALL 区分 FAIL（阻塞）与 WARN（不阻塞）：可容忍的骨架期状态（如占位 target）只产生 WARN 且退出码保持 0。

#### Scenario: 占位 target 产生 WARN 不失败
- **WHEN** Makefile 中某注册 target 尚未实现（仅 TODO 占位）
- **THEN** 输出 `WARN` 行说明该 target 待实现，且退出码为 0
