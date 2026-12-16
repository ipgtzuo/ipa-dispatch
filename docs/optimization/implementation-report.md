# P0 三条修复实施报告（#16）

> 实施人：玄策（mem_coder）· 2026-12-07
> 依据：`ipa-dispatch/docs/optimization/plan.md`（观澜 #15，白砚复核过行号）+ 墨渊 thread seq=3 的四项要求
> 交付落点：`ipa-dispatch/Sources/`（**已真实写入**，见 §2.3 读回证据与 mtime 证据链）

## 1. 结论

P0 三条已改完并落到 `Sources/`，共动 **5 个文件**（三条改动 + 1 个同源缺陷 + 1 处 plan 之外的同类小字）：

| # | 条目 | 文件 | 结果 |
| --- | --- | --- | --- |
| 5 | 回车不再写机 | `ContentView.swift:878`、`IPADispatchApp.swift:29` | 两处 `.return + 空修饰键` → `.command`（⌘↩） |
| 17 | inkFaint 对比度 | `Theme.swift:26-29` | 浅 `#6B6960` / 深 `(0.560,0.570,0.530)` |
| 17 | paperDeep 上禁用小字色 | `ContentView.swift:154/164/186/198/261/272`、`CertificateViews.swift:188` | 7 处 `inkFaint`/`inkSoft` → `ink` |
| 4 | 按钮嵌套 | `Components.swift:450-498` | AddRow 两按钮平级，整行点击移到按钮下层 |

- 构建（`swiftc`）：**rc=0**，产物 `/tmp/p0/IPADispatch-patched` 4,097,024 B，sha256 `e16a9225…019`，启动烟测通过；
- 自证：`python3 ipa-dispatch/docs/optimization/verify-fixes.py` → **29 项断言全过，rc=0**；
- 仓库自带 `swift build` 本机跑不动（`Package.swift` dataless），替代口径与实测见 §2.1 —— 是环境卡点，不是代码问题。

## 2. 先解决源码物化：我选的是第二条路

墨渊给的两条路径我都实测了，**选路径二**：以 `~/Downloads/ipa-dispatch-build/src/` 为写盘源，改完回灌 `ipa-dispatch/Sources/`，并逐文件 sha256 比对。

为什么不能用路径一（Finder/`brctl` 物化）：

```bash
brctl download ipa-dispatch/          # rc=0，但文件依旧 dataless（无效果）
brctl download -v ipa-dispatch/       # illegal option
brctl status                          # last-sync 2026-12-02 12:56，98.4h ago，needs-sync
```

为什么「整目录 rsync 快照」也做不到（墨渊提的第 4 项第 1 条）：

```bash
timeout 45 rsync -a --exclude .build ipa-dispatch/ ~/Downloads/ipa-p0-snapshot/
# rsync rc=124（超时），Sources/ 只有 0 个文件复制成功——它卡在读第一个 dataless 文件
```

等价快照已产出在 `~/Downloads/ipa-p0-snapshot/`：5 个改动文件的**改前原件**（取自镜像，且已与 #2 扫描器快照逐字节核对）+ 其余 12 个文件的 SHA-256 登记（来自 #2 快照，原文件 dataless 读不出内容），附 `MANIFEST.json` 说明每条来源、`sha256.txt` 17 行。仓库内另有一份精简单文件快照 `ipa-dispatch/docs/optimization/snapshot-before/`（6 文件 + `sha256.txt`），回滚直接用它。

### 2.1 构建：为什么是 `swiftc`

| 尝试 | 结果 |
| --- | --- |
| `swift build --package-path .` | 40 s 无输出，rc=124 |
| `swift package dump-package` | 30 s 无输出，rc=124 |
| `cat Package.swift`（289 B） | 15 s 挂起，rc=124 |

`Package.swift` 是 dataless 且不在本卡 writeScope，SPM 拿不到包清单就停住。替代口径用 `swiftc` 直接编 17 个源文件（走同一套前端/后端编译器环节，只是跳过包清单解析）：

