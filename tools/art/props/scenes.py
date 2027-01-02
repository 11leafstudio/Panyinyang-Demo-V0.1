#!/usr/bin/env python3
"""对决场景和现场的空镜。底子都是原有的几张场景图：裁出一角放大，缺的部分补齐，再把证物摆回案发的地方。

用法和 make.py 一样：scenes.py <能 import bpy 的 python> <放大模型目录> <行书字体> <思源宋体> <临时目录> [只做这几张…]
"""
import sys

import cv2

from make import ART, BPY, HERE, TMP, ZM, Image, ImageDraw, ImageEnhance, ImageFilter, ImageOps, atlas, noise, np, subprocess, upscale

STAGES = ART / "03_Stages_and_Scenes"
MIST = np.array([112, 125, 133.])
W, H = 1600, 900


def load(name, size=None):
    im = Image.open(STAGES / f"{name}.webp").convert("RGB")
    return im if size is None or im.size == size else ImageOps.fit(im, size, Image.LANCZOS)


def sharp(im, box, size=(W, H)):
    """裁一块，放大四倍补清线条，再缩到要用的大小"""
    key = TMP / ("sc_%s_%s.png" % (getattr(im, "tag", "x"), "_".join(map(str, box))))
    if not key.exists(): upscale(im.crop(box)).save(key)
    return ImageOps.fit(Image.open(key).convert("RGB"), size, Image.LANCZOS)


def arr(im): return np.asarray(im).astype(float)
def pic(a): return Image.fromarray(a.clip(0, 255).astype(np.uint8))
def mix(a, b, k): return a * (1 - k) + b * k
def lum(a): return (a * [.3, .55, .15]).sum(-1, keepdims=True)
def step(a, b, x): return np.clip((x - a) / (b - a), 0, 1) ** 2 * (3 - 2 * np.clip((x - a) / (b - a), 0, 1))


def cloud(w, h, seed, cells=(190, 80, 34)):
    return sum(k * noise(w, h, c, seed + i) for i, (k, c) in enumerate(zip((.5, .3, .2), cells)))[..., None]


def grid(w, h):
    y, x = np.mgrid[0:h, 0:w]
    return x / w, y / h


def rain(a, n=150, seed=4, dark=1.0):
    h, w = a.shape[:2]
    q, r = np.random.default_rng(seed), Image.new("L", (w, h), 0)
    for _ in range(n):
        x, top, l = q.uniform(-60, w), q.uniform(-40, h * .92), q.uniform(26, 92) * w / 1600
        ImageDraw.Draw(r).line((x, top, x + l * .24, top + l), fill=int(q.uniform(26, 88) * dark), width=1 if q.random() < .75 else 2)
    r = arr(r.filter(ImageFilter.GaussianBlur(.6)))[..., None] / 255
    return mix(a, np.array([205, 218, 224.]), r)


def vignette(a, much=.42, at=(.5, .47), start=.47):
    x, y = grid(a.shape[1], a.shape[0])
    return a * (1 - much * np.clip((np.hypot((x - at[0]) * 1.15, (y - at[1]) * 1.1) - start) / .40, 0, 1) ** 1.4)[..., None]


def bloom(a, much=1.0):
    """朱砂色的光往外晕开"""
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    hot = (np.clip((r - np.maximum(g, b) - 70) / 90, 0, 1) * np.clip((r - 120) / 100, 0, 1))[..., None] * np.array([255, 70, 42.])
    hot = pic(hot)
    for blur, k in ((7, .30), (22, .40), (60, .45)): a = 255 - (255 - a) * (255 - much * k * arr(hot.filter(ImageFilter.GaussianBlur(blur)))) / 255
    return a


