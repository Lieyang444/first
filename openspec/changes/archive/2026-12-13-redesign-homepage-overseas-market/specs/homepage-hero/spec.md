# homepage-hero (delta)

## MODIFIED Requirements

### Requirement: Hero 首屏静态直出
首页 SHALL 以 RSC 静态直出 Hero 区块：品牌标题（页面唯一 `h1`）、副标题、主 CTA 全部包含在首屏 HTML 中，无运行时取数。首页全部面向用户的文案 SHALL 为英文（海外市场唯一定位，中文文案退役），主 CTA 文案 SHALL 精确等于 design 阶段定稿的**英文**标语并以快照锁定，且经 `Button asChild` 渲染为指向 `ROUTES.AI_CHAT` 的单一 `<a>` 元素。原中文定稿 `"Stuck in China? Ask now"` 经本单元改判后失效，任何以该字符串为判据的断言 MUST 同步改为新英文定稿，MUST NOT 保留双文案兼容分支。

#### Scenario: 首屏 HTML 完整
- **WHEN** `npm run build` 后检查首页预渲染产物
- **THEN** HTML 含英文标题、英文副标题与主 CTA 文案，`h1` 有且仅有一个，且 Hero 可见文本不含 CJK 字符

#### Scenario: 主 CTA 为真实链接
- **WHEN** `npm run build` 后统计首页 HTML
- **THEN** 定稿英文 CTA 文案的出现次数恰为 1，且该节点是 `<a href="/assistant">`

#### Scenario: 旧中文定稿不再存在
- **WHEN** `npm run build` 后检查首页 HTML
- **THEN** 不含 `Stuck in China? Ask now`
