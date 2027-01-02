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


def pavilion():
    """听雨亭那晚雨下了一整夜，判官的破绽就在「天上没有月亮」：原图里的月亮换成旁边的云，四周那圈光也收掉。收过的不再动。
    香炉亭用的也是这一幅，原先取自场景图版里的小格"""
    atlas("loc_pavilion", "03_Stages_and_Scenes/stage_pavilion.webp", 0, 0, W, H)
    a, r = arr(load("stage_pavilion")), 47
    x, y = np.meshgrid(np.arange(W), np.arange(H))
    d = np.hypot(x - 473, y - 172)[..., None]
    if lum(a)[d < r].mean() < 150: return print("stage_pavilion 里已经没有月亮")
    def soft(v, s): return cv2.GaussianBlur(v.astype(np.float32), (0, 0), s).reshape(H, W, -1)
    sky = (lum(a) > 62).astype(float)                                  # 竹叶不算在天色里
    away = sky * (d > r * 2.3)
    far, near = (soft(a * k, s) / (soft(k, s) + 1e-3) for k, s in ((away, r * 1.5), (sky, r * .55)))       # 没有月亮时该有的天色；眼下的天色
    other = np.roll(a, (70, -190), (0, 1))                             # 右上方的一片云
    k = (1 - step(r * 1.15, r * 1.75, d)) * step(46, 74, soft(lum(a), .8))
    dim = a * (1 + (far / near - 1) * (1 - step(r * 2.2, r * 4.6, d)))
    save("stage_pavilion", mix(dim, far * other / (soft(other, r * .55) + 1), k), quality=88)


def grove(seed=7):
    """竹林夹着的一片天：取听雨亭左边的竹子和山，翻一份到右边"""
    a = dry(arr(load("stage_pavilion", (W, H)))[:640])
    left, flip = a[:, :600], a[:, 599::-1]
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


# ---------- 现场的空镜 ----------

SPOT = (1280, 720)


def prop(name, size, tone=1.0, warm=.35, flip=False):
    """证物图版里的一件，褪去大半颜色，压进景里"""
    im = Image.open(ART / "06_Godot_VFX_and_Slicing/props_evidence_2.webp").convert("RGBA")
    x, y, w, h = map(int, (ART / f"atlas/ev_{name}.tres").read_text().split("Rect2(")[1].split(")")[0].split(","))
    im = im.crop((x, y, x + w, y + h)).resize((size, round(size * h / w)), Image.LANCZOS)
    if flip: im = ImageOps.mirror(im)
    a = arr(im)
    a[..., :3] = mix(lum(a[..., :3]) * np.array([.90, 1.0, 1.06]), a[..., :3], warm) * tone
    return a


def put(out, a, at):
    """贴一件东西，at 是它的左上角"""
    x, y = at
    h, w = a.shape[:2]
    out[y:y + h, x:x + w] = mix(out[y:y + h, x:x + w], a[..., :3], a[..., 3:] / 255)
    return out


def shade(out, at, size, much=.75):
    """东西脚下的一片暗影"""
    x, y = np.meshgrid(np.arange(out.shape[1]), np.arange(out.shape[0]))
    return out * (1 - much * np.exp(-((x - at[0]) / size[0]) ** 2 - ((y - at[1]) / size[1]) ** 2))[..., None]


def crop(name, box):
    im = load(name)
    im.tag = name
    return arr(sharp(im, box, SPOT))


def storeroom():
    """库房：没有灯，只有窗格里漏进来的月光，照着一口木箱"""
    a = crop("shop", (800, 410, 1600, 860))
    g = lum(a)
    hot = np.clip((a[..., 0] - a[..., 2] - 30) / 60, 0, 1)[..., None]                # 灯笼和符纸的红一律熄掉
    a = mix(a, g * .5, hot)
    ice = np.clip((np.minimum(a[..., 1], a[..., 2]) - a[..., 0] - 26) / 50, 0, 1)[..., None]
    a = mix(a, lum(a) * .55, ice)
    w, h = SPOT
    x, y = grid(w, h)
    out = (lum(a) / 255) ** 1.16 * 255 * np.array([.60, .74, .90]) * .62
    beam = np.exp(-(((x - .24) - (y - .10) * .22) / .12) ** 2) * step(.02, .22, y) * (1 - step(.86, 1.02, y) * .6)
    beam = (beam * (.72 + .5 * wisp(w, h, 17, 160)[..., 0]))[..., None]                # 一道斜进来的月光，里头浮着灰
    out = out * (1 + 1.25 * beam) + np.array([92, 118, 140.]) * beam * .34
    out = shade(out, (486, 668), (190, 24), .8)
    c = prop("chest", 276, .82, .42)
    c[..., :3] *= np.linspace(1.12, .62, c.shape[1])[None, :, None] * np.array([.86, .95, 1.06])
    out = put(out, c, (348, 426))
    save("spot_storeroom", vignette(out, .6, (.40, .52)))


