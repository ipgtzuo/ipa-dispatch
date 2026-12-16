#!/usr/bin/env python3
"""校验 #16 P0 三条修复（改后源码 = ipa-dispatch/Sources/）。

用法（仓库根执行）：
    python3 ipa-dispatch/docs/optimization/verify-fixes.py

退出码 0 = 全部通过；1 = 有断言失败（逐条打印）。
说明：Theme.swift 里每个色值是 `scheme == .dark ? <深色> : <浅色>`，
所以正则第 1 个命中是深色、第 2 个是浅色。
"""
from pathlib import Path
import hashlib
import re
import sys

ROOT = Path(__file__).resolve().parents[3]
PKG = ROOT / "ipa-dispatch"
SRC = PKG / "Sources"
SNAP = PKG / "docs/optimization/snapshot-before"
BUILD = Path("/tmp/p0/build")          # 17 个源文件（含补丁）的副本，用于全仓静态扫描

FAILS = []
CHECKS = [0]


def check(cond, label, detail=""):
    CHECKS[0] += 1
    if cond:
        print(f"  ok   {label}")
    else:
        FAILS.append(label)
        print(f"  FAIL {label}" + (f" | {detail}" if detail else ""))


PAIRS = {"paper": 6, "paperRaised": 10, "paperDeep": 14, "ink": 18,
         "inkSoft": 22, "inkFaint": 26, "card": 35, "verified": 44}
NUM = re.compile(r"Color\(red:\s*([0-9.]+),\s*green:\s*([0-9.]+),\s*blue:\s*([0-9.]+)\)")


def read_palette(path):
    lines = path.read_text(encoding="utf-8").split("\n")
    out = {}
    for name, lineno in PAIRS.items():
        hits = NUM.findall("\n".join(lines[lineno - 1:lineno + 3]))
        if len(hits) < 2:
            raise SystemExit(f"解析 {name} 失败：{path}:{lineno}")
        dark = tuple(float(v) for v in hits[0])
        light = tuple(float(v) for v in hits[1])
        out[name] = {"light": light, "dark": dark}
    return out


def rel_lum(rgb):
    def ch(c):
        return c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4
    r, g, b = (ch(c) for c in rgb)
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def contrast(fg, bg):
    a, b = rel_lum(fg), rel_lum(bg)
    return (max(a, b) + 0.05) / (min(a, b) + 0.05)


def hexof(rgb):
    return "#%02X%02X%02X" % tuple(round(c * 255) for c in rgb)


now = read_palette(SRC / "Theme.swift")
old = read_palette(SNAP / "Theme.swift")

print("== 1. inkFaint 色值：改前 → 改后 ==")
for k in ("light", "dark"):
    print(f"  {k:5s} 旧 {old['inkFaint'][k]} {hexof(old['inkFaint'][k])} → "
          f"新 {now['inkFaint'][k]} {hexof(now['inkFaint'][k])}")
check(hexof(now["inkFaint"]["light"]) == "#6B6960",
      "#17 浅色 inkFaint = #6B6960（plan.md §2 指定值）", hexof(now["inkFaint"]["light"]))
check(now["inkFaint"]["dark"] == (0.560, 0.570, 0.530),
      "#17 深色 inkFaint = (0.560,0.570,0.530)（plan.md §2 指定值）", str(now["inkFaint"]["dark"]))
check(now["inkFaint"] != old["inkFaint"], "#17 inkFaint 确实变了（不是原样）")

print("\n== 2. 改后对比度实算（WCAG：(L亮+0.05)/(L暗+0.05)）==")
rows = [
    ("浅色 inkFaint / paper", "inkFaint", "light", "paper", "light", True),
    ("浅色 inkFaint / card", "inkFaint", "light", "card", "light", True),
    ("深色 inkFaint / 深色 card", "inkFaint", "dark", "card", "dark", True),
    ("浅色 inkFaint / paperRaised", "inkFaint", "light", "paperRaised", "light", False),
    ("浅色 inkFaint / paperDeep（不达标 → 侧栏改 ink）", "inkFaint", "light", "paperDeep", "light", False),
    ("深色 inkFaint / 深色 paper", "inkFaint", "dark", "paper", "dark", False),
    ("浅色 ink / paperDeep（侧栏 6 处 + chip）", "ink", "light", "paperDeep", "light", True),
    ("深色 ink / 深色 paperDeep", "ink", "dark", "paperDeep", "dark", True),
]
must = []
for label, fg, fgk, bg, bgk, required in rows:
    o = contrast(old[fg][fgk], old[bg][bgk])
    n = contrast(now[fg][fgk], now[bg][bgk])
    print(f"  {label}: 旧 {o:.2f}:1 → 新 {n:.2f}:1")
    if required:
        must.append((label, n))
for label, val in must:
    check(val >= 4.5, f"#17 {label} = {val:.2f}:1 ≥ 4.5", f"{val:.2f}")

