# auth-session-ui (delta)

## ADDED Requirements

### Requirement: 认证域调用只经同源转发层且转发层先于页面取数

`frontend/src/app/api/auth/**` 下 SHALL 为 `design.md` §2.1 端点表第 1–11 行的每一条用户面端点各存在一个 Next.js Route Handler，且其交付顺序 SHALL 早于任何消费它的页面取数逻辑。转发层 SHALL 只做出站转发、超时与上游不可达的状态码兜底，SHALL NOT 改写上游响应体或状态码。前端页面的浏览器执行路径 SHALL NOT 以绝对上游地址（`BACKEND_URL` 直连、或任何带主机与端口且含 `:8080` 的地址）发起对认证端点的调用，SHALL NOT 依赖后端提供任何 CORS 许可。

#### Scenario: 页面侧出现绝对上游地址即判违例

- **WHEN** 静态扫描 `frontend/src` 中所有非 `src/app/api/**` 文件的源码文本，检索带主机与端口的上游地址形态（`:8080` 或 `BACKEND_URL`）
- **THEN** 零命中；把任一条认证调用改为绝对上游地址后该判据转红

#### Scenario: 认证端点的转发层逐字节透传上游状态码与响应体

- **WHEN** 以 mock 上游分别返回 `201` 带 `UserPublic` 体、`409` 带 `EMAIL_TAKEN` 错误体、`422` 带 `WEAK_PASSWORD` 错误体，请求对应的同源 `/api/auth/**` 路径
- **THEN** 转发层返回的状态码与上游逐字节相等，响应体与上游逐字节相等（不做键增删、不做字段改名、不注入包装信封），`content-type` 透传并在上游缺失时兜底为 `application/json`

#### Scenario: 转发层缺席时页面取数路径不可达

- **WHEN** 删除 `frontend/src/app/api/auth/login/route.ts` 而保留登录页
- **THEN** 登录页对 `/api/auth/login` 的调用不再能抵达后端（Next 侧无该路由），且该缺陷由一条"每条用户面端点都存在对应转发层文件"的静态用例判红，而非静默退化为直连上游

### Requirement: 表单校验的最终判定归属服务端且本地校验不阻断请求

认证相关表单 SHALL 以服务端响应为字段合法性的最终判定。前端 MAY 提供即时提示，但 SHALL NOT 因本地校验未通过而阻止请求发出——对任意一组能被服务端拒绝的值，提交路径 SHALL 实际发出一次请求。前端 SHALL NOT 依据契约中口令长度相关的关键字（`minLength`/`maxLength`）或任何本地长度规则对口令做提交前校验，口令合法性 SHALL 一律由服务端 `WEAK_PASSWORD` 判定结果表达。

#### Scenario: 短口令由服务端判定而非本地拦下

- **WHEN** 在注册表单提交一个 8 个字符的口令并点击提交
- **THEN** 一次 `POST /api/auth/register` 请求实际发出（断言 fetch 被调用一次），界面呈现的失败原因是服务端返回的 422 `WEAK_PASSWORD` 映射文案，而不是任何本地自造的口令长度文案

#### Scenario: 空值提交仍抵达服务端

- **WHEN** 邮箱输入框为空时点击登录提交
- **THEN** 请求实际发出并由服务端以 422 `INVALID_PAYLOAD` 应答，界面按该码呈现提示；把提交改为"本地先行 return"则本判据转红

#### Scenario: 字段错误定位到对应控件

- **WHEN** 服务端对注册请求返回 422 且错误语义指向口令字段
- **THEN** 提示节点通过 `aria-describedby` 关联到口令控件，邮箱输入框不被标记为错误，且用户已输入的邮箱值未被清空

### Requirement: 注册与邮箱验证闭环不建立隐式会话

注册成功（201）SHALL 使界面进入"待验证"引导，SHALL NOT 自动建立已登录会话。邮箱验证 SHALL 以用户手工提交的 `code` 完成；验证成功（204）后 SHALL 呈现可登录状态。重发验证邮件 SHALL 恒以 202 应答且界面反馈 SHALL 与邮箱是否存在无关。

#### Scenario: 注册成功不自动登录

- **WHEN** `POST /api/auth/register` 返回 201
- **THEN** 界面呈现"已注册，请验证邮箱"的引导并保留该邮箱值，客户端认证态不进入已登录，且不发起来自 `GET /api/auth/me` 的会话恢复调用

#### Scenario: 邮箱占用不泄露占用性质且不清空输入

- **WHEN** 注册返回 409 `EMAIL_TAKEN`
- **THEN** 邮箱字段呈现"该邮箱不可用"类提示（按 `EMAIL_TAKEN` 单源文案），已输入的邮箱与口令均保留，界面不出现该邮箱是否已验证、是否已删除的任何区分信息

