# IPA Dispatch 前端优化建议

> 评审：知微（UX）· 2026-12-07 · 只出建议，未改动任何源码与 dist 产物。

## 取证说明

- 源码逐行核对自物化镜像 `~/Downloads/ipa-dispatch-build/src/`：该目录 17 个 `.swift` 与 `ipa-dispatch/Sources/` 逐一字节相同（`stat -f%z` 比对 17/17），下文行号以此为准。
- 仓库内 `Sources/*.swift` 与 `docs/IPA-Dispatch-UI预览.html` 在本机为 iCloud 未下载（`compressed,dataless`）文件，直接读取会挂起，因此 HTML 预览稿只给流程建议，不做行级评审。
- 对比度按 WCAG 相对亮度公式实算，数值可复算（见文末）。

## 一、顶栏与窗口框架

**1. 副标题没有信息量（P1）**
现象：`ContentView.swift:96` 把 `app.subtitle` 放在标题下，`Localization.swift:224` 里它是「15 Pro Max 专用」。
影响：第一次打开的人看不出这软件干什么，机型限定还容易误解为"只能用这款手机"。
改法：文案改为「把 IPA 装进 iPhone · 本机签名」，11pt、`inkSoft`；`app.subtitle` 的语义从"机型"改成"能力"。

**2. 语言按钮状态有歧义（P1）**
现象：`ContentView.swift:112-117` 按钮只显示 `language.shortLabel`（`Localization.swift:9` 返回「中」/「EN」），点击即切换。
影响：标签到底是"当前语言"还是"切过去"，用户猜不出来。
改法：换成 Menu，列「中文 / English」并在当前项打勾（菜单项行高 22pt、勾选图标 10pt）；按钮仍保持 28×28 命中区，标签最小宽 44pt 以容纳「中 → EN」。

**3. 刷新入口重复且尺寸不一致（P1）**
现象：顶栏 `ContentView.swift:119-124` 是 28×28 带框按钮，侧栏 `ContentView.swift:149-157` 是 9pt 无框图标，两者都调 `refreshDevices()`。
影响：同一动作两种外观，用户会以为是两件事（刷新列表 vs 刷新设备）。
改法：只保留顶栏 28×28 的入口，侧栏删除；如必须保留，统一 28×28 与 `.help("刷新设备")`。

## 二、主内容区（清单与行操作）

**4. `AddRow` 按钮嵌套 + 拖放区整块可点（P0）**
现象：`Components.swift:455` 的外层 `Button` 包住整行，`:464` 又在它的 label 里放了「从 URL 导入」按钮；`Components.swift:571` 还给 DropZone 整块加了 `.onTapGesture(perform: model.chooseFiles)`。
影响：内层按钮的点击可能被外层接管（弹出文件选择器）或双触发，URL 导入入口不可靠；空态整区点击还会和两个 236pt 按钮抢事件。
改法：外层改普通 `HStack`，左侧「添加 IPA」独立按钮 236×44，右侧 URL 按钮同级并列；DropZone 去掉 `onTapGesture`，只让虚线区域成为按钮并补 `.accessibilityAddTraits(.isButton)`。

**5. 回车全局触发安装（P0）**
现象：`ContentView.swift:878` 主安装按钮带 `.keyboardShortcut(.return, modifiers: [])`。
影响：焦点在窗口任意处按回车就开始签名并写设备，属不可逆操作，误触代价高。
改法：改成 `⌘↩`，并在按钮标签右侧加 11pt `inkSoft` 的「⌘↩」提示；`showUpdates`、密码 sheet 展开时禁用该快捷键。

**6. 行内四个图标动作不可发现（P1）**
现象：`Components.swift:291-356` 依次是安装、重命名、日志、删除四个 `.plain` 按钮，图标 9–9.5pt、命中区 22×22、无 hover 反馈。
影响：删除紧挨安装，误触即丢条目；功能靠猜。
改法：行 hover 时给 `paperRaised` 底色；重命名/日志收进「⋯」菜单（28×28），安装与删除常驻，删除仅在 hover 转 `danger`；图标提到 11pt、命中区 28×28。

