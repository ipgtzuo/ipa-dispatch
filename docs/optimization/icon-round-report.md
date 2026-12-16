# 批 B 图标轮：13 处纯文字按钮补图标 + 4 组同类不同形收敛

> 口径：本文件只记录**实测**。行号一律指本轮落盘后的 `ipa-dispatch/Sources/`；「改前」数字取自开工快照 `~/Downloads/ipa-src-20261212-0100/`（`guard-sources.sh snapshot` 产物，17 文件 + SHA256SUMS）。

## 0. 结论与基线

| 项 | 值 |
|---|---|
| 卡面基线（23:15） | ContentView `10ef1626…` / CertificateViews `2174129b…` / Components `6b5c7a8d…` / UpdateCenterView `74ab32a4…` |
| 开工实测（12-12 01:00） | 四个文件与卡面基线**逐个相同**（#42 只动了 `Localization.swift` / `UpdateCenter.swift`，未波及本卡 4 文件） |
| 落盘前置 | `ls -lO ipa-dispatch/Sources/*.swift \| grep -c dataless` = **0**；写盘用 `write_text` 直写（非 `cp`） |
| 改后 sha256（前 16） | ContentView `3a4076b6…` / CertificateViews `1aa4b91f…` / Components `046766e9…` / UpdateCenterView `0765428a…` |
| 改动面 | 4 文件、**共 15 行语义变更**：ContentView 5 处按钮 + CertViews 6 处按钮 + 4 行符号收敛 |

## 1. 13 处纯文字按钮 → `Label(text, systemImage:)`

改造形式统一为 `Button { act } label: { Label(model.t("键"), systemImage: "符号") }`，**保留文字**、不加自定 spacing（用系统 Label 间距，避免各处 5/7/8pt 混用）。

| # | 位置（改后行号） | 文案键 | 符号 | 符号来源 |
|---|---|---|---|---|
| 1 | ContentView.swift:451 | device.refresh | arrow.clockwise | 复用顶栏刷新（:152） |
| 2 | ContentView.swift:706 | device.refresh | arrow.clockwise | 同上 |
| 3 | ContentView.swift:494 | cert.manage | lock.shield | 复用证书语义（Components:675） |
| 4 | ContentView.swift:495 | cert.import | square.and.arrow.down | 复用既有（改前已在 10 处 systemImage 中） |
| 5 | ContentView.swift:784 | cert.manage | lock.shield | 同 #3 |
| 6 | ContentView.swift:785 | cert.import | square.and.arrow.down | 同 #4 |
| 7 | ContentView.swift:953 | clear | trash | 复用（CertViews:204） |
| 8 | CertificateViews.swift:75 | common.done | checkmark | 复用（ContentView:337 列表勾选） |
| 9 | CertificateViews.swift:89 | common.delete | trash | 删除语义 |
| 10 | CertificateViews.swift:93 | cancel | xmark | 关闭语义 |
| 11 | CertificateViews.swift:200 | cert.choose | checkmark.seal | 复用（CertViews:35 证书徽章） |
| 12 | CertificateViews.swift:340 | cancel | xmark | 同 #10 |
| 13 | CertificateViews.swift:342 | cert.import.button | square.and.arrow.down | 同 #4 |

自检：`grep -c 'Label(model.t('` = **14**（13 处新增 + 1 处既有 `sign.only`/`signature`，见 ContentView:938 改前 :926）；13 处原文案键的裸 `Button(model.t("…"))` 残留 **0**。

## 2. 四组「同类不同形」

**① 下载/落盘四符号 → 收敛为 2 个语义位**
规则：`arrow.down.app` 只用于「应用级更新/安装到设备」（Content:109 更新中心入口，保留）；其余一切「落盘」统一 `arrow.down.to.line`。
| 改前 | 改后 | 位置 |
|---|---|---|
| `arrow.down.to.line.compact` | `arrow.down.to.line` | Components:48（拖拽区大图） |
| `arrow.down` | `arrow.down.to.line` | Components:604（空态大图） |
| `arrow.down.to.line`（不动） | 同 | Components:294（行内 28×28 安装按钮） |

**② 「关闭」与「移除」不再共用 `xmark`（10 处 → 8 + 2）**
- 关闭/关闭弹窗/清除提示 = `xmark`（保留 8 处：Components:416/635/825/956、CertViews:25/257、UC:784/927）
- 移除条目 = `trash`（改 2 处：Components:337 `model.remove(item)`、UpdateCenterView:279 `updates.removeSource(source)`）

