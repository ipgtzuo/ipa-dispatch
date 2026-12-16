# followup 对比度修复落地报告（#30）

> 执行人：玄策（mem_coder）· 2026-12-07 04:42
> 补丁来源：`ipa-dispatch/docs/optimization/followup/`（#25 定版，白砚验收通过；#28 已在 `/tmp` 副本预演）
> 落地方式：`bash ipa-dispatch/docs/optimization/followup/apply.sh` 一条命令
> 结论：**4 处 / 2 文件 / 5 行已落到真实 `ipa-dispatch/Sources/`；base 校验通过；重建 rc=0；二次执行因 base 已变而 rc=3 停住、不重复写入；`:809` 装饰点与 `CertificateViews.swift:196` 一分未动。**

---

## 0. 终态复核（#22 claim 后，2026-12-16 · 玄策）

> 背景：#22 在阻塞期由 `#30` 完成落地；之后 `#47` 重设计把令牌改名（`signal`→`accentSolid`、`line`→`borderControl`、`enabled`→`active = enabled && isEnabled`）。#22 本次 claim 后**未改一行代码**，只按语义复核现仓并更新本报告编号。

现仓复核（22:47 实测）：`dataless = 0`；两文件 `ContentView.swift 41,364 B / 99b38a6f57dc7e44`、`Theme.swift 10,065 B / c0cb9b559656af88`。

| 卡面项 | 现仓位置（#47 后） | 现值 | 判定 |
|---|---|---|---|
| ① 未连接设备名 | `ContentView.swift:335` | `device.connected ? p.verified.opacity(0.82) : p.ink` | ✓ ink |
| ② 证书到期日 | `ContentView.swift:390-392` | `Text(cert.expiryLabel)` + `.foregroundStyle(p.ink)` | ✓ |
| ③ 空卡 nextHint | `ContentView.swift:917-919` | `Text(nextHint)` + `.foregroundStyle(p.ink)` | ✓ |
| ④ 禁用态文字 | `Theme.swift:128` | `active ? p.chalkOnSignal : p.inkSoft` | ✓ |
| ⑤ 禁用态底色/描边 | `Theme.swift:134` / `:136` | `.fill(active ? p.accentSolid : p.paper)`、`stroke(active ? Color.clear : p.borderControl)` | ✓ |

`Theme.swift:120` `@Environment(\.isEnabled)`、`:122` `active = enabled && isEnabled` 仍在（#33 修的机制没被 #47 改回）。
仍按 `decisions.md` 不改：`ContentView.swift:913` 的 `Text("·").foregroundStyle(p.inkFaint)` 装饰点、`CertificateViews.swift:196`（`inkFaint` on `paperDeep`）。

**本次复算（现令牌 RGB，WCAG 2.1 相对亮度）**：

| 组合 | 浅色 | 深色 | 阈值 |
|---|---|---|---|
| `ink` on `paperDeep` | 12.82 | 15.48 | ≥4.5 ✓ |
| `ink` on `paperRaised` | 15.34 | 13.85 | ≥4.5 ✓ |
| `inkSoft` on `paper`（禁用态文字） | 4.93 | 7.89 | ≥4.5 ✓ |
| `borderControl` on `paper`（禁用态描边，非文本） | 3.29 | 3.49 | ≥3.0 ✓ |
| `paper` 填充 on `paper` 底 | 1.00 | 1.00 | 仅靠描边成型（3.29/3.49 可见） |

> 与 §1 表中 #30 原值的差异来自 #47 改令牌（如 inkSoft 浅色 0.391/0.401/0.367），改后均达标。

---

## 1. 结论表

| # | 位置 | 改前 | 改后 | 依据 |
|---|---|---|---|---|
| 1 | `ContentView.swift:311` | `… : p.inkFaint` | `… : p.ink` | 设备未连接时状态文字对比度 |
| 2 | `ContentView.swift:368` | `.foregroundStyle(p.inkFaint)` | `.foregroundStyle(p.ink)` | 证书到期文案 |
| 3 | `ContentView.swift:812` | `.foregroundStyle(p.inkFaint)` | `.foregroundStyle(p.ink)` | 安装按钮下一动作提示 |
| 4 | `Theme.swift:89` | `enabled ? p.chalkOnSignal : p.inkFaint` | `… : p.inkSoft` | 禁用态文字 |
| 4 | `Theme.swift:94` | `fill(enabled ? p.signal : Color.clear)` | `… : p.paper` | 禁用态底色（透明→实心） |

`Theme.swift:97` 的 `.stroke(enabled ? Color.clear : p.line, lineWidth: 1)` **未改**（保留描边）。
`ContentView.swift:809` 的 `Text("·").foregroundStyle(p.inkFaint)`（装饰点，`inkFaint/paperRaised` 5.09 已达标）**未改**。
`CertificateViews.swift:196`（`inkFaint` 于 `paperDeep` 4.66，改 `inkSoft` 只有 4.27）**未改**，按 `decisions.md` §4 排除。

