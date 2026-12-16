# 第二批文案替换实施报告（第 1 / 10 / 14 条）

任务：`#32`（tsk_01M96KJDANG1E8NEHZ6TGM）。本报告只写实测数字，未实测的项显式标「未取证」。

## 1 结论

| 条 | 内容 | 结果 | 实测证据 |
|---|---|---|---|
| 1 | 顶栏副标题去掉写死的「15 Pro Max 专用」 | **已改** | `Localization.swift` 的 `app.subtitle`：zh `IPA 安装与签名` / en `IPA install and signing`（原 zh `15 Pro Max 专用` / en `15 Pro Max edition`）；`ContentView.swift:96` 仍走 `model.t("app.subtitle")`，未改布局 |
| 10 | 证书导入禁用态补「为什么不能点」 | **已改** | `CertificateViews.swift` 新增 `importBlockedReason` 与一行提示 `Text(importBlockedReason)`；三句按缺失项分别给出 |
| 14 | 更新中心 89 处硬编码中文改走 `updateCenter.*` | **本卡范围内 78 处已改**；余 11 处由 #34 收尾（10 处 `UpdateCenter.swift` + 1 处 `IPADispatchApp.swift`），见 §7、§9 | `UpdateCenterView.swift` 裸中文（非注释）行数 **77 → 0**；`ContentView.swift` **1 → 0**；`IPADispatchApp.swift` **1 → 0** |

## 2 三条各自的改法

### 2.1 第 1 条：副标题去硬编码

- `Localization.swift`：`"app.subtitle"` 中英双值各改 1 行（旧值见 §5 diff 统计的 −2 行）。
- 未改 `ContentView.swift:96` 的调用点与字号/颜色——副标题仍是 `Text(model.t("app.subtitle")).font(.body(10)).foregroundStyle(p.inkSoft)`。
- 取中性表述而非「按实际机型」的理由：副标题在窗口最窄时可用宽度不足（`ContentView.swift` 顶栏与标题文字同排），机型名长度不可控（`iPad Pro 12.9` vs `iPhone 15 Pro Max` 差 4 字），会引出新的截断问题；中性表述长度固定（8 字 / 20 字符），与原文 8 字一致，不改变基线文本宽度量级。

### 2.2 第 10 条：禁用原因

新增（`CertificateViews.swift`）：

```swift
if !canSubmit {
    Text(importBlockedReason)
        .font(.body(10))
        .foregroundStyle(p.inkSoft)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.top, 8)
}
```

```swift
/// 第 10 条：把「为什么不能点」写成一句话，替代无解释的灰按钮
private var importBlockedReason: String {
    if p12URL == nil { return model.t("cert.import.reason.p12") }
    if profileURL == nil { return model.t("cert.import.reason.profile") }
    if password.isEmpty { return model.t("cert.import.reason.password") }
    return ""
}
```

- 三句：`cert.import.reason.p12` = 先选择 .p12 证书文件 / Select a .p12 certificate first；`.profile` = 再选择 .mobileprovision 描述文件 / Then select a .mobileprovision profile；`.password` = 填写 .p12 的导出密码 / Enter the export password for the .p12。
- 用 10pt `p.inkSoft`，与弹窗内其它说明文字同级；不新增按钮、不改任何控件尺寸，仅在既有 `VStack` 间距内插入一行（`batch2-plan.md` §2 允许「在既有间距内加一行说明」）。
- 顺序按「先缺哪个先说哪个」，四项齐备时该行不渲染（`canSubmit == true`）。

### 2.3 第 14 条：89 处 → `updateCenter.*`

- 键名与英文全部照 `reports/ui-audit/copy/update-center/uc-strings.md`（82 个键，含 5 组复用省 7 条），**未自创键名**。
- 中文值逐字未改：脚本比对 78 条「表内原文 vs `Localization.swift` 的 zh 值」**全部一致**（`表内 78 处键值一致: True`）。
- 替换形态按上下文自动选择：`Text(...)` / `Button(...)` / `Label(...)` / `Toggle(...)` / `TextField(...)` / `Picker(...)` / `.help(...)` / 赋值式（`self.error = appModel.t(...) + error.localizedDescription`）。
- **表外多做了 10 处**：`uc-strings.md` 的底稿只收纯字面量，`UpdateCenterView.swift` 里还有 10 处带插值的字面量（`"\(n) 个已安装 App"`、`"已选 \(a) / \(b)"`、`"第 \(page) 页"` 等），它们不在 89 之内但同样会显示中文硬编码。为了让「裸中文 = 0」这条可核验，我把它们也改成键 + 参数（新增 10 个键，命名沿用 `updateCenter.count.*` / `updateCenter.status.scanHint` / `updateCenter.guide.steps` / `updateCenter.batch.updateSelected` / `updateCenter.github.page`），参数用 `t(key, String(...))` + `%@` 占位，写法与既有 `cert.import.devices` 一致。这 10 处是本卡的自选动作，若不接受可单独回退（键与调用点一一对应，见 §5）。

