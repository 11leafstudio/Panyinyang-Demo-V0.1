#!/usr/bin/env python3
"""把 24 张设定图版切成 Godot 能直接用的素材。

用法：python tools/art/slice.py <图集解压目录> <抠图蒙版目录>
- 角色：用蒙版抠出主体，再补回火焰、符环、光翼这类半透明的光。
- 图标、筹码、天平拆件、面板：图版原位抠底，坐标不变，再各写一个 AtlasTexture（assets/atlas/）。
- 场景、界面大图：只转格式，不改画面。
只依赖 numpy、scipy、opencv。蒙版由 tools/art/matte.py 生成。
"""
import glob
import sys
from pathlib import Path

import cv2
import numpy as np
from scipy import ndimage as nd

SRC, MATTE = sys.argv[1], sys.argv[2]
ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets"
DIRS = {"01": "01_KeyArt_and_Mockups", "02": "01_KeyArt_and_Mockups"}


def path(no):
    return Path(glob.glob(f"{SRC}/**/{no}_*.jpg", recursive=True)[0])


def load(no):
    return cv2.imread(str(path(no))).astype(np.float32)


def save(no, name, img, q=90):
    d = OUT / path(no).parent.name
    d.mkdir(parents=True, exist_ok=True)
    cv2.imwrite(str(d / name), img.clip(0, 255).astype(np.uint8), [cv2.IMWRITE_WEBP_QUALITY, q])
    return f"{d.name}/{name}"


def step(x, a, b):
    t = ((x - a) / (b - a)).clip(0, 1)
    return t * t * (3 - 2 * t)


def unmix(im, a, bg):
    """半透明处把底色减掉，免得带一圈脏边。"""
    a3 = np.maximum(a, 0.08)[..., None]
    return np.where(a[..., None] > 0.98, im, ((im - bg * (1 - a3)) / a3).clip(0, 255))


def trim(rgba, pad=6):
    ys, xs = np.where(rgba[..., 3] > 20)
    return rgba[max(ys.min() - pad, 0):ys.max() + pad, max(xs.min() - pad, 0):xs.max() + pad]


# ---------- 角色 ----------
def actor(no, name, box=None, glow="dark", keep=None, extra=None, cut=None):
    im = load(no)
    m = cv2.imread(f"{MATTE}/{no}.png", 0).astype(np.float32) / 255
    m = step(m, 0.12, 0.85)
    sat = im.max(2) - im.min(2)
    lum = im.max(2)
    if glow == "dark":       # 暗底：又亮又有颜色的就是光
        g = step(sat, 45, 130) * step(lum, 70, 170)
    elif glow == "paper":    # 白纸底：只要有颜色就是光
        g = cv2.GaussianBlur(step(sat, 14, 42), (0, 0), 1.2)
    else:
        g = np.zeros_like(m)
    if extra is not None:
        g = np.maximum(g, extra(im, sat, lum))
    a = np.maximum(m, g)
    if box:
        x0, y0, x1, y1 = box
        k = np.zeros_like(a)
        k[y0:y1, x0:x1] = 1
        a *= k
    if cut:                  # 旁边角色伸进来的部分
        x0, y0, x1, y1 = cut
        a[y0:y1, x0:x1] = 0
    if keep:                 # 同一张图里有几个角色：只留自己的那几块
        lab, n = nd.label(a > 0.25)
        cx, cy = keep
        main = lab[cy, cx]
        own = nd.binary_dilation(lab == main, iterations=14)
        a *= cv2.GaussianBlur(own.astype(np.float32), (0, 0), 3)
    else:
        lab, n = nd.label(a > 0.2)
        size = nd.sum(a > 0.2, lab, range(1, n + 1))
        small = np.isin(lab, [i + 1 for i, s in enumerate(size) if s < 60])
        a[small] = 0
    bg = np.array([236, 240, 240.]) if glow == "paper" else cv2.GaussianBlur(im, (0, 0), 30) * 0.5
    out = np.dstack([unmix(im, a, bg), a * 255])
    out = trim(out)
    save(no, f"{name}.webp", out, 92)
    print(name, out.shape[1], out.shape[0])