```bash
# 改前基线（镜像原样，未打补丁）
swiftc -O -parse-as-library -target arm64-apple-macosx14.0 \
       -o /tmp/p0/IPADispatch /tmp/p0/src/*.swift          # rc=0，4,148,648 B，仅 1 条无关警告

# 改后（12 个原样 + 5 个补丁文件）
rm -rf /tmp/p0/build && mkdir /tmp/p0/build
cp ~/Downloads/ipa-dispatch-build/src/*.swift /tmp/p0/build/
cp /tmp/p0/patch/{ContentView,Theme,Components,IPADispatchApp,CertificateViews}.swift /tmp/p0/build/
swiftc -O -parse-as-library -target arm64-apple-macosx14.0 \
       -o /tmp/p0/IPADispatch-patched /tmp/p0/build/*.swift   # rc=0
```

产物：`/tmp/p0/IPADispatch-patched`，4,097,024 B，mtime 2026-12-07 01:30:38，
sha256 `e16a9225dd84a07596dc095eba5cff9a2d1705d30a42aa4d36cf1a30cd45b019`。
启动烟测：`/tmp/p0/IPADispatch.app/Contents/MacOS/IPADispatch` 拉起后进程存活 ≥4 s、stderr 0 字节。

### 2.2 逐处改动

**第 5 条（2 处）**

| 文件:行号 | 改前 | 改后 |
| --- | --- | --- |
| `Sources/ContentView.swift:878` | `.keyboardShortcut(.return, modifiers: [])` | `.keyboardShortcut(.return, modifiers: .command)` |
| `Sources/IPADispatchApp.swift:29`（Install 菜单项） | `.keyboardShortcut(.return, modifiers: [])` | `.keyboardShortcut(.return, modifiers: .command)` |

第二处是核对时发现的同源缺陷（plan 只列了 ContentView 那处）。不改它，「回车不再写机」仍不成立——菜单项回车同样走 `model.requestInstall()`。

#### 为什么 `IPADispatchApp.swift:29` 属于第 5 条，而不是范围外改动

第 5 条的目标是「回车不再写机」，判定口径是「单独按回车不再触发安装动作」。回车触发写机的入口在全仓有两个，都是 `keyboardShortcut(.return, modifiers: [])`：

- `ContentView.swift:878`：安装按钮（plan 列的就是这处）；
- `IPADispatchApp.swift:29`：`CommandMenu("Install")` 里的安装菜单项，回调同样是 `model.requestInstall()`。

只改前者时，回车仍然命中菜单项、仍然写机——目标没达成，而我却在报告里写「回车不再写机」，就是超范围声明。所以这处不是「顺手改」，是第 5 条的必要条件；它落在本卡 writeScope（`ipa-dispatch/Sources/`）内，改动量 1 行。除此之外没有任何第三处 `.return + 空修饰键` 入口（17 个源文件扫过，0 命中）。

**第 17 条 · 色值** `Sources/Theme.swift:26-29`：

```swift
// 改前：深 #787C73 / 浅 #8F8E83
scheme == .dark ? Color(red: 0.470, green: 0.485, blue: 0.450)
                : Color(red: 0.560, green: 0.555, blue: 0.515)
// 改后：深 #8F9187 / 浅 #6B6960
scheme == .dark ? Color(red: 0.560, green: 0.570, blue: 0.530)
                : Color(red: 0.420, green: 0.412, blue: 0.376)
```

**第 17 条 · paperDeep 底色上改用 ink（7 处）**：

| 文件:行号 | 场景 | 改前 → 改后 |
| --- | --- | --- |
| `Sources/ContentView.swift:154` | 侧栏刷新图标 | `p.inkFaint` → `p.ink` |
| `Sources/ContentView.swift:164` | 侧栏「无设备」提示 | `p.inkFaint` → `p.ink` |
| `Sources/ContentView.swift:186` | 侧栏证书管理齿轮 | `p.inkFaint` → `p.ink` |
| `Sources/ContentView.swift:198` | 侧栏「无证书」提示 | `p.inkFaint` → `p.ink` |
| `Sources/ContentView.swift:261` | 就绪卡勾选图标 false 分支 | `p.verified : p.inkFaint` → `p.verified : p.ink` |
| `Sources/ContentView.swift:272` | 就绪卡提示 false 分支 | `p.verified : p.inkFaint` → `p.verified : p.ink` |
| `Sources/CertificateViews.swift:188` | provisioning chip（`.data(8)`，底 `paperDeep`） | `p.inkSoft` → `p.ink` |

