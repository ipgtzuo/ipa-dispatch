#!/usr/bin/env python3
"""#35 对照渲染读色脚本：读取 land35/render/*.png 的原始像素，输出填充色、字形色与对比度。

复现：
    <python 带 Pillow> docs/optimization/land35/read-render.py docs/optimization/land35/render
判据：WCAG 2.x 相对亮度（sRGB；c<=0.03928 走 c/12.92，否则 ((c+0.055)/1.055)^2.4），
      比值 = (L亮+0.05)/(L暗+0.05)。字形色取「按钮区域内出现次数 >= 300 且不是底色/填充色、
      与填充色亮度差最大」的那个实色色块（避开抗锯齿边缘）。
"""
import glob
import os
import sys
from collections import Counter

from PIL import Image


def lin(v: int) -> float:
    c = v / 255
    return c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4


def lum(rgb):
    return 0.2126 * lin(rgb[0]) + 0.7152 * lin(rgb[1]) + 0.0722 * lin(rgb[2])


def cr(a, b) -> float:
    la, lb = lum(a), lum(b)
    hi, lo = max(la, lb), min(la, lb)
    return (hi + 0.05) / (lo + 0.05)


def hx(c) -> str:
    return "#%02X%02X%02X" % tuple(c)


def main() -> int:
    root = sys.argv[1] if len(sys.argv) > 1 else "docs/optimization/land35/render"
    for f in sorted(glob.glob(os.path.join(root, "*.png"))):
        im = Image.open(f).convert("RGB")
        w, h = im.size
        bg = im.getpixel((2, h // 2))
        cnt = Counter(im.getpixel((x, y)) for y in range(26, 95) for x in range(134, 266))
        name = os.path.basename(f)
        if "primary-enabled" in name:
            # 渐变填充：取中心列按钮内最靠上/最靠下的实色（跳过圆角与抗锯齿边缘）
            col = [im.getpixel((150, y)) for y in range(28, 92)]
            top, bottom = col[0], col[-1]
            label = (255, 255, 255) if cnt.get((255, 255, 255), 0) > 300 else None
            print(f"{name:34s} 渐变上端 {hx(top)} 白字对比度 {cr(label, top):.2f} | 渐变下端 {hx(bottom)} 对比度 {cr(label, bottom):.2f} | 白字像素 {cnt.get(label, 0)}")
            continue
        fill, n = cnt.most_common(1)[0]
        cand = [(c, k) for c, k in cnt.items() if k >= 300 and c != fill and c != bg and max(abs(c[i] - fill[i]) for i in range(3)) > 20]
        label = max(cand, key=lambda t: abs(lum(t[0]) - lum(fill)))[0]
        print(f"{name:34s} 底 {hx(bg)} 填充 {hx(fill)}({n}px) 字形 {hx(label)}({cnt[label]}px) 对比度 {cr(label, fill):.2f}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
