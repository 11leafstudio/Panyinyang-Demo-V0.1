#!/usr/bin/env python3
"""水墨界面件：笔触、圆相、墨点、方印、宣纸。全部由程序画出，不取自任何图片。

用法：ink.py 思源宋体Heavy.ttf [只画这几样…]
笔触是一根根笔毛的干湿模拟；收笔处的飞白接出电路走线和碎像素，这是《判阴阳》界面的笔迹。
除了宣纸，输出都是白色加透明度，颜色在 Godot 里用 modulate 染。
"""
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as nd
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import dijkstra

HEAVY = sys.argv[1]
OUT = Path(__file__).resolve().parents[2] / "assets/07_Ink_Kit"
S = 2                                   # 先画两倍大再缩，边缘才细


def norm(a):
    lo, hi = np.percentile(a, 1), np.percentile(a, 99)
    return ((a - lo) / (hi - lo)).clip(0, 1)


def step(x, a, b):
    t = ((x - a) / (b - a)).clip(0, 1)
    return t * t * (3 - 2 * t)


def hair(rng, h, w, sx, sy):
    """横向拉长的噪声，就是一根根笔毛。"""
    return norm(nd.gaussian_filter(rng.standard_normal((h, w)), (sy, sx), mode="wrap"))


def stroke(w, h, seed, half=0.36, head=0.05, dry_from=0.45, tail=0.9, wob=0.05, arc=0.0, dry=0.9, thin=0.10, hairs=1.1, s=S):
    """一笔。half 半高占比，head 起笔留白，dry_from 开始飞白，tail 收笔，arc 弧度，thin 笔身有多干，hairs 笔毛粗细。"""
    rng = np.random.default_rng(seed)
    w, h = w * s, h * s
    x = np.linspace(0, 1, w)[None, :]
    y = np.linspace(-0.5, 0.5, h)[:, None] - arc * np.sin(x * np.pi) - 0.012 * np.sin(x * 9 + seed)
    top, bottom = [half * (1 + wob * nd.gaussian_filter1d(rng.standard_normal(w), 0.05 * w)[None, :] * 9) for _ in range(2)]
    fine = hair(rng, h, w, 0.10 * w, hairs * s)
    load = 0.6 * fine + 0.4 * hair(rng, h, w, 0.16 * w, 4.0 * hairs * s)
    edge = step(np.where(y < 0, top, bottom) - np.abs(y) + (fine - 0.5) * 0.10, 0.0, 0.018)
    row = norm(nd.gaussian_filter1d(rng.standard_normal(h), 2.0 * hairs * s))[:, None]
    row2 = norm(nd.gaussian_filter1d(rng.standard_normal(h), 9 * hairs * s))[:, None]
    begin = head + 0.010 * (np.abs(y) / half) ** 2 + 0.040 * row2 + 0.022 * row
    end = tail - 0.34 * (0.55 * row + 0.45 * row2)
    body = step(x, begin, begin + 0.006) * (1 - step(x, end, end + 0.05))
    need = dry * step(x, dry_from, tail) + thin
    return edge * body * step(load, need - 0.16, need + 0.06) * (0.965 + 0.035 * hair(rng, h, w, 1.2 * s, 1.2 * s))


def circuit(a, seed, x0, x1, n, px=1.5):
    """笔锋末端接出走线：平走，折 45 度，再平走，末端一个小环。"""
    rng = np.random.default_rng(seed + 99)
    h, w = a.shape
    im = Image.new("L", (w, h))
    d = ImageDraw.Draw(im)
    lw = max(1, round(px * S))
    for y in np.linspace(0.24, 0.76, n) + rng.uniform(-0.03, 0.03, n):
        xa = (x0 + rng.uniform(-0.06, 0.04)) * w
        ya = y * h
        up = rng.choice([-1, 1]) * rng.uniform(0.05, 0.16) * h
        if y < .36: up = -abs(up) * .7
        if y > .64: up = abs(up) * .7
        xb = xa + rng.uniform(0.02, 0.09) * w
        xc = xb + abs(up)
        xe = max(min((x1 + rng.uniform(-0.1, 0.0)) * w, w - 8 * S), xc + 6 * S)
        g = int(rng.uniform(150, 235))
        d.line([(xa, ya), (xb, ya), (xc, ya + up), (xe, ya + up)], fill=g, width=lw)
        r = rng.uniform(1.8, 3.0) * S
        if rng.random() < .75: d.ellipse([xe - r, ya + up - r, xe + r, ya + up + r], outline=g, width=lw)
        else: d.rectangle([xe, ya + up - r * .7, xe + r * 1.4, ya + up + r * .7], fill=g)
    return np.maximum(a, np.asarray(im, np.float64) / 255)