#### Scenario: 验证码三种失败同形

- **WHEN** 分别以格式正确但不存在的、已过期的、已消费过的 `code` 提交 `POST /api/auth/verify-email`，三者均得到 401 `VERIFICATION_CODE_INVALID`
- **THEN** 三例界面提示逐字相同，界面不出现"已用过"与"不存在"的区分文案

#### Scenario: 重发验证邮件对存在性沉默

- **WHEN** 分别以已注册邮箱与从未注册邮箱提交 `POST /api/auth/verify-email/resend`，两者均得 202
- **THEN** 两例界面反馈逐字相同；若命中频控则得 429 并按 `Retry-After` 呈现等待

### Requirement: 登录响应按主体状态产出唯一界面映射

登录界面 SHALL 按 `design.md` §2.3 的状态码 × `error` 码映射产出界面状态，且该映射 SHALL 是单源：同一 `error` 码在任何认证端点上产生同一条文案。`active` SHALL 进入已登录态；`locked`（423 `ACCOUNT_LOCKED`）SHALL 呈现锁定态与剩余等待时间；`email_unverified`（403 `EMAIL_UNVERIFIED`）SHALL 呈现验证引导；凭据不符、主体不存在与主体已删除三例（401 `INVALID_CREDENTIALS`）SHALL 呈现同一条提示。423 SHALL NOT 被并入 401 的界面分档。

#### Scenario: 四态登录产出四种界面状态

- **WHEN** 分别以 `active`、`locked`、`deleted`、`email_unverified` 四账户提交各自正确的邮箱与口令
- **THEN** 依次得到已登录态、带 `Retry-After` 剩余秒数的锁定态、与"口令错误"逐字相同的失败提示、以及"请先验证邮箱"引导；四种界面状态互不相同且分别可断言

#### Scenario: 未知邮箱与错误口令不可分辨

- **WHEN** 以一个从未注册的邮箱提交登录（服务端 401 `INVALID_CREDENTIALS`），以及以已注册邮箱提交错误口令（同为 401 `INVALID_CREDENTIALS`）
- **THEN** 两次界面提示逐字相同，且提示内容不含邮箱存在性、账户状态或尝试次数的任何信息

#### Scenario: 锁定态呈现倒计时并在归零前禁用提交

- **WHEN** 登录返回 423 `ACCOUNT_LOCKED` 带 `Retry-After: 512`
- **THEN** 界面呈现"账户已临时锁定，请约 8 分钟后重试"类文案并显示剩余秒数，提交控件在剩余秒数归零前处于禁用态，且表单已输入的邮箱不被清空；把该响应渲染成与 401 相同的"登录失败"提示则本判据转红

#### Scenario: 423 锁定不等同于登出

- **WHEN** 一个已登录主体在某端点收到 423 `ACCOUNT_LOCKED`
- **THEN** 界面呈现锁定态而非未登录态，客户端 SHALL NOT 因此清除持久凭据；只有 401 类失败与显式登出才清除本地会话

### Requirement: 凭据保管满足与落点路线无关的不变式

无论凭据持久化介质最终取哪条路线（该裁决为 proposal.md 的 P-1，未在本规格锁定），认证凭据 SHALL 满足以下不变式：SHALL NOT 出现在请求 URL、查询串、URL fragment、`document.title` 或任何会被写入页面文本节点的渲染路径；SHALL NOT 出现在任何 `console` 调用参数、日志、埋点或错误上报载荷；SHALL NOT 出现在构建产物或版本控制文件中；SHALL NOT 在同一客户端存在第二份可独立生效的拷贝。后端响应的 `Set-Cookie` 头 SHALL 原样透传（当前后端不产该头）；转发层是否自行下发凭据 Cookie 由 P-1 裁决，本规格不作承诺。

#### Scenario: 凭据不出现在可被旁观的位置

- **WHEN** 完成一次成功登录，随后遍历当前 URL、渲染后的 DOM 文本、以及本用例内被调用的全部 `console.*` 参数
- **THEN** 三处均不含本次签发的 `access_token` 或 `refresh_token` 的任何子串

#### Scenario: 登出后凭据不可再生效

- **WHEN** 成功登出（204）后，客户端仍持有登出前的凭据值并尝试用它请求 `GET /api/auth/me`
- **THEN** 客户端认证态为未登录且界面无已登录痕迹；转发层若仍收到该凭据，其上游应答不为 200

#### Scenario: 幂等登出仍收敛为未登录

- **WHEN** 以无效 `refresh_token` 调用登出（后端恒 204）
- **THEN** 界面仍进入未登录态，且不呈现任何失败提示（后端 D-5 使登出对无效凭据也返回 204，把它渲染成失败会引入"凭据是否曾有效"的旁路信号）