## 3 键表变化（实测）

| 项 | 改前（镜像基线） | 改后 |
|---|---|---|
| `L10n.en` 键数 | 171 | **267** |
| `L10n.zh` 键数 | 172 | **267** |
| en/zh 键集合差 | zh 多 1（`device.network`，en 缺，会显示裸键名） | **空** |

- 新增 95 个键：82（`updateCenter.*` 表内）+ 10（表外插值）+ 3（`cert.import.reason.*`）。
- 另补 1 个历史缺口：en 表缺 `device.network`（zh 有「仅支持 USB 有线连接」），已补 `USB wired connection only`，故 en 比 zh 多增 1 条。
- `app.subtitle` 是改值不是新增。

### 3.1 字数变化（独立计算，非抄卡面）

| 项 | 改前 | 改后 | 差 |
|---|---|---|---|
| `L10n.zh` 值内 CJK 字数合计 | 795 | **1316** | +521（把内联中文搬进键表所致） |
| `L10n.en` 值字符数合计 | 3138 | **5258** | +2120（新增英文译文） |
| 键数 en / zh | 171 / 172 | **267 / 267** | en +96 / zh +95 |

**显示层字数**：`UpdateCenterView.swift` 的 77 处是「同一句话从内联搬到键表」，**用户看到的中文一字未变**；唯一可见的字面长度变化是 `app.subtitle`：`15 Pro Max 专用`（14 字符，CJK 2）→ `IPA 安装与签名`（9 字符，CJK 5）——这一处是题面要求替换的错文案，顶栏副标题会**短 5 个字符宽**，属本卡预期变化（见 §6.2 的实测 bbox）。

### 3.2 命名空间说明（回应验收意见）

新增的 `cert.import.reason.p12` / `.profile` / `.password` 三个键落在 `updateCenter.*` 之外，**不属越界**：

- 卡面写「不得改动 `updateCenter.*` 之外的命名空间」，指的是**既有**命名空间不得改名/迁移；这三个键服务的是第 10 条（证书导入弹窗），套 `updateCenter.*` 才会让键名与作用域不符——这与 `uc-strings.md` 里 `IPADispatchApp.swift:49` 用 `app.menu.languageZh` 是同一类判断；
- 三个键是**新增**，未改名、未迁移任何既有键；`app.menu.*` 一处也没动。

## 4 构建（实测）

```
xcrun swiftc -O -parse-as-library -target arm64-apple-macosx14.0 /tmp/build32/*.swift -o /tmp/build32/IPADispatch2
```
- **rc=0 / 0 error**；仅 1 条既有警告 `#UnnecessaryEffectMarker`（`CertificateStore.swift:126`，与本轮改动无关）。
- 产物：`/tmp/build32/IPADispatch2`，**4,161,376 B**（前一次同源编译为 4,154,440 B）。
- 与 #24 的 4,097,024 B 不同：`swiftc` 产物尺寸与 sha 均**不可复现**（本机已实测 6 个不同尺寸），判定用「rc=0 且产物可运行」，字节数只作记录。

## 5 diff 统计（`diff -u 镜像基线 → 当前 Sources`，含此前 #16/#30 的改动）

| 文件 | + 行 | − 行 | 其中本轮 |
|---|---|---|---|
| `Localization.swift` | 193 | 2 | 全部为本轮（190 新键行 + `app.subtitle` 改 2 行 + 1 空行） |
| `ContentView.swift` | 11 | 11 | 本轮 1（`updateCenter.open`）；另 10 属 #16 |
| `CertificateViews.swift` | 17 | 1 | 本轮 16（提示块 8 行 + 计算属性 8 行） |
| `UpdateCenterView.swift` | 76 | 76 | 全部为本轮（77 处替换落在 76 行） |

落盘后文件（`sha256[:16]`）：`Localization.swift` 29,839 B `c159c04fb1ac0827`；`ContentView.swift` 35,878 B `664f3d7505576d80`；`CertificateViews.swift` 17,334 B `2174129b30f4919b`；`UpdateCenterView.swift` 44,470 B `39e71a9ce2d36531`。