def pixels(a, seed, x0, x1, n, hi=6):
    """飞白里夹的碎像素。"""
    rng = np.random.default_rng(seed + 7)
    h, w = a.shape
    for _ in range(n):
        q = int(rng.integers(2, hi + 1)) * S
        cx = int((x0 + (x1 - x0) * rng.beta(1.3, 2.4)) * w)
        cy = int((0.5 + rng.normal(0, 0.17)) * h)
        if 0 <= cy < h - q and 0 <= cx < w - q: a[cy:cy + q, cx:cx + q * rng.integers(1, 4)] = rng.uniform(0.35, 1.0)
    return a


def drops(a, seed, n, rad=(1, 7), x=(0.02, 0.98), y=(0.04, 0.96)):
    """甩出去的墨点。"""
    rng = np.random.default_rng(seed + 31)
    h, w = a.shape
    im = Image.new("L", (w, h))
    d = ImageDraw.Draw(im)
    for _ in range(n):
        r = (rad[0] + (rad[1] - rad[0]) * rng.beta(1.0, 5.0)) * S
        cx, cy, k = rng.uniform(*x) * w, rng.uniform(*y) * h, rng.uniform(0.7, 1.5)
        d.ellipse([cx - r * k, cy - r / k, cx + r * k, cy + r / k], fill=int(rng.uniform(140, 255)))
    return np.maximum(a, np.asarray(im, np.float64) / 255)


def wrap_noise(rng, n, sigma):
    return norm(nd.gaussian_filter(rng.standard_normal((n, n)), sigma, mode="wrap"))


def flat(a):
    """拉平：每个亮度占的面积一样大，拿它当门槛时，开到几成就盖住几成。"""
    return (np.argsort(np.argsort(a, axis=None)).reshape(a.shape) + 0.5) / a.size


def creep(rng, n, drops_, gap=5.0):
    """水在宣纸里走：从几滴墨出发，顺着纸筋往外渗，记下每一处是什么时候湿的。四边接得上。"""
    fine = 0.55 * wrap_noise(rng, n, 1.2) + 0.45 * wrap_noise(rng, n, 5)
    slow = np.exp(gap * (0.5 * fine + 0.5 * wrap_noise(rng, n, 16)))
    idx = np.arange(n * n).reshape(n, n)
    a, b, w = [], [], []
    for dy, dx in [(0, 1), (1, 0), (1, 1), (1, -1)]:
        to = (-dy, -dx)
        a.append(idx.ravel())
        b.append(np.roll(idx, to, (0, 1)).ravel())
        w.append(((slow + np.roll(slow, to, (0, 1))) / 2 * np.hypot(dy, dx)).ravel())
    web = coo_matrix((np.concatenate(w), (np.concatenate(a), np.concatenate(b))), shape=(n * n, n * n)).tocsr()
    return dijkstra(web, directed=False, indices=rng.integers(0, n * n, drops_), min_only=True).reshape(n, n)


def bleed():
    """洇：所有晕染共用的一张图，可平铺。红是墨几时渗到，绿是哪里湿哪里干，蓝是纸筋。"""
    n = 512
    rng = np.random.default_rng(41)
    when = flat(nd.gaussian_filter(creep(rng, n, 9), 1.3, mode="wrap"))
    damp = flat(0.7 * wrap_noise(rng, n, 46) + 0.3 * wrap_noise(rng, n, 15))
    grain = norm(0.5 * wrap_noise(rng, n, 1.3) + 0.5 * wrap_noise(rng, n, 3.5))
    Image.fromarray((np.stack([when, damp, grain], -1) * 255).round().astype(np.uint8)).save(OUT / "bleed.webp", quality=97, method=6)


def soak(a, seed, far, k=0.5):
    """笔触落在湿纸上：实笔外头洇出一圈淡墨，伸得有长有短，尽头积一道浅浅的水痕。far 是最远洇出几像素。"""
    h, w = a.shape
    rng = np.random.default_rng(seed + 57)
    f = 0.5 * norm(nd.gaussian_filter(rng.standard_normal((h, w)), 9 * S)) + 0.3 * norm(nd.gaussian_filter(rng.standard_normal((h, w)), 3 * S)) + 0.2 * norm(nd.gaussian_filter(rng.standard_normal((h, w)), S))
    solid = nd.gaussian_filter(a, 1.5 * S) > 0.5
    t = nd.distance_transform_edt(~solid) / (far * S * (0.15 + 1.1 * f))
    halo = k * ((1 - t).clip(0, 1) ** 0.8 * 0.8 + 0.2 * np.exp(-((t - 0.9) / 0.10) ** 2)) * (t < 1.15)
    halo = nd.gaussian_filter(halo, 0.9 * S)
    yy, xx = np.mgrid[0:h, 0:w]
    rim = np.minimum(np.minimum(yy, h - 1 - yy), np.minimum(xx, w - 1 - xx)) / (5.0 * S)
    return np.maximum(a, halo * rim.clip(0, 1))


