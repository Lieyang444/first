# homepage-site-chrome (delta)

## MODIFIED Requirements

### Requirement: 全站顶栏与 Hero 出血相接
系统 SHALL 在根布局渲染全站 sticky 顶栏，包含品牌标识、导航项、账号区、通知铃铛、AI 入口 CTA 与移动端菜单按钮；顶栏 SHALL 覆盖在 Hero 之上而非置于其下方（Hero 上顶等高于顶栏高度并以等值 `padding-top` 补偿），使其半透明深底始终叠在深色 Hero 上，SHALL NOT 在页面顶部形成与两侧内容割裂的浅色带。顶栏 AI CTA 文案 SHALL 独立于 `AI_CTA.label`，使定稿主 CTA 文案在整页仅出现一次；顶栏 CTA SHALL 与 Hero CTA 同样受 `FEATURES.AI_CHAT` 门控（同开同关）。账号区 SHALL 在确认存在凭据时给指向个人中心的入口、确认无凭据时给指向登录页的入口，两种情形都 SHALL 可见；账号区的加入 MUST NOT 改变 AI CTA 的门控语义，也 MUST NOT 使顶栏在窄屏产生横向溢出。通知铃铛 SHALL 只在已登录侧出现，并以红点而非数字表达未读；铃铛 SHALL 与账号入口并列在顶栏右侧控件组、MUST NOT 嵌在账号区容器之内。

#### Scenario: 顶栏与 CTA 门控一致
- **WHEN** 分别以 `FEATURES.AI_CHAT` 为真与为假渲染含顶栏的页面
- **THEN** 为真时顶栏含指向 `ROUTES.AI_CHAT` 的链接，为假时顶栏不含任何 AI 入口链接，且其余导航项与账号区不受影响

#### Scenario: 主 CTA 文案整页唯一
- **WHEN** `npm run build` 后检查首页 HTML
- **THEN** `>Ask TripCopilot<` 出现恰好一次（顶栏 CTA 使用独立文案，不沿用 `AI_CTA.label`）

#### Scenario: 未登录时顶栏给登录入口而非隐藏

- **WHEN** 客户端解析完成且无凭据时渲染顶栏
- **THEN** 账号区呈现指向登录页的入口且其可点区域不小于 44px，导航项照常在场；MUST NOT 出现「账号区整块缺席」的实现，且不含铃铛

#### Scenario: 已登录时顶栏给个人中心入口

- **WHEN** 测试注入凭据后渲染顶栏
- **THEN** 账号区呈现指向个人中心的入口，通知铃铛并列在其右侧且位于该账号区容器之外；两枚链接分别取自在册 `ROUTES.ME` 与 `ROUTES.NOTIFICATIONS` 常量而非裸 href 字面量

#### Scenario: 铃铛只给红点且计数为零时缺席

- **WHEN** 未读数分别为 5、120、0 时渲染顶栏
- **THEN** 前两者出现红点且都不出现数字，第三者红点元素整体缺席（MUST NOT 用灰点表达零）；未读为 5 时铃铛的可访问名称含未读语义与数字，因此未读状态并非只靠颜色传达

#### Scenario: 首帧不闪账号入口且窄屏不溢出

- **WHEN** 服务端渲染产物与 390px 视口下分别检查顶栏
- **THEN** 首帧不含账号区任一侧入口与铃铛（只有等高占位），且 `document.documentElement.scrollWidth - clientWidth` 仍为 0
