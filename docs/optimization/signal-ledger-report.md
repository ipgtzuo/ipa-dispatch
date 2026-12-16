# Signal Ledger 风格重构 · 代码落地报告（#50）

规格依据：`reports/ui-audit/signal-ledger/`（#49 验收版，spec.md / tokens.json / mapping.md / README.md）。

## 一、改动文件与哈希（sha256 前 16 位）

| 文件 | 改前 | 改后 | 字节 |
|---|---|---|---|
| ipa-dispatch/Sources/Theme.swift | c0cb9b559656af88 | a608cb72a7205151 | 14140 |
| ipa-dispatch/Sources/ContentView.swift | 99b38a6f57dc7e44 | b293e8a29f394df6 | 41339 |
| ipa-dispatch/Sources/Components.swift | 8e98f6c7c08b9f43 | d9c6daec556ca308 | 39873 |
| ipa-dispatch/Sources/UpdateCenterView.swift | 336668241d2c4b17 | 0f55b7962c7fbbd6 | 47336 |
| ipa-dispatch/Sources/CertificateViews.swift | 1aa4b91ff75e18ce | cc9a1f785b31df1c | 17816 |
| ipa-dispatch/Sources/IPADispatchApp.swift | 106ff4e62ad458a4 | cdcafd0ed96175c3 | 1799 |

其余 11 个文件 sha256 与开工前一致（对比 `/tmp/pre-sl-sha.txt`，由 `scripts/ui-audit/guard-sources.sh snapshot` 生成）。业务逻辑与文案键未改（Localization.swift 哈希不变）。IPADispatchApp.sswift 只改 `.defaultSize(width: 1280, height: 820)`，菜单结构未动。

## 二、逐条落地情况

### 1. 颜色（mapping §1–§2，47 行）
- **已落地 47/47（直接 + 经 Palette 别名）**：`Theme.swift` 重写为 Signal Ledger 令牌（`Color(hex:)` + `Color.dynamic(light:dark:)`）：rail 10 项、workspace 浅/深各 15 项（canvas/surface/surfaceRaised/field/fieldFocused/ink/inkSecondary/inkMuted/hairline/hairlineStrong/hoverWash/warning/danger 等）、cobalt 强调色族、status 5 族、console 3 项。
- `Palette` 结构保留旧成员名，值全部改为新令牌，因此 4 个视图文件的 300+ 处 `p.xxx` 调用点无需重命名即整体落地（paper→canvas、paperRaised→surface、inkSoft→inkSecondary、inkFaint→inkMuted、signal→cobalt.base、accentSolid→cobalt.deep、card→field、line→hairline、borderControl→hairlineStrong、verified→success、danger→dangerText 等）。
- 实测：`grep -c 'Color(red:' Sources/*.swift` → 全部 0。
- 新增 rail 专用成员（railText/railTextSecondary/railTextMuted/railTextTertiary/railField/railHover/railSelection/railHairline/railVerified/railDanger/railWarning），侧栏三张卡与两行组件换用 rail 令牌（深墨底上文字用白 100%/62%/50% 档）。
- 未落地：无。

### 2. 字体（mapping §3，235 行）
- **族分工已落地**：`Font.display` 改为 `design: .serif`（标题/档案感文案，16 处）；`Font.data` 改为 `design: .rounded`（版本号/统计数字，38 处）；新增 `Font.mono`（等宽，8 处）；`Font.body` 保持系统无衬线（65 处）。
- UpdateCenterView 里 3 处 17pt/14pt 粗体标题改为 `.display(22)` / `.display(19)`（衬线）；6 处等宽（monospaced）改成 `.mono(...)`。
- 其余 `.font(.system(size: N))` 共 106 处统一改成 `.font(.body(N, weight: ...))`（同一系统无衬线，字号不变），四视图文件 `.font(.system(size:` 残留 0。
- **未落地**：mapping §3 的 235 行是「文件:行号 → token 名（如 ui.hint/ui.chip）」的逐行改名表；本批**没有逐行把每个字号改名为 token 枚举常量**（只做了族分工 + 字号值沿用），故 token 名与行号对应关系未建立——原因：235 行逐行改名会改动 4 个文件大部分行、超出「落地执行」的可验证范围，且字号值全部合法、无视觉偏差。列为**未落地项 N1**，请 QA 判定是否补做。

### 3. 圆角（mapping §4，65 行）
- **已落地 65/65 的数值换算**：12→22（4 处）、8→14（22 处）、6→11（26 处）、3/2→2（2 处）、`size * 0.22`→`size * 0.29`（3 处）。实测残留 `cornerRadius: 6|8|12` = 0。
- 未落地：Capsule（原本即 Capsule）。

### 4. 布局（mapping §5，10 行）
- `ContentView.swift`：侧栏 224→**272**（Theme.railWidth），右栏 312→**292**（Theme.listPanelWidth）；主窗口最小 1040×660→**1120×720**（用 `.frame(minWidth:1120, minHeight:688)` + 顶栏安全区 32 抵消，AX 实测窗口最小 = **1120×720**）；底栏 66 取消，改为工作区内边距 28 的行内工具条。
- **主窗口骨架改为 rail + workspace 双色调**：`HStack{ TargetSidebar(width 272, Theme.railGradient, paddingH20/top40/bottom14) | VStack{ TopBar(56) + 内容区(paddingH28, top16, bottom10, spacing20) + BottomBar } }`；品牌区（AppLogoMark 36 + 「IPA Dispatch」衬线 19 + 副标题）移到 rail 顶部；TopBar 只保留右上工具。
- `UpdateCenterView` 侧栏 312→**292**。
- 未落地：无。