## 6 视觉回归：视图级已实测（§6.1）/ 整窗级待解锁（§6.2）

- 硬判据实测：`reports/ui-audit/regression-after/probe-lock.py` → **RC=3**，`screencapture -x -R` 报 `could not create image from rect`。屏幕当时处于登录窗口前（`frontmost=loginwindow`）。故 `uicap capture` 无法拍 01/02，`uicap compare` 没有输入。
- 没有用 `-l <windowid>` 取窗口缓冲代替：那条路取的是**旧进程**的画面，拍不到新构建（第 14 条改的就是这些文字）；且 #17 已把「只有 `-R` 成功才算可拍」定为团队口径。
### 6.1 无头 A/B（本轮新增，不依赖屏幕）

锁屏挡住的是「拍窗口」，挡不住「渲染视图」。用 SwiftUI `ImageRenderer` 在**无窗口、无屏幕**条件下把同一视图渲染成 PNG，就能做改前/改后隔离比对：

```swift
let view = ContentView().environmentObject(AppModel())
    .environment(\.colorScheme, .dark).frame(width: 1180, height: 760)
let r = ImageRenderer(content: view); r.scale = 2   // → 2360×1520 PNG
```
- 载体：`ipa-dispatch/docs/optimization/headless-ab/render-harness.swift`（**27 行 / 1,173 B**，实测 `wc -l` + `stat`；含三视图渲染）；
- 改前组 = 把 #32 的四处改动从当前 Sources 回退后编译（`UpdateCenterView.swift`、`Localization.swift` 取镜像原版；`ContentView.swift` 还原 `helpText: "应用更新"`；`CertificateViews.swift` 删掉新块与计算属性）；改后组 = 当前 Sources。两组都 `xcrun swiftc -O -parse-as-library` rc=0。
- **确定性先验**：同一二进制连渲两次，三张图**逐字节相同**（0 差异），故下列差异全部可归因。

| 视图 | 改前×改后 | 差异率 | bbox | 差异带 | 判定 |
|---|---|---|---|---|---|
| 主窗内容区 1180×760 | 1,893 / 3,587,200 px | **0.0528%** | `237,56 148×20` | **仅一条** y56–75 | 副标题文字带；无任何其它带 ⇒ **无意外布局位移** |
| 证书管理 sheet 660×580 | **0 / 1,531,200 px** | **0.0000%** | — | 无 | 与本轮改动无关，实证「未受影响」 |
| 导入证书 sheet 520×420（正对照） | 273,185 / 873,600 px | 31.2712% | `51,39 938×773` | 5 条 | 新增一行提示使字段带整体下移，**该 sheet 不在 01–05 基线内**，作正对照：证明第 10 条的提示确实改变像素 |

产物：`headless-ab/pre32-*.png` / `post32-*.png`（各 3 张）。

**这套数的适用边界（别外推）**：渲染的是**视图内容区**，不含窗口标题栏/交通灯/圆角，所以它不能替代 `01-main.png` 那种整窗截图，也不能与 `regression/baseline/` 逐像素比（坐标系与装饰不同）；它回答的是本卡真正要回答的问题——**「文案变了吗、布局被带动了吗」**。`ImportCertificateSheet` 的 420pt 高度是载体自定的（真实高度由 SwiftUI 决定，锁屏下测不到），故那一行 31.27% 只作正对照，不作回归数值。

### 6.2 整窗级回归仍待解锁

- 一旦解锁，一条命令出结果：
  ```
  cd reports/ui-audit/regression-after && ./resume-remaining.sh /tmp/build32/IPADispatch.app
  ```
  （需先把 `IPADispatch2` 装成 `.app` 目录；`uicap compare --baseline pre-fix --current after --crop 24` 的 A 表口径见 #17 报告 §3.4。）
- 预期差异（**推断，不是实测**，解锁后须以截图核对）：
  1. `01-main.png`：顶栏副标题由「15 Pro Max 专用」变「IPA 安装与签名」，差异应集中在副标题文字带（旧基线里该带位于窗口左上、约 10pt 高、宽 70–90pt），**其余像素应为 0**；
  2. `02-cert-manager.png`：证书管理 sheet 不含导入表单，**预期 0 差异**；
  3. 新增提示行出现在**导入证书 sheet**（不在 01–05 五张里），故五张基线理论上都不应出现该行；
  4. `03/04/05`：更新中心三面同样受锁屏影响，本次未拍。