def halo(im, sat, lum):      # 无常机傀背后那圈残缺的太极光轮：灰白色，单独取
    h, w = lum.shape
    yy, xx = np.mgrid[:h, :w]
    r = np.hypot(xx - 425, yy - 205)
    return step(lum - cv2.GaussianBlur(lum, (0, 0), 60), 6, 60) * step(r, 222, 205) * 0.95


def wings(im, sat, lum):     # 墨蛉的符翼：整片半透明，中间发白的地方也要算进来
    h, w = lum.shape
    yy, xx = np.mgrid[:h, :w]
    zone = (xx > 455) & (yy > 165) & (yy < 575)
    c = nd.binary_closing((sat > 22) & zone, iterations=9)
    c = nd.binary_fill_holes(c)
    return cv2.GaussianBlur(c.astype(np.float32), (0, 0), 1.5) * 0.9


actor("03", "hero_guard", glow="none")
actor("04", "wuchang", extra=halo)
actor("05", "cauldron")
actor("06", "inkmite", glow="none", extra=wings)
actor("07", "froststring", extra=lambda im, s, l: step(im[..., 0] - im[..., 2], 25, 70) * 0.8)
actor("08", "hero_calm", box=(20, 40, 480, 740), glow="none", keep=(215, 350))
actor("08", "hero_yang", box=(372, 60, 900, 740), glow="none", keep=(670, 330))
actor("08", "hero_yin", box=(905, 60, 1320, 740), glow="none")
actor("09", "censer", box=(0, 20, 440, 580), glow="none", keep=(155, 340), cut=(300, 372, 440, 580))
actor("09", "hound", box=(270, 200, 715, 720), glow="none", keep=(520, 510), cut=(270, 200, 455, 378))
actor("09", "umbrella", box=(655, 130, 1000, 720), glow="none", keep=(855, 400))
actor("09", "talisman", box=(960, 90, 1344, 690), glow="none", keep=(1135, 330), cut=(960, 300, 1003, 690))

# ---------- 切片 ----------
ATLAS = OUT / "atlas"
ATLAS.mkdir(parents=True, exist_ok=True)


def atlas(name, sheet, x0, y0, x1, y1):
    (ATLAS / f"{name}.tres").write_text(
        f'[gd_resource type="AtlasTexture" format=3]\n\n'
        f'[ext_resource type="Texture2D" path="res://assets/{sheet}" id="1"]\n\n'
        f'[resource]\natlas = ExtResource("1")\nregion = Rect2({x0}, {y0}, {x1 - x0}, {y1 - y0})\n', encoding="utf-8")


def keyed(no, tol, glow_soft=True, holes=(), fill=()):
    """从四边往里灌：和底色连成一片的是背景；发光的边缘按亮度渐隐。
    fill 是照着轮廓描的多边形：器物本身和底色一样深的地方，按外形补成不透明。"""
    im = load(no)
    base = np.median(im.reshape(-1, 3), 0)
    d = np.abs(im - base).max(2)
    near = d < tol
    lab, _ = nd.label(near)
    rim = set(np.unique(np.r_[lab[0], lab[-1], lab[:, 0], lab[:, -1]])) - {0}
    solid = nd.binary_opening(~np.isin(lab, list(rim)))
    for x0, y0, x1, y1 in holes:      # 托盘吊链之间、线圈中间：露出背后
        z = np.zeros_like(solid)
        z[y0:y1, x0:x1] = True
        l2, n2 = nd.label(near & z)
        for i, s in enumerate(nd.sum(near & z, l2, range(1, n2 + 1))):
            if s > 90:
                solid[l2 == i + 1] = False
    a = solid.astype(np.float32)
    if glow_soft:
        core = nd.binary_fill_holes(nd.binary_closing(d > 62, iterations=3)) & solid
        for x0, y0, x1, y1 in holes:
            core[y0:y1, x0:x1] &= d[y0:y1, x0:x1] >= tol
        a = np.maximum(core, step(d, tol * 0.6, 95) * solid)
    for poly in fill:
        z = np.zeros(a.shape, np.float32)
        cv2.fillPoly(z, [np.round(np.array(poly) * 16).astype(np.int32)], 1, shift=4)
        a = np.maximum(a, z)
    a = cv2.GaussianBlur(a.astype(np.float32), (0, 0), 0.8)
    return im, a, base


