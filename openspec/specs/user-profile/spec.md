# user-profile Specification

## Purpose

对外提供当前用户的资料读写与他人公开主页的只读能力：本人侧是在登录状态下读取并整体替换资料、改名、整批替换兴趣标签，他人侧是匿名按 handle 读取只含公开字段的档案，另有一份匿名可读的两级兴趣标签字典。本能力规定四件事——两枚公开身份的职责切分（展示名可重复、寻址标识全站唯一且大写归一判重，ADR-0014）、私有面与公开面各自的认证边界与失败合流口径（写侧一律要求登录且三条 PUT 各自独立判定、未登录访问私有页是页内门禁而非重定向或 404、改名超频只以 `Retry-After` 表达）、前端呈现的诚实性约束（区块各自仲裁使局部失败不吞已渲染内容、可空字段缺失只减少呈现项而绝不补默认值、保存反馈表现为界面自身变化且失败不丢用户输入）、以及本能力作为新包 MUST 与契约登记、出参守卫白名单和安全链放行同批生效。它对认证域对外视图 `UserPublic` 的键集零改动，这句本身就是这条边界的显式声明。

## Requirements

### Requirement: 用户资料以独立能力面对外表达且认证域对外视图零变化

系统 SHALL 以新增的具名视图 `ProfileView`（本人视角）与 `ProfilePublicView`（他人视角）表达用户资料，MUST NOT 改动认证域对外视图 `UserPublic` 的键集、`contracts/auth.openapi.yaml` 及其锁值。

#### Scenario: 认证面对外键集不变

- **WHEN** 运行认证视图键集守卫与契约锁测试
- **THEN** `UserPublic` 仍逐字为 `id, email, status, createdAt`，`auth` 契约锁值与端点计数断言全部原样通过

#### Scenario: 两份资料视图的键集各自钉死且差集固定

- **WHEN** 逐键比对 `ProfileView` 与 `ProfilePublicView` 的字段名集合
- **THEN** 两份视图的键集各自与契约逐字一致，私密与派生字段的差集仅出现在 `ProfileView` 一侧，其余键两份都有

#### Scenario: 公开视图的可空字段键必出值可为 null

- **WHEN** 某账号未设置简介与头像
- **THEN** `ProfilePublicView` 响应体内 `bio` 与 `avatar_key` 两键仍在场、值为 `null`，MUST NOT 省略键

### Requirement: 展示名可重复而寻址标识全站唯一

系统 SHALL 允许任意多个账号使用相同 `nickname`，并 SHALL 对 `handle` 施以全站唯一约束；`handle` 在写入前 MUST 归一为小写，MUST 匹配 `^[a-z0-9_]{4,15}$`。

#### Scenario: 两个账号取同一展示名成功

- **WHEN** 两个不同账号先后把 `nickname` 设为同一个字符串
- **THEN** 两次写入都成功，两条资料的展示名相同且各自的 `handle` 不受影响

#### Scenario: handle 已被占用是字段级冲突而非整页错误

- **WHEN** 用户提交一个已属于他人且仍存活的 `handle`
- **THEN** 响应为 409 且 `error` 码逐字为 `HANDLE_TAKEN`，界面把冲突标在 handle 输入框（该字段 `aria-invalid` + 一条字段级提示），MUST NOT 呈现整页错误、MUST NOT 渲染后端 `detail` 原文

#### Scenario: 大写输入归一后判重

- **WHEN** 用户提交 `Alice_01` 而库内已有 `alice_01`
- **THEN** 写入被判为冲突而 NOT 产生第二条记录；归一后合法的提交以小写形式落库

#### Scenario: 形态非法的 handle 一次只报一个字段

- **WHEN** 提交的 `handle` 含连字符或长度越界
- **THEN** 响应为 400 且体为 `{"errors":{"handle":"<中文文案>"}}`，`errors` 至多一键，界面只标 `aria-invalid` 不显示后端文案

### Requirement: 资料写侧一律要求登录且三条 PUT 各自独立判定

系统 SHALL 要求 `PUT /api/me/profile`、`PUT /api/me/handle`、`PUT /api/me/interests` 三者各自独立成立：凭据不可用即在进入 handler 前 401（MUST NOT 细分成因），任一动作失败 MUST NOT 影响另两者已提交的结果。