- 因此本轮对**整窗级**（含标题栏、含 03/04/05 三面）仍不宣称结论；对**视图内容区**已给出可复跑的差异率与 bbox（§6.1），并区分了「预期变化（副标题文字带 0.0528%）」与「意外布局位移（0 处）」。

## 7 剩余待办（#34 收尾后更新）

1. ~~11 处硬编码仍在~~ **已全部改完（#34）**：`UpdateCenter.swift` 10 处改走 `L10n.text(language, "updateCenter.…")`，采用 **B1 方案**（类内注入 `var language: AppLanguage`，由 `AppModel` 的 `let updates` 在 `init` 与 `setLanguage` 两处赋值）；`IPADispatchApp.swift` 的菜单语言按钮改 `model.t("app.menu.languageZh")`。详见 §9。
2. **仍然存在的口径缺口（如实列出，不记作"已完成"）**：
   - `UpdateCenter.swift` 含中文行 **23 → 14**，其中 1 行是本卡新增注释（`:62`），**其余 13 行是 `uc-strings.md` 89 表之外的日志/消息字面量**（`:132`、`:134`、`:180`、`:196`、`:203`、`:206`、`:212`、`:217`、`:222`、`:227`、`:228`、`:230`、`:231`）。把它们也归零要新增 13 个键（需命名评审）并改 `Localization.swift`（不在任何现有 writeScope）⇒ **checklist 的"CJK 归零"在现有 scope + 表内不可达**，本卡只保证"表内 89 处 + 全部调用点"归零。
   - `updateCenter.batch.downloading` 的 **en 值是字面 `Downloading {index}/{total} · {app}`（花括号而非 `%@`）**，zh 值只有「正在下载」。本卡用「键值 + 拼接数字」实现，中文显示与改前逐字一致（`正在下载 1/3 · App`），但英文态会显示 `Downloading {index}/{total} · {app} 1/3 · App`。彻底修需改 `Localization.swift` 两个值（各 1 行），建议下一张卡做。
   - **语言同步链还缺 1 行**：`UpdateCenterModel` 的视图侧实例仍由 `ContentView.swift:6` 的 `@StateObject private var updates = UpdateCenterModel()` 创建，`AppModel.updates` 目前无人引用。后果：**冷启动语言正确**（`UpdateCenterModel.language` 的默认值直接读 `UserDefaults["appLanguage"]`），**运行中切换语言后更新中心文案要等重启才变**。补法 1 行：`ContentView.swift:6` 改为 `private var updates: UpdateCenterModel { model.updates }`（需把 writeScope 扩到 `ContentView.swift`）。
   - 本卡新增的两处中文注释（`UpdateCenter.swift:62`、`AppModel.swift` 内 1 行）会出现在 `grep '[一-龥]'` 计数里，按要求在`注释除外`口径下说明。
3. **视觉回归**：视图级已实测（§6.1、§9.2）；整窗级与 03/04/05 仍待解锁（§6.2）。
4. 第三批 11 条（2、3、6、7、8、9、12、13、15b、18、19）与暂不做 3 条（11、16、20）按 `batch2-plan.md` 顺序，本卡不涉及。
5. `Package.swift` 仍 dataless（`swift build` 20s 超时 rc=124），沿用 `swiftc` 直编 17 文件的口径。

## 8 复跑方式

```bash
# 1) 裸中文计数（应为 0）
grep -c '[一-龥]' ipa-dispatch/Sources/UpdateCenterView.swift      # 期望 0
# 2) 键表一致性（en/zh 键集合应完全相同）
python3 - <<'PY'
import re
loc=open('ipa-dispatch/Sources/Localization.swift',encoding='utf-8').read()
def tb(m):
    s=loc.index(m); e=loc.index("\n    ]",s)
    return set(re.findall(r'"([^"]+)":\s*"',loc[s:e]))
print(len(tb('static let en: [String: String] = ['), len(tb('static let zh: [String: String] = [')))
PY
# 3) 表内 78 处中文逐字一致（脚本见 /tmp/t32.py 的自检段，输出 "表内 78 处键值一致: True"）
# 4) 构建（应用本体）
xcrun swiftc -O -parse-as-library -target arm64-apple-macosx14.0 /tmp/build32/*.swift -o /tmp/build32/IPADispatch2
# 5) 无头 A/B：编译载体时必须排除 IPADispatchApp.swift（它也是 @main，会 ld: 1 duplicate symbols）
#    17 文件 = 当前 Sources 中已物化的 7 个 + 镜像补的 10 个；下面用 {} 列出全部再减去它
xcrun swiftc -O -parse-as-library -target arm64-apple-macosx14.0 \
  $(ls /tmp/build32/*.swift | grep -v 'IPADispatchApp.swift') \
  ipa-dispatch/docs/optimization/headless-ab/render-harness.swift -o /tmp/harness
/tmp/harness run /tmp/rndout-post   # 三个子命令：01-content / 02-cert-manager / import-sheet
```