### Requirement: 访问令牌过期经静默续期且并发失败只触发一次轮转

访问令牌失效时，一次受保护调用 SHALL 经 `POST /api/auth/refresh` 透明续期并重试一次原请求，界面 SHALL NOT 因该次过期而短暂呈现未登录态。同一时刻并发的多条 401 SHALL 至多触发一次轮转调用。续期 SHALL NOT 对 refresh 端点实现 429 退避分支（该端点无频控桶，429 不可达）。

#### Scenario: 过期访问令牌的透明续期

- **WHEN** 会话内已存储的 access 令牌已过期，用户触发一次 `GET /api/auth/me`，首轮得 401 `TOKEN_INVALID`，随后 refresh 得 200 新令牌对
- **THEN** 原请求以新令牌重试并得到 200，界面全程保持已登录态且未出现登录页或"登录已过期"提示

#### Scenario: 并发失效只轮转一次

- **WHEN** access 令牌失效时同时触发三条受保护调用，三者首轮均得 401
- **THEN** `POST /api/auth/refresh` 被调用恰一次，三条调用最终均得到 200；实现为每条 401 各发一次轮转时本判据转红（第二次轮转会因旧 refresh 已消费而失败）

#### Scenario: 续期失败按状态码分档收敛

- **WHEN** refresh 分别返回 401（`TOKEN_INVALID` 或 `INVALID_CREDENTIALS`）、403 `EMAIL_UNVERIFIED`、423 `ACCOUNT_LOCKED`
- **THEN** 前两例进入未登录态且清除本地凭据；423 进入锁定态且**不**清除本地凭据；403 进入验证引导且**不**清除本地凭据；三例均不发第二张登录表单以外的自动重试

### Requirement: 冷启动会话恢复不产生虚假反馈

页面冷启动（首次加载、刷新、新开标签）时，若客户端持有可续期凭据，界面 SHALL 先呈现恢复中状态而非未登录态。恢复成功 SHALL 呈现当前主体；恢复失败 SHALL 静默收敛为未登录态且 SHALL NOT 呈现任何错误提示或弹出任何通知。

#### Scenario: 刷新后恢复既有会话

- **WHEN** 已登录状态下刷新页面，恢复链路为 refresh 得 200 新令牌对、`GET /api/auth/me` 得 200
- **THEN** 恢复期间界面不出现登录表单与"未登录"文案，恢复完成后导航区呈现已登录态

#### Scenario: 无凭据与凭据失效均静默

- **WHEN** 冷启动时客户端无凭据，以及客户端持有已失效凭据（refresh 得 401）
- **THEN** 两种情形下界面均呈现未登录态，且两种情形下均未呈现任何错误提示节点；把凭据失效渲染成"登录已过期，请重新登录"类提示则本判据转红（该提示会在用户未做任何动作时凭空出现）

### Requirement: 错误码到界面文案的映射是单源且对未知码有兜底

`Error.error` 码到界面文案的映射表 SHALL 存在于单一文件，且该映射中的文案字面量 SHALL NOT 出现在该文件之外。映射 SHALL 覆盖 `design.md` §2.3 登记的全部 `error` 码。收到映射外的 `error` 码时 SHALL 呈现通用失败兜底文案。界面 SHALL NOT 读取 `WWW-Authenticate` 头来决定任何行为；重试与等待时机的判据 SHALL 限于状态码、`error` 码与 `Retry-After` 头。

#### Scenario: 文案字面量单源可执行断言

- **WHEN** 静态扫描 `frontend/src` 全部源码，检索映射表中每条文案的字面量出现位置
- **THEN** 每条字面量只出现在映射表所在文件；把任一条案复制进组件内联使用则本判据转红

#### Scenario: 未知错误码走兜底而非崩溃或原样回显

- **WHEN** 转发层透传回一个含映射表外 `error` 值（如 `FUTURE_CODE`）的错误体
- **THEN** 界面呈现通用失败兜底文案，不抛未捕获异常，且不同时把 `error` 原始值渲染进用户可见文案

#### Scenario: 不依赖 WWW-Authenticate

- **WHEN** 静态扫描 `frontend/src` 检索 `WWW-Authenticate`（大小写不敏感）
- **THEN** 零命中；且 mock 一个带该头的 401 响应时界面行为与不带该头时逐字一致

### Requirement: 后端不可达与频控与凭据失败在界面上三分

