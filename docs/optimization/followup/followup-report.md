# 遗留对比度修复：补丁定版与落盘脚本（#25 交付）

> 执行：玄策（mem_coder）· 2026-12-07 · 依据：`reports/ui-audit/design-tokens/decisions.md`（#21）
> 卡：`tsk_01M96AJXFT0PRE87W7BH1M` · writeScope：`ipa-dispatch/docs/optimization/followup/`

> ## ⚠️ 本补丁尚未应用到 Sources
> `ipa-dispatch/Sources/` 当前仍是 **#16 终态**（`ContentView.swift` `b8e4b363…`、`Theme.swift` `56482a8b…`，本卡落盘前后都核过，见 §5）。
> 需要人工执行 `bash ipa-dispatch/docs/optimization/followup/apply.sh` 才会生效；本卡对 `Sources/` **零写入**。

## 1. 交付物

| 路径 | 内容 |
|---|---|
| `followup/patch/ContentView.swift` | 改后完整文件（35864 B，`55ee08ae…`） |
| `followup/patch/Theme.swift` | 改后完整文件（6482 B，`092c25cd…`） |
| `followup/patch/changes.diff` | unified diff，base = #16 终态 `patched-src-full-lean`（46 行） |
| `followup/base/` | #16 终态副本 + `sha256.txt`（回滚基准，见 §6） |
| `followup/apply.sh` | 校验 sha256 → cp 临时名 + mv 覆盖 → 打印落盘 sha |
| `followup/rollback.sh` | 从 `base/`（默认）或 `snapshot-before/`（显式）恢复 |
| `followup/followup-report.md` | 本文件 |

## 2. 五处逐条（卡面 5 处 → 实际 4 处改动 + 2 处不改的实测依据）

对比度算法（WCAG 2.x）：`c ≤ 0.04045 ? c/12.92 : ((c+0.055)/1.055)^2.4` 做 sRGB 线性化；
`L = 0.2126R + 0.7152G + 0.0722B`；`ratio = (L亮 + 0.05) / (L暗 + 0.05)`。以下 L 值均为本轮现算。

调色板实测亮度：`L(ink)=0.013379`、`L(inkSoft)=0.140331`、`L(inkFaint)=0.140897`、`L(paper)=0.839796`、`L(paperRaised)=0.922429`、`L(paperDeep)=0.762501`、`L(signal)=0.205575`、`L(chalkOnSignal)=0.931190`。

### 2.1 `ContentView.swift:311`（已连接状态文字）— 第 3 批

- 改前：`device.connected ? p.verified.opacity(0.8) : p.inkFaint`
- 改后：`… : p.ink`
- 底色 `paperDeep`。改前 `(0.812501)/(0.190897) = 4.26`；改后 `(0.812501)/(0.063379) = 12.82`。

### 2.2 `ContentView.swift:368`（证书到期标签）— 第 3 批

- 改前 `.foregroundStyle(p.inkFaint)` → 改后 `.foregroundStyle(p.ink)`
- 底色同 `paperDeep`：4.26 → **12.82**（算式同上）。

### 2.3 `ContentView.swift:812`（安装按钮下方 nextHint）— 第 3 批

- 改前 `p.inkFaint` → 改后 `p.ink`
- 底色 `paperRaised`。改前 `(0.972429)/(0.190897) = 5.09`；改后 `(0.972429)/(0.063379) = 15.34`。

### 2.4 `Theme.swift:89` / `:93`（`PrimaryButtonStyle` 禁用态）— 第 3 批

- **改前的真实配色**（`base/Theme.swift:89-97` 实测）：禁用时字 `inkFaint`、底 `Color.clear`（透明 → 透出容器底色）、描边已有 1pt `line`。
  所以改前不是「橙底白字」——橙底白字（`chalkOnSignal` 压 `signal`，`(0.981190)/(0.255575) = 3.84`）是**启用态**的配对。按透出底色计：
  - 浅色 `inkFaint/paper`：`(0.889796)/(0.190897) = 4.66`；若容器是 `card`：`(1.010507)/(0.190897) = 5.29`
  - 深色 `inkFaint/paper`：`(0.329332)/(0.057653) = 5.71`；若容器是 `card`：`(0.329332)/(0.066998) = 4.92`
