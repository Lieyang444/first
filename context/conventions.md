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

## 语言与语气

文档中文、代码英文；文档风格：短句、表格优先、每个目录一份不超过 100 行的 README。