**③ 选中态三套：复核后**现仓只有两套，卡面写的另两个符号不存在
实测：`checkmark` ×2（ContentView:337/397，列表勾选）、`checkmark.seal` ×1（CertViews:35，空态徽章）。`checkmark.square.fill` / `checkmark.circle.fill` 在 4 文件 **0 命中**（全仓亦无）。故本轮**不改代码**，只固化语义：列表勾选=`checkmark`、证书徽章=`checkmark.seal`；复选框形态在现 UI 不存在，等出现时再归位。

**④ GitHub 源：复核后不构成「同类不同形」**
`chevron.left.forwardslash.chevron.right` 仅在 UpdateCenterView:776（GitHub 面板标题），`shippingbox` 仅在 :482（应用列表空态）。一处是源标识、一处是空态插图，语义不同且各只出现 1 次，**合并会让语义更差**，故不改，仅登记。

## 3. 符号计数（三个数分开报，不用一个总数糊）

| 指标 | 改前 | 改后 | 说明 |
|---|---|---|---|
| `systemName:` 出现数（卡面口径，17 文件） | 63 | **63** | 本批新增图标走 `Label` 的 `systemImage:`，故此口径**不变**——这不是没加图标，而是口径不含 Label |
| `systemImage:` 出现数 | 10 | **23** | +13，即本批 13 处（另 1 处 `signature` 为改前既有） |
| 独立符号数（两口径合并） | 33 | **31** | 净 −2：移除 `arrow.down`、`arrow.down.to.line.compact`；**未新增任何符号**（`square.and.arrow.down` 改前已存在） |

**与卡面「≥76」的差额**：63 + 13 = 76 的口径隐含「13 处图标都进 `systemName:`」；实际用 `Label` 后它们进 `systemImage:`，所以 `systemName:` 停在 63，而**新增视觉符号 13 个**（`systemImage:` 10→23）。合计可见符号位 = 63 + 23 − 1（两者重叠的 10 处是既有 Label）= **85 个符号位**。差额来源：① #1/#2/#3/#5/#6/#7/#8/#9/#11/#13 复用既有符号（不增独立符号）；② ①组收敛 −2；③ 未新增。**没有为凑数硬加图标。**

## 4. 编译与横向空间

- 编译：`xcrun swiftc -O -parse-as-library -target arm64-apple-macosx14.0 ipa-dispatch/Sources/*.swift` → **rc=0**，real **22.11s**，产物 4,389,440 B（仅 1 条既有 warning：`CertificateStore.swift` 的 `try?` 冗余）。
- **未改任何 `frame(width:)`**：逐行 diff 只有 15 行语义变更（4 行符号名 + 11 行按钮形状），`diff` 中不含 `frame(width:`。
- 无截断实测（ImageRenderer 直渲，不依赖桌面会话）：`1180×760` → 2360×1520 px、`1040×660`（最小窗）→ 2080×1320 px；两尺寸下底栏「仅签名 / 安装已签名 / 安装」、主区拖拽区、右侧派送单均无换行/截断。
- 侧面证据：证书管理 sheet（660×580 → 1320×1160 px）里「✓ 完成」、导入 sheet（520×420 → 1040×840 px）里「✕ 取消 / ⇩ 导入」两处新图标正常渲染，按钮宽度未溢出。

## 5. 只读边界

本卡只写 5 个路径：4 个 `Sources/*.swift` + 本报告。`Theme.swift`、`Localization.swift`、其余 11 个 `.swift`、`dist/` 全部未动（快照对比：17 文件中只有上述 4 个 sha 变化）。未做截图回归——按 `#44` 口径由批 C 统一重做。

## 6. 限制与已知假象

1. 渲染用的是 `ImageRenderer`（无窗口装饰），**不是**真机截图；真机基线重拍属批 C。
2. 渲染图里主区有一条**黄色带**：这是 `ImageRenderer` 对 `.contentShape`/`Color.clear` 命中层的占位着色，**改前改后完全一样**（不是本批引入），真机无此色。
3. 证书行上的「选择证书 / 删除」需 model 里有证书才渲染，本轮只有源码级证明（`Label(...)` + 行号），无渲图。
4. `#42` 批 A 同时改了 `Localization.swift`/`UpdateCenter.swift`；本卡基线取开工快照，未与批 A 冲突。