# 20 面板和按钮
im, a, base = keyed("20", 9, False)
s20 = save("20", "ui_panels.webp", np.dstack([im, a * 255]), 95)
for n, b in {"panel_dialog": (52, 48, 972, 299), "panel_dossier": (1010, 51, 1293, 447), "panel_tip": (727, 331, 971, 446),
             "bar_polarity": (51, 337, 684, 422), "btn_normal": (51, 466, 443, 534), "btn_yang": (51, 551, 443, 622),
             "btn_yin": (51, 638, 443, 707), "seal_red": (1040, 484, 1263, 711)}.items():
    atlas(n, s20, *b)

# 21 遗物图标
im, a, base = keyed("21", 14)
s21 = save("21", "icons_relic.webp", np.dstack([unmix(im, a, base), a * 255]), 92)
for i, n in enumerate(["jade", "stamp", "bell", "gourd", "lotus", "orrery", "core", "inkstone", "iceblade", "burner", "bagua", "brush"]):
    c, r = i % 4, i // 4
    x, y = 170 + c * 335, 133 + r * 246
    atlas(f"relic_{n}", s21, x - 118, y - 118, x + 118, y + 118)

# 22 证物：印匣、折扇、画轴两端、药瓶和底色一样深，照轮廓补实；镜环、系绳、线圈的中间要透
FILL22 = [
    [(89, 533), (93, 528), (121, 513), (135, 505), (265, 505), (278, 512), (304, 527), (308, 533), (308, 608), (304, 613), (203, 677), (197, 677), (92, 613), (89, 608)],
    [(485, 71), (505, 78), (524.5, 75.5), (540, 89.5), (560, 90.5), (574.5, 106.7), (593, 111.7), (602.5, 129.5), (617.5, 135), (625, 153.7), (633, 157.5),
     (645, 175.5), (643.7, 182.5), (518.7, 248), (515, 246), (439, 292), (432.5, 315), (429, 323.7), (420, 325.5), (405, 320), (400, 311), (395, 306), (395, 301), (421, 283), (448.5, 200), (448.5, 196)],
    [(490, 304.5), (506, 312.5), (505, 326), (494, 334.5), (479, 327.5), (478, 312.5)],
    [(505, 303.7), (515, 295), (520, 285), (535, 275), (555, 271), (597.5, 272), (600, 282.5), (597.5, 297.5), (580, 300), (555, 299.5), (530, 306), (520, 306), (512.5, 313.7), (504, 310)],
    [(422, 291), (427, 291), (436, 307), (440, 322), (447, 331), (456, 334), (468, 332), (469, 339), (455, 343.5), (442, 340), (434, 328), (431, 311)],
    [(100, 192), (118, 190), (120, 215), (104, 215)],
    [(402.5, 635), (412.5, 622.5), (430, 627.5), (442.5, 640), (448, 655), (431, 678.7), (422.5, 680.5), (402.5, 670), (390, 650), (391, 642.5)],
    [(389, 605), (413, 601), (432, 598), (440, 618), (465, 628), (466, 655), (456, 668), (440, 668), (400, 637), (389, 622)],
    [(583, 426), (590, 417.5), (600, 415.5), (612.5, 421), (626, 436), (629.5, 449), (617.5, 460.5), (615, 452.5), (602.5, 440), (600, 432.5)],
    [(1045.5, 637.5), (1077.5, 577.5), (1125, 492.5), (1140, 482), (1162.5, 477.5), (1172.5, 462.5), (1169, 455), (1174, 447), (1182.5, 446), (1189, 440), (1187, 430), (1190, 425),
     (1202.5, 420.5), (1224.5, 415.5), (1233, 450), (1222.5, 459.5), (1217, 461), (1222, 477.5), (1216, 485), (1210.5, 485.5), (1204, 497.5), (1209.5, 522.5), (1209, 540), (1187.5, 577.5),
     (1160, 622.5), (1127.5, 679), (1112.5, 686), (1092.5, 681), (1060, 657.5), (1047.5, 645)],
    [(1214.5, 522.5), (1221, 509), (1231, 506), (1244, 512.5), (1247, 527.5), (1235, 541), (1219, 537.5)],
    [(1235, 572.5), (1242.5, 575), (1245.5, 591), (1236, 615.5), (1226, 599)],
]
im, a, base = keyed("22", 14, holes=[(1040, 100, 1260, 280), (880, 424, 940, 468), (70, 150, 110, 250), (293, 180, 320, 215)], fill=FILL22)
s22 = save("22", "props_evidence.webp", np.dstack([unmix(im, a, base), a * 255]), 92)
for n, b in {"mask": (61, 73, 338, 344), "fan": (388, 66, 651, 349), "chip": (704, 72, 961, 361), "wire": (1012, 77, 1280, 335),
             "seal": (83, 418, 315, 684), "scroll": (382, 411, 648, 690), "compass": (707, 410, 954, 688), "poison": (1039, 410, 1252, 692)}.items():
    atlas(f"ev_{n}", s22, *b)

