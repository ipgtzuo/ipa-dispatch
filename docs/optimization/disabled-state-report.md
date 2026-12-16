# 禁用态与启用态对比度修复报告（#35）

> **版本说明（rev 4 · 已同步到 Signal Ledger 重构后的现仓）**：同步时间 2026-12-17 02:18；依据 `ipa-dispatch/Sources/Theme.swift` **14,132 B / 312 行 / sha256 `5cde9d9a1e81d91f52e0a0b50d046a57771006a03155aac39e721d7e9a7970f0`**，17 个源文件 `ls -lO Sources/*.swift | grep -c dataless` = **0**。历史落盘时点是 2026-12-07 06:33:17（在 #33 之后串行，只改 `Theme.swift`：`857b37a8…` → `bbe107f4…`）；其后 #40 / #47 / #50（Signal Ledger）重设计了配色与 Theme 结构，**本卡的修法结构保留**，本版把旧调色板下的色值与行号全部换成现仓实读。本轮 rev 4 只改文档并在 `land35/` 下新增复现脚本，未改 `Theme.swift` / `Components.swift`。
> 对比度口径：WCAG 2.x 相对亮度（sRGB；c ≤ 0.03928 走 c/12.92，否则 ((c+0.055)/1.055)^2.4；L = 0.2126R + 0.7152G + 0.0722B；比值 = (L亮+0.05)/(L暗+0.05)）。

## 1. 根因与修法（现仓代码）

**根因**：`PrimaryButtonStyle` / `SecondaryButtonStyle` 是 `ButtonStyle`，不是 `View`，`makeBody` 里读 `@Environment(\.isEnabled)` 只会拿到默认值 `true`；外层 `.disabled(...)` 只拦点击、拦不住渲染。于是「`PrimaryButtonStyle()` 隐式默认 `enabled: true` + 外层 `.disabled(...)`」的按钮禁用时仍按启用态画（当时是橙底白字）。

**修法**：渲染搬进各自的嵌套 `private struct Renderer: View`，在 `View` 体内读 `@Environment(\.isEnabled)`，与显式参数取与：`active = enabled && isEnabled`；文字色、填充、描边、按压缩放全部改用 `active`。

**现仓 diff 摘要（`Sources/Theme.swift`，行号实读）**：

```
:200  struct PrimaryButtonStyle: ButtonStyle { … makeBody → Renderer(configuration:scheme:enabled:) }
:209      private struct Renderer: View { … let enabled: Bool
:213          @Environment(\.isEnabled) private var isEnabled
:216          private var active: Bool { enabled && isEnabled }
:223          .foregroundStyle(active ? p.chalkOnSignal : p.inkSoft)
:228–235      if active { shape.fill(Theme.primaryGradient).shadow(…) }
              else { shape.fill(p.card).overlay(shape.strokeBorder(p.borderControl, lineWidth: 1)) }
:237–238      .opacity(active && isPressed ? 0.88 : 1)  .scaleEffect(active && isPressed && !reduceMotion ? 0.96 : 1)
:245–276  struct SecondaryButtonStyle … Renderer：:255 @Environment(\.isEnabled)；
              :263 isEnabled ? p.ink : p.inkSoft；:268 strokeBorder(p.borderControl.opacity(isEnabled ? 1 : 0.55))
```

**旧名 → 现仓令牌映射**（`Palette` 沿用旧变量名，见 Theme.swift:103–146）：

| Palette 成员（行） | 指向的现仓令牌 | 浅 / 深 |
|---|---|---|
| `p.chalkOnSignal`（:130） | `Theme.onAccent` | `#FFFFFF` |
| 启用填充 `Theme.primaryGradient`（:94–97） | `accent → accentDeep` | `#4262FF → #2541D8`（不随外观） |
| `p.card`（:113） | `Theme.field` | `#F4F6FB` / `#1A2333` |
| `p.inkSoft`（:109） | `Theme.inkSecondary` | `#56637A` / `#9BA9BF` |
| `p.ink`（:108） | `Theme.ink` | `#121A2A` / `#F0F4FB` |
| `p.borderControl`（:112） | `Theme.hairlineStrong` | `#C5CEDD` / `#34425A` |

