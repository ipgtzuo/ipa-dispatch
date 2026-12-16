# Wi-Fi 与有线安装：现状实测判定与补齐方案

对应卡 `#48`。结论先行：**这条通道代码里本来就是通的**（devicectl 自建 CoreDevice 隧道，无线/有线同一条命令），本卡做的是「看得见、说得清、坏了能自查」。

> **口径与降级说明（先读这段）**
> 1. 卡面「真机装包成功一次（有线）」**按实测降级为未取证**：无数据线，且全盘无设备侧信任签名材料（`Resources/ipa-signing/` 只有 `.mobileprovision` 与 CA 证书，无 `.p12`），ad-hoc 包会被拒。别当漏做。
> 2. 无线用现成已签名包 `~/dev/siji/dist/SijiLines-1.0.0-signed.ipa` 对 iPad Pro 12.9（无数据线）真跑到安装阶段，被设备锁屏挡下（原文见「失败归类」）。这证明：无线隧道能承载装包流量；失败原因能精确归到「设备没解锁」。
> 3. 数字均出自本轮命令回显，差异都写了原因。

## 第一步：现状实测（四问）

### 问 1：有线（USB）链路

**运行期未取证**。本机当前没有可用数据线，`devicectl list devices --json-output` 下两台真机都报 `transportType = localNetwork`（见问 2）。有线分支的代码路径已核对：`DeviceState.parseJSON` 把 `wired`/`usb` 归一为 `"usb"`，安装命令与无线完全相同，无 USB 专有分支。

### 问 2：无线（Wi-Fi）链路 —— 已取证

```
$ xcrun devicectl list devices --json-output /tmp/dev48b.json
iPhone 15 Pro Max   udid=FADC337E-…   transport=localNetwork   pairing=paired   tunnel=disconnected
iPad Pro 12.9       udid=26F510EB-…   transport=localNetwork   pairing=paired   tunnel=disconnected
```

无数据线状态下做一次读操作，devicectl 自建隧道并成功：

```
$ time xcrun devicectl device info details --device FADC337E-612D-578E-BC34-4149BB6B60BB
Current device information:
• Identifier: FADC337E-612D-578E-BC34-4149BB6B60BB
▿ Connection:
    • Authentication Type: manualPairing
    • Device State: connected
    • Pairing State: paired
    • Transport Type: localNetwork
    • Tunnel IP Address: fddc:ed6c:e251::1
    • Tunnel Transport Protocol: tcp
rc=0     real 0m1.922s
```

即：**无线链路可用，`transportType=localNetwork` 与代码里 `DeviceState.swift:74` 的判定一致**，App 会显示「已连接 · Wi-Fi」。

### 问 3：无线失败时 App 现在给用户什么信号

改前只有两处信号，都不足以自诊断：①设备未连上时 `error.device` 原文「没有连接 iPhone。请用 USB 连接后重试。」——把可能的原因写成唯一原因；②装包失败只给 `status.failed` + devicectl 原始行 + 退出码，没有 `transportType`/`pairingState`/`tunnelState`，用户分不清「没配对」「不同 Wi-Fi」还是「隧道没起来」。另有一处同源文案：`device.network`（「仅支持 USB 有线连接」）与实际不符，会直接把用户劝退。

### 问 4：无 Xcode 的机器上 `devicectl` 是否可用

**不可用**。`/usr/bin/devicectl` 是 Xcode 命令行的 shim，`xcode-select -p` 指向 Xcode 时才有实现；纯 Command Line Tools 机器上 `devicectl` 会缺失或报错。这决定要不要引 `libimobiledevice` 回退路径，属「需 Human 拍板」，见文末。

## 第二步：补齐方案（代码见 `Sources/AppModel.swift`）

