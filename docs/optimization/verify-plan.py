#!/usr/bin/env python3
"""plan.md 自检：条数/判定要素/对比度实算/回滚命令/排除项/未写 Swift 代码。
用法: python3 verify-plan.py [--src ~/Downloads/ipa-dispatch-build/src]"""
import re, sys, os, pathlib

SRC = pathlib.Path(os.path.expanduser("~/Downloads/ipa-dispatch-build/src"))
for i, a in enumerate(sys.argv):
    if a == "--src" and i + 1 < len(sys.argv):
        SRC = pathlib.Path(os.path.expanduser(sys.argv[i + 1]))

DOC = pathlib.Path(__file__).with_name("plan.md")
t = DOC.read_text(encoding="utf-8")
ok, bad = [], []

def check(name, cond, detail=""):
    (ok if cond else bad).append(f"{name}{('  [' + detail + ']') if detail else ''}")

def lin(c):
    c = c / 255
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

def L(rgb):
    r, g, b = [lin(round(x * 255)) for x in rgb]
    return 0.2126 * r + 0.7152 * g + 0.0722 * b

def cr(a, b):
    la, lb = L(a), L(b)
    hi, lo = max(la, lb), min(la, lb)
    return (hi + 0.05) / (lo + 0.05)

# 1 只覆盖 P0 三条
head = t.split("## 5 排除项")[0]
nums = sorted({int(n) for n in re.findall(r"第 (\d+) 条", head)})
check("只覆盖第 4/5/17 条", nums == [4, 5, 17], f"实得 {nums}")

# 2 第 5 条要素
s5 = t.split("## 1 第 5 条")[1].split("## 2 第 17 条")[0]
for k in ["触发路径", "改成", "通过判定", "为何不拖慢", "不得触碰"]:
    check(f"第5条含「{k}」", k in s5)
check("第5条行号改为 :875/:876", ":875` 的 `PrimaryButtonStyle" in s5 and ":876` 的 `disabled" in s5)
check("第5条不再写错的 :872/:865 口径", ":872` 按钮样式" not in s5 and ":865` 的 disabled" not in s5)
check("第5条四条通过判定", len(re.findall(r"^\d\. ", s5, re.M)) >= 4, str(len(re.findall(r"^\d\. ", s5, re.M))))
check("第5条给出组合键方案", "⌘↩" in s5)
check("第5条写明回车不再触发", "Return 不再触发安装" in s5)

# 3 第 17 条：从 Theme.swift 实算，再对文档数字
th = (SRC / "Theme.swift").read_text(encoding="utf-8")
vals = dict(re.findall(r"(paper|paperRaised|paperDeep|card)\b[^\n]*?Color\(red: ([0-9.]+), green: ([0-9.]+), blue: ([0-9.]+)\)", th))
def triple(name, dark):
    # 取文件中第 n 次出现（浅色在前、深色在后），用顺序解析
    hits = re.findall(name + r"[^\n]*?\n?\s*(?:scheme == \.dark \? )?Color\(red: ([0-9.]+), green: ([0-9.]+), blue: ([0-9.]+)\)", th)
    return tuple(float(x) for x in hits[0 if not dark else 1])
paper, card, deep, raised = triple("paper: Color", False)[0:0] or (None,), None, None, None
# 直接解析浅色块
def light(n):
    m = re.search(n + r": Color \{\s*\n\s*scheme == \.dark \? Color\(red: ([0-9.]+), green: ([0-9.]+), blue: ([0-9.]+)\)\s*\n\s*: Color\(red: ([0-9.]+), green: ([0-9.]+), blue: ([0-9.]+)\)", th)
    return tuple(float(x) for x in m.groups()[3:6])
def dark(n):
    m = re.search(n + r": Color \{\s*\n\s*scheme == \.dark \? Color\(red: ([0-9.]+), green: ([0-9.]+), blue: ([0-9.]+)\)\s*\n\s*: Color\(red: ([0-9.]+), green: ([0-9.]+), blue: ([0-9.]+)\)", th)
    return tuple(float(x) for x in m.groups()[0:3])
paper_l, card_l, deep_l, raised_l = light("paper"), light("card"), light("paperDeep"), light("paperRaised")
card_d = dark("card")
faint_l, faint_d = light("inkFaint"), dark("inkFaint")
ink_l = light("ink")
new_l = (0x6B / 255, 0x69 / 255, 0x60 / 255)
new_d = (0.560, 0.570, 0.530)
calc = {
    "旧-faint/paper": cr(faint_l, paper_l), "旧-faint/card": cr(faint_l, card_l),
    "旧-faint/paperDeep": cr(faint_l, deep_l), "旧-faint/深card": cr(faint_d, card_d),
    "新/paper": cr(new_l, paper_l), "新/card": cr(new_l, card_l),
    "新/paperRaised": cr(new_l, raised_l), "新paperDeep": cr(new_l, deep_l),
    "新深/paper": cr(new_d, dark("paper")), "新深/深card": cr(new_d, card_d),
    "ink/paperDeep": cr(ink_l, deep_l),
}
for k, v in calc.items():
    print(f"  {k:16s} {v:.2f}")