## 2. 调用点现状（`grep -n 'PrimaryButtonStyle(' Sources/*.swift` 实读，2026-12-17）

| 文件:行 | 写法 | 是否靠 `.disabled()` | 说明 |
|---|---|---|---|
| `Components.swift:442` | `PrimaryButtonStyle()` | 是（隐式） | 紧随 `.disabled(name.trimmingCharacters(...).isEmpty)`（重命名保存）；名字为空时走 `active=false` |
| `Components.swift:923` | `PrimaryButtonStyle()` | 是（隐式） | 紧随 `.disabled(url.trimmingCharacters(...).isEmpty)`（URL 下载） |
| `Components.swift:1011` | `PrimaryButtonStyle()` | 否（隐式，恒启用） | 密码 sheet 的「签名 / 安装」按钮，上下文无 `.disabled`；`enabled` 与 `isEnabled` 均为默认 `true` → 与改前渲染等价，语义不变 |
| `CertificateViews.swift:78` | `PrimaryButtonStyle()` | 否（隐式，恒启用） | 证书管理 sheet 的「完成」，上下文无 `.disabled`；同上 |
| `CertificateViews.swift:355` | `PrimaryButtonStyle(enabled: canSubmit)` + `.disabled(!canSubmit \|\| model.isImportingCertificate)` | 显式 + 环境 | `active = canSubmit && isEnabled`，语义不变 |
| `ContentView.swift:984` | `PrimaryButtonStyle(enabled: model.canInstall \|\| model.isInstalling)` + `.disabled(!model.canInstall && !model.isInstalling)` | 显式 + 环境 | 底栏「安装」；语义不变 |

`SecondaryButtonStyle()` 调用点 11 处（grep 实读）：`CertificateViews.swift:73,209,351,417`、`Components.swift:437,905,921,1009`、`ContentView.swift:943,961,971`。

**口径更正（对照旧版）**：旧报告「六个调用点 / 既有 5 个显式调用点回归」描述的是 12-07 的代码。重设计后现仓 `PrimaryButtonStyle(` 只剩 **2 个显式**（`CertificateViews.swift:355`、`ContentView.swift:984`）与 **4 个隐式**（其中仅 `Components.swift:442`、`:923` 仍靠 `.disabled()` 生效）。两个显式调用点在 `active = enabled && isEnabled` 下仍与各自的 `.disabled(...)` 条件取与，语义不变；`enabled: false` 与 `.disabled(true)` 的渲染等价性见 §4。

## 3. 对比度实算（现仓令牌口径）

| 状态 | 配对 | 浅色 | 深色 |
|---|---|---|---|
| 启用 Primary 文字 · 渐变上端（最浅档，最差） | `#FFFFFF` on `#4262FF` | **4.75** ✓ | **4.75** ✓ |
| 启用 Primary 文字 · 渐变下端 | `#FFFFFF` on `#2541D8` | **7.43** ✓ | **7.43** ✓ |
| 禁用 Primary / Secondary 文字 | `inkSecondary` on `field` | **5.61** ✓ | **6.62** ✓ |
| 启用 Secondary 文字 | `ink` on `field` | **16.09** ✓ | **14.29** ✓ |
| 禁用描边（非文字装饰，不参与 4.5 判定） | `hairlineStrong` on `field` | 1.47 | 1.56 |
| 禁用填充 vs 面板底（非文字） | `field` on `surface` | 1.08 | 1.04 |

