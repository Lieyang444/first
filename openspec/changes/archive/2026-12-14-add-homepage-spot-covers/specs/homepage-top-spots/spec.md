# homepage-top-spots (delta)

## ADDED Requirements

### Requirement: 榜单封面素材为仓内自托管的程序生成抽象示意图

榜单封面素材 MUST 是仓内自托管的静态资产，路径为站内相对路径 `/media/spots/spot-90NN.webp`，MUST NOT 依赖任何外部图床域名。素材 MUST 由可复现脚本 `frontend/scripts/generate-spot-covers.mjs` 产出（固定种子 PRNG + 分层构图 + 光栅化），使配色或构图变更可通过重跑脚本恢复，而不是手工逐张调图。素材内容 MUST 是抽象示意图，MUST NOT 冒充任何真实景点的实景照片——仓库没有图库凭据也没有权威实景来源，配一张假冒实景等于造数据。`spot_id` 为 `9008` 与 `9010` 两条 MUST 保持 `cover_url` 为 `NULL`，作为「无封面」态的真实样本，MUST NOT 为凑满十张而生成占位图。单张产物体积 MUST NOT 超过 60KB。

#### Scenario: 素材可由脚本完整复现

- **WHEN** 删除 `public/media/spots/` 后重跑 `node scripts/generate-spot-covers.mjs`
- **THEN** 八张 1280×960 webp 全部重新产出且构图一致（种子固定），单张体积在 60KB 预算内，且 `9008`/`9010` 两张文件不存在

#### Scenario: 种子中的封面路径全部站内可达

- **WHEN** 以新种子灌库后请求首页产物 HTML 中的每个 `/_next/image` URL
- **THEN** 全部返回 200 且 `url` 查询参数为 `/media/spots/` 前缀的站内相对路径，产物中不出现 `images.example.com`

#### Scenario: 无封面态保留真实样本

- **WHEN** 渲染十张榜单卡
- **THEN** 恰有八张输出 `<img>` 且带 `data-cover="ok"`，另两张（`9008`/`9010`）输出 `data-cover="placeholder"` 的占位元素且不含 `<img>`

## MODIFIED Requirements

### Requirement: 响应式断点类名以常量单点管理

断点 MUST 由 `content/top-spots.ts` 导出的类名常量单点管理：375px 档横滑（`overflow-x-auto` + `snap-x`，卡宽 240px、右侧露出 16px）、768px 两列、1280px（Tailwind `xl`）五列两行；`next/image` 的 `sizes` MUST 与断点一一对应。五列断点 MUST NOT 上调为 1366px——`xl`=1280px 是实现与 `sizes` 分档的共同口径，抬高断点会让 1280–1365px 视口从五列退回两列，属可见回退。卡片定宽（`w-60`）MUST 只作用于移动档横滑，进栅格 MUST 交回宽度（`md:w-auto`）：定宽带入栅格会顶开列宽，使相邻卡片重叠。横滑容器 MUST 支持键盘滚动（`tabIndex={0}` + `role="group"` + `aria-label`）。三断点截图对比移交 backlog `add-frontend-e2e-toolchain`（design D-10），故类名常量本身是本单元的断言对象。

#### Scenario: 三档断点类名与 sizes 一致

- **WHEN** 检视区块与卡片的类名及 `sizes` 属性
- **THEN** 容器类含 375 档横滑、`md:` 两列、`xl:` 五列三档标记，`sizes` 为 `(max-width: 767px) 240px, (max-width: 1279px) 45vw, 202px`（202px 是 `xl` 五列扣除列间隙后的推导值），且这些字符串来自导出常量而非内联字面量

#### Scenario: 栅格档下列宽与卡片实宽不冲突

- **WHEN** 在 `xl` 视口下测量榜单栅格的列宽与每张卡的实际宽度
- **THEN** 卡片实宽等于所在列宽（不超出），相邻卡片之间的可见间隙等于 `gap` 值且为正值，横向溢出为 0

#### Scenario: 移动档定宽与 sizes 首档吻合

- **WHEN** 在 390px 视口下测量卡片宽度、封面盒尺寸与页面横向溢出
- **THEN** 卡片宽为 240px、封面盒为 240×180（严格 4:3）、文档横向溢出为 0，横滑容器的 `scrollWidth` 大于其 `clientWidth` 且 `scroll-snap-type` 为 `x mandatory`

### Requirement: 封面域名白名单由环境变量驱动且三态同尺寸占位

`next.config.mjs` SHALL 从 `NEXT_IMAGE_HOSTS`（逗号分隔主机名）生成 `images.remotePatterns`；未设置时 MUST 为空数组且 MUST NOT 写死任何域名（design D-8）。种子 `cover_url` 现为站内相对路径，而相对路径不查 `remotePatterns`，故该变量留空是当前真实形态而非临时状态。`images.formats` MUST 含 `image/avif` 与 `image/webp`，由 Next 运行时按 `Accept` 现场转换，仓库只存 webp 一份源图。`cover_url` 缺失、为 `null` 或加载失败三态 MUST 渲染与真图同尺寸的渐变占位，其余信息正常、布局不位移。占位类名 MUST 单点为 `COVER_PLACEHOLDER_CLASS`，颜色 MUST 只来自 `--fx-cover-missing` 令牌（design D-4）。三态 MUST 以 `data-cover` 属性对外可观测，且「加载失败」与「本无封面」两态 MUST 不靠动画即可区分。

#### Scenario: 未配置图床时不注入任何 pattern

- **WHEN** 未设置 `NEXT_IMAGE_HOSTS` 时解析配置
- **THEN** `images.remotePatterns` 为空数组；设为 `a.example,b.example` 时生成两条 https hostname pattern 且顺序与输入一致

#### Scenario: 封面三态占位不改变布局

- **WHEN** 分别以缺 `cover_url`、`cover_url:null`、图片加载失败三种输入渲染卡片
- **THEN** 三者均输出与正常封面同尺寸的占位元素，标题与浏览量文本仍在场，且前两者与失败态在 `data-cover` 取值上可区分

#### Scenario: 三态取值构成可枚举集合

- **WHEN** 某张卡的封面请求失败（404、超时或格式不支持）
- **THEN** 该卡由 `data-cover="ok"` 改判为 `"error"` 并渲染同尺寸占位，其余卡片不受影响；全页 `data-cover` 取值只可能是 `ok`、`error`、`placeholder` 之一，不会在同一张卡上并存

#### Scenario: 同源图按 Accept 协商格式

- **WHEN** 对同一 `/_next/image?url=%2Fmedia%2Fspots%2F...&w=...` 分别以 `Accept: image/avif`、`Accept: image/webp` 与不带 `Accept` 请求
- **THEN** 响应 `Content-Type` 依次为 `image/avif`、`image/webp` 与 jpeg 回落，三者均返回 200
