# Signal Ledger 版发布报告（#51 替换旧版本并提交 git）

时间：2026-12-17 01:39–01:44（Asia/Shanghai）。前置 #50 已验收。

## 一、正式构建

命令（17 个 .swift 拷到非 iCloud 临时目录 `/Users/zuog.t./Downloads/ipa-release-build/src` 后执行，避免 FileProvider 元数据干扰）：

```
xcrun swiftc -O -parse-as-library -target arm64-apple-macosx14.0 -sdk "$(xcrun --sdk macosx --show-sdk-path)" *.swift \
  -o "$BR/app/Contents/MacOS/IPADispatch" -framework SwiftUI -framework AppKit -framework UniformTypeIdentifiers
```

- rc=0，real 23.15 s
- 编译产物（签名前）：4,544,552 B，sha256 `aadf3358ff9f1b1932a0597501cf62164b454bd75a157eea44419ad755c74f14`
- 组装 `Contents/Info.plist`、`Resources/` 后 `codesign --force --deep --sign -`（adhoc）→ 签名后 4,518,304 B，sha256 `0098f9a5d15cb7a41fe2b74336b6f894ac64cfc748cb9f19118defb6a32727c3`
- `codesign --verify --deep --strict --verbose=2`：`valid on disk` / `satisfies its Designated Requirement`；`codesign -dv`：Identifier=com.local.ipadispatch，Signature=adhoc

## 二、旧 → 新版本哈希对照（三处一致）

| 位置 | 旧版（2026-12-12） | 新版（2026-12-17） |
|---|---|---|
| /Applications/IPA Dispatch.app/Contents/MacOS/IPADispatch | 5a7f169eacd2fb51b7a6d2c35d1e645ad2b4efbf445a996823a1a354aeb60774 | **0098f9a5d15cb7a41fe2b74336b6f894ac64cfc748cb9f19118defb6a32727c3** |
| dist/IPA-Dispatch.zip 解包后 `IPA Dispatch.app/.../IPADispatch` | 5a7f169e…60774 | **0098f9a5…727c3**（4,518,304 B） |
| dist/IPA-Dispatch.dmg 挂载后 `IPA Dispatch.app/.../IPADispatch` | 5a7f169e…60774 | **0098f9a5…727c3** |

- 三处与 12-12 旧版哈希不同；三处彼此相同。
- dist：`IPA-Dispatch.zip` 1,183,146 B、`IPA-Dispatch.dmg` 1,950,146 B（旧包被覆盖，无并存旧包）。
- 新 app 启动：`open -a "/Applications/IPA Dispatch.app"` 后 `pgrep -fl` 见进程 PID 38957，窗口列表见 `1180x760 layer=0 IPA Dispatch`（窗口 frame 沿用系统保存值，默认尺寸已设 1280×820）。

## 三、回滚路径

- 旧 app 用 `mv` 备份在：`/Users/zuog.t./Downloads/IPA-Dispatch-old-5a7f169e.app`（sha256 = 5a7f169e…60774，原 12-12 版）。
- 回滚命令：`rm -rf "/Applications/IPA Dispatch.app" && mv "/Users/zuog.t./Downloads/IPA-Dispatch-old-5a7f169e.app" "/Applications/IPA Dispatch.app"`。

## 四、git 修复与提交

修复前：`git status` → `fatal: not a git repository`。原因：`.git/HEAD` 文件缺失；`.git/config`、`index`、`packed-refs`、`shallow` 及 45 个 object 为 iCloud dataless（`ls -lO` 显示 dataless）。

修复动作（未 `git init`，未重写历史）：
1. 逐个读取物化 50 个 dataless 文件（`dd if=… of=/dev/null`），`剩余 dataless: 0`；
2. 补回缺失的 `.git/HEAD`：内容 `ref: refs/heads/main`（与现有 `.git/refs/heads/main` = c217901 对应）；
3. 校验：`git log --oneline` 正常（3 条旧提交）、`git fsck --connectivity-only` rc=0、`git rev-list --count HEAD` = 3。

提交：工作区自 12-01 提交 c217901 以来的累计改动（各批 UI 修复、Signal Ledger 重构、文档）一并提交；
`dist/` 为 `.gitignore` 规则忽略项，二进制不入库；提交后 `git log -1 --stat` 与 commit hash 见交付回执（本报告随该 commit 提交，不能自含自身 hash）。

## 五、口径与未覆盖

- 构建命令与 build.sh 的差异：build.sh 用 `-Onone`/`-swift-version 5`/`-disable-sandbox`；本次按 #51 卡面命令用 `-O -parse-as-library -target arm64-apple-macosx14.0` 编译，打包步骤与 build.sh 相同（dmg-stage + hdiutil UDZO + ditto zip --keepParent）。
- 未覆盖：未跑 `run-tests.sh` 单元测试；未验证签名/安装真机链路（本次只换 app 与产物）。