- 启用态主按钮是渐变（浅深同值），13.5pt semibold 小字按 4.5 判定，以最浅端 4.75 为最差档，通过；禁用态 5.61 / 6.62 通过。
- 数值由仓内 `docs/optimization/land35/contrast-calc.py` 产出，输出存 `land35/render/contrast.txt`；与白砚 2026-12-17 02:13 独立重算的 4.75 / 7.43 / 5.61 / 6.62 一致。
- **旧数作废**：12-07 版 §3/§4/§7 的「启用 3.84 / 2.93、禁用 `fill(paper)` on `paper` 1.00、描边 `line` 1.35 / 1.78」是旧橙色调色板（chalkOnSignal / signal / paper / line）下的值；#40 已把主按钮改为「渐变 + 白字」、禁用态改为「`card` 填充 + `borderControl` 描边」，#47/#50 的 Signal Ledger 重构后旧名只剩别名。**旧报告里的 #40 待决方案 A（全局压暗 signal ×0.78）/ B（新增 `Palette.buttonFill`）已被 Signal Ledger 重设计取代，不再是待决项。**

## 4. 渲染正对照（headless `ImageRenderer`，跑现仓代码）

工具已入仓（`docs/optimization/land35/`）：

- `render-two-states.swift`（106 行）：只编 `Sources/Theme.swift` + 本文件；5 种按钮 × 浅/深 = 10 张 PNG（200×60pt @2x，底色 `Theme.surface`）。
- `read-render.py`（60 行）：用 Pillow 读 PNG 原始像素，输出填充色、字形实色与对比度；输出在 `render/readings.txt`。

```
cd ipa-dispatch
xcrun swiftc -O -parse-as-library -target arm64-apple-macosx14.0 \
    Sources/Theme.swift docs/optimization/land35/render-two-states.swift -o /tmp/render-two-states
/tmp/render-two-states docs/optimization/land35/render
<python3，带 Pillow> docs/optimization/land35/read-render.py docs/optimization/land35/render
```

本次实测：编译 rc=0；10 张 PNG 全部生成（400×120 px，4,728–15,765 B，sRGB）。读数（原始像素，填充像素数为该色像素计数）：

| 方案 | 外观 | 填充 | 字形（实色像素数） | 对比度 |
|---|---|---|---|---|
| primary-enabled | 浅 | 渐变上端 `#4260FE` → 下端 `#2642D9` | `#FFFFFF`（432 px） | 4.84（上端）/ 7.33（下端） |
| primary-enabled | 深 | 同渐变 | `#FFFFFF`（432 px） | 4.84 / 7.33 |
| primary-disabled（`.disabled(true)`） | 浅 | `#F4F6FB`（6532 px） | `#56637A`（373 px） | **5.61** |
| primary-explicit-off（`enabled: false`） | 浅 | `#F4F6FB`（6532 px） | `#56637A`（373 px） | **5.61** |
| primary-disabled | 深 | `#1A2333`（6494 px） | `#9BA9BF`（419 px） | **6.62** |
| primary-explicit-off | 深 | `#1A2333`（6494 px） | `#9BA9BF`（419 px） | **6.62** |
| secondary-enabled | 浅 | `#F4F6FB`（5399 px） | `#121A2A`（346 px） | 16.09 |
| secondary-disabled | 浅 | `#F4F6FB`（5415 px） | `#56637A`（346 px） | 5.61 |
| secondary-enabled | 深 | `#1A2333`（5311 px） | `#F0F4FB`（421 px） | 14.29 |
| secondary-disabled | 深 | `#1A2333`（5324 px） | `#9BA9BF`（417 px） | 6.62 |

判定：

- **`.disabled(true)` 不再按启用态渲染**：浅/深禁用态填充均为统一纯色（浅 `#F4F6FB`、深 `#1A2333`，上下取样相同），启用态是 `#4260FE → #2642D9` 渐变 + 白字，两者明显区分。✓
- **`enabled: false` 与 `.disabled(true)` 等价**：深色两张 PNG sha256 完全相同（`a2130df0369c70ec…`）；浅色两图色表计数逐项相同，仅 51 个抗锯齿像素差 1/255（文字边缘），读数同为 5.61。✓
- **Secondary 禁用时文字转淡**：`ink → inkSoft`（浅 16.09 → 5.61；深 14.29 → 6.62），仍 ≥ 4.5。✓
- 像素读数是 sRGB PNG 原始值，禁用态与令牌完全一致；启用渐变在圆角内缘测得接近端点的 `#4260FE → #2642D9`（令牌 `0x4262FF → 0x2541D8`），像素实测 4.84 / 7.33、令牌口径 4.75 / 7.43，两档都 ≥ 4.5。
- **限制**：「改前（橙底白字）」版本源码已被重设计覆盖，现仓无可编的旧版，本对照只证现仓「启用 / 禁用可区分」，不回放旧缺陷。白砚用独立 harness（`/tmp/qa35/harness.swift`）得到同向结论。

