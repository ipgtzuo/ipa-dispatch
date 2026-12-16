# 含 Wi-Fi 安装修复的新版发布报告（#53）

时间：2026-12-17 02:22–02:35（Asia/Shanghai）。前置 #52（AppModel Wi-Fi 安装修复）已验收。

## 结论
- 内置签名脚本 `sign-ios-ipa.sh` 安装段不再对 `localNetwork/network` 报 "USB only"，无线设备放行；USB 路径不变。
- 正式构建并打包 dist；`/Applications/IPA Dispatch.app` 从旧版 `0098f9a5…` 换为新版 `6acfc65d…`；旧版已 mv 备份；新 app 启动后进程存活、窗口在屏。
- git 一个提交 `38e873874e66b529e5206e5558484e5ef5edfdaf`：AppModel.swift（#52）、wifi-install-report.md、sign-ios-ipa.sh、本报告；并一并带上已验收的 #35 文档（disabled-state-report.md + land35/ 渲染复现文件）。

## 一、脚本改动（Resources/sign-ios-ipa.sh）
改前 `93ba1680b3925dc501eaa1c5f02c7bffbfde39f4e711804cb1ff533ba7e6a1f1`（20,953 B）→ 改后 `198e96afa22129e1af919bab3080814c3b05a26f47e7682cae3d5e2b4c629d9c`（20,954 B），`git diff --stat`：4 insertions(+), 5 deletions(-)。

- 改后 :401–402 注释：USB(wired/usb) 与 Wi-Fi(localNetwork) 都是可安装链路。
- 改后 :441 probe 循环：`Device State: connected` 且 `Transport Type: (wired|localNetwork)` 即判 `connected`。
- 改后 :458 `case` 首行：`connected|network) ;;`；删除原 `network) die "…This app uses USB only…"` 分支。
- 安装命令未改：`xcrun devicectl device install app --device "$UDID" --timeout 1800 "$APP"`（App 层 #52 的 `devicectlInstall` 同命令）。

### 验证
- `bash -n Resources/sign-ios-ipa.sh` → rc=0。
- 把脚本里 `if (( DO_INSTALL )); then … esac` 整段原样切出（`/tmp/b53/gate.snippet.{orig,patched}.zsh`，只把现场跑 devicectl 写 JSON 的两行换成读取真机现抓的 `/tmp/dev53.json`），在 zsh 中执行：
  - 改前：`DIED: device 00008130-000059DC1151001C is connected over Wi-Fi/local network. This app uses USB only; connect a USB data cable and disable network pairing for installation.` rc=1
  - 改后：`RESULT: DEVICE_STATUS=connected (gate passed)` rc=0
  - 反向：iPad `…C43EF0C01E`（unavailable）→ `DIED: … is unavailable (not connected). …`；不存在 UDID → `DIED: … was not found by devicectl. …`（均 rc=1）。
- 同款安装命令真机复验（2026-12-17 02:33，`Device State: connected` / `Transport Type: localNetwork` / `Pairing State: paired`）：
  `xcrun devicectl device install app --device 00008130-000059DC1151001C --timeout 1800 /tmp/wifi-sign/DSH_Go-signed.ipa` → `App installed: • bundleID: io.github.ccch1mneyyy.dshgo …`，rc=0。日志：`~/Downloads/ipa-release-20261217-evidence/wifi-install-reverify.log`。
- 限制：无本机 p12 口令，未能用真机参数把脚本从头到尾跑一遍；以上是「闸门段原样执行 + 同款安装命令真机 rc=0」。App 主安装路径已改为 `--no-install` 只签名再由 App 调 `devicectlInstall`，不依赖本段。

## 二、构建与打包
Sources 17 个 .swift 拷到非 iCloud 的 `/tmp/b53/release/src` 编译：

```
xcrun swiftc -O -parse-as-library -target arm64-apple-macosx14.0 -sdk "$(xcrun --sdk macosx --show-sdk-path)" *.swift \
  -o "<app>/Contents/MacOS/IPADispatch" -framework SwiftUI -framework AppKit -framework UniformTypeIdentifiers
```

- rc=0，real 22.08 s，0 error。
- 签名前 4,579,736 B `f24cd72d1b73378e132a4e646c0b1475a27696a0728067e7917e231d71b67579`；`codesign --force --deep --sign -` 后 **4,553,264 B** `6acfc65d04b1b317e2195b3df0c8ab213d359aabca303a75bbec2ec84ae7ce37`。
- `codesign --verify --deep --strict --verbose=2`：valid on disk / satisfies its Designated Requirement；`codesign -dv`：Identifier=com.local.ipadispatch，Signature=adhoc。

