# tasks/ — 任务编排与执行状态

定位：`openspec/changes/<id>/tasks.md` 是**计划内**的分步清单（做什么）；本目录管**跨清单**的调度状态（现在该做什么、做到哪了、下一步给谁）。两者以 change id 互相引用，不重复内容。

```text
tasks/
├── README.md      # 本文件：编排规则
├── backlog.md     # 未排期工作项收口（想法先落纸，不占大脑/上下文）
└── sessions/      # 会话检查点：跨会话交接的接力棒
    └── YYYY-MM-DD-<change-id>.md
```

## 规则

1. **单一在途**：同一时间只有一个变更处于 apply（见 `openspec/changes/README.md`）。backlog 条目升级为 change 时才进 `openspec/changes/`。
2. **检查点三写**：长任务暂停前必写；上下文用到约七成必写；换人/换会话必写。内容 = 在哪个 task 的哪一步、已试且失败的路径（防止重蹈）、下一步的确切第一个动作、关键文件的当前状态。
3. **检查点命名** `YYYY-MM-DD-<change-id>.md`，完成后不删除（会话历史也是考古材料），但可季度压缩进 archive。
4. **backlog 卫生**：每条一行到五行的要点；被 apply 中的变更顺带解决就删掉并注明 change id。防止变成第二真相源：backlog 里不放需求细节，细节等开 change 时写进 proposal。

## 与工具原生任务列表的关系

若你的 AI 工具自带任务/todo 列表（如 Claude Code 的 Task 工具），会话内可直接使用它做细粒度跟踪——它是易失的；本目录的 markdown 是持久的。**会话结束前把值得保留的状态落到检查点文件**，这是两者的交接协议。