## 5. 构建（现仓）

```
xcrun swiftc -O -parse-as-library -target arm64-apple-macosx14.0 Sources/*.swift -o /tmp/r35/repo-build   # 17 文件
```

- 我 2026-12-17 02:17 实测：**rc=0 / real 24.22 s / 产物 4,519,096 B**（sha256 `cea646e1a4be0c51…`）。
- 同日 02:12 一次 21.62 s / 4,519,104 B；白砚 02:13 独立重编 21.89 s / 4,519,096 B。同一份源码重复编译产物在 4,519,096–4,519,104 B 间波动，字节数只作「真有产物」的参考，判据是 rc=0 与 0 error。

## 6. 回滚（时点限定）

```
ipa-dispatch/docs/optimization/land35/apply.sh    --repo <仓库根> [--dry-run]
ipa-dispatch/docs/optimization/land35/rollback.sh --repo <仓库根>
```

- **只适用 2026-12-07 06:33 那次落盘**（#33 态 → #35 态）：`snapshot-before-35/Theme.swift` 6,544 B / `857b37a8…`，`land35/patched/Theme.swift` 7,651 B / `bbe107f4…`；`apply.sh:19-20` 的 `PRE_HASH` / `POST_HASH` 与 `rollback.sh:10-11` 同这两个值。
- **对现仓会拒绝**：现仓 `Theme.swift` 14,132 B / sha256 `5cde9d9a…` 与两值都不等。我刚实跑 `apply.sh --repo .` → **rc=3**，提示期望 `857b37a8…`，未写入（跑前跑后 sha 均为 `5cde9d9a…`）。`rollback.sh:16` 对不匹配的当前态只打 `[WARN]`，不覆盖。这是有意的保护，不是缺陷；**不要用这套脚本回滚现仓**。
- 现仓 `Theme.swift` 的版本在 git 里（`git -C ipa-dispatch log --oneline -- Sources/Theme.swift` 最近一次改动提交为 `bcf9a53 "Signal Ledger redesign and UI polish batches"`）；要回退现仓的 Theme 用 git，不用 land35。

## 7. 本版（rev 4）对照白砚退回 5 条的修订

| 退回项 | 本版处理 |
|---|---|
| ① 对比度实算与现码不符 | §3 换现仓数值（4.75 / 7.43 / 5.61 / 6.62 …），旧数在 §3 明写「旧数作废」；§7 旧 #40 方案标注已被 Signal Ledger 取代 |
| ② 缺渲染证据 | §4 补正对照；`land35/render-two-states.swift`、`land35/read-render.py`、`land35/render/*.png`（10 张）、`readings.txt` 入仓 |
| ③ 调用点行号过期 | §2 更新为 `Components.swift:442/923/1011`、`CertificateViews.swift:78/355`、`ContentView.swift:984`，并区分「仍靠 `.disabled()` 的隐式调用」与「无 `.disabled` 的隐式调用」；§1 附 `@Environment` / `active` / 禁用分支的 diff 摘要 |
| ④ 「既有 5 个显式调用点回归」口径 | §2 口径更正：现仓仅 2 个显式调用点，其余 4 个隐式；两者 `active = enabled && isEnabled` 语义不变，§4 像素实测 `enabled: false` ≡ `.disabled(true)` |
| ⑤ 文档卫生 | §6 回滚合并为一节（去掉重复）；`apply.sh` / `rollback.sh` 的「仅 2026-12-07 时点」已标注并实测 rc=3；§5 补现仓重编字节数 |
