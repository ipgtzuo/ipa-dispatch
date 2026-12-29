# 主按钮两态对比度修复报告（#40）

时间：2026-12-17 02:40（Asia/Shanghai）。改动文件：仅 `ipa-dispatch/Sources/Theme.swift`（+本报告）。

## 结论

| 卡面硬判据 | 现仓实测 | 判定 |
|---|---|---|
| 启用态文字对比度 ≥4.5（两 scheme） | 白字 on `primaryGradient` 全渐变 21 点最小值 **4.75**（#4262FF 端 4.75 / 中点 5.89 / #2541D8 端 7.43），两 scheme 同值 | **通过** |
| 禁用态与画布可区分、文字仍 ≥4.5 | 本次把禁用填充/描边改为专用令牌；描边对画布/面板 **3.13–3.50**（≥3:1），禁用文字 on 新填充 **5.04 / 6.06**（≥4.5） | **通过** |

- 缺陷 1（启用态）在 #50 Signal Ledger 重设计后已随旧橙色调色板消失：旧值 `chalkOnSignal` on `signal` 4.11/3.14（纯白口径；按 chalkOnSignal 口径 3.84/2.93）已不存在于现仓。现仓启用态是固定钴蓝渐变 + 纯白 `onAccent`，实算 4.75–7.43，**本次未改启用态任何色值**（`Theme.swift:97-100` 保持 `#4262FF→#2541D8`，`onAccent=#FFFFFF`；`onAccent` 在 :68）。
- 缺陷 2（禁用态）在现仓改前仍成立：`PrimaryButtonStyle` 禁用分支是 `.fill(p.card)`（=`field`）+ `strokeBorder(p.borderControl)`（=`hairlineStrong`）。改前实算：填充 on 画布 浅 **1.02** / 深 1.20；描边 on 画布 浅 **1.44** / 深 1.87；on 面板 1.59 / 1.67 —— 填充与画布近乎同色、边界过弱。**本次只改这一处**。

## 一、改动（Theme.swift 改前 `5cde9d9a…7a7970f0` 14,132 B → 改后 `1b82e8e65bdfeb8747971b7ace5c14aa92d1c515b7339cf3d07eb31080232a81` 14,457 B）

`git diff --stat`：`Sources/Theme.swift | 7 +++++--`，1 file changed, 5 insertions(+), 2 deletions(-)。

改后新增令牌（`Theme.swift:69-71`）：

```
    // 主按钮禁用态（#40）：可辨识但不抢眼的中间档；与画布/面板边界 ≥3:1，禁用文字仍 ≥4.5
    static let buttonDisabledFill = Color.dynamic(light: 0xE6EAF4, dark: 0x1F2A3C)
    static let buttonDisabledStroke = Color.dynamic(light: 0x7E8BA1, dark: 0x5B6B85)
```

`PrimaryButtonStyle.Renderer.body` 禁用分支（改后 `Theme.swift:234-237`）：

```
                        } else {
                            shape.fill(Theme.buttonDisabledFill)
                                .overlay(shape.strokeBorder(Theme.buttonDisabledStroke, lineWidth: 1))
                        }
```

改前同处（HEAD `b22390f` 的 `Theme.swift:232-233`）：`shape.fill(p.card)` / `shape.strokeBorder(p.borderControl, lineWidth: 1)`。启用分支、`SecondaryButtonStyle`、其它任何 token 均未动。

### 选值理由
- 浅色描边 `#7E8BA1`：对画布 3.13、对白面板 3.45，达到非文字边界 3:1；比 `inkMuted #627087`（4.56）弱、比原 `hairlineStrong #C5CEDD`（1.44）清晰。深色描边 `#5B6B85`：对画布 3.50、对面板 3.13。
- 浅色填充 `#E6EAF4` 比画布略深（1.09），深色 `#1F2A3C` 比深色画布略亮（1.31）；文字 `inkSoft` 压在其上 5.04 / 6.06 仍 ≥4.5。
- 启用 vs 禁用可分：启用为钴蓝渐变 + 纯白字 + 投影；禁用为无渐变灰填充 + 灰描边 + 灰字。渐变中点 `#3452EC` 对新填充 浅 4.89 / 深 2.45；且在 34pt 高度内启用态有 shadow、禁用态无。

## 二、对比度实算表（sRGB 相对亮度）

公式：对每个通道 c∈{R,G,B} 先线性化 `c/255 ≤ 0.04045 ? c/255/12.92 : ((c/255+0.055)/1.055)^2.4`；相对亮度 `L = 0.2126R + 0.7152G + 0.0722B`；对比度 `(Lmax+0.05)/(Lmin+0.05)`。渐变按 SwiftUI 默认 sRGB 分量线性插值取 21 点（t=0,0.05,…,1），最差点在 t=0。复算脚本逻辑见本节末（纯 Python，无第三方库）。