## 2. 执行记录（apply.sh 原始输出）

```
== 步骤 1/3 校验 patch 自身完整性
   ok  patch/ContentView.swift  55ee08ae415eeba2d0b293c7d01d577cede831a3f2984265474e15008a7cd43e
   ok  patch/Theme.swift  092c25cd41c875f4a020dd9aa8d51cae8d0c7b62e855e53f30729082ee8efd44
== 步骤 2/3 校验目标文件是否为本批的 base
   ok  Sources/ContentView.swift  b8e4b363cceeb3149a974dc87fff88f0707421857043f90333a2650292871191
   ok  Sources/Theme.swift        56482a8baec1e6fcb26ff38989c2affceb43fa591191ed69bcf8bc561269b57d
== 步骤 3/3 落盘（cp 到临时名 + mv 覆盖）
   落盘 Sources/ContentView.swift  55ee08ae…a7cd43e  35864 bytes
   落盘 Sources/Theme.swift        092c25cd…ee8efd44  6482 bytes
== 完成：4 处对比度修复已写入。回滚用 rollback.sh。
rc=0
```

落盘后真实文件：

| 文件 | 字节 | sha256 |
|---|---|---|
| `Sources/ContentView.swift` | 35,864 | `55ee08ae415eeba2d0b293c7d01d577cede831a3f2984265474e15008a7cd43e` |
| `Sources/Theme.swift` | 6,482 | `092c25cd41c875f4a020dd9aa8d51cae8d0c7b62e855e53f30729082ee8efd44` |

两文件与 `followup/patch/` 中的副本逐字节相同（`apply.sh` 用 `cp` + `mv` 覆盖，不读旧内容，避开 iCloud dataless 挂死）。

## 3. 逐处 diff（相对 #16 终态）

```diff
--- ContentView.swift
@@ -308,7 +308,7 @@
                     Text(device.connected ? model.t("device.connected") : model.t("device.notConnected"))
                         .font(.body(10))
-                        .foregroundStyle(device.connected ? p.verified.opacity(0.8) : p.inkFaint)
+                        .foregroundStyle(device.connected ? p.verified.opacity(0.8) : p.ink)
@@ -365,7 +365,7 @@
                     Text(cert.expiryLabel)
                         .font(.data(9.5))
-                        .foregroundStyle(p.inkFaint)
+                        .foregroundStyle(p.ink)
@@ -809,7 +809,7 @@
                         Text("·").foregroundStyle(p.inkFaint)
                         Text(nextHint)
                             .font(.body(11))
-                            .foregroundStyle(p.inkFaint)
+                            .foregroundStyle(p.ink)
--- Theme.swift
@@ -86,12 +86,12 @@
         configuration.label
             .font(.body(13, weight: .semibold))
-            .foregroundStyle(enabled ? p.chalkOnSignal : p.inkFaint)
+            .foregroundStyle(enabled ? p.chalkOnSignal : p.inkSoft)
             .padding(.vertical, 11)
             .background(
                 RoundedRectangle(cornerRadius: 7, style: .continuous)
-                    .fill(enabled ? p.signal : Color.clear)
+                    .fill(enabled ? p.signal : p.paper)
                     .overlay(
```

## 4. 对比度实算（读落地后 `Theme.swift` 的色值现算，sRGB 线性化 + WCAG 相对亮度）

色值（`Theme.swift` 实读）：`ink` 深`(0.925,0.91,0.868)`/浅`(0.105,0.125,0.108)`；`inkSoft` 深`(0.66,0.675,0.635)`/浅`(0.405,0.415,0.38)`；`inkFaint` 深`(0.56,0.57,0.53)`/浅`(0.42,0.412,0.376)`；`paper` 深`(0.078,0.086,0.074)`/浅`(0.941,0.925,0.89)`；`paperRaised` 深`(0.105,0.115,0.099)`/浅`(0.976,0.965,0.933)`；`paperDeep` 深`(0.06,0.067,0.058)`/浅`(0.905,0.886,0.846)`；`card` 深`(0.13,0.142,0.122)`/浅`(0.992,0.982,0.958)`。

| 前景 / 底色 | 浅色 | 深色 |
|---|---|---|
| `ink` / `paper` | **14.04** | **14.88** |
| `ink` / `paperRaised` | **15.34** | **13.85** |
| `ink` / `paperDeep` | **12.82** | **15.48** |
| `ink` / `card` | **15.94** | **12.81** |
| `inkSoft` / `paper`（禁用态新组合） | **4.67** | **7.89** |
| `inkSoft` / `card` | 5.31 | 6.79 |
| `inkFaint` / `paperDeep`（未改处，参照） | 4.26 | 5.94 |
| `inkFaint` / `paper`（旧禁用态组合，参照） | 4.66 | 5.71 |

