# Wi-Fi 场景下 IPA 安装到手机 — 实测与修复报告（#52）

## 结论

- Wi-Fi 通道本身通：`devicectl` 在 `transportType=localNetwork` 的已配对 iPhone 上**装包成功一次**（签名后的 DSH Go，rc=0），设备端出现并运行了该应用。
- 首次失败的原因不是 Wi-Fi，而是送装的 IPA **未签名**（`0xe800801c No code signature found`）。
- App 层真正挡住无线安装的位置：`ipa-dispatch/Sources/AppModel.swift` 的 `runInstall(password:)` 把「签名 + 安装」整体交给 `Resources/sign-ios-ipa.sh`，而脚本自带安装段遇到 `localNetwork/network` 直接拒绝（只认 USB）。已改为「脚本只签名（`--no-install`）→ App 用自己的 `devicectlInstall` 安装」，沿用 #48 已验收的分档超时 / 重试一次 / 可执行提示 / 自动诊断。
- 顺带修了 `appendDiagnostics` 查 UDID 的错位（devicectl JSON 顶层 `identifier` 是 coredevice id，不是 UDID），原先永远落到「list devices 未返回该设备（可能已断开）」的误报。

## 第一步：实测四问

### 1) 设备链路：`xcrun devicectl list devices --json-output …`

`reports/ui-audit/wifi-install/devices-015508.json`（原始输出）里 iPhone 15 Pro Max 的 `connectionProperties`：

```json
{"authenticationType":"manualPairing","pairingState":"paired","transportType":"localNetwork",
 "tunnelState":"disconnected","tunnelTransportProtocol":"tcp"}
```

`devicectl device info details` 同时给出：`Device State: connected`、`Transport Type: localNetwork`、`Tunnel IP Address: fdc4:caed:4795::1`、`Pairing State: paired`。UDID `00008130-000059DC1151001C`，developerMode enabled，OS 27.3。iPad Pro 12.9 为 `unavailable`。

### 2) 直接装 Human 提供的 IPA

`/Users/zuog.t./Downloads/IPA Dispatch Downloads/DSH_Go-2.0.0.ipa`（166,595,323 B）不含 `_CodeSignature` 与 `embedded.mobileprovision`。`devicectl device install app` 原文（`01-cli-install-wifi.log`，rc=1）：

```
ERROR: Failed to install the app on the device. (com.apple.dt.CoreDeviceError error 3002 (0xBBA))
  无法安装“DSH Go” (IXUserPresentableErrorDomain error 14 (0x0E))
  Failed to verify code signature of … Payload/Runner.app : 0xe800801c (No code signature found.)
```

说明：请求已到达设备安装阶段，失败点是签名。

### 3) 前置条件补齐后 Wi-Fi 装包成功

用钥匙串已有身份 `iPhone Distribution: kua hui (FHEXG3V9J8)`（sha1 `385579465B…`，即内置 profile `A5F73066-…` 的 DeveloperCertificates 唯一证书）按脚本流程手动签名：删 PlugIns/Watch/AppClips/Extensions、嵌 profile、entitlements 取自 profile、由内向外 codesign、`--verify --deep --strict` rc=0 → `/tmp/wifi-sign/DSH_Go-signed.ipa`（173,887,336 B）。

```bash
xcrun devicectl device install app --device 00008130-000059DC1151001C /tmp/wifi-sign/DSH_Go-signed.ipa
```

输出（`03-cli-install-signed-wifi.log`）：`App installed: • bundleID: io.github.ccch1mneyyy.dshgo • installationURL: …/Runner.app/`、`rc=0`。随后 `device info apps` 列出 `DSH Go … 2.0.0`，`device process launch` 返回 `Launched application with io.github.ccch1mneyyy.dshgo bundle identifier.`，`device capture screenshot` 得到运行画面（`07-device-screen.png`，1290×2796）。全程没有插线（本机也没有连接 iPhone 的数据线）。

### 4) App 层定位

- `AppModel.swift` 原 `runInstall(password:)`：`zsh sign-ios-ipa.sh -i … -c … -m … -u <udid> --cleanup`，无 `--no-install`。
- `Resources/sign-ios-ipa.sh` 安装段：`device status == network` 时 `die "device $UDID is connected over Wi-Fi/local network. This app uses USB only; …"`。
- #48 已经具备的部分（本次未改）：`DeviceState.swift` 把 `localnetwork/network/wifi` 视为在线且可选中；`AppModel.installTimeout`（`usb` 600s，其余 900s）、`devicectlInstall`、`installFailureHint`、`appendDiagnostics`、`noteTransportChange`；`ContentView` 三处链路标识。
- 另外实测发现 `appendDiagnostics` 取 `devices.first(where: ($0["identifier"] as? String) == device.udid)` 匹配不到真实设备（顶层 `identifier` 为 `FADC337E-…`，UDID 在 `hardwareProperties.udid`），导致诊断里固定多出一句「list devices 未返回该设备（可能已断开）」。