must = {
    "旧 faint/paper ≈2.8": abs(calc["旧-faint/paper"] - 2.8) < 0.1 and "≈2.8:1" in t,
    "旧 faint/card ≈3.2": abs(calc["旧-faint/card"] - 3.2) < 0.1 and "≈3.2:1" in t,
    "旧 faint/paperDeep ≈2.6": abs(calc["旧-faint/paperDeep"] - 2.6) < 0.1 and "≈2.6:1" in t,
    "旧 faint/深card ≈3.7": abs(calc["旧-faint/深card"] - 3.7) < 0.1 and "≈3.7:1" in t,
    "新/paper ≈4.7": abs(calc["新/paper"] - 4.7) < 0.1 and "≈4.7" in t,
    "新/card ≈5.3": abs(calc["新/card"] - 5.3) < 0.1 and "≈5.3" in t,
    "新/paperRaised ≈5.1": abs(calc["新/paperRaised"] - 5.1) < 0.1 and "≈5.1" in t,
    "新paperDeep ≈4.3 且写明不达标": abs(calc["新paperDeep"] - 4.26) < 0.1 and "≈4.3" in t and "不达标" in t,
    "新深/深card ≈4.9": abs(calc["新深/深card"] - 4.9) < 0.1 and "≈4.9" in t,
    "新深/paper ≈5.7": abs(calc["新深/paper"] - 5.7) < 0.1 and "≈5.7" in t,
    "ink/paperDeep ≈12.8": abs(calc["ink/paperDeep"] - 12.8) < 0.1 and "12.8" in t,
}
for k, v in must.items():
    check(k, v)
check("三要求底色均 ≥4.5", all(calc[k] >= 4.5 for k in ["新/paper", "新/card", "新深/深card"]),
      f'{calc["新/paper"]:.2f}/{calc["新/card"]:.2f}/{calc["新深/深card"]:.2f}')

# 4 第 4 条判定
s4 = t.split("## 3 第 4 条")[1].split("## 4 回滚")[0]
for k in ["通过判定", "失败判定", "单击", "双击", "文件选择框"]:
    check(f"第4条含「{k}」", k in s4)

# 5 回滚
s6 = t.split("## 4 回滚")[1].split("## 5 排除项")[0]
check("回滚含快照命令", "rsync -a --exclude .build" in s6)
check("回滚含一键恢复", "rsync -a --delete" in s6)
check("回滚含 sha256 清单", "shasum -a 256" in s6)

# 6 排除项
s7 = t.split("## 5 排除项")[1]
check("排除项点名其余 17 条", "17 条" in s7)
check("排除项含 13–16 与 20", "13–16" in s7 and "20" in s7)

check("§2 写明允许的预期变化", "允许的预期变化" in t and "不计作意外改动" in t)

# 7 不写 Swift 代码
check("无 ```swift 代码块", "```swift" not in t)
check("无 func/struct 定义", not re.search(r"^\s*(func|struct|var\s+\w+:\s*Color)\b", t, re.M))

# 8 源码未被改（按引用行核对存在性，不改文件）
srcs = {"ContentView.swift": 878, "Theme.swift": 26, "Components.swift": 455}
for f, ln in srcs.items():
    p = SRC / f
    n = len(p.read_text(encoding="utf-8").splitlines())
    check(f"{f}:{ln} 存在", n >= ln, f"{n} 行")
con = (SRC / "ContentView.swift").read_text(encoding="utf-8").splitlines()
check("ContentView:878 是 keyboardShortcut(.return)", "keyboardShortcut(.return" in con[877], con[877].strip()[:50])
comp = (SRC / "Components.swift").read_text(encoding="utf-8").splitlines()
check("Components:455 是外层 Button", "Button {" in comp[454], comp[454].strip()[:40])
check("Components:571 是 onTapGesture(chooseFiles)", "onTapGesture(perform: model.chooseFiles)" in comp[570], comp[570].strip()[:50])

print(f"\n{len(ok)}/{len(ok)+len(bad)} 条通过")
for b in bad:
    print("FAIL", b)
print("ALL CHECKS PASSED" if not bad else "FAILED")
sys.exit(0 if not bad else 1)