def save(name, a, size=None, quality=84):
    im = pic(a) if isinstance(a, np.ndarray) else a
    if size: im = im.resize(size, Image.LANCZOS)
    im.save(STAGES / f"{name}.webp", quality=quality, method=6)
    print(name, im.size, (STAGES / f"{name}.webp").stat().st_size // 1024, "KB")


# ---------- 对决场景 ----------

def wisp(w, h, seed, cell=260):
    """一层水墨云：横向拉长，再让它自己搅一搅"""
    a = sum(k * noise(w, h * 3, max(8, int(cell * m)), seed + i)[::3] for i, (k, m) in enumerate(((.46, 1), (.26, .5), (.16, .25), (.12, .12))))
    dx, dy = noise(w, h, cell, seed + 9) - .5, noise(w, h, cell // 2, seed + 10) - .5
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    a = cv2.remap(a.astype(np.float32), (x + dx * cell * 1.3).astype(np.float32), (y + dy * cell * .5).astype(np.float32), cv2.INTER_CUBIC, borderMode=cv2.BORDER_REFLECT)
    return ((a - a.min()) / (a.max() - a.min()))[..., None]


def dry(a, n=9):
    """抹掉画里原有的雨丝：细而亮、又接近竖直的线"""
    a = a.clip(0, 255).astype(np.uint8)
    low = cv2.morphologyEx(a, cv2.MORPH_OPEN, np.ones((1, n), np.uint8))
    return np.where((a.astype(int) - low).max(-1, keepdims=True) > 7, cv2.GaussianBlur(low, (0, 0), 1.2), a).astype(float)


def floor():
    """桥面：去掉发光的阵纹，只留石板和水光"""
    key = TMP / "floor.png"
    if not key.exists():
        a = np.asarray(load("stage_bridge"))[556:756]
        o = cv2.morphologyEx(a, cv2.MORPH_OPEN, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (9, 9))).astype(float)
        g = lum(o)
        near = cv2.GaussianBlur(g[..., 0], (0, 0), 34)[..., None]
        row = g.mean(1, keepdims=True)
        g = g / (near + 6) * (row * .55 + near * .45)
        upscale(pic(g * np.array([.93, 1.0, 1.04]))).save(key)
    return arr(ImageOps.fit(Image.open(key), (W, 238), Image.LANCZOS))


def plain(name, box):
    """场景图版里的一格，放大到整屏"""
    im = load("locations")
    im.tag = "loc"
    save(name, sharp(im, box))


def grove(seed=7):
    """竹林夹着的一片天：取听雨亭左边的竹子和山，翻一份到右边，月亮只留一个"""
    a = dry(arr(load("stage_pavilion", (W, H)))[:640])
    left = a[:, :600]
    flip = left[:, ::-1].copy()
    x, y = np.meshgrid(np.arange(600), np.arange(640))
    d = np.hypot(x - 125, y - 170)
    flip = cv2.inpaint(flip.astype(np.uint8), (d < 84).astype(np.uint8), 9, cv2.INPAINT_TELEA).astype(float)
    flip = flip * (1 - .22 * np.exp(-(d / 110) ** 2) * (.5 + wisp(600, 640, 4, 120)[..., 0]))[..., None]
    row = cv2.GaussianBlur(a[:, 560:620].mean(1), (1, 0), sigmaX=.1, sigmaY=40)[:, None]
    gx, gy = grid(W, 640)
    sky = np.repeat(row, W, 1) * (.66 + .62 * wisp(W, 640, seed) * (1 - gy[..., None] * .35))
    full = np.zeros_like(sky)
    full[:, :600], full[:, 1000:] = left, flip
    n = (wisp(W, 640, 31, 120)[..., 0] - .5) * .10
    k = (1 - step(.300, .372, gx + n)) * (1 - step(.33, .374, gx)) + step(.628, .700, gx + n) * step(.626, .67, gx)
    return mix(sky, full, k.clip(0, 1)[..., None])


def bamboo():
    """竹桥：竹林、山影、石栏和一片湿石板，当中的路通进雾里"""
    br = load("stage_bridge"); br.tag = "bridge"
    out = np.zeros((H, W, 3))
    sky = grove()
    out[:662] = np.concatenate([sky, np.repeat(sky[-1:], 22, 0)])
    out[662:] = floor()
    rail = arr(sharp(br, (0, 500, 1344, 590), (W, 107)))
    red = np.clip((rail[..., 0] - np.maximum(rail[..., 1], rail[..., 2]) - 12) / 40, 0, 1)[..., None]
    x, y = grid(W, 107)
    rail = np.where(y[..., None] > .74, mix(rail, lum(rail) * .9, np.maximum(red, step(60, 110, lum(rail)))), rail)
    k = step(.0, .16, y) * (1 - step(.72, .95, y))
    k *= 1 - (step(.390, .396, x) * (1 - step(.604, .610, x))) * (1 - step(.60, .74, y))      # 石栏当中的豁口后面只有雾
    out[585:692] = mix(out[585:692], rail * np.array([.96, 1.0, 1.02]), k[..., None])
    gx, gy = grid(W, H)
    gate = np.exp(-((gx - .5) / .10) ** 2)[..., None]                   # 当中那条路起雾
    band = (.86 * np.exp(-((gy - .655) / .050) ** 2))[..., None] * np.clip((wisp(W, H, 11, 200) - .30) * 2.4, 0, 1)
    hold = np.ones((H, W, 1)); hold[600:692] = .18 + .82 * gate[600:692]
    out = mix(out, MIST * 1.10, band * hold)
    out = vignette(bloom(out, .6), .5)
    save("stage_bamboo", out)


JOBS = {"alley": lambda: plain("stage_alley", (27, 388, 660, 731)), "vault": lambda: plain("stage_vault", (684, 388, 1317, 731)), "bamboo": bamboo}

if __name__ == "__main__":
    TMP.mkdir(parents=True, exist_ok=True)
    for job in JOBS:
        if len(sys.argv) < 7 or job in sys.argv[6:]: JOBS[job]()