# 23 天平拆件与筹码
im, a, base = keyed("23", 14, False, holes=[(852, 87, 1053, 365), (1085, 87, 1285, 365), (150, 80, 200, 130)])
s23 = save("23", "parts_scale.webp", np.dstack([im, a * 255]), 95)
for n, b in {"scale_base": (57, 70, 291, 450), "scale_beam": (292, 172, 828, 316), "scale_pan_yang": (852, 87, 1053, 407),
             "scale_pan_yin": (1085, 87, 1285, 406), "slot": (1081, 479, 1296, 695), "hex_yang1": (61, 499, 215, 677),
             "hex_yang2": (230, 499, 384, 677), "hex_yang3": (400, 499, 554, 677), "hex_yin1": (570, 499, 724, 677),
             "hex_yin2": (740, 499, 894, 677), "hex_yin3": (910, 499, 1064, 677)}.items():
    atlas(n, s23, *b)

# 18 卡框与八卦能量球：底上有网格，按外形裁
im = load("18")
a = np.zeros(im.shape[:2], np.float32)
FR = {"frame_yang": (128, 68, 398, 450), "frame_yin": (534, 66, 808, 450), "frame_taiji": (952, 68, 1220, 448)}
for x0, y0, x1, y1 in FR.values():
    c = 12
    cv2.fillPoly(a, [np.array([(x0 + c, y0), (x1 - c, y0), (x1, y0 + c), (x1, y1 - c), (x1 - c, y1), (x0 + c, y1), (x0, y1 - c), (x0, y0 + c)])], 1)
cv2.circle(a, (672, 604), 106, 1, -1)
a = cv2.GaussianBlur(a, (0, 0), 1)
s18 = save("18", "ui_cardframes.webp", np.dstack([im, a * 255]), 93)
for n, b in FR.items():
    atlas(n, s18, *b)
atlas("orb_taiji", s18, 564, 496, 780, 712)

# 19 卡面、10 头像、12 场景：规则网格
s19 = save("19", "cardart.webp", load("19"), 88)
for i, n in enumerate(["fanslash", "redline", "burnseal", "stele", "jadewall", "silvernet", "moonshade", "abacus"]):
    c, r = i % 4, i // 4
    x, y = 98 + int(c * 304.6), 44 + r * 358
    atlas(f"art_{n}", s19, x, y, x + 236, y + 302)
s10 = save("10", "portraits.webp", load("10"), 90)
for i, n in enumerate(["diviner", "songstress", "coroner", "judge", "pawnbroker", "monk"]):
    c, r = i % 3, i // 3
    x, y = 138 + c * 389, 57 + r * 351
    atlas(f"face_{n}", s10, x, y, x + 291, y + 291)
s12 = save("12", "locations.webp", load("12"), 90)
for i, n in enumerate(["pawnshop", "pavilion", "alley", "vault"]):
    c, r = i % 2, i // 2
    x, y = 27 + c * 657, 21 + r * 367
    atlas(f"loc_{n}", s12, x, y, x + 633, y + 343)

# 24 特效
im = load("24")
s24 = save("24", "vfx.webp", im, 92)
for i, n in enumerate(["slash", "crescent", "burst", "array", "noise", "mist"]):
    c, r = i % 3, i // 3
    x, y = [20, 470, 930][c], [10, 385][r]
    atlas(f"vfx_{n}", s24, x, y, x + 400, y + 365)
save("24", "ink_noise.webp", im[422:714, 526:818], 95)   # 单独存一张：要开启重复平铺

# 整图
for no, n in {"01": "title", "11": "stage_bridge", "13": "observatory", "14": "desk", "15": "scale_table", "16": "gates", "17": "scroll_map"}.items():
    save(no, f"{n}.webp", load(no), 90)