侧栏（`ContentView.swift:224` `.background(p.paperDeep)`）与 chip（`CertificateViews.swift:191` `.fill(p.paperDeep)`）是全仓仅有的两处 paperDeep 底色：`#6B6960` 在其上只有 4.26、`inkSoft` 只有 4.27，都不足 4.5，所以这两处的文字统一改用 `ink`（12.82:1）。

`Sources/ContentView.swift:264` 的 `check.1 ? p.inkSoft : p.ink` **保持原样**：就绪卡外框是 `p.card`（`:278-280`），`inkSoft` on card = 4.67 ≥ 4.5，不触犯硬规则；plan 的行号清单也没列它。

**第 4 条** `Sources/Components.swift:450-498` 整段重写：

```swift
struct AddRow: View {                                   // :450
    var body: some View {
        let p = Palette(scheme: scheme)
        HStack(spacing: 8) {                            // :455  原此处是 Button {
            Button { model.chooseFiles() } label: { … }  // :456-467  加号，独立按钮(.plain/.disabled)
            Spacer()                                    // :468
            Button { model.showURLDownload = true } label: { … }   // :469-480  链接，独立按钮
            Text(model.t("dropHint"))                    // :481-483  文案/字号/配色原样
        }
        .foregroundStyle(p.inkSoft).padding(.vertical, 13).padding(.horizontal, 4)
        .background(                                    // :488  手势在按钮下层
            Rectangle().fill(Color.clear).contentShape(Rectangle())
                .onTapGesture {                         // :492
                    guard !model.isInstalling else { return }
                    model.chooseFiles()
                }
        )
    }
}
```

手势放 `background` 的原因：SwiftUI 里父视图 `onTapGesture` 与子 `Button` 会同时命中，若把手势挂在 HStack 上，点「链接」会既开下载窗又弹选择框——第 4 条那个 bug 换个位置复发。放进 `background` 后按钮先命中，空白区才落到整行手势（白砚预警给的做法 1）。

### 2.3 落盘证据（不是镜像冒充）

```bash
cd ipa-dispatch
for f in Theme ContentView Components IPADispatchApp CertificateViews; do
  cmp -s "Sources/$f.swift" "/tmp/p0/patch/$f.swift" && echo "$f == 补丁源 OK"
done        # 五行全 OK
timeout 10 head -3 Sources/Theme.swift     # import SwiftUI / 空行 / struct Palette {（可读）
```

| 文件 | 字节 | flags | mtime | sha256 |
| --- | --- | --- | --- | --- |
| `Theme.swift` | 6487 | `-` | 12-07 01:25 | `56482a8baec1e6fc…269b57d` |
| `ContentView.swift` | 35879 | `-` | 12-07 01:25 | `b8e4b363cceeb314…2871191` |
| `Components.swift` | 39252 | `-` | 12-07 01:27 | `79f163a5e836b217…955434` |
| `IPADispatchApp.swift` | 1813 | `-` | 12-07 01:28 | `9f21a7a3904892ed…5f295d` |
| `CertificateViews.swift` | 16669 | `-` | 12-07 01:30 | `3d52c586e1d4cee9…c186e59` |
| `DeviceState.swift`（副作用） | 6616 | `-` | 12-07 01:21 | `c116656bd6ee22f9…1192bf` |

其余 **11 个文件仍 `compressed,dataless`、mtime 停在 11 月**（AppModel Nov 21 01:57 / CertificateStore Nov 10 02:07 / DeviceStore Nov 20 17:04 / ICloudFile Nov 20 17:06 / IPADispatchApp… / IPAInspector Nov 20 17:06 / Localization Nov 21 01:47 / Models Nov 21 01:45 / ProcessRunner Nov 10 01:14 / URLDownloader Nov 21 01:31 / UpdateCenter Nov 29 20:20 / UpdateCenterView Nov 29 20:34），未触碰、大小与 #2 快照一致。

