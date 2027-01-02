"""代笔票师的占位剪影：背着光的侧影，长发用一支笔挽起，掌上一枚圆印，袖口浸墨。画像出了，这一份就不用了。

用法：scribe.py <存到哪>
身上只有三样线索：长发、圆印、墨迹。别的一样也不能添，添了就是误导。
"""
import sys

import cv2
import numpy as np
from scipy.interpolate import splev, splprep

N = 1068
Y, X = np.mgrid[0:N, 0:N].astype(float)
SILVER, FROST, INK, BRONZE = np.array([.557, .792, .902]), np.array([.80, .82, .84]), np.array([.045, .05, .065]), np.array([.50, .38, .21])
rng = np.random.default_rng(7)
img = np.zeros((N, N, 3))


def noise(cell, seed):
    g = (np.random.default_rng(seed).random((N // cell + 3,) * 2) * 255).astype(np.uint8)
    return cv2.resize(g, (N + 2 * cell,) * 2, interpolation=cv2.INTER_CUBIC)[cell:cell + N, cell:cell + N].astype(float) / 255


def soft(m, r): return cv2.GaussianBlur(m, (0, 0), r)


def warp(a, far, cell, seed):
    """把一片墨推歪，水痕的边才不规矩"""
    d = [(noise(cell, seed + i) - .5) * far + (noise(cell // 3, seed + 2 + i) - .5) * far * .4 for i in (0, 1)]
    return cv2.remap(a.astype(np.float32), (X + d[0]).astype(np.float32), (Y + d[1]).astype(np.float32), cv2.INTER_LINEAR, borderMode=cv2.BORDER_REFLECT)


def curve(p, n=160, closed=False):
    p = np.asarray(p, float)
    if closed: p = np.vstack([p, p[:1]])
    k, _ = splprep(p.T, s=0, k=min(3, len(p) - 1), per=closed)
    return np.array(splev(np.linspace(0, 1, n), k)).T


def area(p):
    m = np.zeros((N * 2, N * 2), np.uint8)
    cv2.fillPoly(m, [np.round(np.asarray(p) * 32).astype(np.int32)], 255, cv2.LINE_AA, 4)
    return cv2.resize(m, (N, N), interpolation=cv2.INTER_AREA).astype(np.float32) / 255


def stroke(p, w, taper=(.25, .35), rough=.12, seed=0, n=200):
    """一笔：两头收，中间压，边上略毛"""
    c, t = curve(p, n), np.linspace(0, 1, n)
    shake = np.convolve(np.random.default_rng(seed).normal(0, 1, n + 20), np.ones(9) / 9, "same")[10:-10]
    w = w * np.minimum(1, np.minimum(t / taper[0], (1 - t) / taper[1])) ** .7 * (1 + rough * shake)
    d = np.gradient(c, axis=0)
    side = np.c_[-d[:, 1], d[:, 0]] / (np.linalg.norm(d, axis=1)[:, None] + 1e-9) * w[:, None] / 2
    return area(np.vstack([c + side, (c - side)[::-1]]))


def put(m, color, a=1.0):
    global img
    k = (m * a)[..., None]
    img = img * (1 - k) + np.asarray(color) * k


def light(m, a):
    global img
    img = img + (m * a)[..., None] * SILVER


def draw(p, w, color, a, seed=0, **how): put(stroke(p, w, seed=seed, **how), color, a)


def head(p):
    """头略低，看着手里的印：头上的点都绕颈根转一点"""
    a, c = np.deg2rad(11), np.array([480., 600.])
    return (np.asarray(p, float) - c) @ np.array([[np.cos(a), np.sin(a)], [-np.sin(a), np.cos(a)]]) + c + [-20, 46]


def hand(p): return np.asarray(p, float) + [-22, -84]


def disc(r, dx=0, dy=0):
    a, t = np.linspace(0, 2 * np.pi, 160), np.deg2rad(-16)
    return np.c_[r * np.cos(a), r * .9 * np.sin(a)] @ np.array([[np.cos(t), np.sin(t)], [-np.sin(t), np.cos(t)]]) + SEAL + [dx, dy]


SEAL = hand([806, 668])
glow = np.exp(-((X - SEAL[0]) ** 2 + (Y - SEAL[1]) ** 2) / (2 * 150 ** 2))

# 底：几层淡墨，上暗下亮，每层都有水痕的边
low = np.clip((Y / N - .22) / .78, 0, 1)
v = np.full((N, N), 26.)
for i, (cell, at, a) in enumerate([(330, .50, 34), (260, .52, 38), (200, .55, 42), (150, .58, 40), (110, .62, 34)]):
    n = warp(noise(cell, 60 + i * 7), 170, 150, 90 + i * 5) + .46 * low - .22
    k = np.clip((n - at + .16) / (.055 + .05 * noise(90, 70 + i)), 0, 1)
    v += a * (k * (.35 + .75 * low) + .16 * np.exp(-((n - at + .13) / .016) ** 2) * low)
v *= 1 - .5 * np.clip(np.hypot(X / N - .5, Y / N - .62) * 1.5 - .35, 0, 1)
img += (soft(v, 2.2) * (.93 + .14 * noise(7, 77)))[..., None] / 255 * np.array([1.01, 1., .97])

# 人：先铺大块，再分墨色
face = curve(head([(520, 250), (566, 268), (592, 304), (602, 342), (604, 366), (597, 388), (610, 414), (628, 440), (634, 452), (624, 464), (606, 469), (607, 481), (618, 493), (617, 500),
                   (606, 505), (614, 513), (612, 522), (599, 530), (600, 546), (594, 566), (574, 580), (548, 582), (520, 574), (496, 560)]), 300)
back = curve([(330, 690), (270, 716), (206, 752), (160, 810), (128, 900), (108, 1000), (100, 1090)], 120)
front = curve([(664, 1090), (690, 1000), (700, 920), (694, 850), (670, 790), (630, 748), (560, 716)], 120)
BODY = area(np.vstack([back, front, curve([(560, 716), (520, 690), (500, 650), (494, 600)], 40), [(400, 560), (350, 640)]]))
NECK = area(np.vstack([curve([(430, 560), (420, 650), (470, 740)], 40), curve([(590, 742), (530, 700), (503, 655), (498, 610)], 40)]))
FACE = area(np.vstack([face, head([(440, 540), (440, 280)])]))
HAIR = area(curve(head([(574, 262), (548, 226), (496, 200), (430, 188), (352, 200), (288, 244), (258, 314), (266, 396), (304, 462), (346, 510), (350, 570), (330, 640), (320, 700),
                        (352, 742), (404, 720), (440, 650), (462, 580), (474, 520), (486, 452), (500, 392), (530, 332), (566, 292)]), 320, True))
BUN = area(curve(head([(330, 226), (292, 190), (286, 138), (318, 96), (372, 84), (424, 102), (446, 146), (434, 196), (396, 226), (360, 236)]), 200, True))
sleeve = [hand([(470, 1190), (540, 1040), (616, 936), (690, 868), (742, 836)]), hand([(794, 902), (764, 966), (716, 1050), (640, 1190)])]
ARM = area(np.vstack([curve(sleeve[0], 80), curve(sleeve[1], 60)]))
palm = hand([(738, 842), (752, 812), (776, 792), (806, 784), (838, 780), (868, 762), (890, 738), (903, 730), (912, 738), (906, 760), (890, 786), (884, 800), (868, 822), (846, 842), (818, 858), (796, 876), (782, 896)])
PALM = area(curve(palm))
WHO = np.clip(BODY + NECK + FACE + HAIR + BUN + ARM + PALM, 0, 1)
cloth = np.clip((warp(noise(170, 5), 150, 110, 15) - .34) / .34, 0, 1) * .75 + .25 * noise(26, 6)


def tone(m, dark, pale): put(m, (dark + (pale - dark) * cloth)[..., None] * np.array([.98, 1, 1.03]))


put(soft(WHO, 22), INK, .66)
for m, dark, pale in [(BODY, .045, .20), (NECK, .07, .10), (FACE, .085, .125), (HAIR, .03, .05), (BUN, .03, .05)]: tone(m, dark, pale)
light(FACE * soft(1 - area(np.vstack([face, [(0, N), (0, 0)]])), 26), .55)

# 交领、衣纹
for i, (p, w, a) in enumerate([([(470, 742), (520, 820), (560, 910), (572, 1000)], 11, .95), ([(590, 742), (566, 800), (520, 870), (440, 960), (360, 1080)], 13, .95), ([(420, 716), (452, 800), (500, 880), (520, 960)], 7, .8)]): draw(p, w, INK * .5, a, i)
for i, (p, w, a) in enumerate([([(482, 744), (530, 820), (570, 906), (584, 1000)], 4, .55), ([(604, 746), (580, 806), (534, 878), (454, 968), (374, 1088)], 5, .6), ([(456, 722), (498, 790), (536, 850)], 6, .5)]): draw(p, w, FROST, a, 20 + i)
for i, p in enumerate([[(176, 830), (214, 900), (226, 1000), (214, 1080)], [(240, 780), (290, 880), (300, 1000)], [(330, 760), (372, 850), (384, 960)]]): draw(p, 6, INK * .4, .8, 40 + i)
for i, p in enumerate([[(150, 880), (178, 950), (182, 1060)], [(262, 800), (312, 890), (322, 990)]]): draw(p, 2.6, FROST, .28, 50 + i)

# 窄袖，袖口浸墨
tone(ARM, .22, .44)
for i, p in enumerate(sleeve): draw(p, 9, INK * .4, .95, 60 + i, taper=(.05, .05))
draw(sleeve[0] + [6, 6], 3.5, FROST, .5, 63)
for i, p in enumerate([[(620, 950), (660, 960), (700, 1000)], [(590, 1010), (630, 1020), (668, 1062)], [(668, 900), (700, 908), (722, 930)], [(566, 1084), (610, 1086), (650, 1120)]]): draw(hand(p), 5, INK * .4, .75, 64 + i)
wet = (X - hand([742, 868])[0]) * .62 - (Y - hand([742, 868])[1]) * .78 + 84 + 84 * (noise(46, 9) - .5) + 40 * (noise(16, 10) - .5)
put(ARM * np.clip(wet / 9, 0, 1), INK * .35, .97)
for i, (x, y, l, w) in enumerate([(702, 938, 96, 10), (728, 932, 160, 12), (756, 920, 74, 10), (780, 905, 124, 11)]):
    draw(hand([(x, y - 30), (x + 1, y + l * .5), (x, y + l)]), w, INK * .25, 1, 80 + i, taper=(.02, .5))
    put(area(curve(hand([(x, y + l - 4), (x + w * .55, y + l + w * .9), (x, y + l + w * 1.5), (x - w * .55, y + l + w * .9)]), 30, True)), INK * .25)
for x, y, r in [(728, 1126, 6), (782, 1066, 7), (757, 1030, 5), (784, 1096, 4)]: put(area(curve(hand([(x - r, y), (x, y - r * 1.5), (x + r, y), (x, y + r)]), 24, True)), INK * .25)

# 手
tone(PALM, .13, .23)
light(PALM * glow, .30)
draw(palm, 5, INK * .3, .95, 70, taper=(.02, .02))
for i, p in enumerate([[(838, 786), (862, 776), (888, 752)], [(828, 802), (858, 796), (884, 774)], [(818, 822), (850, 816), (874, 798)]]): draw(hand(p), 3.6, INK * .3, .85, 72 + i)
draw(hand([(776, 790), (806, 781), (838, 777), (868, 759), (890, 735)]), 4, SILVER * 1.05, .9, 76)
draw(hand([(734, 824), (750, 842), (772, 868), (800, 908)]), 13, INK * .25, 1, 77, taper=(.05, .05))
draw(hand([(742, 822), (758, 840), (780, 866), (806, 902)]), 2.6, FROST, .5, 78)

# 发：一绺一绺的亮线，散下来几缕
for i in range(34):
    t = i / 33
    draw(head([(560 - 250 * t, 262 + rng.uniform(-10, 10) - 54 * np.sin(t * 3.1)), (470 - 180 * t, 250 + 60 * t), (372 - 64 * t + rng.uniform(-8, 8), 330 + 80 * t),
               (356 - 30 * t, 470 + 30 * t), (372 - 50 * t + rng.uniform(-10, 10), 620 + 70 * t)]), rng.uniform(1.6, 3.4), FROST, rng.uniform(.10, .34), 100 + i, taper=(.3, .5))
for i, p in enumerate([[(548, 232), (470, 196), (390, 196), (322, 240), (296, 310)], [(560, 258), (486, 222), (404, 220), (340, 262), (310, 330)]]): draw(head(p), 5 - i, FROST, .62 - .2 * i, 140 + i, taper=(.35, .45))
draw(head([(300, 190), (290, 140), (320, 100), (372, 86), (420, 102)]), 5, FROST, .7, 165, taper=(.3, .4))
for i, (p, w) in enumerate([([(528, 286), (560, 380), (548, 480), (566, 600), (540, 700)], 5), ([(520, 300), (530, 420), (514, 540), (530, 660)], 4), ([(318, 470), (286, 560), (300, 660), (256, 770)], 9),
                            ([(340, 520), (330, 620), (352, 720), (330, 830)], 8), ([(276, 420), (246, 500), (262, 590), (206, 690)], 6), ([(356, 600), (380, 700), (372, 800), (400, 880)], 6)]):
    draw(head(p), w + 3, INK * .3, .96, 170 + i, taper=(.1, .6))
    draw(head(np.asarray(p) + [2.5, 0]), 1.8, FROST, .42, 180 + i, taper=(.3, .6))

# 侧脸：印上的光勾出一道，轻重不匀
for i, (a, b, w, c, k, t) in enumerate([(24, 150, 3.6, SILVER * .55 + FROST * .5, .9, (.35, .2)), (140, 215, 3.0, SILVER * .55 + FROST * .5, .9, (.2, .3)), (205, 285, 3.4, SILVER * .6 + FROST * .35, .75, (.25, .6))]): draw(face[a:b], w, c, k, 188 + i, taper=t, rough=.5)
light(soft(stroke(face[40:262], 9, taper=(.2, .3)), 7) * FACE, .30)
for i, (p, w, a) in enumerate([([(566, 352), (580, 360), (594, 360)], 3.5, .9), ([(560, 386), (576, 394), (590, 392)], 5, .95), ([(600, 505), (584, 508), (574, 506)], 3, .85)]): draw(head(p), w, INK * .25, a, 191 + i)
draw([(498, 612), (506, 655), (532, 700), (588, 740)], 3.5, SILVER, .5, 195)

# 挽发的笔，中段藏在发髻里
p0, p1 = head([(222, 258)])[0], head([(520, 34)])[0]
long = np.linalg.norm(p1 - p0)
d = (p1 - p0) / long
n = np.array([-d[1], d[0]])


def bar(a, b, w): return area([p0 + d * long * a + n * w / 2, p0 + d * long * b + n * w / 2, p0 + d * long * b - n * w / 2, p0 + d * long * a - n * w / 2])


put(soft(bar(0, .8, 16), 4), INK * .3, .8)
for a, b, w, c, k in [(0, .8, 16, (.30, .27, .22), 1), (0, .8, 4, FROST, .5), (.78, .84, 20, BRONZE * .9, 1), (0, .02, 15, BRONZE, 1)]: put(bar(a, b, w), c, k)
tip = area(np.vstack([curve([p0 + d * long * a + n * w for a, w in ((.84, 10), (.93, 13), (1.05, 1))], 40), curve([p0 + d * long * a - n * w for a, w in ((1.05, 1), (.93, 13), (.84, 10))], 40)]))
put(tip, (.62, .61, .58))
put(tip * np.clip(((X - p0[0]) * d[0] + (Y - p0[1]) * d[1] - long * .92) / 12, 0, 1), INK * .3)
tone(area(curve(head([(322, 206), (312, 150), (344, 112), (398, 112), (424, 150), (410, 196), (366, 216)]), 120, True)), .03, .05)
for i, (p, w, a) in enumerate([([(304, 190), (330, 168), (372, 158), (424, 164)], 5, .5), ([(300, 170), (336, 140), (388, 132), (436, 150)], 4, .42), ([(316, 140), (350, 112), (396, 110), (428, 130)], 4, .5),
                               ([(330, 214), (368, 190), (410, 186), (436, 182)], 4, .34), ([(312, 152), (344, 126), (392, 120), (432, 140)], 2, .3), ([(302, 182), (334, 154), (380, 146), (430, 158)], 2, .28)]): draw(head(p), w, FROST, a, 200 + i, taper=(.35, .45))

# 圆印：暗铜，一圈银青刻线
light(np.exp(-((X - SEAL[0]) ** 2 + (Y - SEAL[1]) ** 2) / (2 * 88 ** 2)), .42)
put(area(disc(84, 7, 8)), BRONZE * .34)
top = area(disc(82))
put(top, BRONZE * .95)
img = img * (1 - top[..., None]) + img * (.55 + .8 * np.clip(.55 - ((X - SEAL[0]) * .5 + (Y - SEAL[1]) * .8) / 150, 0, 1))[..., None] * top[..., None]
for r, w, c, a, far in [(82, 6, INK * .6, .9, 0), (70, 9, SILVER * .9, .5, 5), (68, 4, SILVER * 1.1, 1, 0), (44, 4, INK * .9, .85, 0), (40, 2.5, BRONZE * 1.6, .8, 0)]:
    k = np.clip(area(disc(r)) - area(disc(r - w)), 0, 1)
    put(soft(k, far) if far else k, c, a)
for i in range(24):
    p = [disc(r)[round(i * 159 / 24)] for r in (50, 60)]
    put(stroke([p[0], (p[0] + p[1]) / 2, p[1]], 4, taper=(.01, .01), n=12), SILVER if i % 3 == 0 else INK * .8, .9)
for r, dx, dy, k in [(22, -2, -3, .55), (15, -5, -6, 1.35)]: put(area(disc(r, dx, dy)), BRONZE * k)
thumb = area(curve(hand([(760, 836), (748, 800), (742, 764), (752, 738), (766, 734), (776, 748), (778, 778), (792, 808)]), 80))      # 拇指压在印前
tone(thumb, .16, .24)
light(thumb * glow, .25)
draw(hand([(752, 812), (744, 776), (748, 746), (762, 732), (776, 746), (780, 780), (790, 806)]), 4.2, INK * .3, .95, 210)
draw(hand([(764, 737), (773, 748), (776, 772)]), 3, SILVER * 1.05, .85, 211)
light(soft(np.clip(area(disc(70)) - area(disc(64)), 0, 1), 9), .5)

# 左边甩几点墨，肩上一道背光
for _ in range(26):
    x, y, r = rng.normal(118, 46), rng.normal(470, 70), rng.uniform(1.5, 3.5) ** (2.1 if rng.random() < .25 else 1)
    a = np.linspace(0, 2 * np.pi, 18)
    put(area(np.c_[x + r * 1.1 * np.cos(a), y + r * np.sin(a)]) * (1 - WHO), INK * .6, .85)
draw(back[8:104], 7, FROST, .55, 220, taper=(.25, .4), rough=.6)
draw(front[92:], 4, FROST, .35, 221, taper=(.3, .3), rough=.6)
cv2.imwrite(sys.argv[1], (np.clip(img, 0, 1) * 255).astype(np.uint8)[..., ::-1])