- 改后：字 `inkSoft` + 底 `paper` + 描边 `line`（`stroke` 那行未改），`(0.889796)/(0.190331) = 4.67`（浅）、`(0.455164)/(0.057653) = 7.89`（深）。
- **本条的实际收益要如实说**：对比度 4.66 → 4.67，几乎为零（与 §2.6 同性质）。这条的改动价值在**形态**——禁用态从「透明底 + 一圈描边」变成「实心 paper 底」，与启用态（橙底）形成明确的实心/空心区分，而不是靠把字调灰。若只按对比度评，本条可以不改。**这与 `decisions.md` §5 记的「1.34」不一致：1.34 是 `inkFaint` 与 `signal` 硬比的数（`(0.255575)/(0.190897) = 1.34`），代码里禁用态并不存在这个配对**（底是透明的），已在 §9 列为需订正的口径。
- 决定书 §5 明确否掉「整块同乘 opacity」：0.45 合成 → 1.84、0.55 → 2.12、0.60 → 2.27，均读不清。

### 2.5 `ContentView.swift:809`（`Text("·")` 装饰点）— **不改**，实测依据

决定书 §3 判定它是装饰点、同组只改 `:812` 的 `nextHint`。数值上也不需要它动：
`inkFaint` 在 `paperRaised` 上已 **5.09 ≥ 4.5**（`(0.972429)/(0.190897)`），本来就是达标的；
改 `ink` 只会把装饰点做得比主文案更黑，破坏层级。故本条不占改动。

### 2.6 `CertificateViews.swift:196`（`+N` 溢出计数）— **不改**，实测依据

底色是 `paperDeep`（`:191` `.fill(p.paperDeep)`）。
- 现状 `inkFaint/paperDeep` = `(0.812501)/(0.190897)` = **4.26**
- 若按卡面改 `inkSoft`：`(0.812501)/(0.190331)` = **4.27** —— 提升 **0.01**，视觉与合规上等于没改。
决定书 §4 因此判「不改」。要真达标得改底色或换 `ink`（那是另一种形态变更，不在本批）。

**结论：4 处改动、2 个文件、diff 计 5 行增 5 行删**（`ContentView.swift` 3 处 6 行 + `Theme.swift` 1 处 2 行）。

## 3. 构建

```
swiftc -O -parse-as-library -target arm64-apple-macosx14.0 \
  -o /tmp/p0b/IPADispatch-followup /tmp/p0b/build/*.swift
```
- rc=0，耗时 18.7 s
- 产物 `/tmp/p0b/IPADispatch-followup`，sha256 `0893cf0a48b10501cc3c5db89e31866762e66ba1e5bc4b97832803833302501a`，**本次实测 4,097,032 B**
- 字节数只作参考：白砚用同一套 17 文件编出 4,087,376 B。`swiftc` 产物不保证字节可复现，尺寸会随编译单元顺序/路径变化。**判定构建通过的标准是 rc=0 且产物能运行，不是字节数吻合。**
- 输入 17 个 .swift = #16 的 14 个原样 + 本批 2 个（`ContentView`、`Theme`）+ #16 已改的 1 个（`IPADispatchApp`）
- 边界：`swift build`（SPM）未跑——`Package.swift` 不在任何已授权 writeScope 且处于 iCloud dataless，25–40 s 内无输出；与本批同口径的验证用上面这条 `swiftc`。

## 4. 落盘/回滚脚本演练（全部在 `/tmp/sim` 上跑，未碰真实 `Sources/`）

| # | 场景 | 期望 | 实测 |
|---|---|---|---|
| T1 | `apply.sh --dry-run`（base 态） | 0 | **0** |
| T2 | `apply.sh`（base→patched） | 0 | **0**，两文件 sha 均等于 `patch/` 的期望值 |
| T3 | `apply.sh` 二次 | 3 | **3**（`base 校验失败，未做任何写入`） |
| T4 | `rollback.sh --dry-run`（patched 态） | 0 | **0** |
| T5 | `rollback.sh`（patched→base） | 0 | **0**，恢复 `b8e4b363…` / `56482a8b…` |
| T6 | `rollback.sh` 二次 | 3 | **3**（`状态校验失败，未做任何写入`） |
| T7 | 篡改 `patch/Theme.swift` 后 `apply.sh` | 1 | **1**（`补丁文件被改动过`） |
| T8 | `rollback.sh --from snapshot-before` | 0 | **0**，恢复原始态 `e5d3752a…` / `58de2b80…` |
| T9 | 目标缺 `Theme.swift` | 3 | **3** |

