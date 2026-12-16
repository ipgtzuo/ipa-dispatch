# 第三批（#33）无头 A/B 渲染与差异归因

> 用途：给 `batch3-report.md` §8（视觉回归）提供可复跑的像素证据。
> 生成人：玄策（mem_coder）· 2026-12-07 07:05 · 卡号 #33

## 1. 为什么不是 uicap，也不是 ImageRenderer

- **uicap**：需要 GUI，本机 `CGSSessionScreenIsLocked = true`，拍不了。
- **ImageRenderer**（`headless-ab/render-harness.swift` 用的那套）：**渲不出 `Menu`**。受控实验（120×60、`Menu { Button("A") } label: { Text("中") }`）用 ImageRenderer 得到黄底红斜杠占位块，同样的视图用 `NSHostingView` 得到正常「中 ˅」。本批第 2、12 条都引入 `Menu`，用 ImageRenderer 会把「控件渲不出」误读成「界面塌了」。
- 所以本目录一律用 **`NSHostingView` + `bitmapImageRepForCachingDisplay`**（`render-harness-batch3.swift`，borderless NSWindow、`colorScheme = .dark`、`pixelsWide/High = 2×`）。

## 2. 三组基线的定义

| 组 | 构成 | 用途 |
|---|---|---|
| `before-*` | `snapshot-before-batch3/` 的 4 文件 + 其余现仓文件（dataless 用镜像） | 含 #35 与 #33 之前的原始态 |
| `mid-*` | 同 `before`，但 `Theme.swift` 换成「现仓 Theme 去掉两处 `.frame(height: 38)`」 | 含 #35、不含 #33-第19条 → `before→mid` = #35 的贡献 |
| `after-*` | 现仓 17 文件（dataless 用 `~/Downloads/ipa-dispatch-build/src` 镜像） | 落盘终态 |
| `ctrl-no19-*` | **与 `after` 同源**：现仓 17 文件去掉两处 `.frame(height: 38)` 后重编重渲（2026-12-07 07:10 重做） | 隔离第 19 条 |
| `ctrl-no8-*` | `after` 把 `padding(.horizontal, 20)` 退回 28 | 隔离第 8 条 |
| `comp-*` | 单独渲 `AppTile` / `StatusStamp(done)` / `ErrorBanner(text)` | 覆盖整窗里看不到的状态（第 7、9、18 条） |

## 3. 复跑命令

```bash
# 渲染（每组各编一次；必须排除 IPADispatchApp.swift，否则 ld duplicate symbols）
xcrun swiftc -O -target arm64-apple-macosx14.0 \
  -o /tmp/ab-bin <组目录>/*.swift render-harness-batch3.swift
/tmp/ab-bin <输出目录>

# 差异（纯 Python 解 PNG，不依赖 PIL/numpy）
python3 diff.py mid-01-content.png after-01-content.png
```

## 4. 结果（2x 像素；总像素 01=3,587,200 / 02=1,531,200 / import=873,600）

| 对比 | 01-content | 02-cert-manager | import-sheet |
|---|---|---|---|
| `before→mid`（#35，不属本卡） | 0.1709%（6,132 px） | 0.0000% | 0.0000% |
| `mid→after`（纯 #33） | **1.5347%**（55,052 px） | **0.1211%**（1,855 px） | **12.7431%**（111,324 px） |
| `ctrl-no19→after`（仅第 19 条） | 0.1047%（3,756 px） | 0.1211%（1,855 px） | 12.7431%（111,324 px） |
| `ctrl-no8→after`（仅第 8 条） | 1.4209%（50,972 px，全在主区） | — | — |

### 4.1 分区归因（`mid→after`，01-content 2360×1520）

| 区域 | 变化 | 占比 | 归因 |
|---|---|---|---|
| 顶栏（y 0-111） | 181 px | 0.068% | 第 2 条：语言按钮加回 28×28 外框后与兄弟按钮对齐，只剩字形差异 |
| 侧栏（x 0-447） | 143 px | 0.023% | 第 3 条：删掉重复刷新按钮空出的位置 |
| 主区（x 448-1735） | 51,269 px | 2.827% | 第 8 条：水平内边距 28→20，内容整体右移 8pt（隔离实验 100% 归此条） |
| 右栏（x 1736-2359） | 3,459 px | 0.394% | 第 19 条：按钮外框统一 38pt |

### 4.2 组件级

| 图 | 变化 | 归因 |
|---|---|---|
| `03-apptile` | 0.0000% | 第 7 条的 hover / 勾选是交互态，静态渲染不变 → **本项覆盖不到，如实标注** |
| `04-stamp` | 7.7583% | 第 9 条：印章 8.5pt→10pt、去掉 -2° 旋转（目视：字更大且正立） |
| `05-error` | 38.2875% | 第 18 条：错误横幅由「橙色底 + 深字（几乎不可见）」改为「危险红字 + 红描边」（目视确认，本批最明显改善） |

## 4.3 两处必须写明的方法约束（都是踩过的）

1. **控制组图必须与 `after` 同源**。第一版 `ctrl-no19-*.png` 是在第 2、12 条重写**之前**渲的，对 `after` 求差得到 11,259 px（0.3139%），其中顶栏 7,503 px 其实是第 2 条的改动混进来的，被误算成「第 19 条的影响」。2026-12-07 07:10 用现仓代码重渲后：**3,756 px / 0.1047%**，顶栏 0 px、侧栏 0 px、主区 297 px、右栏 3,459 px。凡拿两张图对比，先确认它们来自同一版源码。
2. **阈值统一为「任一 RGB 通道差 > 0」**。本目录所有差异率（主表与分区表）都是一个口径。换阈值会得另一组数：`mid→after` 01-content 在 >0 / >3 / >8 / >16 下分别是 55,052(1.5347%) / 54,124(1.5088%) / 21,632(0.6030%) / 16,329(0.4552%)。第三方复算时按 >0 才与本文一致。

## 5. 覆盖不到的与不能声称的

- **交互态**（第 7 条的整行点选、第 12 条的点击展开菜单、第 6 条的 hover 提亮）静态渲染无法体现 —— 本目录只证明「静态视觉没有意外位移」，不证明「点下去的行为对」。
- **整窗 03/04/05 与真实显示器上的观感**仍待解锁后补（`CGSSessionScreenIsLocked`）。
- import-sheet 的 12.7% 全部来自第 19 条引起的**纵向重排**（左侧标签基线移动 1–6px），目视两图内容一致、无丢失；不把它算作「意外位移」，但也不声称「零像素变化」。