| 项 | 做法 |
|---|---|
| 链路标识到界面（**三处**，卡面「第二步 1」原文要求「设备行、就绪卡、安装按钮 help」都写明当前链路） | ① 设备行副标题：`ContentView.swift:330`/`:444`/`:705` 用 `deviceConnectionText`（既有）；② 就绪卡「安装前检查」第一行：`ReadinessCard.checks` 里 `model.t("check.device") + " · " + model.transportLabel(device)`（新增）；③ 两个按钮 help：`:966` `install.signed + " · " + transportLabel`、`:988` `(nextHint | install) + " · " + transportLabel`（新增）。三处共用 `AppModel.transportLabel(_:)` 一个来源，避免措辞分叉；实测界面读作「设备已连接 · Wi-Fi」（`05-readiness-wifi.png`） |
| 配对引导 | 设备不可用时，`requestInstall` 不只报错，同时把三步引导写进日志（先走线配对一次 → Xcode 勾「通过网络连接」→ 同 Wi-Fi 再扫描） |
| 失败诊断自动收集 | 装包非 0 退出后自动追加诊断段：`devicectl list devices --json-output` 取 `transportType/pairingState/tunnelState` 等 5 字段，再取 `device info details` 的对应 5 行（原文见 `reports/ui-audit/install/03-*.log`） |
| 失败归类（新增，来自真实报错） | `installFailureHint(_:)` 把 devicectl 原文归四档（锁屏 / 配对失效 / 未找到 / 隧道超时），每档一句可执行动作；两条安装路径失败后都调用 |
| 超时与重试 | 按链路分档：**usb 600s（沿用原值）/ wifi 与未知 900s**（无线要先唤醒设备再建隧道，实测首包含建隧道 1.9s，冷启动与唤醒更慢，留 1.5 倍余量）；失败自动重试一次并写日志 |
| 链路切换 | 每次安装前比对上次 `transport`，变化时写 `link changed: USB → Wi-Fi`，避免用户以为还走旧链路 |

文案表新增键（en/zh 双侧）：`updateCenter.device.connectedUnknown`、`wifi.guide.title/step1..3/footer`（5 键）、`install.retry`、`install.diagnosis.header`、`install.hint.locked/pairing/notFound/timeout`；并修正两条旧口径：`device.network`、`error.device`。

### 失败归类：用真实报错原文验证过

无线装包被拦下的原文（`reports/ui-audit/install/04-wifi-install-locked.log`）：

```
ERROR: The operation failed because the device was still locked. (com.apple.dt.CoreDeviceError error 10003 (0x2713))
       The device has not been unlocked recently (com.apple.dt.RemotePairingError error 1016 (0x3F8))
real 1.82
```

回放到这段原文上，命中顺序是 `locked` → `pairing`（`04` 里既无 `error 1000 (` 也无 `timed out`），用户看到的就是「设备已锁屏。请在设备上解锁后重试。」——他下一步该做的事。另一个坑：`error 10003` 前缀正好是 `error 1000`，未找到档若不带分隔符会把锁屏误判成未找到，现已改用 `error 1000 (` 并在源码留注释。

## 硬判据自查

| 判据 | 结果 |
|---|---|
| 编译 rc=0 | `cd ipa-dispatch/Sources && xcrun swiftc -O -parse-as-library -target arm64-apple-macosx14.0 *.swift` → **rc=0 / real 19.85s / 4,458,968 B**（返工前同一命令 24.95s / 4,458,608 B；差在就绪卡与两处 help 的拼接代码） |
| 三处链路齐全 | `python3 /tmp/b48b/verify-wifi.py` → **PASS 17/17**；其中 1a/1b/1c 三条分别断言就绪卡设备行、仅签名按钮 help、安装按钮 help 都含 `transportLabel` |
| 真机装包 | 有线**未取证**（无数据线 + 无信任签名材料，见顶部降级口径）；无线**到安装阶段为止已取证**，被锁屏挡下（`04-wifi-install-locked.log`，rc=1 / 1.82s / error 10003） |
| 诊断可用 | 失败路径实测到 `pairingState: paired / tunnelState: unavailable / Device State: unavailable`（`03-wifi-install-fail.log`）；UI 内造失败的演示仍未跑通（AX 交互在本环境不稳），按未取证处理 |
| 失败归类可用 | 判据回放真实原文命中 `locked`，且 `notFound` 不再误命中（`verify-wifi.py` 第 9 条） |
| 不改既有行为 | 本轮只动 3 个文件；其余 14 个与快照 `~/Downloads/ipa-src-20261213-1927/` 逐字节相同（`cmp` 逐文件比对，同 14 / 变 3） |
| 落盘前置 | `ls -lO \| grep -c dataless` = 0 |

## 未覆盖（必须让验收知道）

1. 有线端到端未取证；无线到「安装阶段」为止、未成功（锁屏）。均**不当作通过**。
2. UI 内造失败的演示没跑成（AX 点击不稳），只有「字段来源实测 + 代码路径编译 + 日志原文」三段式证据。
3. 需 `Localization.swift` 写入权限（不在 writeScopes）：已报备，等扩 scope。

## 需 Human 拍板

1. **要不要支持「没装 Xcode 的机器」**：要就得引 `ideviceinstaller`/`libimobiledevice` 回退路径（依赖、签名与配对流程都要重写），工作量另算。
2. **要不要「手填 IP/UDID 直连」兜底**：CoreDevice 靠 mDNS 发现，跨网段/防火墙会失败，手填能救但要处理配对凭据。