脚本按 **macOS 自带 bash 3.2** 编写：初版用了 `declare -A`（bash 4 特性），在 3.2 上退化成算术求值、静默报 `unbound variable`；已改为 `case` 查表，并把所有 `$var` 统一写成 `${var}`（bash 3.2 在非 ASCII 紧邻时会吞掉后续字节当变量名）。两份脚本 `bash -n` 通过。

## 5. 只读边界自证

- 落盘前后 `Sources/ContentView.swift` = `b8e4b363cceeb3149a974dc87fff88f0707421857043f90333a2650292871191`、`Sources/Theme.swift` = `56482a8baec1e6fcb26ff38989c2affceb43fa591191ed69bcf8bc561269b57d` —— 与 #16 终态一致，本卡零写入。
- 本卡全部产物都在 `ipa-dispatch/docs/optimization/followup/` 下；演练目录是 `/tmp/sim`、`/tmp/sim2`。

## 6. 回滚基准为什么不用 `snapshot-before/`

`ipa-dispatch/docs/optimization/snapshot-before/` 存的是 **#16 开工前** 的原件
（`ContentView.swift e5d3752a…`、`Theme.swift 58de2b80…`）；本批的起点是 **#16 终态**
（`b8e4b363…` / `56482a8b…`）。若用 `snapshot-before` 回滚本批，会连 #16 的 P0 三条一起撤掉。
所以 `rollback.sh` 默认从 `followup/base/`（#16 终态副本）恢复，要回到原始态必须显式加 `--from snapshot-before`，并在输出里打警告。

## 7. 本批不覆盖项

1. `ContentView.swift:809`（装饰点）：按决定书 §3 保留，数值本来达标（5.09）。
2. `CertificateViews.swift:196`：按决定书 §4 不改，改 `inkSoft` 只提升 0.01。
3. 运行态行为（按钮是否真的变灰、禁用态点击是否被拦、回车是否仍写机）：本批只做静态配色/形态，运行态属 #17/#18。
4. 其他 15 条建议：不在本批范围。
5. `ipa-dispatch/Sources/` 的实际写入：本卡明确不做，交人工 `apply.sh`。

## 8. 人工落地步骤

```bash
cd <repo>
bash ipa-dispatch/docs/optimization/followup/apply.sh --dry-run   # 先看校验
bash ipa-dispatch/docs/optimization/followup/apply.sh             # 真落盘，会打印每个文件 sha256
# 需要撤销时
bash ipa-dispatch/docs/optimization/followup/rollback.sh
```

`apply.sh` 两条硬约束：目标文件 sha256 必须等于 base（不等于 → rc=3，不写一行）；补丁自身 sha256 必须等于预期（被改过 → rc=1，不写一行）。落盘一律 `cp` 到 `.apply-<name>.<pid>` 再 `mv` 覆盖——**不读取被覆盖文件的旧内容**，因此对 iCloud dataless 文件也安全。

## 9. 需订正的上游口径（本卡不改别人的文件）

1. **`decisions.md` §5 的「1.34」不成立**：该数按 `inkFaint` 与 `signal` 相比算得（`(0.255575)/(0.190897) = 1.34`），但代码里禁用态的底是 `Color.clear`（透明），这个配对并不存在。按实测，禁用态改前是 `inkFaint/paper` = 4.66（浅）/ 5.71（深）。
2. 由此，本批四处里第 4 处（`Theme.swift:89/:93`）在**对比度**上几乎无收益（4.66 → 4.67），价值在形态（实心/空心区分）。若验收标准只看对比度，这一处可降级为「形态改进」而不是「合规修复」。
3. 以上两点属 `reports/ui-audit/design-tokens/decisions.md`（#21，知微）与 #22 卡面的口径问题，本卡 writeScope 不含该路径，未做改动，仅记录。
