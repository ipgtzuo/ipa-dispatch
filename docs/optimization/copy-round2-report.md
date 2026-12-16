# 批 A 文案落地报告（术语统一 + 错误提示改写）

- 实施：玄策（mem_coder）· 2026-12-07 · Task #42（含白砚 seq=1 返工后的第二次交付）
- 卡面口径：`reports/ui-audit/next-round/plan.md` §三「批 A 文案」+ §四 第 1 题 **B 档（术语 + 错误提示改写）**
- 术语权威：`reports/ui-audit/copy/copy-audit.md` §2（14 行术语表）

## 1. 结论

1. 术语表 14 行逐条落地：**10 处旧写法改掉、8 个概念统一**；扫描器改成**词族模型**（9 族 + 5 个键值断言），现仓 **9 族 0 命中、5 个键值全符合、0 违例、rc=0**。
2. 错误提示改写成「可转述原因 + 下一步」共 **5 条路径**：源读取失败、扫描失败、签名失败、**下载失败（批量）**、**下载失败（单条）**；原始系统串一律只进日志（`error.rawSuffix`），界面上不再出现 `localizedDescription`。
3. en/zh 各 **291 键**、重复 0、两侧键集完全一致（含本次新增 `updateCenter.download.failed`）。
4. 17 文件全量编译 **rc=0**（31 s，4,366,704 B）。字节数与 sha256 不作判定依据。
5. 只改 `Localization.swift`、`UpdateCenter.swift`；其余 15 个 .swift 的 sha256 前 16 位与卡面基线**逐个相同**（§6.1）。

## 2. 术语统一（逐条对照 copy-audit.md §2）

| 概念（表行） | 统一写法 | 旧写法 | 落点（现仓行号） |
|---|---|---|---|
| 4 Bundle ID | 读取 Bundle ID 中… | 读取**包名**中… | zh:430 / en:136 |
| 12 第三方源 | 第三方源 / 第三方源（AltStore JSON） | **三方源**（2 处） | zh:522 / zh:604 |
| 10 设备 | 没有找到设备 | 没有找到**真机** | zh:360 |
| 13 单包状态词 | 已安装（INSTALLED） | **完成** / **已完成** | zh:437 / zh:450（en:143 / en:156） |
| 6 安装（动作） | 安装前检查 | **派送**前检查 | zh:504 |
| 2 描述文件 | 描述文件（.mobileprovision） | 匹配的 **mobileprovision**、**.mobileprovision 描述文件** | zh:383 / zh:614 |
| 2+10 未包含 | 描述文件未包含此设备 / 未包含任何设备 / 所选证书未包含当前设备 / **证书未包含当前设备** | **不含**此设备、**不包含**当前选择的设备、**不包含**当前设备（三种写法） | zh:364 / zh:374 / zh:478 / **zh:515** |

- 第 8 行「未包含」原来漏了第四处（`next.incompatible`，白砚退回项 A），本次补上并把 **`不包含` 加入扫描正则**；现在四种说法只有一种写法。

## 3. 错误提示改写（before → after）

| 键 | 改前 | 改后 |
|---|---|---|
| `updateCenter.source.readFailed` | 源读取失败：%@ | 无法读取这个更新源：%@。请确认地址能在浏览器打开，或换一个源重试。 |
| `updateCenter.scan.failed` | 扫描失败：%@ | 扫描未完成：%@。请检查网络与源地址，再点「扫描」重试。 |
| `status.failed` | 签名进程退出码 %@。 | 签名未完成（退出码 %@）。请确认证书与描述文件匹配后重试；仍失败请查看日志。 |
| `updateCenter.download.failed`（新增） | 直接透出 `error.localizedDescription` | 下载未完成：%@。请检查网络后重试，或换一个来源。 |

代码侧（`UpdateCenter.swift`）：
- `private func friendlyReason(_ error: Error) -> String`（`:121` 起）：`UpdateError.http(code)` → `error.reason.http`；`NSURLErrorDomain` 分断网 / 超时 / 连不上 / 地址非法；`DecodingError` → `error.reason.badFormat`；其余 → `error.reason.unknown`。原因串全部走 `Localization`，代码里没有新增裸中文。
- `:160` 源读取失败、`:256` 扫描失败 → `friendlyReason(error)`。
- **`:310-313`（批量下载失败）与 `:317-319`（单条下载失败）→ `friendlyReason(error)` + `appendScanLog(... error.rawSuffix ...)`**：白砚退回项 B 的两处，属于「界面真会显示」的路径（`UpdateCenterView.swift:420` 直接渲染 `downloadError`）。
- `:257-258` 日志行同样保留原始串。

新增键（en/zh 各 9+1=10 个）：`error.reason.offline/.timeout/.unreachable/.badURL/.badFormat/.http/.unknown`、`error.rawSuffix`、`expired.on`、**`updateCenter.download.failed`**（en:248 / zh:542）。

