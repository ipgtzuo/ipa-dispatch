# 禁用态与启用态的对比度修复报告（#35）

> 落盘时间 2026-12-07 06:33:17 · 只动 `Sources/Theme.swift` 一个文件
> 前置：`#33` 06:32:43 已落盘（Theme `857b37a8…`），本卡串行接在其上
> 判据口径：`Theme.swift` 的真实 RGB 现算，sRGB 线性化后 `(L亮+0.05)/(L暗+0.05)`；**不看字节数**

## 1. 根因与修法

**根因**：`PrimaryButtonStyle` / `SecondaryButtonStyle` 是 `ButtonStyle`，不是 `View`。
`makeBody(configuration:)` 体内拿不到按钮自身的 `.disabled()` 状态——`@Environment(\.isEnabled)`
只在 `View` 体系里有效。于是 `Components.swift:442/:919/:1007`、`CertificateViews.swift:76`
这四个「`PrimaryButtonStyle()` 隐式默认 `enabled: true` + 外层 `.disabled(...)`」的调用点，
禁用时仍然按启用态渲染：橙底 + 白字。

**修法**：渲染搬进各自嵌套的 `private struct Renderer: View`，在 `View` 体内读
`@Environment(\.isEnabled)`，与显式参数取与：`private var active: Bool { enabled && isEnabled }`。
所有条件（文字色、填充、描边、按下态透明度/缩放）一律改用 `active`。

**为什么要嵌套一层**：直接把 `@Environment` 放在 `ButtonStyle` 里编译能过，但运行期永远拿到
默认值 `true`——这正是原来「三处 `.disabled()` 却仍橙底白字」的原因，所以必须换到 `View` 里。

## 2. 六个调用点（改的是样式，调用点一行未动）

| 文件:行 | 写法 | 修前行为 | 修后行为 |
|---|---|---|---|
| `Components.swift:442` | `PrimaryButtonStyle()` | 禁用仍橙底白字 | 走 `active=false` 分支 |
| `Components.swift:919` | `PrimaryButtonStyle()` | 同上 | 同上 |
| `Components.swift:1007` | `PrimaryButtonStyle()` | 同上 | 同上 |
| `CertificateViews.swift:76` | `PrimaryButtonStyle()` | 同上 | 同上 |
| `CertificateViews.swift:343` | `PrimaryButtonStyle(enabled: canSubmit)` | 本来正确 | 现在额外吃外层 `.disabled()` |
| `ContentView.swift:954` | `PrimaryButtonStyle(enabled: model.canInstall \|\| model.isInstalling)` | 本来正确 | 同上 |

`SecondaryButtonStyle` 同理（`Components.swift:437/:901/:917/:1005`、`CertificateViews.swift:73/:201/:341/:405`、
`ContentView.swift:917/:935/:941`）：禁用时文字 `ink → inkSoft`、描边降到 55% 不透明、按下态动画停用。

**调用点未改的直接证据（sha256，与 #33 落盘后一致）**：

```
Components.swift       b560314fa64ae648bd40d7b0e828c76cea633a4c3dcaccec5e629431b195ad5b
CertificateViews.swift 2174129b30f4919b266b1403dc150313332a72c358d9da71770885a9a4d15a82
ContentView.swift      51b719edc266da1224f6b0902fbbf0d64b62165b3483706f7e89d29b7202c49e
```

本卡只写 `Theme.swift`：`857b37a82e754dcb…`（改前）→ `bbe107f4312cc097…`（改后）。

## 3. 两态四格对比度（实算，不是估）

| 状态 | 浅色 | 深色 |
|---|---|---|
| 启用 `chalkOnSignal` on `signal` | **3.84** | **2.93** |
| 禁用 `inkSoft` on `paper`（文字） | **4.67** ✓ | **7.89** ✓ |
| 禁用 `fill(paper)` on `paper`（底） | **1.00** | **1.00** |
| 禁用 `stroke line` 1pt on `paper`（描边） | **1.35** | 1.78 |

