# homepage-site-chrome (delta)

## MODIFIED Requirements

### Requirement: 全站页脚静态直出
系统 SHALL 在根布局渲染 RSC 页脚（不引入客户端 JS），包含品牌与标语、至少一组分类链接、外部社媒链接与法务链接（`/privacy`、`/terms`、`/contact`）；外部社媒链接 SHALL 带 `target="_blank"` 与 `rel="noreferrer noopener"`；版权行 SHALL 含 `©` 与四位年份及品牌名，且页脚全部可见文案 SHALL 为英文。法务三链接 SHALL 指向同批交付的承载页（静态直出、`id="main"` 与顶栏外框齐备），SHALL NOT 指向未交付路由形成死链。

#### Scenario: 页脚出现在构建产物
- **WHEN** `npm run build` 后检查首页 HTML
- **THEN** HTML 含页脚链接分组与匹配 `©\s*20\d{2}` 的版权行

#### Scenario: 外链安全属性
- **WHEN** 渲染页脚社媒链接
- **THEN** 每个外链同时含 `target="_blank"` 与包含 `noreferrer` 和 `noopener` 的 `rel`

#### Scenario: 法务链接有承载页
- **WHEN** 生产构建产物中依次请求页脚三个法务路径
- **THEN** 三者均返回 200 且渲染出正文容器（非 404），页脚在三个页面上同样存在