`decisions.md` 引用的 12.82 / 15.34 / 4.67（深 15.48 / 13.85 / 7.89）在本表中逐一可对上：12.82 = `ink`/`paperDeep`、15.34 = `ink`/`paperRaised`、4.67 = `inkSoft`/`paper`。**所有 ≥4.5 的判据成立**，最紧的一条是禁用态 `inkSoft/paper` 浅色 4.67。

## 5. 与 #16 终态的范围对账（供白砚重跑范围 diff）

| 文件 | 本次改动 |
|---|---|
| `ContentView.swift` | +3 / −3 |
| `Theme.swift` | +2 / −2 |
| `Components.swift` / `IPADispatchApp.swift` / `CertificateViews.swift` / `DeviceState.swift` | 0 / 0（与 #16 终态逐字节相同） |

- 本次新增：**+5 / −5**（2 个文件）。
- #16 已验收基线：5 文件 **+50 / −39**。
- ⇒ 落地后全仓相对 #16 开工前应为：**5 文件 +55 / −44**。
- 白砚重跑 `diff` 时按此对账；差异若大于 +55/−44，说明有第三方改动，不是本批。

## 6. 重建

```
xcrun swiftc -O -parse-as-library -target arm64-apple-macosx14.0 -o /tmp/ack/IPADispatch-landed <17 个 .swift>
rc=0，18.09 s
产物 /tmp/ack/IPADispatch-landed  4,097,024 B  Mach-O 64-bit executable arm64
sha256 e38a526f068ba929975d012effe61b9de2e9365723fb0013069a22a0edfb1093
```

编译输入 = 真实 `Sources/` 中可读的 6 个文件（含刚落地的 ContentView / Theme）+ 镜像中 11 个 dataless 文件（内容与 #16 终态相同，`Sources` 里读不到）。仅 1 条既有警告 `CertificateStore.swift:126 #UnnecessaryEffectMarker`。

**关于字节数**：本次 4,097,024 B 与 #24 的记录同值，但**尺寸与 sha 均不可复现**（#28 已实测：同一套 17 文件同一条命令连编四次得 4,097,024 / 4,087,584 / 4,086,176 / 4,122,984 / 4,124,104 B）。判据是 **rc=0 且产物可运行**，字节数不作一致性依据。

## 7. 幂等自证（第二次执行 apply.sh）

```
== 步骤 2/3 校验目标文件是否为本批的 base
ERROR: ContentView.swift 不是本批的 base（期望 b8e4b363…, 实得 55ee08ae…）
       目标已被别的改动动过，先人工确认再重跑；本脚本不做覆盖式强写。
ERROR: Theme.swift 不是本批的 base（期望 56482a8b…, 实得 092c25cd…）
ERROR: base 校验失败，未做任何写入
rc=3
```

二次执行后两文件 sha256 与 mtime 均未变（`55ee08ae…` / `092c25cd…`，04:41:54）。**不会重复写入、不会覆盖式强写。**

## 8. 回滚

```bash
SRC_DIR="$PWD/ipa-dispatch/Sources" bash ipa-dispatch/docs/optimization/followup/rollback.sh
```

来源 `followup/base/`（#16 终态）。恢复后应回到：

| 文件 | sha256 | 字节 |
|---|---|---|
| `Sources/ContentView.swift` | `b8e4b363cceeb3149a974dc87fff88f0707421857043f90333a2650292871191` | 35,879 |
| `Sources/Theme.swift` | `56482a8baec1e6fcb26ff38989c2affceb43fa591191ed69bcf8bc561269b57d` | 6,487 |

注意：`--from snapshot-before` 是 #16 **开工前**原件，用它回滚会连 #16 的 P0 三条一起撤掉，只在确认要整体回退到 P0 之前时使用。

## 9. 边界与未覆盖

- **只动了这 4 处 / 2 文件**；其余 15 个文件零改动（6 个可读文件逐个 `diff` 验证，11 个 dataless 未被 apply.sh 触碰）。
- **`swift build` 未跑**：`ipa-dispatch/Package.swift` 仍是 iCloud dataless，`swift build` 25–40 s 卡死（rc=124）；构建证据来自 `swiftc` 直编 17 文件 rc=0。这一条与 #16 相同，不因本次改动改变。
- **运行态未验**：按钮是否真变灰、禁用态点击是否被拦、手势是否冒泡，属 #17/#18 与解锁后的存档卡，本报告不宣称已验。
- **视觉变化提示**：`Theme.swift:94` 从 `Color.clear` 换 `p.paper`、`:97` 保留描边，意味着禁用态从「无底」变成「有底有框」——截图对比时这一处会出现**预期差异**，不是回归；对比度收益本身≈0（4.66→4.67），改的是形态。