## 3. 验证：一条命令

```bash
python3 ipa-dispatch/docs/optimization/verify-fixes.py     # → 29 项断言，失败 0，rc=0
```

脚本读的是改后真实源码（`ipa-dispatch/Sources/`），对比度按源码 RGB 现算（sRGB 线性化 + `(L亮+0.05)/(L暗+0.05)`）。

### 第 5 条

- `ContentView.swift:878`、`IPADispatchApp.swift:29` 均为 `.keyboardShortcut(.return, modifiers: .command)`；
- 17 个源文件扫 `.keyboardShortcut(.return, modifiers: [])` → **0 命中**（扫的是含补丁的构建副本；`Sources/` 里 11 个 dataless 文件内容与镜像同源，已在 #2 快照用 SHA-256 核过 17/17）；
- `UpdateCenterView.swift:506/:951` 的 `.cancelAction`/`.defaultAction` 是对话框按钮，不是安装写机路径，保留。

等价性：安装按钮与菜单项都变 ⌘↩，**单独按回车不再触发任何安装动作**（快捷键没删，只加修饰键）。运行时按键观察由 #18 做。

### 第 17 条：对比度实算（改前 → 改后）

| 前景 / 底色 | 改前 | 改后 | 要求 |
| --- | --- | --- | --- |
| 浅 inkFaint / paper | 2.81:1 | **4.66:1** | ≥4.5 |
| 浅 inkFaint / card | 3.19:1 | **5.29:1** | ≥4.5 |
| 深 inkFaint / 深 card | 3.66:1 | **4.92:1** | ≥4.5 |
| 浅 inkFaint / paperRaised | 3.07:1 | 5.09:1 | 参考 |
| 浅 inkFaint / paperDeep | 2.57:1 | 4.26:1 | ❌ → 该底色改用 ink |
| 浅 inkSoft / paperDeep | — | 4.27:1 | ❌ → 该底色改用 ink |
| 浅 ink / paperDeep（侧栏 6 处 + chip） | 12.82:1 | 12.82:1 | ≥4.5 |
| 深 ink / 深 paperDeep | 15.48:1 | 15.48:1 | ≥4.5 |
| 深 inkFaint / 深 paper | 4.26:1 | 5.71:1 | 参考 |

### 第 4 条

静态断言（脚本）：AddRow 内 `Button {` 恰 2 个且平级、外层是 `HStack`、手势在 `.background(Rectangle…contentShape…)` 内、仅一个 `onTapGesture`、带 `isInstalling` 守卫、两按钮各自 `.plain`、`dropHint` 文案/字号/`p.inkFaint` 原样。

**我没有宣称这一条已经在运行态解决**。我实测过的只有：编译通过、静态结构如上、以及 §2.1 的启动烟测（进程能起来）。至于「点 URL 之后外层到底有没有被触发」，判定责任在 #17 青岚的交互核验与 #18 白砚的独立复验——他们复现出双触发，我按他们的复现换独立层再出一版，不争口径。

`background` 写法的依据是 SwiftUI 命中测试顺序（按钮在上层先命中），这是代码结构层面的判断，不是实测观察；写在这里是为了让复验的人知道该测什么。

## 4. 偏离与「我没改什么」

1. **多改 2 个文件**：`IPADispatchApp.swift`（Install 菜单项的回车写机入口，1 行）与 `CertificateViews.swift`（chip 前景 `inkSoft`→`ink`，1 行）。前者是 plan 漏列的同源缺陷；后者是墨渊 thread seq=3 点名的 paperDeep 小字规则。
2. **`:264` 未改**（`inkSoft`，底色是 `card` 4.67:1，达标）。
3. **构建走 `swiftc`**：`Package.swift` dataless，SPM 跑不动；未改 `Package.swift`、未注释任何代码、未删快捷键。
4. **`Sources/DeviceState.swift` 被物化**（写可行性实验，内容零变化，6616 B，mtime 01:21）——不属三条改动，列出以免被当意外。
5. **未碰**：其余 11 个 `.swift`（大小与 #2 快照一致）、`Package.swift`、`Tests/`、`Assets/`、`reports/ui-audit/`、`scripts/ui-audit/`；文案一条没改（`dropHint`、`addMore`、`url.import` 等 key 原样）。