**7. 整行不可点选（P1）**
现象：`Components.swift:241-252` 只有勾选框能切换选择，点行主体没反应。
影响：习惯点行的用户以为没选中，会重复点或误点相邻行，每次选择多花一次点击。
改法：行加 `.contentShape(Rectangle())` 与 `onTapGesture` 切换选择（行高 70pt 不变，可点区不小于 44pt 高）；勾选框保留，安装中仍禁用。

**8. 最小窗口下名称列被压扁（P1）**
现象：`ContentView.swift:587` 水平内边距 28；1040pt 窗口下主区实宽约 502pt，扣掉行内各项 327（勾选 18 + 序号 22 + 图标 42 + 状态 66 + 四个动作 88 + 间距约 91）与主区内边距 56（左右各 28），名称列只剩 502−327−56=119pt。
影响：名称被截成 6–8 个字，中文名更难辨，装错包的概率上升。
改法：内边距 28→20（释放 16pt）；动作折叠后约释放 66pt；名称行高 18pt 允许两行，bundle ID 单行截断。

**9. 状态印章旋转且过小（P1）**
现象：`Components.swift:114-124` 状态文字 8.5pt、`tracking 0.7`、`rotationEffect(-2°)`。
影响：斜置小字在行里最难读，却是判断成败的唯一标识。
改法：10pt、去掉旋转，改用「色点 + 文字」；失败态文字直接用 `danger`。

## 三、证书与签名

**10. 导入证书弹窗的禁用态没有原因（P1）**
现象：`CertificateViews.swift:334-336` 主按钮由 `canSubmit`（`:360-362`，需 p12 + mobileprovision + 密码）控制，缺项时只是变灰。
影响：用户不知道该补哪一项，只能逐个试。
改法：按钮上方常显 11pt 提示「还差：p12 / 描述文件 / 密码」，缺失项文字用 `danger`。

**11. 证书设备列表只显示 3 个（P2）**
现象：`CertificateViews.swift:185-197` 只渲染前 3 个 UDID，其余折叠成「+N」纯文本。
影响：无法确认目标设备是否在授权列表里，而这正是签名失败的头号原因。
改法：「+N」改成可点 Popover（宽 260pt、行高 22pt，9pt 等宽逐行列全部 UDID）；或直接改成两行，第二行放全量 UDID。

**12. 签名单（DispatchSlip）只读（P1）**
现象：`ContentView.swift:635-703` 目标设备与签名证书都是静态文本。
影响：想换目标必须回到左侧栏，往返打断流程。
改法：两行改成 Menu，复用 `DeviceMenu` / `CertificateMenu`（`ContentView.swift:404-487`）就地切换；行高 44pt（图标 24 + 文字 9.5/11pt），点击区覆盖整行 272pt（卡片 312pt 减左右 20pt 内边距）。

## 四、更新中心与弹窗

**13. 强制深色且自带配色（P1）**
现象：`UpdateCenterView.swift:65` 硬写 `.preferredColorScheme(.dark)`，`UpdateCenterView.swift:3-16` 另建一套 `UCPalette`。
影响：主窗口是暖纸质浅色，弹窗一开变冷色深底，是当前最明显的视觉割裂。
改法：去掉强制深色，面板底色改 `Palette.paper`（浅色 0.941/0.925/0.890）、卡片 `Palette.card`、描边 `Palette.line`；mint、amber 只留作状态色。

**14. 整块硬编码中文（P1）**
现象：`UpdateCenterView.swift:101,141,155,230,288,306,374` 等处直接写中文。
影响：切到英文后更新中心仍是中文，语言按钮看起来失效。
改法：全部走 `model.t(...)`，键补进 `Localization.swift`；英文标签预留最小宽度 88pt 防折行。

**15. 「全部更新」无数量无确认（P1）**
现象：`UpdateCenterView.swift:302-314` 一次点击就对全部更新执行下载并安装。
影响：误点会对几十个包连续下载安装，设备侧无法批量回滚。
改法：文案改「全部更新 (N)」，点击弹确认 sheet（宽 420pt、逐行 22pt 列出 N 个包与总大小，9.5pt 等宽），主/次按钮统一 88×32pt，确认后再执行 `upgrade`。