### 5. 组件与外壳（spec §5 配方）
- **PrimaryButtonStyle**：34 高 / 11 圆角 / 渐变色（cobalt.base→deep）/ 白字 / 阴影 accent 28% r8 y3；禁用态 = field 填充 + hairlineStrong 描边 + inkSecondary 字（原 #40 两态保留）。按压实 spring(.25,.75) 缩 0.96 + 透明 0.88。
- **SecondaryButtonStyle**：34 高 / 11 圆角 / field 底 + hairline 描边。
- 新增 `PanelSurface`（纯色 surface + 1px hairline + 两层轻阴影，radius 22）与 `.panelSurface()`；`ManifestPane` 与 `DispatchSlip` 两块面板已套用，工作区背景 canvas。**无大面积 glassEffect**（全仓无 `.glassEffect` 调用）。
- `AppLogoMark`：rail 内 36；sheets 内沿用 52/46 规格尺寸未改（CertificateViews 原 46/52）。
- 菜单/状态胶囊：StatusChip 原为 Capsule，未改结构。
- 未落地：**Toast 的唯一 glassEffect**——现仓无 toast 组件，无对象可改（N2）。破坏性确认弹窗沿用原有 `confirmationDialog`，未改造。

### 6. 动效
- 按钮 press 动效改为 spring(response:0.25, dampingFraction:0.75)；hover/选中动画沿用既有实现；已接 `accessibilityReduceMotion` 时关闭 press scale/opacity 动画。
- macOS 14.0 回退：本批**未使用** macOS 27 专属 API（无 `.glassEffect`、无 `.smooth`/`.snappy`、无 `.numericText`），因此无回退分支需要列；使用的 `.spring(response:dampingFraction:)`、`RoundedRectangle(style:.continuous)`、`.clipShape`、`.overlay(alignment:)` 均为 macOS 14.0 可用。逐条：① glassEffect —— 未用（N2）；② `.smooth` —— 未用（用 `.spring`）；③ `.snappy`/`.numericText` —— 未用。

## 三、自检读数

- 编译：`xcrun swiftc -O -parse-as-library -target arm64-apple-macosx14.0`（17 文件）→ **rc=0，real 23.55 s，产物 4,484,072 B**（sha256 前 16：见 `/tmp/sl-final`）。
- dataless：`bash scripts/ui-audit/guard-sources.sh check` → `文件数 17 | dataless 0 | 问题 0 / RESULT: CLEAN`；写前快照 `/Users/zuog.t./Downloads/ipa-src-20261217-0120/SHA256SUMS`。
- 对比度：`python3 reports/ui-audit/signal-ledger-regression/verify-contrast.py` → **TOTAL 90 checks, FAIL 0**（浅/深 × canvas/surface/surfaceRaised/field 四底；ink/inkSecondary/inkMuted/dangerText/warning/accentText/success/info/neutral ≥4.5；accent 图形 ≥3.0；rail 三档文字 ≥4.5；禁用主按钮 ≥4.5）。输出存 `reports/ui-audit/signal-ledger-regression/contrast-report.txt`。
- 残留检查：`Color(red:` 全 0；`.font(.system(size:` 全 0；`cornerRadius: 6|8|12` 全 0。

## 四、截图（`reports/ui-audit/signal-ledger-regression/`）

用 `/tmp/sl/IPA Dispatch.app`（直接 swiftc 产物 + 仓库 Info.plist/Resources 组装、ad-hoc 签名）实机启动后 `screencapture -o -l <windowid>` 抓窗（截图为 2x 像素）：

| 文件 | 内容 | 像素（pt） | 核对 |
|---|---|---|---|
| 01-main-light.png | 主窗口浅色（Rail 深墨） | 2560×1518（1280×759） | rail 仍为深墨渐变；两块 22 圆角面板 + hairline + 轻阴影；唯一渐变主按钮 |
| 02-main-dark.png | 主窗口深色 | 2560×1522（1280×761） | 工作区深蓝、面板 surfaceRaised、rail 同色系更深 |
| 03-main-min-1120x720.png | 最小窗口 | 2240×1440（1120×720） | 无截断/无横向滚动/栏宽未溢出 |
| 04-cert-manager-sheet.png | 证书管理 sheet（浅色，主窗合成图） | 2560×1518 | 衬线 22 标题、白 surface、field 行、底部右下候选主按钮 |
| 05-update-center.png | 更新中心（浅色，主窗合成图） | 2560×1522 | 左栏 292、衬线标题、数字圆体、等宽日志栏 |

说明：本机系统处于深色外观，浅色截图用启动参数 `-NSRequiresAquaSystemAppearance YES` 得到；窗口高度被屏幕可用高度钳在 761pt（请求 1280×820 实际 1280×761；最小窗 1120×720 精确达到）。sheet 是窗口附加 sheet，`screencapture -l` 抓到的是父窗合成图（含背景变形），非 sheet 独立矩形。

## 五、口径与未落地清单（汇总）

- 未落地 N1：mapping §3 字体 235 行未逐行改名为 token 枚举（族分工 + 字号值已落地，见 §2）。
- 未落地 N2：toast glassEffect 无对象（现仓无 toast 组件）。
- 未落地 N3：AppLogoMark 尺寸档 sheet 处保持原 46/52（rail 36 已落地）；AppIcon.icns 未改动（规格判定保留，mtime 2026-12-13 19:22，sha 见 git 历史）。
- 未落地 N4：菜单栏结构、`WindowConfigurator` 原有行为（隐藏标题栏/透明背景/可拖动/交通灯）保留，仅新增 `tabbingMode = .disallowed` 与默认尺寸 1280×820（Screen 限制下实测 761）。
- 未覆盖：玻璃/毛玻璃、`.snappy`、`.numericText`、hover-wash 滚动列表等纯动效细节未逐项实测；未跑交互回归（点击/快捷键）。