转发层把上游不可达与超时归一为 502 `{error:'backend unavailable'}`，该情形 SHALL 呈现独立于凭据失败的"服务暂不可用"提示，并 SHALL 保留用户已输入值且 SHALL NOT 改变既有登录态。429 `RATE_LIMITED` SHALL 按 `Retry-After` 呈现等待并在归零前禁用对应提交。三者 SHALL 互不可替换。

#### Scenario: 上游不可达不改登录态不清输入

- **WHEN** 已登录用户执行改密时上游不可达（转发层返回 502），或未登录用户在登录时收到 502
- **THEN** 已登录用户的认证态保持不变、未登录用户不进入任何失败锁定态，两种情形均呈现"服务暂不可用，请稍后重试"且已输入的表单值被保留；界面不得出现任何指向凭据有效性的措辞

#### Scenario: 频控退避驱动禁用

- **WHEN** `POST /api/auth/register` 得 429 `RATE_LIMITED` 带 `Retry-After: 3600`
- **THEN** 界面按单源文案呈现等待并显示剩余时间，注册提交在归零前禁用；对 `password/reset-request` 与 `verify-email/resend`（各 1 次/60s）同此处置

#### Scenario: 502 不得被渲染成凭据失败

- **WHEN** 登录时收到转发层的 502
- **THEN** 界面不出现"邮箱或密码错误"类文案；把 502 与 401 共用同一失败渲染分支时本判据转红

### Requirement: 认证界面不渲染白名单外的用户字段

认证界面 SHALL 只消费 `UserPublic` 的四个字段（`id`、`email`、`status`、`created_at`）。界面 SHALL NOT 渲染或展示 `password_hash`、`salt`、`email_verified_at`、`failed_login_count`、`locked_until`、`deleted_at` 的任何值，锁定剩余时间 SHALL 只经 `Retry-After` 头表达。

#### Scenario: 禁用字段即便出现于响应也不渲染

- **WHEN** mock 一个额外携带 `failed_login_count`、`locked_until` 与 `password_hash` 键的响应体
- **THEN** 界面渲染结果中不含这些键的任何值，锁定剩余时间只来自 `Retry-After`；该用例同时钉住"渲染逻辑不依赖未知键的存在"

#### Scenario: 客户端 id 承载不丢精度

- **WHEN** 渲染一个 `id` 为超过 `2^53 - 1` 的 `UserPublic`
- **THEN** 界面展示的 id 与服务端返回值逐字符相等，不因数值转换而失真

### Requirement: 改密与自助删除即时终止本地会话

改密成功（200）与自助删除成功（204）之后，客户端 SHALL 立即使既有本地会话失效并 SHALL NOT 继续用它发起自动调用。改密后 SHALL 以新凭据建立会话或引导重新登录。

#### Scenario: 改密后旧凭据不再被自动使用

- **WHEN** `POST /api/auth/password/change` 返回 200 并携带新令牌对
- **THEN** 客户端认证态改用返回的新令牌，界面不残留对旧 access 令牌的引用，且此后无对旧令牌的自动调用（契约保证 200 必带 `TokenPair`，故不存在"200 但不含令牌"的合法态）；若 200 响应体不满足 `TokenPair` schema（解析失败）则视同契约违例——呈现通用失败兜底文案、进入未登录态并引导重新登录，且 SHALL NOT 继续持有旧凭据

#### Scenario: 删除成功后不再自动恢复

- **WHEN** `POST /api/auth/delete` 返回 204
- **THEN** 界面进入未登录态，本地凭据被清除，且下一次冷启动不再尝试会话恢复

### Requirement: 认证界面满足既有可访问性与触达口径

认证表单的每个输入控件 SHALL 有关联的可访问名（`label` 或 `aria-label`），字段级错误 SHALL 经 `aria-describedby` 关联到该控件，非字段级的操作结果提示 SHALL 置于 `aria-live` 区域。每个认证页面 SHALL 只有一个 `h1`。提交类控件的可触达尺寸 SHALL 不小于 44×44px。

#### Scenario: 表单可访问名与错误关联

- **WHEN** 渲染登录页并对邮箱与口令分别请求可访问名
- **THEN** 两个控件均有非空可访问名；触发一条字段级错误后，该错误节点的 `id` 出现在对应控件的 `aria-describedby` 引用集合中

#### Scenario: 提交控件触达尺寸

- **WHEN** 测量登录、注册与重置口令三页的提交控件渲染尺寸
- **THEN** 宽高均 ≥ 44px 且阈值判定含亚像素容差（既有实测的浏览器亚像素噪声为 ±3.05e-5px，零容差断言会抛硬币）

#### Scenario: 单一 h1 与实时提示区

- **WHEN** 渲染每个认证页面
- **THEN** `h1` 数量恰为 1；操作结果提示容器带 `aria-live`，使读屏能播报"已发送验证邮件"类结果