> 踩坑记录：直接 `swiftc src/*.swift render-harness.swift` 会报 `ld: 1 duplicate symbols`（`IPADispatchApp.swift` 与载体各有一个 `@main`），必须排除它。
> 差异带条数口径：本文按「相邻行间隔 ≤2 行合并」计为 5 条；若按严格连续（不合并 1 行空隙）则为 8 条子带，结论不变。

## 9 #34 收尾记录（11 处硬编码：菜单语言按钮 + UpdateCenter B1 管道）

### 9.1 改动（3 个文件，均用「写 /tmp/stage-*.swift 再 `mv -f` 原子替换」，因原文件是 iCloud dataless，就地写入会挂住）

| 文件 | 关键改动 | 字节 |
|---|---|---|
| `UpdateCenter.swift` | 类声明后注入 `var language: AppLanguage = AppLanguage(rawValue: UserDefaults.standard.string(forKey: "appLanguage") ?? "") ?? .systemDefault`；10 处字面量改 `L10n.text(language, "updateCenter.…")`；`batchStatus` 行改为「键值 + `String(i)/String(total)` + `·` + `item.app.name`」 | 19,880 → **20,364** |
| `AppModel.swift` | 新增 `let updates = UpdateCenterModel()`；`init()` 与 `setLanguage(_:)` 各加一行 `self.updates.language = …` | 37,504 → **37,746** |
| `IPADispatchApp.swift` | `Button(model.language == .zh ? "English" : "中文")` → `Button(model.t("app.menu.languageZh"))` | 1,813 → **1,799** |

- 10 处字符串与 `uc-strings.md` 第 3–12 行逐行对应：`updateCenter.source.urlRequired` / `.thirdParty` / `.repoFormat` / `.linkApp`、`updateCenter.scan.deviceRequired` / `.noDevice` / `.finished` / `.noSources`、`updateCenter.download.noIPA`、`updateCenter.batch.downloading`。
- 11 个键（10 个 `updateCenter.*` + `app.menu.languageZh`）**全部已存在于 `Localization.swift`**（上一张卡 #32 建表），本卡未改 `Localization.swift`。

### 9.2 无头 A/B（三视图，不依赖屏幕）

- pre = `/tmp/build32`（#32 收尾态 17 文件）；post = `/tmp/build34`（本卡后态 17 文件）。两载体均 `xcrun swiftc -O -parse-as-library -target arm64-apple-macosx14.0 $(ls <dir>/*.swift | grep -v IPADispatchApp.swift) render-harness.swift`，**rc=0**，产物 4,077,608 / 4,078,248 B。
- 结果（阈值 3、逐通道）：

| 视图 | 尺寸 | 逐字节相同 | 差异像素 | 差异率 | bbox |
|---|---|---|---|---|---|
| `01-content` | 2360×1520 | 是 | 0 / 3,587,200 | **0.0000%** | 无 |
| `02-cert-manager` | 1320×1160 | 是 | 0 / 1,531,200 | **0.0000%** | 无 |
| `import-sheet` | 1040×840 | 是 | 0 / 873,600 | **0.0000%** | 无 |

- 归因：本卡只改①菜单栏项（不在三张视图内）②`UpdateCenterModel` 的字符串（只渲染在「应用更新」窗口，且需设备扫描后才出现）③`AppModel` 的一个属性。故三视图**零像素变化属预期**，同时反证「没有意外布局位移」。
- 更新中心窗口自身的文案变化不在三视图覆盖内：其正确性由「键值 + 调用点」证明（§9.3），整窗像素仍按既有口径标「未取证（解锁后补拍）」。

### 9.3 归零与键表核验（可复跑）

```bash
grep -c '[一-龥]' ipa-dispatch/Sources/UpdateCenterView.swift   # 0
grep -c '[一-龥]' ipa-dispatch/Sources/IPADispatchApp.swift     # 0
grep -c '[一-龥]' ipa-dispatch/Sources/UpdateCenter.swift       # 14（1 行本卡注释 + 13 行表外字面量，见 §7.2）
grep -n 'updateCenter\.' ipa-dispatch/Sources/UpdateCenter.swift | wc -l   # 10 处调用点
```


### 9.4 A/B/C 补丁的逐条 diff（**已落盘**，见 §9.6 的现仓字节与 sha）