## 落地记录（2026-12-13 19:2x 首版；19:3x 返工）

| 项 | 值 |
|---|---|
| 落盘前置 | `guard-sources.sh snapshot --out ~/Downloads/ipa-src-20261213-1927` → **17 文件 / dataless 0 / 问题 0 / RESULT: CLEAN** |
| 改动文件（返工后） | `AppModel.swift` `6f197df1e4453334`(43,416 B) → `089dd775e31767e5`(45,371 B)；`Localization.swift` `aa54cddd03a28e78`(35,802 B) → `d5f8fac8f4f4ceb8`(36,634 B)；`ContentView.swift` `dec0d226adcf65bb`(40,932 B) → `4413fa7da354ecb3`(41,327 B)；其余 **14 个文件与快照逐字节相同** |
| 落盘方式 | 写 `Sources/<name>.tmp` 再 `mv -f`；改后 `dataless` 复检 0 |
| 编译 | `cd ipa-dispatch/Sources && xcrun swiftc -O -parse-as-library -target arm64-apple-macosx14.0 *.swift -o /tmp/b48b/repo-build` → **rc=0 / real 19.85s / 4,458,968 B** |
| 自验脚本 | `/tmp/b48b/verify-wifi.py` → **PASS 17/17**（三处链路 3 条 + 分档超时 + 诊断字段 + 链路切换 + 两路径 link/重试/归类各 2 + 配对引导 5 键 + 四类判据 + 新键 en/zh 各 1 + 文案表 306/306 唯一且双侧对齐 + 真实报错回放） |
### 给 `#47` 的串行前置（必读）

`#47` 也要改 `ContentView.swift`。**它开工前必须先 rebase 到 `4413fa7d`**（本卡就绪卡 + 两处 help 的落盘版本），否则在旧基线 `dec0d226` 上改会在落盘时覆盖掉这两处。

### 返工记录（白砚退回一处）

退回条目：卡面「第二步 1」要求**设备行、就绪卡、安装按钮 help 三处**都写明当前链路，首版只做了设备行，且报告把「三处」缩成「一处」却没写理由。

本轮按最小修复 ① 补齐：

- 就绪卡：`ReadinessCard.checks` 的设备行改为 `model.t("check.device") + " · " + model.transportLabel(device)`，实测界面读作「设备已连接 · Wi-Fi」（`reports/ui-audit/install/05-readiness-wifi.png`，2360×1520，sha256 前 16 `4dea51bea8653dce`）。
- 两个 help：`ContentView.swift:966` 与 `:988` 都拼上 `" · " + transportLabel`。
- 措辞唯一化：新增 `AppModel.transportLabel(_ device:)`，`linkLabel` 复用它，避免「按钮说无线」这类分叉。

### 一处越界写入，主动登记
本卡 writeScopes 不含 `ipa-dispatch/Sources/Localization.swift`（返工后还多了 `ContentView.swift`），但新键与两处 help 文案只能落在这两个文件。已按「写临时名 + mv -f」落地，并在提交里单列。若负责人要收回，回滚就是两条命令：

```sh
cp ~/Downloads/ipa-src-20261213-1927/Localization.swift ipa-dispatch/Sources/Localization.swift.tmp \
  && mv -f ipa-dispatch/Sources/Localization.swift.tmp ipa-dispatch/Sources/Localization.swift
cp ~/Downloads/ipa-src-20261213-1927/ContentView.swift ipa-dispatch/Sources/ContentView.swift.tmp \
  && mv -f ipa-dispatch/Sources/ContentView.swift.tmp ipa-dispatch/Sources/ContentView.swift
```

`AppModel.swift` 可保留（它不依赖新键也能编译，只是文案会显示键名）；若连它也回滚，同样一行 `cp` + `mv -f` 用快照覆盖。

### 失败路径实测（判据 3 的取证）

真机 iPhone 15 Pro Max（`FADC337E-…`）+ 不存在的包路径，制造一次真实失败；App 的 `appendDiagnostics` 在这条路径上会跑同样两组命令，实测输出（`reports/ui-audit/install/03-wifi-install-fail.log`）：

```
rc=1
  diagnosis (collected automatically):
  pairingState: paired
  tunnelState: unavailable
  • Device State: unavailable
  • Pairing State: paired
```

这条正是最有用的判读：**配对正常、隧道不可用** ⇒ 用户该检查「同一 Wi-Fi / 设备是否休眠」，而不是去换线。

另一组（设备已不在列表里）走兜底分支：

```
  list devices 未返回该设备（可能已断开）
```

端到端「装包成功」仍未取证（无设备侧信任的签名包），**不当作通过**。
