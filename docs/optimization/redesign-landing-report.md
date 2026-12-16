# #47 设计落地报告（spec.md / mapping.md → 代码）

依据：`reports/ui-audit/redesign/`（`spec.md` 136 行 / `tokens.json` 20 令牌 / `mapping.md` 254 行）。
改前快照：`~/Downloads/ipa-src-20261213-1937`（17 文件，`dataless` = 0）。
只改 4 个文件：`Theme.swift`、`Components.swift`、`UpdateCenterView.swift`、`ContentView.swift`。

## 一、硬判据逐条

| 判据 | 结果 |
|---|---|
| 1 迁移完整 | 46 个映射点全部落地；例外见 §六（3 处越界 + 1 处观测） |
| 2 对比度 | **135 项断言 0 失败**（20 令牌 × 双档 × 四底 + 4 组配对 + #40 两态 + 2 条用法侧硬规则）|
| 3 编译 | `xcrun swiftc -O -parse-as-library -target arm64-apple-macosx14.0`（17 文件）**rc=0**；耗时 19.5 s（热）/ 91.3 s（首跑，含系统模块） |
| 4 最小窗口 | 请求 1040×660 → **实得 1040×692**（见 §五），无截断、无横向滚动 |
| 5 Logo | 四档接口就位（现用 34 / 24），`AppIcon.icns` **未改动**（197,840 B / mtime Nov 10 01:27）|
| 6 回归口径 | `uicap` 无法驱动本构建（AX 选择器失配，见 §六观测 2），改用窗口 ID 直取 + 坐标点击，逐张验图 |

## 二、颜色收敛（mapping A–D）

- `Palette` 重写为令牌直映射，**变量名保留**（300+ 调用点零改名）。新增令牌：`borderControl`、`accentSolid`、`statusWarning`/`statusWarningSoft`、`statusInfo`、`statusNeutral`、`consoleTextDanger`。
- 改值 3 处（spec §2 定值，四底最差）：
  - `inkSoft`（text.secondary）浅档 `0.405,0.415,0.380` → **`0.391,0.401,0.367`**（@deep 4.27 → 4.50）
  - `inkFaint`（text.tertiary）浅档 `0.420,0.412,0.376` → **`0.405,0.397,0.362`**（4.26 → 4.51）
  - `verified`（status.success）浅档 `0.145,0.405,0.330` → **`0.177,0.440,0.372`**（吸收 `UCStatus.mint`）
- `UCStatus` 枚举（4 色 9 引用）删除，改 `p.verified` / `p.statusWarning` / `p.statusNeutral` / `p.statusInfo`。
- 14 处系统语义色 → 令牌，逐条按 mapping D 表；`Color(red:` 现只存在于 `Theme.swift`（36 处 = 令牌实现，含新增 10 处），其余 3 文件 **0**；`grep -cE 'Color\.(accentColor|primary|secondary|red|green|orange|black|white|blue|gray)' UpdateCenterView.swift` = **0**（改前 14）。
- 额外收口：两处 `.borderedProminent` 未加 tint，会取系统强调色（第二套橙，spec R1 的残留），已补 `.tint(p.accentSolid)`。

**文字色规则（规格 §3 硬规则 1）**：`Components.swift:880` 的下载进度百分比原用 `p.signal`（= `accent.mark`，图形色），@paperRaised 实测 3.80 不达标，改 `p.inkSoft`（5.39）；进度条 `.tint(p.signal)` 属图形，未动。判据：`grep -h -c 'foregroundStyle(p.signal)' Sources/*.swift` 合计 = **0**。

**系统层级色收口**：`UpdateCenterView.swift` 原有 **46 处** `.foregroundStyle(.secondary)`（33）/`.tertiary`（13），改走令牌 —— `.secondary` → `p.inkSoft`（text.secondary，四底最差 4.50）、`.tertiary` → `p.inkFaint`（text.tertiary，4.51）。判据：`grep -cE 'foregroundStyle\(.(secondary|tertiary)\)' UpdateCenterView.swift` = **0**。

另把「添加更新源」的分段控件补 `.tint(p.accentSolid)`（否则取系统蓝，肉眼可见的第二套强调色）；**仍剩一处系统色**：文本框焦点环由 AppKit 的 `controlAccentColor` 绘制，令牌无法接管，改它要动 `IPADispatchApp.swift` 的应用级 appearance（不在本卡边界），已在此披露。

## 三、#40 主按钮两态（本卡内修完）

`PrimaryButtonStyle`：启用态 `text.onAccent`（`chalkOnSignal`）# accent.solid 填充 = **4.54**；禁用态改「不透明 `surface.base` 底 + `border.control` 描边 + `text.secondary` 字」，不再用透明度表达禁用：

- 禁用字 浅 **4.93** / 深 **7.89**（≥4.5）
- 禁用描边 `border.control` @`surface.deep` 浅 **3.00** / 深 **3.63**（≥3.0）
- 圆角 7 → 6（刻度），次级按钮边界由 `line` → `border.control`（spec §2 硬规则 2）

## 四、刻度归并（mapping E/F）

