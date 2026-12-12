# 0003 - 任务字段校验手写，不引入 validation starter

- 状态：accepted
- 日期：2026-12-12
- 关联：openspec/changes/archive/2026-12-12-add-task-management/（design.md D-2、D-3）

## 背景

需求要求"创建时校验 title 长度，少于 10 个字符返回明确的验证错误"。Spring 生态的常规做法是加 `spring-boot-starter-validation` 后用 `@Size`/`@NotBlank` 注解。但本仓库当前只有 `spring-boot-starter-webmvc` 与 `starter-test` 两个依赖，且需求同时要求错误信息可读、能指明字段与实际字符数。护栏 7 规定引入依赖须给出理由与备选。

## 决策

我们决定在 `TaskRules` 里手写全部四条规则（标题长度、优先级枚举、日期格式、标签数量与长度），失败统一抛 `TaskFieldException`，由包内 `TaskApiAdvice` 映射为 400 的 `{errors:{字段:文案}}`；不引入 `spring-boot-starter-validation`。

## 备选方案

| 方案 | 优点 | 缺点 | 结论 |
| --- | --- | --- | --- |
| A（选定）手写规则 + 自定义异常 | 零依赖；文案完全可控，可精确到"至少 10 个字符，当前 8 个"；创建与更新天然共用同一套代码 | 校验代码自己写自己测 | 选 |
| B validation starter | 声明式、规则多了以后省代码 | 新增一整个校验实现；中文文案与"当前字符数"仍要自定义 `MessageInterpolator` 与占位符；PATCH 场景下注解无法表达"未出现的字段不校验" | 否 |

## 后果

- 正面：400 响应只有一种形状且文案可测（测试直接断言文案含下限值与实际字符数）；同一套规则被 POST 与 PATCH 复用，不会出现两端校验分叉。
- 代价（明确承认的取舍）：规则条数增长时手写成本上升，校验逻辑本身也需要测试覆盖（已落在 `TaskRulesTest`）。
- 未来什么信号出现时应重新评估：字段规则超过约十条、需要国际化文案、或出现大量同构 DTO 校验时，再评估引入 bean validation——届时按护栏 7 另开 change。