| 状态 | 外观 | 前景 → 背景 | 实算 | 阈值 | 判定 |
|---|---|---|---|---|---|
| 启用 | 浅色=深色（固定渐变） | #FFFFFF → #4262FF | **4.75** | ≥4.5 | 通过 |
| 启用 | 同上 | #FFFFFF → #3452EC（中点） | **5.89** | ≥4.5 | 通过 |
| 启用 | 同上 | #FFFFFF → #2541D8 | **7.43** | ≥4.5 | 通过 |
| 启用（最差值） | 同上 | 全渐变 21 点最小值 | **4.75** | ≥4.5 | 通过 |
| 禁用·文字 | 浅色 | #56637A (inkSoft) → #E6EAF4 (buttonDisabledFill) | **5.04** | ≥4.5 | 通过 |
| 禁用·文字 | 深色 | #9BA9BF (inkSoft) → #1F2A3C (buttonDisabledFill) | **6.06** | ≥4.5 | 通过 |
| 禁用·描边边界 | 浅色 | #7E8BA1 → 画布 #F2F4F9 | **3.13** | ≥3 | 通过 |
| 禁用·描边边界 | 浅色 | #7E8BA1 → 面板 #FFFFFF | **3.45** | ≥3 | 通过 |
| 禁用·描边边界 | 深色 | #5B6B85 → 画布 #0C111A | **3.50** | ≥3 | 通过 |
| 禁用·描边边界 | 深色 | #5B6B85 → 面板 #151D2B | **3.13** | ≥3 | 通过 |
| 禁用·填充（记录值） | 浅色 | #E6EAF4 → 画布 #F2F4F9 / 面板 #FFFFFF | 1.09 / 1.20 | — | — |
| 禁用·填充（记录值） | 深色 | #1F2A3C → 画布 #0C111A / 面板 #151D2B | 1.31 / 1.17 | — | — |

对照（本次改动前，同公式）：禁用字 on field 浅 5.61 / 深 6.62；填充 on 画布 1.02 / 1.20；hairlineStrong 描边 on 画布 1.44 / 1.87、on 面板 1.59 / 1.67。

```
lin(c): c/=255; return c<=0.04045 ? c/12.92 : ((c+0.055)/1.055)**2.4
L(h): 0.2126*lin((h>>16)&255)+0.7152*lin((h>>8)&255)+0.0722*lin(h&255)
cr(a,b): (max(La,Lb)+0.05)/(min(La,Lb)+0.05)
```

## 三、反例保护：调用点一行未改

`git status --short` 改后仅 `M Sources/Theme.swift`（本报告为新增未跟踪文件）。三个调用点文件改前/改后 sha256 完全一致（在 Theme.swift 修改**之前**与**之后**各算一次）：

| 文件 | sha256（改前 = 改后） | 现仓 `PrimaryButtonStyle` 调用行 |
|---|---|---|
| Sources/Components.swift | `d9c6daec556ca308a2a24bc1f68c356f15b583cb320a7fa8d346de884b672eab` | :442（名字为空，隐式 `.disabled()`）、:923（URL 为空，隐式 `.disabled()`）、:1011（密码 sheet 提交，隐式） |
| Sources/CertificateViews.swift | `cc9a1f785b31df1c57ccf13cabada7aeb98ec60bc5e8e361ebebf057ac5a3f35` | :78（导入 sheet 完成，隐式）、:355（`enabled: canSubmit` 显式） |
| Sources/ContentView.swift | `b293e8a29f394df6213c17d9d2af975e55ff551fbfef1e9546d0dc653ab572aa` | :984（`enabled: model.canInstall || model.isInstalling` 显式） |

说明：卡面写的 `Components 442/919/1007、Cert 76/343、ContentView 954` 是 12-07 时点行号；经 #42/#47/#50 落盘，现仓实读为 **442/923/1011、78/355、984**。六个调用点形态未变（4 隐式 + 2 显式）；`SecondaryButtonStyle` 调用点同样未动（文件 sha 已证）。

## 四、重编

`xcrun swiftc -O -parse-as-library -target arm64-apple-macosx14.0 Sources/*.swift -o /tmp/b40/build2.out`（17 个文件）→ **rc=0 / real 22.12 s / 0 error**；产物 4,532,952 B（仅作参考，不进判定）。`ls -lO Sources/*.swift | grep -c dataless` = 0。

## 五、无头渲图（可选证据，不作主观断言）与边界

用现仓已入库的 `docs/optimization/land35/render-two-states.swift` 配新 `Theme.swift` 渲染（`xcrun swiftc -O -parse-as-library -target arm64-apple-macosx14.0 Sources/Theme.swift docs/optimization/land35/render-two-states.swift -o /tmp/b40/render-two-states && /tmp/b40/render-two-states /tmp/b40/render`；PNG 在 /tmp，未入仓）：

```
light primary-enabled   fill #4F78FB→#365FE3  label #FFFFFF  border #426DEF
light primary-disabled  fill #EBEEF6           label #69778D  border #909DB1
light primary-explicit-off 与 primary-disabled 四项读数完全相同
dark  primary-enabled   fill #4F78FB→#365FE3  label #FFFFFF  border #223355
dark  primary-disabled  fill #29384D           label #ABB8CB  border #6E7F97
dark  primary-explicit-off 与 primary-disabled 读数完全相同
```

（像素读数是渲染后在 harness 背景上的合成采样，与设计令牌值略有混合；`.disabled(true)` 与 `enabled:false` 渲出同一结果，说明环境态与显式参数仍按 `active = enabled && isEnabled` 取与。）

**边界**：色值是对比度公式下的确定结果，已逐格列出；**整窗观感待解锁后由人目视确认**，本报告不对「好看/舒服」作任何断言，也未据此改动任何其它文件。

## 六、回滚

- 改动尚未提交，当前 HEAD `b22390f` 的 Theme 为改前版本：`git checkout HEAD -- ipa-dispatch/Sources/Theme.swift`。
- 或 `cp ~/Downloads/ipa-src-20261217-0240/Theme.swift.orig ipa-dispatch/Sources/Theme.swift`（sha `5cde9d9a1e81d91f52e0a0b50d046a57771006a03155aac39e721d7e9a7970f0`，14,132 B）。