#### Scenario: 匿名写入统一 401 单一文案

- **WHEN** 无 `authorization` 头、前缀非 Bearer、令牌值为空、认证接缝未装配、令牌不存活这五种情形分别发起任一 PUT
- **THEN** 五者响应完全一致：401、体键序 `["error","detail"]`、`detail` 逐字为既有的缺少或无效令牌文案，MUST NOT 按成因分档

#### Scenario: 整批替换兴趣标签幂等

- **WHEN** 同一用户以同一标签集合连续两次调用 `PUT /api/me/interests`
- **THEN** 两次响应相同、`user_interest` 行数不变，重复调用不产生重复行

#### Scenario: 改昵称失败不覆盖已成功的 handle

- **WHEN** 用户先成功设置 handle，随后一次昵称提交因超频被拒
- **THEN** 昵称输入保持不变、handle 的已提交值仍为真，两条状态互不覆盖

### Requirement: 改名频率限制只以 Retry-After 表达

系统 SHALL 在 `nickname` 七天内超过两次或 `handle` 三十天内超过一次时拒绝写入并返回 429，且该响应 MUST 携带 `Retry-After`；系统 MUST NOT 另开锁定字段，客户端计算等待时长 MUST 只读该响应头。

#### Scenario: 超频返回 429 且必带 Retry-After

- **WHEN** 触发昵称或 handle 的频率上限
- **THEN** 响应为 429 且存在 `Retry-After` 头，值为不小于 1 的秒数

#### Scenario: 界面倒计时只信响应头

- **WHEN** 客户端收到该 429
- **THEN** 提交按钮进入禁用并在按钮下方给一句倒计时文案，秒数取自 `Retry-After`，文案 MUST NOT 出现窗口天数或配额数字，也 MUST NOT 出现该错误码字符串

### Requirement: 他人公开主页按 handle 寻址、只出公开字段且匿名可读

系统 SHALL 通过 `GET /api/users/{handle}` 公开返回 `ProfilePublicView`，匿名请求 MUST NOT 返回 401；不存在或形态非法的 handle MUST 走「不可寻址」口径而非空态。

#### Scenario: 不存在的主页是真 404 且不可寻址

- **WHEN** 请求一个库内不存在的 handle
- **THEN** 上游回 404 且体为两键 `{error, handle}`（回显值截断至 64 码点），前端呈现域内 `not-found`（目录句子 + 可达的返回入口），响应 body MUST NOT 含字符串 "404"

#### Scenario: 匿名访客照常读到公开资料

- **WHEN** 无任何凭据请求一个存在的 handle
- **THEN** 返回 200 与公开视图，页面所有区块可 `ok`，MUST NOT 出现门禁或登录提示（公开主页本身不因未登录而失败）

### Requirement: 展示名解析有唯一降级链且以码点度量

系统 SHALL 在唯一的实现位置按 `nickname` → 邮箱掩码标签 → `handle` 的顺序解析展示名；所有长度校验 MUST 以 Unicode 码点为度量口径。

#### Scenario: 昵称为空时不显示 null 也不显示邮箱

- **WHEN** 渲染一条 `nickname` 为 `null` 的资料
- **THEN** 展示位显示邮箱掩码标签（本地部分前 3 码点 + 掩码后缀），MUST NOT 出现 `null`、空串或完整邮箱地址

#### Scenario: 同一作者在两处显示同一串

- **WHEN** 同一个昵称为空的作者分别出现在个人中心与条目作者位
- **THEN** 两处显示的展示串逐字相同，MUST NOT 出现两套作者标识

#### Scenario: 中文与 emoji 按码点计数

- **WHEN** 昵称含非 BMP 字符并处在长度边界上
- **THEN** 通过与否由码点数决定（`Array.from(s).length` 口径），MUST NOT 按 UTF-16 长度判定

### Requirement: 私有页在未登录时呈现为页内门禁而非重定向或 404

系统 SHALL 在客户端确认「已解析完访问态且无令牌」时为 `/me` 与 `/me/edit` 呈现页内登录门禁；MUST NOT 重定向、MUST NOT 返回 404、MUST NOT 隐藏表单，且服务端渲染首帧 MUST NOT 闪现该门禁。