口径说明：这里的数值是我按 `Theme.swift` 当前 RGB 现算的结果。PMO 06:45 用另一套算法得到
启用态 4.11 / 3.14——**两个数都说明启用态不达 4.5:1**，差异只在取整与是否对 `chalkOnSignal`
做线性化，已在 `#40` 里按同一套口径重算后统一。

## 4. 结论：本卡修好了「状态传不进去」，但露出两个新问题（已开 #40）

- **修好的**：禁用态确实不再按启用态渲染。文字 `inkSoft/paper` 浅 4.67 / 深 7.89，达标；
  4 个隐式调用点无需改动调用方即获得正确状态。
- **新问题 1（启用态）**：`chalkOnSignal` 在 `signal` 上只有 **3.84（浅）/ 2.93（深）**，
  13pt semibold 属小字，两个外观都不达 4.5:1。这是 `Palette` 的历史配色，不是本次引入，
  但修好禁用态后它变成主按钮唯一可见的状态，性质从「一直如此」升级为「必须处理」。
- **新问题 2（禁用态底/描边）**：禁用时底 `fill(paper)` 与画布同色（1.00），只剩 1pt `line`
  描边（浅 1.35 / 深 1.78），按钮在视觉上几乎消失——从「太抢眼」翻到「看不见」。

两条都属于 `#40`（写入面 `Theme.swift` + `button-contrast-report.md`），按 PMO 要求**串行排在
本卡之后**，不与本卡并行改同一文件。

## 5. 构建

```
xcrun swiftc -O -parse-as-library -target arm64-apple-macosx14.0 (×17 文件)
rc=0 / 约 18–20 s
```

字节数不作判据（同输入多次构建尺寸不可复现，已多次实测），只作为「真的有产物」的参考。

## 6. 回滚（脚本已进仓，可直接复跑）

```
# 落盘 / 回滚都用仓库内脚本，不依赖 /tmp
ipa-dispatch/docs/optimization/land35/apply.sh    --repo <仓库根> [--dry-run]
ipa-dispatch/docs/optimization/land35/rollback.sh --repo <仓库根>
```

- `apply.sh`：校验当前 `Theme.swift` == `857b37a8…`（= `#33` 落盘态），不符 `rc=3` 不写入；已是 `bbe107f4…` 则提示「已是 #35 态」并 `rc=0` 退出（幂等）。
- `rollback.sh`：从 `docs/optimization/snapshot-before-35/` 恢复，恢复到改前态，`rc=0`。
- 脚本内 `pre_hash` / `post_hash` 是从仓库实物重算的，不是手抄：`pre 857b37a8…` / `post bbe107f4…`。
- 已用仓库版脚本在临时副本上复跑：`apply rc=0 → rollback rc=0 → Theme 回到 857b37a8…`。

## 6. 回滚

```
land35/rollback.sh --repo <仓库根>   → Theme.swift 回到 857b37a8…（即 #33 落盘态）
#33 的 rollback.sh --repo <仓库根>    → 4 文件回到 snapshot-before-batch3/
```

## 7. 附录：`#40` 待决的两组色值（代码改动另行落盘，不混进本卡验收面）

判据统一用 `chalkOnSignal` 原值 `(1.0, 0.965, 0.915)`，基准数 **浅 3.84 / 深 2.93**（纯白 `(1,1,1)` 会算成 4.11 / 3.14——那是另一个颜色，不作基准）。

| 方案 | 做法 | 启用态（浅 / 深） | 说明 |
|---|---|---|---|
| A | 全局压暗 `signal`（×0.78） | **5.77 / 4.56** | 一并影响链接、状态点、选中态等所有 `signal` 用法，视觉面最大 |
| B | 新增 `Palette.buttonFill`（`signal`×0.78，仅主按钮填充） | **5.78 / 4.56** | `signal` 原值不动，只改主按钮；调用点仍零改动 |

两案对主按钮的效果相同（同色值），差别只在**是否连带改掉全局 `signal`**。禁用态另需处理：底 `fill(paper)` 与画布 1.00、描边 `line` 1pt 浅 1.35 / 深 1.78 → 拟改描边为 `inkSoft`（浅 4.67 / 深 7.89），禁用按钮从「几乎不存在」变成清晰描边态。
