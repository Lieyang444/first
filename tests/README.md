# tests/ — 测试

```text
tests/
├── unit/         # 快速回路（L2，目标 < 30s）：镜像 src 结构
│   └── <module>/test_<name>.<ext>
└── integration/  # 提交前回路（L3）：跨模块与外部边界
```

约定（细则见 `context/conventions.md` 与 TDD 技能）：

- 测试与被测代码同一个 change 提交，且测试先行。
- 测试名/注释引用 spec 的 Scenario 名，形成"规格 ↔ 测试"双向可追溯。
- 确定性强制：无 sleep、无真实网络时钟、无共享可变状态；不稳定测试按 bug 处理。
- 集成测试自备 fixture 与清理，可单独运行单个文件。