#### Scenario: 门禁呈现而不隐藏入口

- **WHEN** 客户端解析完成且令牌为空时访问 `/me`
- **THEN** 呈现门禁外框（标题 + 原因 + 指向登录页的链接，链接可点区域不小于 44px），入口按钮在场但不可点并说明原因

#### Scenario: 编辑页表单照常渲染只是保存不可点

- **WHEN** 未登录访问 `/me/edit`
- **THEN** 全部字段照常渲染并可编辑，仅保存按钮禁用并说明原因；以回车或程序化提交绕过禁用时，提交处理函数仍有第二道闸门拒绝发出请求

#### Scenario: 服务端渲染首帧不闪门禁

- **WHEN** 客户端尚未解析出访问态（服务端渲染期与首个水合帧）
- **THEN** 呈现骨架而 NOT 门禁，MUST NOT 出现「请先登录」类文案的闪现

### Requirement: 页面区块各自仲裁且局部失败不吞已渲染内容

系统 SHALL 按「链路不可用 → 会话失效 → 无权 → 不存在 → 部分缺失 → 空 → 正常」的固定优先级为每个区块独立判定主态，一个区块失败 MUST NOT 使整页抛错或撤除其他区块已渲染内容。

#### Scenario: 上游不可达显示链路失败而非业务态

- **WHEN** 某区块取数得到 502 且体为 `{"error":"backend unavailable"}`，或取数抛出传输错误
- **THEN** 该区块呈现骨架的失败形态（撤除脉冲动画、`aria-busy` 键整体缺席）加一条链路不可用的区块级提示，其余区块照常，MUST NOT 把它映射成未登录或空态

#### Scenario: 续拉失败只出一条提示并保留第一页

- **WHEN** 「我的帖子」或「我的收藏」的续拉请求失败
- **THEN** 撤掉滚动哨兵，尾部只出现一条失败提示与一个手动重试入口（MUST NOT 每页一条），第一页内容留在原位

#### Scenario: 链路不通不得被判成未登录

- **WHEN** 携带有效令牌的用户在链路不通时打开 `/me`
- **THEN** 页面呈现链路不可用而 NOT 登录门禁；若实现把传输错误漏进身份分支，该判据转红

### Requirement: 可空字段缺失只减少呈现项且绝不补默认值

系统 SHALL 在字段缺失时使该项整行或整段缺席，MUST NOT 补 `0`、`NaN`、假时间或占位容器，MUST NOT 让单条脏数据使整块列表失败。

#### Scenario: 简介缺失不留空容器

- **WHEN** `bio` 为 `null`
- **THEN** 简介整段不渲染，MUST NOT 出现空段落或占位框

#### Scenario: 计数缺键整位缺席

- **WHEN** 统计位所需的计数键不在响应里
- **THEN** 该统计位整体缺席，MUST NOT 显示 `0`；schema MUST NOT 对该键使用 `.optional()` 或 `.default(0)`

#### Scenario: 脏项丢弃而其余照常

- **WHEN** 列表响应中混入一条契约违规的条目
- **THEN** 该条被逐项校验丢弃并计入告警日志，其余条目照常渲染，整块不失败

### Requirement: 保存的反馈是界面自身变化且失败不丢用户输入

系统 SHALL 在写请求在途时禁用提交控件并切换其标签为进行时，MUST 用成功响应体整体覆盖本地态而不做本地合并，MUST NOT 呈现成功提示，失败时 MUST NOT 清空或回滚用户输入。

#### Scenario: 提交中不可重复提交

- **WHEN** 用户在保存进行期间连续再次触发提交
- **THEN** 只有第一次请求发出，按钮处于禁用且标签为进行时

#### Scenario: 成功无提示、失败保留输入

- **WHEN** 保存分别成功与遇到 502
- **THEN** 成功时界面按响应体更新且无任何成功提示或撤销条；失败时出现一条区块级失败提示与诊断参考号，全部输入值原样保留、不回滚成服务端旧值

### Requirement: profile 域的失败形态在归一层有可分辨分支且认证域档位不外溢