## 4. 构建

```
xcrun swiftc -O -parse-as-library -target arm64-apple-macosx14.0 \
  -o /tmp/b42/IPADispatch-rework ipa-dispatch/Sources/*.swift
rc=0   31 s   4,366,704 B
```

仅一条改动前就存在的警告：`CertificateStore.swift:126` no calls to throwing functions。

## 5. 自检

| 检查 | 命令 | 结果 |
|---|---|---|
| 词族模型（白砚建议） | `python3 reports/ui-audit/copy/round2/scan-terms.py` | 9 族（包含/源/设备/状态/动作/签名/包/描述文件/语言）0 命中；5 个键值断言全符合；en 291 / zh 291、dup 0、两侧键集一致；`全部通过`，rc=0 |
| 反向验证 | 把 4 处值改回旧写法（含 `不包含`）后 `--src /tmp/b42/old2` | **rc=1，5 处违例**：包含族 1、源族 1、设备族 1、状态族 1、`next.incompatible` 取值不符 1 |
| 全量编译 | §4 | rc=0 |
| 回滚复原 | `python3 reports/ui-audit/copy/round2/revert-batchA.py` | 还原后两文件 sha256 = `8d0958d9b0f84e25…` / `6bca208649719523…`，**与批 A 前逐字节相同**，rc=0 |
| 未动其它文件 | 15 个 .swift sha256 前 16 位 | 与卡面基线逐个相同（§6.1） |

## 6. 边界、偏离与未做

### 6.1 只改两个文件
`Components 6b5c7a8d64fd8db2`、`ContentView 10ef16263d324aaf`、`CertificateViews 2174129b30f4919b`、`UpdateCenterView 74ab32a4df7001d4`、`Theme bbe107f4312cc097`、`IPADispatchApp 106ff4e62ad458a4` 与卡面基线完全一致。
两文件现值：`Localization.swift` 33,838 B / `3b48748cbd7eb22c…`（改前 `8d0958d9b0f84e25…`）、`UpdateCenter.swift` 22,576 B / `26ecc4c3421d4671…`（改前 `6bca208649719523…`）。

### 6.2 仍存在的 `localizedDescription` 直出（本卡写入面之外，如实登记）
| 位置 | 场景 | 界面会不会显示 |
|---|---|---|
| `UpdateCenterView.swift:906` | GitHub 搜索失败：`t("updateCenter.github.searchFailed") + error.localizedDescription` | **会显示**（视图层拼接），属 `#44` 写入面 |
| `AppModel.swift:286 / :391 / :662 / :768 / :815 / :905` | 导入、URL 下载、拉起 signer/devicectl 失败 | 前两处进 UI 字段，后四处在日志 |
| `IPAInspector.swift:53` | 解析失败写 `item.message` | 会显示（清单行） |

### 6.3 数字更正（白砚小账）
`UpdateCenter.swift` 的中文注释是 **2 行**（`:62` 既有 + `:120` 本次新增的 `friendlyReason` 说明），`AppModel.swift` 是 **1 行**（`:14`）。上一版报告写的「各剩 1 行」已纠正。

### 6.4 未做
- 3 张截图重做：本卡 qaChecklist 未要求，留给 `#44` 统一做视觉回归。
- `Components.swift` 未改：`ErrorBanner` 只渲染传入文本，自身不产生 `localizedDescription`（哈希未变即证）。

## 7. 回滚

```bash
python3 reports/ui-audit/copy/round2/revert-batchA.py              # 生成回滚件到 /tmp/batchA-revert
shasum -a 256 /tmp/batchA-revert/Localization.swift /tmp/batchA-revert/UpdateCenter.swift
# 期望 8d0958d9b0f84e25… / 6bca208649719523…（脚本自校验并给 rc）
cp /tmp/batchA-revert/Localization.swift /tmp/batchA-revert/UpdateCenter.swift ipa-dispatch/Sources/
```

## 8. 返工记录（白砚 seq=1）

| 项 | 内容 | 处理 |
|---|---|---|
| 必修 A | `next.incompatible` 仍是「证书不包含当前设备」，第四种写法漏改；扫描词表没有「不包含」 | 改「证书未包含当前设备」（zh:515）；`不包含`/`不含` 进词族；加 5 个键值整串断言 |
| 必修 B | `UpdateCenter.swift:310/:314` 仍直出 `localizedDescription`，且经 `UpdateCenterView.swift:420` 真会显示 | 两处改走 `friendlyReason` + 新键 `updateCenter.download.failed`，原串进 `appendScanLog`（`:310-313` / `:317-319`） |
| 小账 | 注释行数写成「各 1 行」，实测 UpdateCenter 2 行 | §6.3 已更正 |
| 方法建议 | 「别列违禁词，要列词族 + 每族只允许一个值」 | 扫描器重写为 9 族 + 取值断言模型，反向样张 5 处违例验证会咬 |