## 第二步：改动（仅 `ipa-dispatch/Sources/AppModel.swift`，+46 / −4 行）

| 位置（改后行号） | 改动 |
|---|---|
| `runInstall(password:)` :998–1122（签名参数 :1034–1043；安装 :1064–1095） | 签名输出到临时目录 `<tmp>/ipadispatch-signed-<UUID>/<base>-signed.ipa`，参数加 `--no-install`（脚本不再走它自己的 USB-only 安装）；签名 rc=0 后按链路取 `installTimeout`、记 `link: Wi-Fi · timeout 900s`、调 `devicectlInstall`；失败给 `installFailureHint`、按 `install.retry` 重试一次、仍失败 `appendDiagnostics`；成功后置 `.done` / `status.installed`；无论成败删除临时目录（:1097） |
| `appendDiagnostics(device:env:itemID:)` :244–249 | 查找设备改为 `hardwareProperties.udid == device.udid`（兼容 `identifier`），诊断不再误报设备缺失 |

写法与已验收的 `runInstallSigned`（:918–966）完全同构，提示/重试/诊断措辞未新造。未改 `Resources/sign-ios-ipa.sh`（不在 writeScopes），其自带安装段仍只认 USB；App 主安装路径已绕开它。

## 验证

- 落盘：`ls -lO ipa-dispatch/Sources/*.swift | grep -c dataless` = 0；改前快照 `/Users/zuog.t./Downloads/ipa-src-20261217-0159/`（17 个文件）；与快照逐文件比 sha256，只有 `AppModel.swift` 变（`089dd775e31767e5…` → `1296ad79ca69d600…`，1,151 行）。
- 编译：`xcrun swiftc -O -parse-as-library -target arm64-apple-macosx14.0 *.swift -o …` → rc=0，real **20.89 s**，产物 **4,519,096 B**，0 error。
- 失败路径（跑的是 App 自己的代码）：临时 harness 调 `AppModel.installSigned` 装未签名 IPA，日志落 `reports/ui-audit/wifi-install/06-app-log-failpath.log`（41 行）：

```
── install signed 1/1  DSH_Go-2.0.0.ipa
link: Wi-Fi · timeout 900s
[err] ERROR: Failed to install the app on the device. (com.apple.dt.CoreDeviceError error 3002 (0xBBA))
… 0xe800801c (No code signature found.)
重试 1/1 —— 链路 Wi-Fi，超时 900s
… 同样的错误 …
[err] 诊断（自动收集）：
  transportType: localNetwork
  pairingState: paired
  tunnelState: connected
  • Device State: connected / • Pairing State: paired / • Transport Type: localNetwork
  • Tunnel IP Address: fdec:a568:9d6e::1 / • Tunnel Transport Protocol: tcp
```

## 证据清单（`reports/ui-audit/wifi-install/`）

| 文件 | 说明 |
|---|---|
| `devices-015508.json`、`devices-015741.json`、`devices-text.txt` | 装前 / 装后 `devicectl list devices` 原始输出 |
| `01-cli-install-wifi.log` | 未签名 IPA 安装失败原文 |
| `03-cli-install-signed-wifi.log` | Wi-Fi 下安装已签名 IPA 成功（rc=0） |
| `04-device-after-install.txt` | 装后 `list devices` / `info details` / `info apps` |
| `05-app-launch.log` | 设备端启动应用成功 |
| `06-app-log-failpath.log` | App 代码失败路径日志（含 #48 诊断字段） |
| `07-device-screen.png` | 手机屏幕：应用已安装并运行 |

## 未取证与边界

- **口令**：证书库 p12 的口令不落盘、本次也未持有，所以「在 App 界面输入口令 → 自动签名 → Wi-Fi 安装」这条整链没有在界面上点过；等价流程用 CLI 分步走通（签名 rc=0 + 安装 rc=0）。`runInstall` 改动为编译通过 + 同构复用已验收的 `devicectlInstall/installFailureHint/appendDiagnostics`，未做界面级端到端。
- `02-manual-sign.log` 为空（手动签名的详细输出没有重定向保存），以产物 + `codesign --verify` rc=0 为准。
- harness 是临时验证器（不在仓库内），只为在不知道口令的前提下触发 App 代码的失败分支并拿日志。
- iPhone 上现装的 `io.github.ccch1mneyyy.dshgo` 是本次用命令行签名的 DSH Go（团队证书 FHEXG3V9J8），不是新版 IPA Dispatch 的产物；新版 App 二进制只编到 `/tmp/wifi-sign/app-build`，未替换 `/Applications` 里的应用。