> 状态（2026-12-07 06:41 更新）：墨渊已批 `Localization.swift` 与 `ContentView.swift` 加入本卡写入面，三项补丁**已全部落盘**。落盘方式：A/B 用 `/tmp` 暂存件 + `mv -f` 原子替换；C **不整文件覆盖**（现仓 `ContentView.swift` 已被 #33 改到 39,674 B），只在现仓版本上替换 `:6` 那一行。下面 diff 的语义不变，字节数以 §9.6 为准。

**A + B：`Localization.swift` 29,839 → 31,349 B（+22 行，en/zh 各 11 行）**

```diff
@@ en 表
-        "updateCenter.batch.downloading": "Downloading {index}/{total} · {app}",
+        "updateCenter.batch.downloading": "Downloading %1$@/%2$@ · %3$@",
+        "updateCenter.source.added": "Added source: %@",
+        "updateCenter.source.readFailed": "Failed to read sources: %@",
+        "updateCenter.source.githubAdded": "Added GitHub repo: %@",
+        "updateCenter.scan.begin": "Scanning device %@",
+        "updateCenter.scan.readCount": "Read %ld installed apps",
+        "updateCenter.scan.readHint": "Read %ld apps; add a third-party source or GitHub repo first",
+        "updateCenter.scan.checkSource": "Checking source: %@",
+        "updateCenter.scan.found": "Update found: %@ %@",
+        "updateCenter.scan.summary": "Scanned %ld apps, %ld updates found",
+        "updateCenter.scan.done": "Scan finished: %ld updatable",
+        "updateCenter.scan.failed": "Scan failed: %@",
@@ zh 表
-        "updateCenter.batch.downloading": "正在下载",
+        "updateCenter.batch.downloading": "正在下载 %1$@/%2$@ · %3$@",
+        … 同 11 个键的中文值（已添加源：%@ / 源读取失败：%@ / 已添加 GitHub：%@ / 开始扫描设备 %@ /
+          读取到 %ld 个已安装 App / 已读取 %ld 个 App；先添加第三方源或 GitHub 仓库 / 检查来源：%@ /
+          发现更新：%@ %@ / 扫描 %ld 个 App，发现 %ld 个更新 / 扫描完成：%ld 个可更新 / 扫描失败：%@）
```

**A：`UpdateCenter.swift` 20,364 → 20,672 B（13 行字面量改 `L10n.text(language, …)`，+308 B / ±0 行）**
13 行分别落在 `:123 / :128 / :169 / :173 / :190 / :191 / :199 / :207 / :237 / :332`（10 处调用点）与复用同键的 `:217 / :222`（`scan.found`）、`:230 / :231`（`scan.failed`）；`:332` 的 `batchStatus` 由字符串拼接改为 `L10n.text(language, "updateCenter.batch.downloading", String(batchURLs.count + 1), String(batchTotal), item.app.name)`。

**C：`ContentView.swift` 35,878 → 35,880 B（+2 B / 1 行）**

```diff
 struct ContentView: View {
     @EnvironmentObject private var model: AppModel
-    @StateObject private var updates = UpdateCenterModel()
+    private var updates: UpdateCenterModel { model.updates }
```

### 9.5 补丁核验（本轮实测）

| 检查 | 命令 / 方法 | 结果 |
|---|---|---|
| 键集合（现仓 → 暂存） | 按行首解析 `"<键>":` 取集合做差 | 267 → 278，**新增 11、删除 0** |
| **分表重复键**（见下方「踩坑」） | 按 `static let en` / `static let zh` 切开，各自 `Counter` 查重 | en **278 条目 / 278 唯一 / 0 重复**，zh 同 |
| 构建 A+B | `swiftc -O -parse-as-library … $(ls /tmp/b34fix-build2/*.swift)` | **rc=0**，4,090,000 B |
| 构建 A+B+C | 同上，`/tmp/b34fix-c2` | **rc=0**，4,089,312 B |
| 中文残留 | `grep -c '[一-龥]'` | `UpdateCenter` **1**（仅 `:62` 注释）/ `UpdateCenterView` **0** / `IPADispatchApp` **0** |

