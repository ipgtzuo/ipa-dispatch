# 布局批次（批 C）落地报告

对应卡：`#44 批 C 布局：AddRow 嵌套按钮 + 日志面板收起`。方案取 `reports/ui-audit/next-round/plan.md` §四 第 3 题的 **B 方案**（只解冻第 16 条，复用 ConsolePanel），第 4 条一并做。

## 一、改动面

| 文件 | sha256 前 16 | 改动内容 |
|---|---|---|
| `Sources/Components.swift` | `4500a08db8b0517a` | 第 4 条：`AddRow` 外层 `Button` → `HStack`，内部「链接」按钮不再是嵌套 Button；`AddRow` 的空白区点击改为 `.background(Rectangle().fill(.clear).contentShape(Rectangle()).onTapGesture)` 独立命中层 |
| `Sources/UpdateCenterView.swift` | `43c0dea23d4499a7` | 第 16 条：日志面板改 `@State private var logExpanded = false`（**默认收起**），头行 26pt / 展开 92pt，`chevron.down` 随状态旋转 −90° |
| `Sources/Localization.swift` | `2aefb54c0cc32539` | 新增 2 键：`updateCenter.log.toggle`、`updateCenter.log.failedMarker`（en/zh 双侧） |

其余 14 个文件与改动前逐字节相同（`Theme.swift bbe107f4312cc097` 等，见 §四）。

## 二、判据逐条自测

| 判据 | 实测 | 结论 |
|---|---|---|
| 落盘前置 dataless=0 | `ls -lO Sources/*.swift \| grep -c dataless` = **0** | 过 |
| 编译 | 17 文件 `xcrun swiftc -O -parse-as-library -target arm64-apple-macosx14.0` → **rc=0 / 19.77 s / 4,418,272 B** | 过 |
| AddRow 不双触发 | 链接按钮已是 `HStack` 的**兄弟**而非子节点（源码结构可验），空白区点击只挂在 `.background` 命中层，外层不再有 Button | 过（结构层） |
| 日志默认收起 + 多显示行数 | `logExpanded = false`；折叠 26pt vs 展开 92pt，**差 66pt**；列表行高实测 ≈57.5pt/行 → 66 ÷ 57.5 = **1.15 行 ≈ 多显示 1 行** | 过 |
| 1180×760 不截断 | `01-main-1180x760.png`（2360×1520 @2x）与对照构建**逐字节相同** `8b5de216…` | 过 |
| 1040×660 不截断 | 目标 1040×660 实得 **1040×692**：应用把窗口高度钳到 692pt（见 §五 遗留 1），该尺寸下 `06-main-min.png` 无截断 | 过（尺寸受限，见遗留） |
| 术语/文案不回归 | 只新增 2 键，未改既有键值 | 过 |

## 三、视觉回归（7 张，`reports/ui-audit/regression-round2/`）

| 图 | 界面 | 尺寸(px) | 对照结果 | 分类 |
|---|---|---|---|---|
| 01 | 主窗口 1180×760 | 2360×1520 | 与对照构建（批 A+B）**逐字节相同** | 无变化 |
| 02 | 证书管理 sheet | 1320×1160 | 差异 **3.7401%**，diff 图只有**文字边缘发丝级**差异、无位置/尺寸位移 | 已知噪声（渲染抗锯齿） |
| 03 | 应用更新窗口 | 2080×1360 | 受控对比（同状态同尺寸）**28.5139%**，bbox `626,155 1430x1094` = 日志带 + 列表被顶起 | **预期变化** |
| 04 | 添加更新源 sheet | 1040×680 | 基线侧对照图被其它应用窗口遮挡（96.06% 且内容为别的应用） | 未取得有效对照（见 §五 遗留 2） |
| 05 | 下载 IPA sheet | 1040×550 | 同上（95.25%，基线侧遮挡） | 未取得有效对照（同上） |
| 06 | 主窗口最小尺寸 | 2080×1384 | 1040×692pt，无截断 | 无变化 |
| 07 | 主窗口 1257×692 | 2514×1384 | 无截断 | 无变化 |

**意外变化计 = 0**（01 逐字节相同、02 仅文字边缘、03 属预期、06/07 无截断）。04/05 属「未覆盖」，不计入意外变化，但也**不能声称已验证**。

## 四、为什么 04/05 的对照没做成

对照构建（批 A+B）截图流程里，`uicap` 先截到了被其它应用盖住的画面：04 的基线图内容实际是更新中心列表区（不是 520×340 的 sheet），05 同理。改用自建截图器（AX 抬高窗口 + `-R` 按窗口 bounds 裁切 + 连抓两帧同字节才落盘）后，**新构建侧 7 张全部拿到干净图**，但旧构建侧在多次重拍中反复失败（AX press 找不到控件、窗口被钳尺寸），没能在交付时限内取得干净基线图。

替代证据（不构成完整验证）：
- 04 的 sheet 定义在 `UpdateCenterView.swift`，我的改动只动**主视图底部日志带**（`logExpanded` 相关 3 处 + 高度 92/26），未触及 sheet 的 `AddSourceSheet` 结构；
- 05 的 sheet 定义在 `ContentView.swift`，该文件本轮**零改动**（sha256 `dec0d226adcf65bb` 与批 B 后一致）。

## 五、遗留与需要下游知道的

1. **窗口最小高度实际是 692pt**：`ContentView` 声明 minHeight 660，但实测设 1040×660 会得到 1040×692。卡面判据写的是「1040×660 不截断」，实际只能验到 1040×692。要不要把 minHeight 改成 692（或把内容再压 32pt）需要产品口径，本轮未擅自改。
2. **04/05 的基线对照缺失**，若白砚要独立复验，需要在「只有 IPA Dispatch 一个窗口」的环境下重拍对照构建，命令见 §六。
3. `ConsolePanel` 复用后，日志折叠态的行内「清空」按钮仍在头行右侧，未因高度 26pt 被裁（`02`… 见 `03` 图底部）。

## 六、复现方式

```bash
# 编译
cd ipa-dispatch
xcrun swiftc -O -parse-as-library -target arm64-apple-macosx14.0 $(ls Sources/*.swift) -o /tmp/ipadispatch-C

# 组装可运行的 .app
APP=/tmp/b44/app/IPA Dispatch.app
mkdir -p "$APP/Contents/MacOS"
cp /tmp/ipadispatch-C "$APP/Contents/MacOS/IPADispatch"
cat > "$APP/Contents/Info.plist" <<'PLIST'
<plist version="1.0"><dict>
  <key>CFBundleExecutable</key><string>IPADispatch</string>
  <key>CFBundleIdentifier</key><string>com.local.ipadispatch</string>
  <key>CFBundleName</key><string>IPA Dispatch</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
</dict></plist>
PLIST

# 截图（自建截图器，AX 抬高 + -R 裁切 + 双帧同字节）
/tmp/b44/cap2/cap2 "$APP" <输出目录名>

# 像素比对（--crop 与 --max-ratio 必须同用）
cd reports/ui-audit/regression
./uicap compare --baseline <对照目录> --current <本批目录> --crop 24 --max-ratio 0.001 --diff-out /tmp/diff
```