print("\n== 3. 第 5 条：回车不再写机 ==")
cv = (SRC / "ContentView.swift").read_text(encoding="utf-8")
app = (SRC / "IPADispatchApp.swift").read_text(encoding="utf-8")
check(cv.count(".keyboardShortcut(.return, modifiers: .command)") == 1,
      "#5 安装按钮（ContentView.swift:878）改为 ⌘↩")
check(app.count(".keyboardShortcut(.return, modifiers: .command)") == 1,
      "#5 Install 菜单项（IPADispatchApp.swift:29，plan 未列但同属回车写机路径）改为 ⌘↩")
allleft = []
for f in sorted(BUILD.glob("*.swift")):
    if ".keyboardShortcut(.return, modifiers: [])" in f.read_text(encoding="utf-8", errors="replace"):
        allleft.append(f.name)
check(not allleft, "#5 17 个源文件里已无「回车 + 空修饰键」的写机入口", f"命中 {allleft}")
modal = "UpdateCenterView.swift"
if (BUILD / modal).exists():
    txt = (BUILD / modal).read_text(encoding="utf-8", errors="replace")
    check(".keyboardShortcut(.defaultAction)" in txt,
          "#5 复核：UpdateCenterView 的 .defaultAction 是对话框按钮（非安装写机路径），保留")

print("\n== 4. 第 4 条：AddRow 不再 Button 套 Button ==")
co = (SRC / "Components.swift").read_text(encoding="utf-8")
add = co[co.index("struct AddRow: View {"): co.index("private struct DropActionButtonStyle")]
check(add.count("Button {") == 2, "#4 AddRow 内只有两个平级 Button", f"实得 {add.count('Button {')}")
check("let p = Palette(scheme: scheme)\n        HStack(spacing: 8) {" in add,
      "#4 AddRow 主体是 HStack（不是 Button）")
check(".background(\n            Rectangle()" in add,
      "#4 整行点击区位于 background 的透明 Rectangle（在按钮下层）")
check(add.count(".onTapGesture") == 1, "#4 AddRow 只有一个 onTapGesture")
check("guard !model.isInstalling else { return }" in add, "#4 整行手势保留 isInstalling 守卫")
check(add.count(".buttonStyle(.plain)") == 2, "#4 两个按钮各自 .buttonStyle(.plain)")
check("Text(model.t(\"dropHint\"))" in add and "p.inkFaint" in add,
      "#4 dropHint 文案与配色保留（p.inkFaint / body(10.5)）")

print("\n== 5. 改动范围与快照 ==")
for name in ["Theme.swift", "ContentView.swift", "Components.swift",
             "IPADispatchApp.swift", "CertificateViews.swift"]:
    nb, ob = (SRC / name).read_bytes(), (SNAP / name).read_bytes()
    print(f"  {name}: {len(ob)} B → {len(nb)} B | 新 sha256 {hashlib.sha256(nb).hexdigest()[:16]}…")
    check(nb != ob, f"{name} 确有改动")
check((SNAP / "sha256.txt").exists() and len((SNAP / "sha256.txt").read_text().split()) >= 12,
      "改前快照 sha256.txt 完整（6 文件 × 2 项）")

print("\n== 6. 第 17 条硬规则：paperDeep 底色上的文字 ==")
import os
cert = (SRC / "CertificateViews.swift").read_text(encoding="utf-8")
chip = cert[cert.index("ForEach(cert.provisionedDevices.prefix(3)"):]
chip = chip[:chip.index("}")+1]
check(".font(.data(8))" in chip and "fill(p.paperDeep)" in chip,
      "#17 chip 仍是最小字 8 + paperDeep 底（改动只碰前景色）")
check(".foregroundStyle(p.ink)" in chip and "inkSoft" not in chip and "inkFaint" not in chip,
      "#17 chip 前景改为 ink（inkSoft 4.27 / inkFaint 4.26 在 paperDeep 上都不足 4.5）")

DATALESS = 0x40000000
census = []
for f in sorted(SRC.glob("*.swift")):
    flags = os.stat(f).st_flags
    census.append((f.name, f.stat().st_size, bool(flags & DATALESS)))
dataless = [c[0] for c in census if c[2]]
material = [c[0] for c in census if not c[2]]
print(f"  已物化 {len(material)} 个：{', '.join(material)}")
print(f"  仍 dataless {len(dataless)} 个（未触碰，mtime 仍是 11 月）")
check(len(census) == 17, "#16 Sources 下仍是 17 个 .swift")
check(len(material) == 6 and len(dataless) == 11,
      "#16 只物化 6 个（5 个改动 + DeviceState 副作用），其余 11 个原封未动",
      f"物化 {len(material)} / dataless {len(dataless)}")

print(f"\n合计 {CHECKS[0]} 项断言，失败 {len(FAILS)} 项")
if FAILS:
    print("FAILED:", ", ".join(FAILS))
    sys.exit(1)
print("ALL CHECKS PASSED")