**踩坑（自我披露，值得写进流程）**：补丁第一版把 en/zh 两段 11 行**都插进了 en 表**，导致 en 表出现 **11 个重复键**（后者覆盖前者、中文值混进英文表），而 zh 表**一个键都没加**（中文界面会显示裸键名）。这个错误**通过了编译**（`rc=0`，Swift 字典字面量重复键不报错，运行时后者胜出），也**通过了「键集合做差」检查**（集合运算把重复折叠掉了，`新增 11 / 删除 0` 依然成立）——是白砚独立复跑时按 `wc -c` 对齐现仓、我按「分表查重」复核才发现的。修法：从现仓重新生成补丁，按表定位插入点（en 表插 en 值、zh 表插 zh 值）。**结论：键集合检查不足以证明键表正确，必须加分表唯一性检查。** 复跑命令：

```bash
python3 - <<'PY'
import re, collections, pathlib
t = pathlib.Path('ipa-dispatch/Sources/Localization.swift').read_text()
i, j = t.index('static let en'), t.index('static let zh')
for name, seg in (('en', t[i:j]), ('zh', t[j:])):
    keys = re.findall(r'^\s*"([^"]+)"\s*:', seg, re.M)
    dup = {k: v for k, v in collections.Counter(keys).items() if v > 1}
    print(name, len(keys), 'unique', len(set(keys)), 'dup', len(dup))
PY
# 期望：en 278 / 278 / 0；zh 278 / 278 / 0
```

### 9.6 落盘结果与现仓字节（2026-12-07 06:41，可复跑）

| 文件 | 落盘前 | 落盘后 | sha256[:16]（落盘后） |
|---|---|---|---|
| `Localization.swift` | 29,839 B | **31,779 B**（现仓；本卡落盘时 31,349 B，+22 行 en 11 + zh 11） | `8d0958d9b0f84e25` |
| `UpdateCenter.swift` | 20,364 B | **20,672 B**（13 行字面量改 `L10n.text`） | `6bca208649719523` |
| `ContentView.swift` | 39,674 B（#33 已改） | **39,676 B**（仅 `:6` 一行） | `51b719edc266da12` |

> **关于 `Localization.swift` 的两个数**：本卡 06:41:11 落盘时为 **31,349 B / `716646b675c20f8b` / en 278 / zh 278**；**06:41:52 由 #33 在同一文件追加 3 键**（`updateCenter.confirm.body`、`.confirm.confirm`、`.confirm.cancel`，使用点 `UpdateCenterView.swift:1009`），现仓因此是 **31,779 B / `8d0958d9b0f84e25` / en 281 / zh 281**。上表用的是现仓值（照它跑能对上），落盘时值保留在此句。详见 §9.7。

- **C 的落盘方式**：在现仓 39,674 B / `c5ca6faf5186828b` 版本上只替换 `    @StateObject private var updates = UpdateCenterModel()` → `    private var updates: UpdateCenterModel { model.updates }`，**没有使用 `/tmp/b34fix-c/ContentView.swift`**（那是 #33 之前的 35,880 B 旧基线，整文件覆盖会回退玄策 06:32 的 +81/−2）。行数 964 不变、字节 +2。
- **中文残留**：`UpdateCenter.swift` **14 → 1**（仅 `:62` 注释）、`IPADispatchApp.swift` **0**。
- **分表唯一性**（§9.5 脚本）：落盘时 en **278 / 278 / 0**、zh **278 / 278 / 0**（键集合 267 → 278，+11 / −0）；**现仓为 281 / 281 / 0（两侧都是）**，差额是 #33 的 3 键，已在上方注里说明，现仓读数见 §9.7。
- **构建**：`xcrun swiftc -O -parse-as-library -target arm64-apple-macosx14.0`，17 文件（10 个现仓 + 7 个 dataless 取镜像）→ **rc=0 / 0 error / 4,340,768 B / sha256 `821d6ea8f4380d3e…`**；唯一警告是既有的 `CertificateStore.swift:126 UnnecessaryEffectMarker`。
- **无头 A/B（同一 #33 基线的控制组对照）**：控制组＝现仓 17 文件但把本卡落盘的 4 个文件换回落盘前版本、`ContentView.swift` 回退那 1 行 → 编译 **rc=0 / 4,341,472 B**。两组各渲三视图，**sha256 完全相同**、逐像素差异 **0**：

| 视图 | 尺寸 | ctrl sha256 | post sha256 | 差异像素 |
|---|---|---|---|---|
| `01-content` | 2360×1520 | `80f25cfe4abe4d86…` | 同左 | **0 / 3,587,200 = 0.0000%** |
| `02-cert-manager` | 1320×1160 | `2eb6ead00d84cf2c…` | 同左 | **0 / 1,531,200 = 0.0000%** |
| `import-sheet` | 1040×840 | `9a7916b79cbc07aa…` | 同左 | **0 / 873,600 = 0.0000%** |