dist（旧包被覆盖，无并存旧包）：

| 文件 | 字节 | sha256 |
|---|---|---|
| dist/IPA-Dispatch.dmg | 1,961,098 | `35acb2276e761ffad979d97677d9d0bdc62ac32ea69a77213b66e2ef34c80c71` |
| dist/IPA-Dispatch.zip | 1,191,846 | `ed83c0c53cc1ca8496c04fa7f6f1b8cbd913a826ae0e7b2ed04f76123eb13e8d` |

### 三处可执行文件 sha256（彼此一致，且 ≠ 旧版）

| 位置 | 可执行 sha256 | 字节 |
|---|---|---|
| `/Applications/IPA Dispatch.app/Contents/MacOS/IPADispatch` | `6acfc65d…84ae7ce37` | 4,553,264 |
| dist/IPA-Dispatch.zip 解包后 `IPA Dispatch.app/Contents/MacOS/IPADispatch` | `6acfc65d…84ae7ce37` | 4,553,264 |
| dist/IPA-Dispatch.dmg 挂载后 `IPA Dispatch.app/Contents/MacOS/IPADispatch` | `6acfc65d…84ae7ce37` | 4,553,264 |

旧版（Signal Ledger 版）：`0098f9a5d15cb7a41fe2b74336b6f894ac64cfc748cb9f19118defb6a32727c3`（4,518,304 B）。三处内置 `Contents/Resources/sign-ios-ipa.sh` 均为 `198e96af…9d9c`。

## 三、换装与启动
1. `pkill -f 'IPA Dispatch.app/Contents/MacOS/IPADispatch'`
2. `mv "/Applications/IPA Dispatch.app" ~/Downloads/IPA-Dispatch-old-0098f9a5.app`（备份，sha `0098f9a5…`）
3. `ditto "/tmp/b53/release/IPA Dispatch.app" "/Applications/IPA Dispatch.app"`；`codesign --verify --deep --strict` 通过。
4. `open -a "/Applications/IPA Dispatch.app"` → `pgrep -fl` 见 PID 47422；CGWindowList：win 3351 layer=0 onscreen=1 1180×760 @68,85「IPA Dispatch」。截图 `~/Downloads/ipa-release-20261217-evidence/new-app-window.png`（2360×1520，界面显示 iPhone 15 Pro Max「已连接 · Wi-Fi」）。

## 四、git 提交
- commit `38e873874e66b529e5206e5558484e5ef5edfdaf`：`Release Wi-Fi install fix: script gate, AppModel split, rebuild dist`，父提交 `bcf9a53`（未 git init、未改历史）。
- `git show --stat 38e873874e66`：20 files changed, 569 insertions(+), 85 deletions(-)（Resources/sign-ios-ipa.sh 9 ±、Sources/AppModel.swift +50/−…、disabled-state-report.md 176 ±、land35/* 渲染复现文件、wifi-install-report.md、本报告）。
- 本报告随该 commit 入库，不能自含自身 hash；之后仅有一次只改本行的文档微调提交把该 hash 写回。
- `dist/` 在 .gitignore 第 15 行，二进制不入库。

## 五、未取证
- 界面级「输入 p12 口令 → 自动签名 → Wi-Fi 安装」：无真机 p12 口令，未实跑，不冒充已验证。
- 用真机参数完整执行 `sign-ios-ipa.sh`（p12 导入 / 签名 / 安装三段）：同上，未跑。
- 本次未重跑 `run-tests.sh`。

## 六、回滚
```sh
# App 回滚（脚本可 git 还原）
pkill -f 'IPA Dispatch.app/Contents/MacOS/IPADispatch' 2>/dev/null
rm -rf "/Applications/IPA Dispatch.app"
mv "$HOME/Downloads/IPA-Dispatch-old-0098f9a5.app" "/Applications/IPA Dispatch.app"
codesign --verify --deep --strict "/Applications/IPA Dispatch.app"
# 脚本回滚
cp "$HOME/Downloads/ipa-src-20261217-0222/sign-ios-ipa.sh.orig" "<repo>/ipa-dispatch/Resources/sign-ios-ipa.sh"
```