系统 SHALL 在进入页面之前具备把 profile 域失败形态归为不同目录档位的能力，且 MUST NOT 把认证域错误码写入用户面提示目录。

#### Scenario: handle 冲突归为字段级校验

- **WHEN** 归一层收到 409 且 `error` 为 `HANDLE_TAKEN`
- **THEN** 产出字段级校验档并把字段键定位为 `handle`，MUST NOT 落通用失败

#### Scenario: 令牌失效按未登录呈现而不新增目录档

- **WHEN** 请求返回 401 且 `error` 为 `UNAUTHENTICATED`
- **THEN** 界面呈现与未登录完全一致的状态，MUST NOT 新增提示档位；把 `UNAUTHENTICATED` 写进提示目录文件的改动使文案目录守卫转红

#### Scenario: 配置事故型空体 403 留可查证据

- **WHEN** 响应为 403 且响应体去空白后为空串
- **THEN** 用户仍只看到通用失败，但实现侧记录一条标明该形状为安全链放行缺项的日志（用户侧 MUST NOT 出现任何诊断细节）

#### Scenario: 框架默认错误体不得被解析

- **WHEN** 响应体含 `timestamp` 与 `path` 且无 `detail`
- **THEN** 归为通用失败，实现 MUST NOT 尝试解析或渲染其中的任何字段

### Requirement: 新契约、守卫登记与安全放行三处同批生效

系统 SHALL 要求新增端点的契约条目、出参白名单登记与安全链放行在同一次变更内齐备，缺任一处即判违例。

#### Scenario: 契约缺锁值即判红

- **WHEN** 新增 `contracts/user-profile.openapi.yaml` 而未同步 `contracts/contract.lock` 与域内锁值常量
- **THEN** 契约锁清单守卫判红，`contracts/index.md` 未重生成时总览守卫亦判红

#### Scenario: 新包出参未登记即判红

- **WHEN** `com.example.app.userprofile` 的出参未进架构守卫白名单
- **THEN** 全仓出参守卫判红；修复动作 MUST 是登记，任何放宽豁免面的改动同样被判红

#### Scenario: 匿名公开端点漏放行必须被发现

- **WHEN** 安全链未补 `/api/users/**` 的匿名放行行
- **THEN** 一条匿名公开读的 HTTP 判据转红（表现为空体 403），MUST NOT 以「前端看起来正常」通过验收

### Requirement: 兴趣标签字典匿名可读、整表以裸数组输出且两级结构只靠出现序表达

系统 SHALL 通过 `GET /api/interest-tags` 匿名返回整张兴趣标签字典：响应体是 JSON 数组本身，MUST NOT 套 `{items: […]}` 之类外壳；每个条目 MUST 恰含 `id`、`name`、`parent_name` 三键，一级条目的 `parent_name` 为 `null`、二级条目的该值是父级条目的 `name` 而不是父级 id。本端点 MUST NOT 提供查询参数、分页或截断档位。

#### Scenario: 匿名访客拿到的是裸数组而不是外壳

- **WHEN** 无任何凭据请求 `GET /api/interest-tags`
- **THEN** 返回 200 且顶层就是数组本身，每个条目恰为 `id, name, parent_name` 三键且 `name` 非空白；给字典顺手套外壳会使按裸数组解码的消费侧整块空态，因此「有 items 或本身就是数组」这种合取判据 MUST NOT 作为验收口径

#### Scenario: 二级条目紧跟属于自己的那个一级条目

- **WHEN** 按响应数组顺序逐项检查 `parent_name`
- **THEN** 第一个条目是一级条目，任一二级条目的 `parent_name` 恰等于紧邻在它前面那个一级条目的 `name`（序错则二级漂到别组下面而一个键都不会少），一级组数不少于 6、整表行数落在 24 至 36 之间且一次请求即得全集，同层按 `sort` 升序；消费侧按该序顺序分组渲染，MUST NOT 自行重排

#### Scenario: 字典条目与本人资料里的兴趣条目逐字同形

- **WHEN** 某账号保存至少一个兴趣标签后，分别读字典与本人资料视图中的 `interests`
- **THEN** 两处条目的键集逐字相同，消费侧 MUST 用同一份条目描述解码两者，MUST NOT 为字典另立一套形状
