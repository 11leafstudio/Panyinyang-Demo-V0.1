#!/usr/bin/env python3
"""主标题字形：宋体骨架，折角 45° 机械斜切，笔画留电路断口；全字霜白，只有「判」的立刀点朱砂、拉飞白。"""
import sys
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as nd

ROOT = Path(__file__).resolve().parents[2]
F = sys.argv[1]                         # 思源宋体 Heavy，用 fonts.py 裁 900 字重得到
S = 2
rng = np.random.default_rng(7)


def glyph(ch, px):
    f = ImageFont.truetype(F, px)
    b = f.getbbox(ch)
    im = Image.new("L", (b[2] - b[0] + 160, b[3] - b[1] + 160))
    ImageDraw.Draw(im).text((80 - b[0], 80 - b[1]), ch, font=f, fill=255)
    return np.array(im) > 128


def diamond(r):
    y, x = np.mgrid[-r:r + 1, -r:r + 1]
    return (abs(x) + abs(y) <= r).astype(np.uint8)


def chamfer(m, px):
    """开运算用菱形：凸角被切成 45°。细横画会被吃掉，再补回来。"""
    r = max(px // 26, 3)
    o = cv2.morphologyEx(m.astype(np.uint8), cv2.MORPH_OPEN, diamond(r)) > 0
    thin = cv2.morphologyEx(m.astype(np.uint8), cv2.MORPH_OPEN, diamond(max(r // 3, 2))) > 0
    rest = thin & ~nd.binary_dilation(o, iterations=2)
    return o | nd.binary_dilation(rest, iterations=3) & thin | o


def slit(m, x, y, n, w):
    """一道 45° 的细断口。"""
    yy, xx = np.mgrid[:m.shape[0], :m.shape[1]]
    band = (abs((xx - x) + (yy - y)) < w) & (abs((xx - x) - (yy - y)) < n)
    m[band] = False


W, H = 680 * S, 700 * S
white = np.zeros((H, W), bool)
red = np.zeros((H, W), np.float32)


def put(dst, m, x, y):
    h, w = m.shape
    dst[y:y + h, x:x + w] |= m


pan = glyph("判", 330 * S)
lab, n = nd.label(pan)
# 立刀旁：最右侧的长竖钩单独成一块
info = [(i + 1, s[1].start, s[0].stop - s[0].start) for i, s in enumerate(nd.find_objects(lab))]
hook = max((i for i in info if i[2] > pan.shape[0] * 0.5), key=lambda t: t[1])[0]
blade = lab == hook
body = chamfer(pan & ~blade, 330 * S)
slit(body, 175 * S, 250 * S, 60 * S, 5 * S)
ox, oy = 0, 30 * S
put(white, body, ox, oy)

ys, xs = np.where(blade)
b = chamfer(blade, 330 * S).astype(np.float32)
h, w = b.shape
yy, xx = np.mgrid[:h, :w]
# 飞白：顺着笔势的长条枯丝，越往下越碎
streak = nd.gaussian_filter1d(rng.random((h, w)), 60 * S, axis=0)
streak = (streak - streak.mean(1, keepdims=True)) / streak.std(1, keepdims=True)
t = ((yy - ys.min()) / (ys.max() - ys.min())).clip(0, 1)
b *= (streak > (2.6 - 3.0 * t ** 1.4) * -1 * 0 + (-3.2 + 3.1 * t ** 1.6)).astype(np.float32)
red[oy:oy + h, ox:ox + w] = b
# 往下甩出的枯笔
x0 = int(np.median(xs)); y0 = ys.max() + oy
for k in range(26):
    dx = int(rng.normal(0, 10 * S)); ln = int(rng.uniform(30, 120) * S)
    cv2.line(red, (x0 + dx, y0 - 30 * S), (x0 + dx - ln // 7, y0 - 30 * S + ln), float(rng.uniform(.5, 1)), int(rng.integers(1, 3)) * S)

x = 360 * S
for ch, y in (("阴", 20 * S), ("阳", 205 * S)):
    g = chamfer(glyph(ch, 180 * S), 180 * S)
    slit(g, g.shape[1] // 2 - 20 * S, int(g.shape[0] * .55), 46 * S, 3 * S)
    put(white, g, x, y)

a = cv2.GaussianBlur(white.astype(np.float32), (0, 0), 1.0)
red = cv2.GaussianBlur(red, (0, 0), 1.0).clip(0, 1)
al = np.maximum(a, red)
rgb = np.zeros((H, W, 3), np.float32)
rgb[:] = (0xEF, 0xEC, 0xE8)
rgb = rgb * (1 - red[..., None]) + np.array([0x2A, 0x1E, 0xE6]) * red[..., None]
out = cv2.resize(np.dstack([rgb, al * 255]), None, fx=.75, fy=.75, interpolation=cv2.INTER_AREA)
ys, xs = np.where(out[..., 3] > 10)
out = out[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
cv2.imwrite(str(ROOT / "assets/00_Logo/logo.webp"), out.astype(np.uint8), [cv2.IMWRITE_WEBP_QUALITY, 95])
t = cv2.imread(str(ROOT / "assets/01_KeyArt_and_Mockups/title.webp"))
print(out.shape)