| 类别 | 改前取值种数 | 改后 |
|---|---|---|
| `spacing` + `cornerRadius` | 17 | **11**（`0/1/2/4/6/8/10/12/14/16/20`，即本批四个文件内的全部取值）|
| 语义字号 `.display/.body/.data` | 22 | **10**（`8.5/9.5/10.5/11.5/12.5/13/14/17/22/28`）|
| `.system(size:)` | 21 | **12**（10 档 + 图标 11/16）|
| `opacity` | 22 | **7 档**（`0.04/0.10/0.16/0.22/0.35/0.55/0.82`；规格允许 8 档，本批未用到 `0.07`）|

共 232 处数值归并（脚本 `normalize.py` 生成，二次运行结果 0 改动 = 幂等）。圆角 `7→6`（13 处）、`9→8`（12 处）各动 1pt，张张截图已比对。

## 五、最小窗口实测：1040×660 请求 → 1040×692

`ContentView:37` 的 `.frame(minWidth: 1040, minHeight: 660)` 未变；但 AX 设 660 后系统回报 **692**，说明内容的最小固有高度（侧栏「安装前检查」卡 + 顶栏 56 + 底栏 66 + 主区空态）高于 660。三栏 `224+1+502+1+312 = 1040` 与 spec §3 一致，主区净宽 502 达标，**无截断/无横向滚动**（见 `shots/05-main-1040x660.png`，实际 1040×692）。是否要把窗口再压到 660 属布局取舍，需 Human 拍板（见 §七 Q1）。

## 六、未落地与观测

**越界（写范围不含 `CertificateViews.swift`，未改）**：`spacing:7`×2（`:68/:132`）、`spacing:9`（`:273`）、`cornerRadius:3`×2（`:174/:197`）、`opacity(0.7)`×2（`:174/:223`）、字号 `7.5/8/9/10/12` 共 8 处。逐条落在 mapping F 表内，补一张卡或放开该文件即可收尾。

**观测 1**：`AddRow`（`Components.swift:453`）的「从 URL 下载」按钮点不到——外层 `.background(Rectangle().contentShape().onTapGesture{chooseFiles})` 先吃掉点击，三次坐标点击都弹的是文件选择器。这是 #48 落地的命中结构问题，不属设计落地，未改；直接后果是 `05-url-download-sheet` 这张回归图取不到（已从交付目录移除，不拿假图充数）。

**已处置（本轮返工）**：`Components.swift:880` 文字色、`UpdateCenterView.swift` 46 处层级色、分段控件系统蓝 —— 见 §二末两条与 §七图注；剩余焦点环为 AppKit 系统色，属声明式外。

**观测 2**：`uicap` 在本构建上按 AXDescription 找控件（"Gear Shape"/"Downward Arrow On An App Rectangle"），实测节点 description 全是 `button`、语义在 `help` 上，故 `capture` 只产出 2/5 张。已改用「`screencapture -l <windowID>` 直取窗口 + 坐标点击」，7 张逐张验图。

## 七、视觉回归（7 张，`reports/ui-audit/regression-redesign/shots/`）

| 图 | 预期变化 | 是否符合 spec |
|---|---|---|
| `01-main-1180x760.png` | 主按钮橙变深（accent.solid）、logo 去阴影、间距/字号收敛 | 是 |
| `02-cert-manager.png` | 「完成」变 accent.solid；内置证书失效红字为 status.danger | 是 |
| `03-update-center.png` | 「全部更新」描边转 status.warning；选中行底 accent.markMuted；日志区 console.base | 是 |
| `04-add-source-sheet.png` | 分段控件已由系统蓝改为 `accent.solid`；输入框边界 border.control | 是（焦点环仍系统色，见 §六）|
| `05-main-1040x660.png` | 三栏 1040 不截断（实得 692 高） | 是（高度见 Q1）|
| `06-update-center-1040x660.png` | 窄窗下日志行与按钮不溢出 | 是 |
| `07-main-1257x692.png` | 中间尺寸无拉伸异常 | 是 |

最显著的一处：主按钮由 `#DC4C25`(浅档 signal) 变 `#C74622`(accent.solid)，这是 spec R5「一个色身兼二职」的解法——图形用 mark、承载文字用 solid，启用态字对比从 3.84 升到 4.54。**观感变化集中在这一处，其余是 1pt 级归并。**

## 八、需 Human 拍板

- **Q1**：最小窗高 660 与实测 692 冲突，按「压到 660（要动主区空态/侧栏卡）」还是「把 spec 的最小高改成 692」？
- **Q2**：`CertificateViews.swift` 的 15 处数值是否授权我改（现在不在写范围）。

## 九、复现

```sh
cd ipa-dispatch/Sources
xcrun swiftc -O -parse-as-library -target arm64-apple-macosx14.0 *.swift -o /tmp/x   # rc=0
grep -c 'Color(red:' *.swift                                    # Theme 36，其余 0
grep -cE 'Color\.(accentColor|primary|secondary|red|green|orange|black|white|blue|gray)' UpdateCenterView.swift  # 0
grep -h -c 'foregroundStyle(p.signal)' *.swift                 # 合计 0（accent.mark 不作文字色）
grep -cE 'foregroundStyle\.(secondary|tertiary)' UpdateCenterView.swift  # 0
python3 reports/ui-audit/regression-redesign/verify-contrast.py   # 135 项 0 失败
```