def counter():
    """柜台：打烊以后，木栅里还亮着算盘"""
    save("spot_counter", vignette(crop("shop", (190, 92, 1154, 634)) * .94, .5))


def bridge():
    """桥头：上亭子只有这一座桥，石敢当立在边上"""
    im = load("stage_bamboo")
    im.tag = "bamboo"
    out = arr(ImageOps.fit(im.crop((130, 60, 1470, 814)), SPOT, Image.LANCZOS))
    out = shade(out, (300, 650), (150, 22), .75)
    out = put(out, prop("stone", 232, .74, .55), (188, 316))
    gx, gy = grid(*SPOT)
    fog = (np.exp(-((gy - .93) / .07) ** 2) * .34)[..., None] * wisp(*SPOT, 23, 180)
    save("spot_bridge", vignette(rain(mix(out, MIST, fog), 120, 12), .5))


def kiosk():
    """亭中：香只烧了一半"""
    a = dry(crop("stage_pavilion", (872, 330, 1472, 668)), 7)
    save("spot_kiosk", vignette(rain(bloom(a, .5), 90, 15, .8), .46))


def boards():
    """台上：灯重新亮起以后，只剩一张没有五官的脸"""
    save("spot_boards", vignette(crop("stage_opera", (620, 262, 1330, 661)), .5))


def seats():
    """台下：几条空凳，三根银线从地上走过"""
    save("spot_seats", vignette(crop("stage_opera", (0, 426, 842, 900)) * 1.06, .5))


def ferry():
    """渡口：没有人的乌篷船，半开着的门，水面平得像镜子"""
    w, h = SPOT
    raw = TMP / "ferry.png"
    if not raw.exists(): subprocess.run([BPY, HERE / "ferry.py", raw, TMP, ZM, "24", "1280"], check=True, stdout=subprocess.DEVNULL)
    f, far = arr(Image.open(raw).convert("RGBA")), arr(Image.open(TMP / "ferry_far.png").convert("L"))[..., None] / 255
    hills = grove()
    sky = arr(ImageOps.fit(pic(hills[:575, 330:1352]), SPOT, Image.LANCZOS)) * .86
    line = 262                                                          # 水天相接的地方
    back = np.zeros((h, w, 3))
    back[:line + 40] = sky[h - line - 40 - 150:h - 150]
    y = np.linspace(0, 1, h)[:, None, None]
    back = mix(back, np.repeat(np.repeat(MIST[None, None] * .92, h, 0), w, 1), step((line - 120) / h, (line - 12) / h, y))      # 山脚没进雾里
    rgb, a = f[..., :3], f[..., 3:] / 255
    r, g, b = rgb[..., :1], rgb[..., 1:2], rgb[..., 2:]
    keep = np.clip((r - np.maximum(g, b) * 1.35 - 6) / 50, 0, 1)
    t = np.clip(lum(rgb) / 255 * 1.30 - .05, 0, 1)
    grey = t * t * (3 - 2 * t) * 255 * np.array([.90, 1.0, 1.06])
    rgb = (.18 * rgb + .82 * grey) * (1 - keep) + rgb * keep
    x, y = grid(w, h)
    water = (y > line / h)[..., None]
    mirror = back[::-1][h - 2 * line:h - 2 * line + h] if 2 * line >= h else np.concatenate([back[:line][::-1], np.repeat(back[:1], h, 0)], 0)[:h - line]
    low = np.zeros_like(back)
    low[line:] = mirror[:h - line]
    solid = np.clip(1 - far * 1.7, 0, 1)
    out = mix(back, rgb, a * np.clip(1 - (far - .10) / .55, 0, 1) ** .8)
    out = np.where(water, out + low * .16 * np.clip(1 - lum(out) / 120, 0, 1), out)
    fog = (.78 * np.exp(-((y - line / h) / .050) ** 2))[..., None] * np.clip((wisp(w, h, 41, 220) - .18) * 1.9, 0, 1) * np.clip((far - .05) * 7, 0, 1)
    out = mix(out, MIST * 1.05, np.where(a > .02, fog, fog * 1.0))
    flat = pic(out)
    out = arr(upscale(flat.resize((960, 540), Image.LANCZOS)).resize(SPOT, Image.LANCZOS))
    save("spot_ferry", vignette(bloom(out, .9), .5))


JOBS = {"pavilion": pavilion, "alley": lambda: plain("stage_alley", (27, 388, 660, 731)), "vault": lambda: plain("stage_vault", (684, 388, 1317, 731)), "bamboo": bamboo,
        "storeroom": storeroom, "counter": counter, "bridge": bridge, "kiosk": kiosk, "boards": boards, "seats": seats, "ferry": ferry}

if __name__ == "__main__":
    TMP.mkdir(parents=True, exist_ok=True)
    for job in JOBS:
        if len(sys.argv) < 7 or job in sys.argv[6:]: JOBS[job]()
