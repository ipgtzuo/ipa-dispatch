#!/usr/bin/env python3
"""#35 报告 §3 的对比度实算（令牌口径，不依赖 Pillow）。

颜色取自 ipa-dispatch/Sources/Theme.swift（Signal Ledger 令牌）：
  accent 0x4262FF / accentDeep 0x2541D8 / onAccent 0xFFFFFF
  inkSecondary light 0x56637A dark 0x9BA9BF / field light 0xF4F6FB dark 0x1A2333
  ink light 0x121A2A dark 0xF0F4FB / hairlineStrong light 0xC5CEDD dark 0x34425A
  surface light 0xFFFFFF dark 0x1C2638
口径：WCAG 2.x 相对亮度；c<=0.03928 走 c/12.92，否则 ((c+0.055)/1.055)^2.4；
      L = 0.2126 R + 0.7152 G + 0.0722 B；对比度 = (L亮+0.05)/(L暗+0.05)。
运行：python3 docs/optimization/land35/contrast-calc.py
"""
from itertools import product

PAL = {
    "accent": 0x4262FF, "accentDeep": 0x2541D8, "onAccent": 0xFFFFFF,
    "inkSecondary.light": 0x56637A, "inkSecondary.dark": 0x9BA9BF,
    "field.light": 0xF4F6FB, "field.dark": 0x1A2333,
    "ink.light": 0x121A2A, "ink.dark": 0xF0F4FB,
    "hairlineStrong.light": 0xC5CEDD, "hairlineStrong.dark": 0x34425A,
    "surface.light": 0xFFFFFF, "surface.dark": 0x1C2638,
}


def lum(h):
    def lin(v):
        c = v / 255
        return c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4
    return 0.2126 * lin((h >> 16) & 255) + 0.7152 * lin((h >> 8) & 255) + 0.0722 * lin(h & 255)


def cr(a, b):
    la, lb = lum(a), lum(b)
    hi, lo = max(la, lb), min(la, lb)
    return (hi + 0.05) / (lo + 0.05)


ROWS = [
    ("启用 Primary 文字 · 渐变上端（最差档）", "onAccent", "accent", "both"),
    ("启用 Primary 文字 · 渐变下端", "onAccent", "accentDeep", "both"),
    ("禁用 Primary / Secondary 文字 · 浅", "inkSecondary.light", "field.light", "light"),
    ("禁用 Primary / Secondary 文字 · 深", "inkSecondary.dark", "field.dark", "dark"),
    ("启用 Secondary 文字 · 浅", "ink.light", "field.light", "light"),
    ("启用 Secondary 文字 · 深", "ink.dark", "field.dark", "dark"),
    ("禁用描边（非文字，不参与 4.5 判定）· 浅", "hairlineStrong.light", "field.light", "light"),
    ("禁用描边（非文字，不参与 4.5 判定）· 深", "hairlineStrong.dark", "field.dark", "dark"),
    ("禁用填充 vs 面板底（非文字）· 浅", "field.light", "surface.light", "light"),
    ("禁用填充 vs 面板底（非文字）· 深", "field.dark", "surface.dark", "dark"),
]

for name, a, b, _ in ROWS:
    print(f"{name:44s} #{PAL[a]:06X} on #{PAL[b]:06X} = {cr(PAL[a], PAL[b]):.2f}")