def save(a, name, s=S):
    im = Image.fromarray((a.clip(0, 1) * 255).astype(np.uint8))
    im = im.resize((im.width // s, im.height // s), Image.LANCZOS)
    Image.merge("RGBA", [Image.new("L", im.size, 255)] * 3 + [im]).save(OUT / f"{name}.webp", lossless=True, method=6)


def brush():
    """按钮和悬停用的一笔：长、短两种。"""
    a = circuit(soak(stroke(760, 116, 8, dry_from=.40, tail=.97, half=.36, dry=.95, thin=.20, hairs=1.5, head=.02), 8, 15), 8, .74, .99, 6)
    save(pixels(a, 8, .62, .97, 18), "stroke")
    a = circuit(soak(stroke(380, 116, 21, dry_from=.44, tail=1.0, half=.37, dry=.9, thin=.20, hairs=1.5, head=.02), 21, 15), 21, .86, .99, 3)
    save(pixels(a, 21, .66, .98, 9), "stroke_s")


def swash():
    """大字底下的那一笔。"""
    a = circuit(soak(stroke(1600, 420, 5, half=.34, dry_from=.30, arc=-.05, tail=.93, dry=.98), 5, 62), 5, .74, .99, 12, 1.8)
    save(drops(pixels(a, 5, .55, .99, 60, 9), 5, 120), "swash")


def slab():
    """说明牌：左边起笔，右边短飞白，上下是毛边；中间平整，好压字。按九宫格拉伸。"""
    a = circuit(soak(stroke(900, 320, 13, half=.425, head=.012, dry_from=.80, tail=1.0, wob=.012), 13, 24), 13, .90, .995, 5, 1.4)
    save(pixels(a, 13, .82, .99, 16, 5), "slab")


def line():
    save(stroke(1024, 26, 4, half=.26, head=.0, dry_from=.25, tail=1.0, dry=.85, wob=.10), "line")


def ring():
    """圆相：一笔画成的圈。粗的给落定和画像，细的给卦槽。"""
    for name, seed, thick in [("ring", 5, .075), ("ring_thin", 9, .036)]:
        a = stroke(1800, 220, seed, half=.40, head=.0, dry_from=.2, tail=1.0, dry=.95, wob=.03, s=1)
        n = 420 * S
        yy, xx = np.mgrid[0:n, 0:n]
        dx, dy = (xx - n / 2) / n, (yy - n / 2) / n
        ang = (np.degrees(np.arctan2(dy, dx)) + 110) % 360
        u = (ang / 345).clip(0, 1)
        rad = 0.37 + 0.018 * np.sin(np.radians(ang) + 1.0) + 0.02 * u
        v = (np.hypot(dx, dy) - rad) / (thick * (1.15 - 0.55 * u)) * 0.5 + 0.5
        ok = (ang <= 345) & (v >= 0) & (v <= 1)
        save(soak(nd.map_coordinates(a, [(v * 219).clip(0, 219), u * 1799], order=1) * ok, seed, 26 if name == "ring" else 15, .42), name)


def blot():
    n = 256 * S
    rng = np.random.default_rng(6)
    yy, xx = np.mgrid[0:n, 0:n]
    dx, dy = (xx - n / 2) / n, (yy - n / 2) / n
    ang = np.arctan2(dy, dx) % (2 * np.pi)
    turn = np.linspace(0, 2 * np.pi, 720, endpoint=False)
    edge = 0.34
    for sigma, amp in [(16, .045), (3, .016)]:
        k = nd.gaussian_filter1d(rng.standard_normal(720), sigma, mode="wrap")
        edge = edge + amp * np.interp(ang, turn, k / np.abs(k).max())
    a = step(edge - np.hypot(dx, dy), 0, .012) * (.82 + .18 * norm(nd.gaussian_filter(rng.standard_normal((n, n)), 14)))
    save(drops(soak(a, 6, 38, .55), 6, 16, x=(.05, .95), y=(.05, .95)), "blot")


def seal(text, w, h, name, seed, size, frame=True, relief=False):
    """白文方印：手刻的边，印泥不匀。relief 是朱文，字和边框是红的，盖在画像上也认得出。"""
    s = 3
    w, h, size = w * s, h * s, size * s
    rng = np.random.default_rng(seed)
    low = min(w, h)
    p, q = int(low * .035), int(low * .07)
    base, cut = Image.new("L", (w, h)), Image.new("L", (w, h))
    ImageDraw.Draw(base).rounded_rectangle([p, p, w - p, h - p], radius=int(low * .05), fill=0 if relief else 255, outline=255, width=int(low * .05))
    d = ImageDraw.Draw(cut)
    if frame and not relief: d.rounded_rectangle([p + q, p + q, w - p - q, h - p - q], radius=int(low * .03), outline=255, width=max(2, int(low * .022)))
    f = ImageFont.truetype(HEAVY, size)
    for i, c in enumerate(text):
        b = f.getbbox(c)
        y = h / 2 + (i - (len(text) - 1) / 2) * size * 1.10
        d.text((w / 2 - (b[0] + b[2]) / 2, y - (b[1] + b[3]) / 2), c, font=f, fill=255)
    big = norm(nd.gaussian_filter(rng.standard_normal((h, w)), 7 * s)) - .5
    small = norm(nd.gaussian_filter(rng.standard_normal((h, w)), 2 * s)) - .5
    yy, xx = np.mgrid[0:h, 0:w].astype(float)
    off = low * .045
    shape = nd.map_coordinates(np.asarray(base, np.float64) / 255, [yy + (big + small * .5) * off, xx + (big + small * .5)[::-1] * off], order=1)
    text_ = nd.map_coordinates(np.asarray(cut, np.float64) / 255, [yy + small * off * .25, xx + small[::-1] * off * .25], order=1)
    wear = norm(nd.gaussian_filter(rng.standard_normal((h, w)), 1.1 * s)) * .62 + norm(nd.gaussian_filter(rng.standard_normal((h, w)), 9 * s)) * .50
    save((np.maximum(shape, text_) if relief else shape * (1 - text_)) * step(wear, .20, .34), name, s)


def seals():
    seal("定", 96, 96, "seal_ding", 3, 64, False)
    seal("证", 84, 84, "seal_proof", 15, 56, False)
    seal("落定", 150, 232, "seal_settle", 11, 92)
    seal("盖印", 150, 232, "seal_stamp", 12, 92)
    seal("凶", 260, 260, "seal_guilty", 14, 205, relief=True)
    seal("定", 200, 200, "seal_case", 23, 132)
    seal("签", 84, 84, "seal_sign", 17, 56, False)
    seal("判", 84, 84, "seal_verdict", 19, 56, False)
    seal("冤", 260, 260, "seal_wronged", 31, 205, relief=True)
    seal("囚", 260, 260, "seal_jailed", 33, 205, relief=True)
    seal("赎", 200, 200, "seal_redeemed", 35, 132)
    seal("荐", 200, 200, "seal_first", 37, 132)
    seal("访", 84, 84, "seal_visit", 39, 56, False)
    seal("殁", 84, 84, "seal_dead", 41, 56, False)


def paper():
    n = 512
    rng = np.random.default_rng(2)
    cloud = norm(nd.gaussian_filter(rng.standard_normal((n, n)), 60, mode="wrap"))
    grain = norm(nd.gaussian_filter(rng.standard_normal((n, n)), 1.0, mode="wrap"))
    im = np.array([226, 217, 198.]) * (0.93 + .06 * cloud + .045 * grain)[..., None]
    fib = Image.new("L", (n * 2, n * 2))
    d = ImageDraw.Draw(fib)
    for _ in range(190):
        x, y = rng.uniform(0, 2 * n, 2)
        an, far, c = rng.uniform(0, np.pi), rng.uniform(14, 70), rng.uniform(-.6, .6)
        d.line([(x + np.cos(an + c * t) * far * t, y + np.sin(an + c * t) * far * t) for t in np.linspace(0, 1, 9)], fill=int(rng.uniform(40, 120)), width=1)
    k = np.asarray(fib.resize((n, n), Image.LANCZOS), np.float64)[..., None] / 255
    im = im * (1 - k * .35) + np.array([120, 100, 70.]) * k * .10
    Image.fromarray(im.clip(0, 255).astype(np.uint8)).save(OUT / "paper.webp", quality=82, method=6)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    jobs = [j for j in [brush, swash, slab, line, ring, blot, seals, paper, bleed] if len(sys.argv) < 3 or j.__name__ in sys.argv[2:]]
    with ProcessPoolExecutor() as pool:
        for r in [pool.submit(j) for j in jobs]: r.result()