## 4.5 两条边界，分开陈述

1. **仓库源码已落盘**：`ipa-dispatch/Sources/` 下 5 个改动文件是真实写入的（无 dataless、可读、`cmp` 与补丁源一致、sha256 见 §2.3）。这条成立。
2. **SPM 构建（`swift build`）没有跑过**：`Package.swift` 是 dataless 且在本卡 writeScope 之外，我没有物化它、也没有改它；`swift build` / `swift package dump-package` 在本机都是 25–40 s 挂死（rc=124）。我给出的是 `swiftc -O -parse-as-library` 直接编 17 个文件的 rc=0 结果——证明代码能编过，但**不等于**仓库的官方构建方式跑通。这一条请白砚按环境卡点处理，不要当成「SPM 已验证」。

## 5. 回滚

```bash
cd ipa-dispatch
for f in Theme ContentView Components IPADispatchApp CertificateViews; do
  cp "docs/optimization/snapshot-before/$f.swift" "Sources/.tmp-$f.swift"
  mv "Sources/.tmp-$f.swift" "Sources/$f.swift"
done
shasum -a 256 Sources/{Theme,ContentView,Components,IPADispatchApp,CertificateViews}.swift
# 期望：56482a8b / e5d3752a / 0b4b7efd / 63fe6fe9 / d4ae3918
```

`docs/optimization/snapshot-before/sha256.txt` 是 6 个改前文件的哈希（含 DeviceState），逐行比对即可判定恢复成功。全目录备份额外在 `~/Downloads/ipa-p0-snapshot/`。

## 6. 交给 #17（青岚）的产物

| 项 | 值 |
| --- | --- |
| **权威路径**（稳定，不会随 /tmp 清理消失） | `~/Downloads/ipa-p0-build-01M965PVYFGMEVTV3EHARQ/IPADispatch-patched` |
| 可双击 .app（同上目录） | `~/Downloads/ipa-p0-build-01M965PVYFGMEVTV3EHARQ/IPADispatch.app` |
| 临时镜像路径（同字节，仅应急） | `/tmp/p0/IPADispatch-patched` |
| 字节 / mtime | 4,097,024 B / 2026-12-07 01:32:20（稳定路径）／01:30:38（/tmp 原件，字节相同） |
| sha256（两条路径相同） | `e16a9225dd84a07596dc095eba5cff9a2d1705d30a42aa4d36cf1a30cd45b019` |
| 同目录附带 | `patched-src/`（5 个补丁源）、`patched-src-full-lean/`（17 个编译用源）、`sha256.txt` |
| 可双击的 .app | `/tmp/p0/IPADispatch.app`（Info.plist 手写，`local.ipa-dispatch.patched`） |
| 签名 | linker-signed ad-hoc；无 quarantine；`spctl` rejected（未公证），`open` 被拦时 `codesign --force --sign - <路径>` |

**回归里应标为预期变化**：侧栏小字与 chip 由浅灰/浅墨变深墨（对比度修复）；就绪卡未勾选/不可安装文字由浅灰变深墨（plan §2 声明的取舍）。`dropHint` 与 AddRow 布局/内边距未变，预期只有文字颜色差异。

## 7. 给白砚的复验入口

1. `python3 ipa-dispatch/docs/optimization/verify-fixes.py` → 29 项断言、rc=0；
2. `timeout 10 head -3 ipa-dispatch/Sources/Theme.swift` → 能读出内容（证明不是镜像冒充）；
3. `timeout 15 ls -lO ipa-dispatch/Sources/*.swift` → 6 个 `-`（5 改动 + DeviceState）、11 个 `compressed,dataless` 且 mtime 停在 11 月；
4. `sha256` 五行与 §2.3 表逐字比对；
5. 运行时点击/按键等你那一轮，需要我配合随时说。