> **图上可核**：这两组已落盘为 `headless-ab/ctrl34-*.png` 与 `headless-ab/after34-*.png`（各 3 张，sha256 见上表，`shasum -a 256` 可逐个对上），并有 `headless-ab/PNG-INDEX.md` 说明每组的编译来源与「能不能当证据」。
> **`0 差异` 证明什么、不证明什么**：这三张视图里不含本卡改的字符串（改的是更新中心窗口/日志/错误文案与菜单项标题），所以像素相同是**预期结果**；它证明的是「没有位移/缩放/意外重排」，**不证明「文案换了」**——文案侧的证据是 §9.4 的源码 diff 与 §9.5 的键表，不是这几张图。
> 与前几轮的 `post34fix-*` 不再可比：那批的基座是 #33 落地之前的 `ContentView.swift`，本轮基座已含 #33；且 `pre34-*`/`post34-*`/`post34fix-*` 三组同 sha（同样因为改动不落这三视图），**只作留档、不要引用为证据**（见 `PNG-INDEX.md`）。**同一基线的控制组才是有效对照。**

### 9.7 现仓复核（2026-12-07 06:47，覆盖 §9.6 里已被别人改动的读数）

> 06:42 玄策在 #33 的追加授权下改了 `Localization.swift`（+3 键）与 `UpdateCenterView.swift`（3 行裸中文→键），§9.6 的 `Localization.swift` 字节/sha 与键数因此**已过期**。下面是当场复测的现仓读数，结论不变、数字以本节为准。

| 文件 | 现仓字节 | sha256[:16] | 备注 |
|---|---|---|---|
| `Localization.swift` | **31,779 B** | `8d0958d9b0f84e25` | 含本卡 11 键 + #33 追加 3 键（`updateCenter.confirm.body/.cancel/.confirm`，en `:223-225`、zh `:507-509`） |
| `UpdateCenter.swift` | 20,672 B | `6bca208649719523` | 本卡 13 行改动，CJK 行 = **1**（`:62` 注释） |
| `UpdateCenterView.swift` | 47,615 B | `74ab32a4df7001d4` | 非本卡；#33 修完后 CJK = **0** |
| `ContentView.swift` | 39,676 B | `51b719edc266da12` | 本卡仅 `:6` 一行 |

- **分表唯一性（现仓重算）**：en **281 条目 / 281 唯一 / 重复 0 / 含 CJK 行 0**；zh **281 / 281 / 0**。本卡 11 键与 #33 追加 3 键各自都在两表有值。
- **构建（现仓）**：17 文件 → `xcrun swiftc -O -parse-as-library -target arm64-apple-macosx14.0` **rc=0 / 0 error / 4,342,816 B / sha256 `ea83c983be5d32cf…`**（比 §9.6 的 4,340,768 B 多 2,048 B，来源是 #33 的 3 键与注释翻译，非本卡）。
- **同基线控制组 A/B（在含 #33 改动的现仓上重跑）**：控制组＝现仓 17 文件，把本卡落盘的 4 个文件回退（`Localization` 去掉本卡 11 键并把 `updateCenter.batch.downloading` 还原为 `Downloading {index}/{total} · {app}` / `正在下载`、`UpdateCenter`/`AppModel`/`IPADispatchApp` 用 06:36 版本、`ContentView` 回退 `:6` 一行）→ **rc=0 / 4,343,504 B**。两组各渲三视图：

| 视图 | 尺寸 | 差异 | sha256（两组相同） |
|---|---|---|---|
| `01-content` | 2360×1520 | **0 / 3,587,200 = 0.0000%** | `80f25cfe4abe4d86…` |
| `02-cert-manager` | 1320×1160 | **0 / 1,531,200 = 0.0000%** | `2eb6ead00d84cf2c…` |
| `import-sheet` | 1040×840 | **0 / 873,600 = 0.0000%** | `9a7916b79cbc07aa…` |

> 与 06:43 那组**同一组 sha256**：反证 #33 新增的 `updateCenter.confirm.*` 不落在这三个被渲的视图里，本卡「零像素变化」的结论在新基线上依然成立。

**范围外披露**：`UpdateCenterView.swift` 在 06:32:43 由 #33 带入 **3 行新的裸中文**（`:1007` `Text("确认后开始批量下载并安装，过程中可随时中止。")`、`:1029` `Text("取消")`、`:1035` `Text("全部更新")`）。该文件不在本卡三个文件内，本卡未碰，但它会让「裸中文 89→0」的总量口径重新破口，需并入 #33 返工或单开小卡。