**16. 扫描日志常驻占位（P2）**
现象：`UpdateCenterView.swift:457` 日志面板固定 92pt，0 行时也占着。
影响：空日志白白吃掉 92pt，把更新列表挤到屏幕下方，必须滚动才看到后面的包。
改法：默认收起（高度 0），只保留 28pt 标题栏写「日志 N 行」，展开时 150–240pt 且可拖拽。

## 五、设计系统

**17. 次要文字对比度不达标（P0）**
现象：`Theme.swift:26-29` 的 `inkFaint` 在浅色 `paper` 上 2.81:1、`card` 上 3.19:1，深色 `card` 上 3.66:1；它被用在 8.5–9.5pt 文本上（`Components.swift:76` 设备卡摘要 8.5pt、`ContentView.swift:272` 就绪检查提示 9.5pt）。对比：同尺寸的 `ContentView.swift:545` 计数徽章用的是 `inkSoft`（4.67:1，达标）。
影响：小字大量发灰到看不清，是最普遍的可读性问题（AA 要求 4.5:1）。
改法：浅色 `inkFaint` 改 `#6B6960`（paper 上 4.67:1、card 上 5.30:1），深色改 (0.560,0.570,0.530)（深色 card 4.92:1）；同时把小于 10pt 的说明文字统一提到 10.5pt 起。

**18. 错误横幅用了警告色（P1）**
现象：`Components.swift:631-637` 背景 `signalSoft`、描边 `signal.opacity(0.4)`，都是橙。
影响：失败与提醒同色，分不清「出错」还是「提醒」。实测 `p.danger` 13 处：印章 1（`Components.swift:110`）、状态/底色 2（`:368`/`:386`）、错误文案 3（`:613`/`:848`/`:984`）、证书到期 7（`CertificateViews.swift:121/147/152/319`、`ContentView.swift:360/374/691`）——红是失败，橙是提醒。
改法：背景 `danger.opacity(0.10)`、描边 `danger.opacity(0.45)`，图标与文字同用 `danger`；横幅高度 36pt、圆角 8pt、内边距 12×8。

**19. 按钮高度不统一（P1）**
现象：`Theme.swift:88-91` 主按钮 13pt+上下 11pt，NSFont 实算 15.31+22＝**37.31pt**（原估 39pt）；`Theme.swift:111-114` 次按钮 12.5pt+上下 9pt，实算 14.72+18＝**32.72pt**（原估 35pt）；差 4.59pt（原口径 4pt）。
影响：同一行按钮上下边缘错位。
改法：两者统一 `.frame(height: 38)`，不低于主按钮 37.31pt 的自然高度，垂直内边距保持 11。

## 六、静态预览稿

**20. `docs/IPA-Dispatch-UI预览.html` 缺少同步机制（P2）**
现象：该文件头没有 commit / 日期标记，也看不出与 `Theme.swift` 色值的对应关系，无法判断它评审的是哪一版实现。
影响：静态稿与 SwiftUI 实现一旦漂移，评审依据就会过期，图上看到的问题在代码里可能早已不存在。
改法：文件头写「对应 commit 短哈希 + 日期」；或从 `Theme.swift` 生成 token 表附在 docs（每行：色值 + 4.5:1 判定），评审以 token 表为准。

## 优先级汇总

- P0（先修）：4 按钮嵌套、5 回车触发安装、17 对比度。
- P1：1、2、3、6、7、8、9、10、12、13、14、15、18、19。
- P2：11、16、20。

## 验证方式

- 对比度：按 WCAG 公式 `(L1+0.05)/(L2+0.05)` 对 `Theme.swift` 各色值实算，上表数值可复算（修复值 `#6B6960` 在 paper 0.941/0.925/0.890 上 4.67:1、card 上 5.30:1，深色 (0.560,0.570,0.530) 在深色 card 上 4.92:1）。
- 行号：以 `~/Downloads/ipa-dispatch-build/src/` 镜像为准，该目录与 `Sources/` 字节一致（17/17）。
- 未改代码：本次只新增本文件；`Sources/*.swift` 的大小与修改时间保持原状。
- 勘误：据 `reports/ui-audit/consistency/consistency.md` 改 3 处（`:289`→`:288`、`p.danger` 13 处、按钮 37.31/32.72pt）。该报告基于修正前原文，18/19 行仍显示旧口径；可用 `verify_claims.py` 复算。
