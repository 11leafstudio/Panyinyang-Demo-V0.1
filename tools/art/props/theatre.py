"""桥头戏台：石台、四柱、歇山顶、帷幕、一桌二椅，台下一地湿石板和几条空凳，长桥从左后方接过来。

出两张图：画面本身，和一张远近图（文件名加 _far，越远越白）。天、月、雾和灯的光晕由 make.py 叠上去。
"""
import math
from kit import *

W, H = PX, PX * 9 // 16
s = scene(line=1.5)
s.render.resolution_x, s.render.resolution_y = W, H
eye, aim = Vector((-9.2, -24.5, 2.5)), Vector((-2.35, 0, 3.72))
cam = s.camera
cam.data.type, cam.data.lens, cam.location = "PERSP", 44, eye
cam.rotation_euler = (aim - eye).to_track_quat("-Z", "Y").to_euler()
bg = s.world.node_tree.nodes["Background"].inputs
bg[0].default_value, bg[1].default_value = (0.30, 0.37, 0.43, 1), 0.36
for o, v, p, a in zip([o for o in s.collection.objects if o.type == "LIGHT"], ((-0.55, -0.72, 0.60), (-0.80, 0.42, 0.62)), (1.25, 4.6), (16, 3)):      # 左前补光，左后是月亮
    o.data.energy, o.data.angle, o.data.color = p, math.radians(a), (0.80, 0.92, 1.0)
    o.rotation_euler = (-Vector(v)).to_track_quat("-Z", "Y").to_euler()

stone = mat("stone", lin("5d666b"), lin("343b40"), lin("8d979b"), rough=0.75, scale=2.2, bump=0.35, wear=0.5)
wood = mat("wood", lin("4a3a31"), lin("261d1a"), lin("7b6252"), rough=0.6, scale=1.6, stretch=(3, 3, 0.7), bump=0.2, wear=0.5)
plank = mat("plank", lin("3a302b"), lin("1f1a18"), lin("5d4d43"), rough=0.7, scale=1.3, stretch=(6, 0.6, 1), bump=0.2, wear=0.3)
tile = mat("tile", lin("39434a"), lin("1b2126"), lin("6d7d86"), rough=0.55, scale=1.8, bump=0.2, wear=0.6)
pan = mat("pan", lin("1b2126"), lin("0f1317"), lin("2f3a41"), rough=0.7, scale=2.5, bump=0.1, wear=0)
ridge = mat("ridge", lin("414c53"), lin("20272c"), lin("7d8d95"), rough=0.6, scale=3, bump=0.2, wear=0.7)
cloth = mat("cloth", lin("8a1c24"), lin("430d13"), lin("c73a42"), rough=0.95, scale=1.4, bump=0.1, wear=0)
drape = mat("drape", lin("6d1219"), lin("35090e"), lin("a32730"), rough=0.95, scale=1.4, bump=0.1, wear=0)
lamp = mat("lamp", lin("ff4630"), lin("e82c22"), lin("ff8a5c"), rough=1.0, glow=1.7, scale=1.5, bump=0, wear=0)
red = mat("red", lin("a31c24"), lin("6a1017"), lin("d2454c"), rough=0.7, bump=0, wear=0)
pale = mat("pale", lin("d8d2c0"), rough=0.7, glow=0.35, bump=0, wear=0)
ink = mat("ink", lin("14171c"), rough=0.7, bump=0, wear=0)
white = mat("white", lin("dfeaee"), rough=0.5, glow=0.6, bump=0, wear=0)
hot = mat("hot", lin("ff4a44"), rough=0.5, glow=1.3, bump=0, wear=0)
far = mat("farstone", lin("56616a"), lin("414b53"), lin("77838b"), rough=0.95, scale=0.8, bump=0, wear=0)


def light(at, power, color=(1.0, 0.22, 0.10), r=0.25):
    o = bpy.data.objects.new("lamp", bpy.data.lights.new("lamp", "POINT"))
    o.data.energy, o.data.color, o.data.shadow_soft_size = power, color, r
    o.location = at
    s.collection.objects.link(o)


def grid(fn, n, k, m, outline=True, thick=0.0):
    """参数曲面：fn(u, v) 给出一点，u、v 都从 0 到 1"""
    v = [fn(i / n, j / k) for j in range(k + 1) for i in range(n + 1)]
    f = [(j * (n + 1) + i, j * (n + 1) + i + 1, (j + 1) * (n + 1) + i + 1, (j + 1) * (n + 1) + i) for j in range(k) for i in range(n)]
    o = mesh("grid", v, f, m, outline=outline)
    for p in o.data.polygons: p.use_smooth = True
    if thick:
        t = o.modifiers.new("t", "SOLIDIFY")
        t.thickness = thick
    return o


# ---------- 石台 ----------
TOP = 1.35
box((0, 3.0, 0.14), (10.5, 8.5, 0.28), stone, 0.04)
box((0, 3.0, 0.72), (9.8, 7.8, 0.95), stone, 0.03)
box((0, 3.0, TOP - 0.09), (10.3, 8.3, 0.18), stone, 0.04)
for i in range(7): box((-4.8 + 1.6 * i, -0.95, 0.72), (0.26, 0.14, 0.95), stone, 0.02)
for i in range(6): box((-4.0 + 1.6 * i, -0.92, 0.72), (1.05, 0.06, 0.58), stone, 0.05)
for i in range(6): box((-4.95, -0.8 + 1.5 * i, 0.72), (0.14, 0.26, 0.95), stone, 0.02)
for i in range(5): box((-4.92, -0.05 + 1.5 * i, 0.72), (0.06, 0.95, 0.58), stone, 0.05)
box((0, 3.0, TOP + 0.01), (9.6, 7.4, 0.04), plank, 0)


def rail(a, b, n):
    """石栏：望柱顶着圆头，中间一道扶手、一块透空栏板"""
    a, b = Vector(a), Vector(b)
    turn = math.atan2((b - a).y, (b - a).x)
    for i in range(n + 1):
        p = a.lerp(b, i / n)
        box(p + Vector((0, 0, 0.40)), (0.17, 0.17, 0.80), stone, 0.02)
        o = lathe([(0.0, 0.80), (0.085, 0.80), (0.07, 0.86), (0.115, 0.92), (0.115, 1.00), (0.05, 1.09), (0, 1.10)], stone, seg=20, bevel=0)
        o.location = p
        if i == n: break
        q, l = a.lerp(b, (i + 0.5) / n), (b - a).length / n
        box(q + Vector((0, 0, 0.64)), (l, 0.11, 0.10), stone, 0.02, rot=(0, 0, turn))
        box(q + Vector((0, 0, 0.22)), (l, 0.08, 0.30), stone, 0.02, rot=(0, 0, turn))
        for k in (-0.25, 0.25): box(q + Vector((math.cos(turn) * l * k, math.sin(turn) * l * k, 0.50)), (0.12, 0.08, 0.20), stone, 0.02, rot=(0, 0, turn))


rail((-4.95, -0.95, TOP), (-1.55, -0.95, TOP), 2)
rail((1.55, -0.95, TOP), (4.95, -0.95, TOP), 2)
rail((-4.95, 2.6, TOP), (-4.95, 6.9, TOP), 3)
for i in range(5): box((0, -1.15 - 0.34 * i, (TOP - 0.27 * i) / 2 - 0.10), (2.9, 0.36, TOP - 0.27 * i - 0.06), stone, 0.02)      # 正面的台阶
for k in (-1, 1):
    mesh("side", [(k * 1.45 + d, y, z) for d in (-0.13, 0.13) for y, z in ((-0.95, 0), (-0.95, TOP + 0.05), (-1.15, TOP + 0.05), (-2.85, 0.24), (-2.85, 0))],
         [(0, 1, 2, 3, 4), (9, 8, 7, 6, 5), (0, 5, 6, 1), (1, 6, 7, 2), (2, 7, 8, 3), (3, 8, 9, 4)], stone)

# ---------- 柱、梁、斗栱 ----------
CAP = TOP + 3.75
for x in (-4.1, 4.1):
    for y in (0, 2.7, 5.4):
        o = lathe([(0.36, 0), (0.40, 0.10), (0.38, 0.24), (0.27, 0.30), (0.215, 0.32), (0.205, 3.75), (0, 3.75)], wood, seg=40, bevel=0)
        o.location = (x, y, TOP)
for z, h, t in ((CAP - 0.16, 0.34, 0.26), (CAP - 0.86, 0.17, 0.16)):
    box((0, 0, z), (8.9, t, h), wood, 0.02)
    for x in (-4.1, 4.1): box((x, 2.7, z), (t, 6.1, h), wood, 0.02)
for i in range(21):          # 两道梁之间的棂格
    x = -3.8 + 0.38 * i
    box((x, 0, CAP - 0.55), (0.045, 0.05, 0.46), wood, 0)
    if i % 2 == 0 and i < 20: box((x + 0.19, 0, CAP - 0.55), (0.24, 0.05, 0.22), wood, 0.01)
for i in range(13): box((-4.1, 0.35 + 0.40 * i, CAP - 0.55), (0.05, 0.045, 0.46), wood, 0)
for k in (-1, 1):            # 柱头两侧的雀替
    for j in range(4): box((k * (3.78 - 0.17 * j), 0, CAP - 1.03 - 0.075 * (3 - j)), (0.19, 0.09, 0.16 + 0.15 * (3 - j)), wood, 0.02)
box((0, 2.7, CAP + 0.08), (9.2, 6.4, 0.14), wood, 0.02)


def bracket(x, y, turn):
    e = empty((x, y, CAP + 0.15), (0, 0, turn))
    for k, (sx, sy, sz) in enumerate(((0.24, 0.26, 0.15), (0.15, 0.72, 0.13), (0.62, 0.15, 0.13), (0.15, 1.15, 0.13))):
        box((0, -0.10 - sy * 0.34, 0.08 + 0.145 * k), (sx, sy, sz), wood, 0.015, e)
    for d in (-0.25, 0, 0.25): box((d, -0.34, 0.60), (0.15, 0.17, 0.11), wood, 0.015, e)


for i in range(9): bracket(-4.1 + 1.025 * i, 0, 0)
for i in range(1, 7): bracket(-4.1, 0.9 * i, -math.pi / 2)

# ---------- 歇山顶 ----------
EAVE, RIDGE, CUT, FX, GX = CAP + 0.72, CAP + 3.45, 0.42, 6.1, 4.65
MID, DEEP = 2.7, 4.7


def rise(v): return EAVE + (RIDGE - EAVE) * (0.42 * v + 0.58 * v * v)
def hip(v): return FX - (FX - GX) * min(1.0, v / CUT) ** 0.9


def lift(t, v):
    """翼角起翘：越靠近角越往上翘、往外挑。t 是沿檐口离正中多远，0 到 1"""
    k = max(0.0, (t - 0.50) / 0.50) ** 2.3 * max(0.0, 1 - v / CUT) ** 1.3
    return 0.85 * k, 0.42 * k


def front(x, v, back=False):
    up, out = lift(abs(x) / FX, v)
    y = DEEP * (1 - v) + out
    return Vector((x, MID + y if back else MID - y, rise(v) + up))


def side(y, v):
    """左侧的披檐，y 是离进深正中多远"""
    up, out = lift(abs(y) / DEEP, v)
    return Vector((-hip(v) - out, MID + y, rise(v) + up))


def span(v): return DEEP * (1 - v)


grid(lambda u, v: front((2 * u - 1) * (hip(v) if v < CUT else GX + 0.25), v), 60, 30, pan, outline=False)
grid(lambda u, v: side((2 * u - 1) * span(v * CUT), v * CUT), 40, 12, pan, outline=False)
n = 23
for i in range(-n, n + 1):   # 正面的瓦垄，到戗脊或者正脊为止
    x = i * (FX - 0.06) / n
    top = 1.0 if abs(x) <= GX else CUT * ((FX - abs(x)) / (FX - GX)) ** (1 / 0.9)
    tube([front(x, top * k / 16) + Vector((0, 0, 0.03)) for k in range(17)], 0.078, tile, res=2)
    p = front(x, 0)
    disc(p + Vector((0, -0.05, 0.03)), 0.10, 0.06, tile, rot=(math.pi / 2, 0, 0), seg=18, bevel=0.01)
n = 17
for i in range(-n, n + 1):   # 左侧披檐的瓦垄
    y = i * (DEEP - 0.06) / n
    top = min(CUT, 1 - abs(y) / DEEP)
    tube([side(y, top * k / 10) + Vector((0, 0, 0.03)) for k in range(11)], 0.078, tile, res=2)
    disc(side(y, 0) + Vector((-0.05, 0, 0.03)), 0.10, 0.06, tile, rot=(0, math.pi / 2, 0), seg=18, bevel=0.01)
# 檐口、椽子、望板
edge = [front(-FX + 2 * FX * k / 60, 0) for k in range(61)]
left = [side(DEEP - 2 * DEEP * k / 40, 0) for k in range(41)]
for path in (edge, left):
    tube([p - Vector((0, 0, 0.09)) for p in path], 0.055, wood, res=2)
    tube([p - Vector((0, 0, 0.20)) for p in path], 0.035, wood, res=2)
grid(lambda u, v: front(-FX + 2 * FX * u, 0).lerp(Vector((-4.3 + 8.6 * u, -0.1, EAVE - 0.02)), v) - Vector((0, 0, 0.14)), 60, 4, plank, outline=False)
grid(lambda u, v: side(DEEP - 2 * DEEP * u, 0).lerp(Vector((-4.2, MID + 3.0 - 6.0 * u, EAVE - 0.02)), v) - Vector((0, 0, 0.14)), 40, 4, plank, outline=False)
for i in range(41):
    u = (i + 0.5) / 41
    a, b = front(-FX + 2 * FX * u, 0) - Vector((0, -0.06, 0.17)), Vector((-4.3 + 8.6 * u, -0.1, EAVE - 0.10))
    tube([a, a.lerp(b, 0.9)], 0.045, wood, res=2)
for i in range(29):
    u = (i + 0.5) / 29
    a, b = side(DEEP - 2 * DEEP * u, 0) - Vector((-0.06, 0, 0.17)), Vector((-4.2, MID + 3.0 - 6.0 * u, EAVE - 0.10))
    tube([a, a.lerp(b, 0.9)], 0.045, wood, res=2)
# 山花：左侧露出来的三角，镶博风板
g = [Vector((-GX + 0.12, MID - DEEP * (1 - v), rise(v))) for v in [CUT + (1 - CUT) * k / 10 for k in range(11)]]
g += [Vector((p.x, 2 * MID - p.y, p.z)) for p in reversed(g[:-1])]
mesh("gable", g, [tuple(range(len(g)))], wood)
tube([p + Vector((-0.30, 0, -0.14)) for p in g], 0.10, wood, res=2)
lathe([(0, -0.62), (0.05, -0.55), (0.16, -0.36), (0.10, -0.20), (0.13, -0.06), (0, 0)], wood, seg=16, bevel=0).location = (-GX - 0.20, MID, RIDGE - 0.30)
# 脊：正脊两头微翘，垂脊、戗脊一路落到翼角再挑起来
grid(lambda u, v: Vector(((2 * u - 1) * (GX + 0.28), MID - 0.13, RIDGE - 0.05 + 0.50 * v + 0.30 * abs(2 * u - 1) ** 4)), 40, 3, ridge, thick=0.26)
for z, r in ((0.02, 0.10), (0.48, 0.085)): tube([Vector(((2 * k / 30 - 1) * (GX + 0.30), MID - 0.02, RIDGE + z + 0.30 * abs(2 * k / 30 - 1) ** 4)) for k in range(31)], r, ridge, res=3)
for k in (-1, 1):            # 鸱吻
    c = Vector((k * (GX + 0.16), MID, RIDGE + 0.66))
    tube([c + Vector((-k * (0.52 - 0.10 * t) * math.cos(t) * 0.9, 0, 0.62 * math.sin(t) * (1 - 0.05 * t))) for t in [0.15 * i - 0.3 for i in range(24)]], 0.125, ridge, kind="NURBS", res=3)
    lathe([(0, 0), (0.16, 0.02), (0.10, 0.16), (0.05, 0.42), (0, 0.5)], ridge, seg=16, bevel=0).location = c + Vector((-k * 0.1, 0, 0.55))
o = lathe([(0.24, 0), (0.26, 0.10), (0.13, 0.18), (0.20, 0.30), (0.24, 0.44), (0.16, 0.60), (0.05, 0.70), (0.03, 0.95), (0, 1.0)], ridge, seg=28, bevel=0)
o.location = (0, MID - 0.02, RIDGE + 0.42)
for k in (-1, 1):
    down = [front(k * (GX + 0.10), 1 - (1 - CUT) * i / 10) + Vector((0, 0, 0.13)) for i in range(11)]
    tube(down, 0.135, ridge, res=3)
    tube([p + Vector((0, 0, 0.15)) for p in down], 0.07, ridge, res=2)
    q = [front(k * hip(CUT * (1 - i / 10)), CUT * (1 - i / 10)) + Vector((0, 0, 0.13)) for i in range(11)]
    tip = q[-1] + Vector((k * 0.30, -0.22, 0.26)), q[-1] + Vector((k * 0.46, -0.34, 0.74))
    o = tube(q + list(tip), 0.125, ridge, res=3)
    o.data.splines[0].points[-1].radius = 0.35
    o.data.splines[0].points[-2].radius = 0.75
    for i in (6, 7, 8): lathe([(0, 0), (0.085, 0.02), (0.06, 0.14), (0.075, 0.22), (0, 0.32)], ridge, seg=12, bevel=0).location = q[i] + Vector((0, 0, 0.10))
    for z, r in ((CUT, 0.20),): lathe([(0, 0), (0.15, 0.02), (0.12, 0.22), (0.05, 0.40), (0, 0.46)], ridge, seg=14, bevel=0).location = q[0] + Vector((0, -0.05, 0.05))
q = [side(span(CUT * (1 - i / 10)), CUT * (1 - i / 10)) + Vector((0, 0, 0.13)) for i in range(11)]     # 左后角的戗脊
tube(q + [q[-1] + Vector((-0.30, 0.22, 0.26)), q[-1] + Vector((-0.46, 0.34, 0.74))], 0.12, ridge, res=3)

# ---------- 台上：后壁、画幕、上下场门、帷幕、一桌二椅 ----------
box((0, 5.5, TOP + 1.9), (8.2, 0.12, 3.8), plank, 0)
for i in range(18): box((-4.0 + 0.47 * i, 5.42, TOP + 1.9), (0.04, 0.04, 3.8), ink, 0)
o = mesh("screen", [(-1.85, 5.36, TOP + 0.55), (1.85, 5.36, TOP + 0.55), (1.85, 5.36, TOP + 3.05), (-1.85, 5.36, TOP + 3.05)], [(0, 1, 2, 3)], image_mat("screen", TEX + "/t_moon.png"))
uv = o.data.uv_layers.new()
for l, c in zip(uv.data, ((0, 0), (1, 0), (1, 1), (0, 1))): l.uv = c
for a, b in (((0, TOP + 3.12), (4.0, 0.16)), ((0, TOP + 0.48), (4.0, 0.16)), ((-1.93, TOP + 1.8), (0.16, 2.8)), ((1.93, TOP + 1.8), (0.16, 2.8))): box((a[0], 5.32, a[1]), (b[0], 0.10, b[1]), wood, 0.02)


def curtain(x0, x1, top, low, y, m, folds, tie=None, amp=0.07):
    """一幅布：folds 道褶，tie 是束起来的高度（0 到 1，从上往下）和束向哪一边"""
    def fn(u, v):
        w = 1.0 if tie is None else 1 - 0.66 * math.exp(-((v - tie[0]) / 0.20) ** 2)
        a = u * w if tie is None or tie[1] < 0 else 1 - (1 - u) * w
        d = amp * math.sin(u * folds * 2 * math.pi) * (0.5 + 0.5 * v) + 0.02 * math.sin(u * 31 + v * 5)
        return Vector((x0 + (x1 - x0) * a, y + d, top + (low - top) * v))
    return grid(fn, folds * 10, 24, m, outline=True, thick=0.02)


for k, word in ((-1, "出将"), (1, "入相")):
    box((k * 3.0, 5.36, TOP + 2.55), (1.55, 0.10, 0.50), ink, 0.02)
    text(word, FONT, 0.46, 0.01, pale, (k * 3.0, 5.29, TOP + 2.55), (math.pi / 2, 0, 0), outline=False)
    curtain(k * 3.0 - 0.60, k * 3.0 + 0.60, TOP + 2.28, TOP + 0.25, 5.28, drape, 5)
curtain(-3.92, -2.30, CAP - 0.95, TOP + 0.06, 0.55, cloth, 6, (0.60, -1))
curtain(2.30, 3.92, CAP - 0.95, TOP + 0.06, 0.55, cloth, 6, (0.60, 1))
grid(lambda u, v: Vector((-3.9 + 7.8 * u, 0.36 + 0.05 * math.sin(u * 26 * 2 * math.pi), CAP - 0.93 - (0.42 + 0.20 * abs(math.sin(u * 6 * math.pi))) * v)), 260, 6, cloth, thick=0.02)
tube([Vector((-3.9 + 7.8 * k / 120, 0.32, CAP - 0.95 - 0.42 - 0.20 * abs(math.sin(k / 120 * 6 * math.pi)))) for k in range(121)], 0.022, pale, outline=False)
for x in (-3.72, 3.72): tube([Vector((x + 0.28 * math.cos(a), 0.55 + 0.14 * math.sin(a), TOP + 1.18)) for a in [math.pi * i / 8 for i in range(17)]], 0.035, pale, res=2)
# 一桌二椅
box((0, 3.0, TOP + 0.82), (1.30, 0.75, 0.07), wood, 0.02)
grid(lambda u, v: Vector((-0.66 + 1.32 * u, 2.60 + 0.03 * math.sin(u * 5 * 2 * math.pi) * v, TOP + 0.86 - 0.80 * v)), 50, 8, cloth, thick=0.02)
for k in (-1, 1):
    box((k * 1.30, 3.05, TOP + 0.48), (0.52, 0.50, 0.06), wood, 0.02)
    for dx in (-0.22, 0.22):
        for dy in (-0.21, 0.21): box((k * 1.30 + dx, 3.05 + dy, TOP + (0.24 if dy < 0 else 0.56)), (0.055, 0.055, 0.48 if dy < 0 else 1.12), wood, 0.01)
    box((k * 1.30, 3.26, TOP + 0.98), (0.50, 0.05, 0.22), wood, 0.01)
    curtain(k * 1.30 - 0.24, k * 1.30 + 0.24, TOP + 0.96, TOP + 0.52, 3.20, drape, 2, amp=0.02)
# 台口悬着一张没有五官的脸，四根红线提着
def face(u, v):
    """半张面壳：眉弓、眼窝、鼻梁只有起伏，没有开口"""
    a, b = (u - 0.5) * math.pi * 0.96, (v - 0.5) * math.pi
    x, z, y = math.sin(a) * math.cos(b), math.sin(b), -math.cos(a) * math.cos(b)
    g = lambda cx, cz, sx, sz: math.exp(-((x - cx) / sx) ** 2 - ((z - cz) / sz) ** 2)
    y -= 0.13 * g(0, -0.10, 0.15, 0.28) - 0.20 * (g(-0.34, 0.12, 0.22, 0.15) + g(0.34, 0.12, 0.22, 0.15)) + 0.04 * g(0, -0.52, 0.22, 0.09)
    return Vector((0.05 + x * (0.40 - 0.10 * max(0, -z) ** 1.6), -0.10 + y * 0.30, TOP + 1.48 + z * 0.56))


china = mat("china", lin("dfe3e2"), lin("b4bcbe"), lin("f6f7f4"), rough=0.35, scale=2, bump=0.02, wear=0)
grid(face, 48, 48, china)
for u, v, x in ((0.16, 0.66, -1.95), (0.38, 0.88, -0.62), (0.62, 0.88, 0.72), (0.84, 0.66, 2.05)):
    p = face(u, v)
    tube([p, Vector((x, -0.44, CAP - 0.10))], 0.011, hot, outline=False, res=1)
    disc(p + Vector((0, -0.01, 0)), 0.022, 0.03, hot, rot=(math.pi / 2, 0, 0), seg=14, bevel=0, outline=False)
light((-1.3, -2.2, TOP + 2.0), 34, (0.75, 0.93, 1.0), 0.3)
# 匾
e = empty((0, -0.70, CAP + 0.14), (math.radians(-12), 0, 0))
box((0, 0, 0), (2.9, 0.10, 0.92), ink, 0.03, e)
for a, b in (((0, 0.44), (3.0, 0.11)), ((0, -0.44), (3.0, 0.11)), ((-1.45, 0), (0.11, 0.95)), ((1.45, 0), (0.11, 0.95))): box((a[0], -0.03, a[1]), (b[0], 0.16, b[1]), red, 0.02, e)
text("无面戏", FONT, 0.80, 0.02, pale, (0, -0.07, -0.02), (math.pi / 2, 0, 0), e, outline=False)
# 前柱上的一副联，亮着红光
for x, word in ((-4.1, "台上人唱台下事"), (4.1, "台下人听台上声")):
    box((x, -0.27, TOP + 2.0), (0.44, 0.06, 2.75), red, 0.02)
    for i, c in enumerate(word): text(c, FONT, 0.42, 0.005, hot, (x, -0.31, TOP + 3.12 - 0.375 * i), (math.pi / 2, 0, 0), outline=False)

# ---------- 灯 ----------
def lantern(at, k, power, drop=0.5):
    at = Vector(at)
    c = at - Vector((0, 0, drop + 0.42 * k))
    tube([at, c + Vector((0, 0, 0.42 * k))], 0.012, ink, outline=False, res=1)
    o = lathe([(0.13, -0.42), (0.27, -0.36), (0.33, -0.18), (0.345, 0), (0.33, 0.18), (0.27, 0.36), (0.13, 0.42)], lamp, seg=28, bevel=0)
    o.location, o.scale, o.visible_shadow = c, (k, k, k), False          # 灯在灯罩里面，罩子不挡光
    for z in (-0.43, 0.43): disc(c + Vector((0, 0, z * k)), 0.17 * k, 0.07 * k, ink, seg=24)
    for i in range(6):
        a = math.pi * 2 * i / 6 + 0.3
        tube([c + Vector((r * 1.02 * k * math.cos(a), r * 1.02 * k * math.sin(a), z * k)) for r, z in ((0.27, -0.36), (0.33, -0.18), (0.345, 0), (0.33, 0.18), (0.27, 0.36))], 0.010 * k, red, outline=False, res=1)
    tube([c - Vector((0, 0, 0.46 * k)), c - Vector((0, 0, 0.62 * k))], 0.020 * k, ink, res=1)
    tube([c - Vector((0, 0, 0.62 * k)), c - Vector((0, 0, 1.02 * k))], 0.045 * k, red, res=2)
    if power: light(c, power)


lantern(front(-5.55, 0) - Vector((0, 0, 0.1)), 1.15, 70, 0.35)
lantern(front(5.55, 0) - Vector((0, 0, 0.1)), 1.15, 70, 0.35)
lantern(side(3.9, 0) - Vector((0, 0, 0.1)), 1.0, 30, 0.35)
for x in (-2.55, -0.85, 0.85, 2.55): lantern((x, -0.30, CAP - 0.30), 0.72, 22, 0.15)
light((0, 2.2, CAP - 0.9), 170, (1.0, 0.62, 0.36), 0.8)        # 台上自己的灯
light((0, 4.4, TOP + 2.9), 40, (1.0, 0.70, 0.45), 0.6)

# ---------- 地面：湿石板 ----------
m = bpy.data.materials.new("wet")
m.use_nodes = True
nd, ln = m.node_tree.nodes, m.node_tree.links
b = nd["Principled BSDF"]
tc, br, nz = nd.new("ShaderNodeTexCoord"), nd.new("ShaderNodeTexBrick"), nd.new("ShaderNodeTexNoise")
br.inputs["Scale"].default_value = 1.0
br.inputs["Brick Width"].default_value, br.inputs["Row Height"].default_value = 1.7, 0.95
br.inputs["Mortar Size"].default_value = 0.045
br.inputs["Color1"].default_value, br.inputs["Color2"].default_value, br.inputs["Mortar"].default_value = (*lin("3e464b"), 1), (*lin("2c3338"), 1), (*lin("0c0f12"), 1)
ln.new(tc.outputs["Object"], br.inputs["Vector"])
ln.new(br.outputs["Color"], b.inputs["Base Color"])
nz.inputs["Scale"].default_value = 0.55
ln.new(tc.outputs["Object"], nz.inputs["Vector"])
rr = nd.new("ShaderNodeValToRGB")
rr.color_ramp.elements[0].position, rr.color_ramp.elements[0].color = 0.42, (0.10, 0.10, 0.10, 1)
rr.color_ramp.elements[1].position, rr.color_ramp.elements[1].color = 0.62, (0.55, 0.55, 0.55, 1)
ln.new(nz.outputs["Fac"], rr.inputs["Fac"])
ln.new(rr.outputs["Color"], b.inputs["Roughness"])
bp = nd.new("ShaderNodeBump")
bp.inputs["Strength"].default_value, bp.inputs["Distance"].default_value = 0.35, 0.03
bp.invert = True
ln.new(br.outputs["Fac"], bp.inputs["Height"])
ln.new(bp.outputs["Normal"], b.inputs["Normal"])
mesh("ground", [(-60, -20, 0), (60, -20, 0), (60, 9, 0), (-60, 9, 0)], [(0, 1, 2, 3)], m, outline=False)
mesh("river", [(-120, 9, -0.9), (120, 9, -0.9), (120, 140, -0.9), (-120, 140, -0.9)], [(0, 1, 2, 3)], mat("water", lin("2b343a"), lin("1d2429"), lin("3c4850"), rough=0.16, scale=1.2, stretch=(0.5, 2.5, 1), bump=0.5, wear=0), outline=False)
for x, y in ((-13.3, 22), (-14.3, 27), (-14.5, 37), (-7.6, 22), (-6.9, 27), (-7.5, 36)):       # 放下水的河灯
    o = lathe([(0, 0), (0.17, 0.02), (0.25, 0.14), (0.13, 0.11), (0.06, 0.22), (0, 0.25)], lamp, seg=10, bevel=0, outline=False)
    o.location = (x, y, -0.88)
# 地上的走线：从台阶两边往外走，左边白，右边红
for k, c in ((-1, white), (1, hot)):
    for i in range(3):
        d = 0.52 * i
        tube([(k * (x + d * 0.5), y - d, 0.006) for x, y in ((2.0, -3.3), (3.0, -4.3), (7.4, -4.3), (9.6, -6.5), (40, -6.5))], 0.011, c, outline=False, res=1)

# ---------- 台下的空凳 ----------
def bench(x, y, turn, over=False):
    e = empty((x, y, 0.56 if over else 0), (math.radians(172) if over else 0, 0, math.radians(turn)))
    box((0, 0, 0.50), (1.75, 0.30, 0.075), wood, 0.015, e)
    for dx in (-0.66, 0.66):
        for dy in (-1, 1): box((dx, dy * 0.13, 0.24), (0.07, 0.06, 0.50), wood, 0.01, e, rot=(dy * 0.18, 0, 0))
        box((dx, 0, 0.22), (0.045, 0.26, 0.045), wood, 0.005, e)


for q in ((-7.6, -4.4, 4), (-4.9, -5.9, -7), (-9.2, -6.6, 10), (-6.6, -8.2, 24, True), (3.9, -4.6, -4), (6.3, -5.6, 8), (4.2, -6.9, 3)): bench(*q)

# ---------- 长桥：从左后方一路接到台边 ----------
A, B, ARCH = Vector((-5.3, 5.2, 0)), Vector((-58, 62, 0)), 11
along = (B - A).normalized()
across = Vector((along.y, -along.x, 0)) * -1


def deck(t): return 1.45 + 2.6 * math.sin(math.pi * min(1.0, t * 1.25)) ** 1.2
def under(t):
    p = (t * ARCH) % 1.0
    a = (p - 0.14) / 0.72
    return -0.9 if not 0 < a < 1 else -0.9 + (deck(t) + 0.35) * math.sqrt(max(0.0, 1 - (2 * a - 1) ** 2)) ** 0.85


N = ARCH * 30
face = -across * 1.0
v, f = [], []
for i in range(N + 1):
    t = i / N
    p = A.lerp(B, t)
    u = under(t)
    v += [p + face + Vector((0, 0, deck(t))), p + face + Vector((0, 0, u)), p - face + Vector((0, 0, u)), p - face + Vector((0, 0, deck(t)))]
for i in range(N):
    a, c = 4 * i, 4 * i + 4
    f += [(a, a + 1, c + 1, c), (a + 1, a + 2, c + 2, c + 1), (a, c, c + 3, a + 3)]
mesh("bridge", v, f, far)
for z, r in ((0.05, 0.10), (0.62, 0.055), (0.95, 0.075)): tube([A.lerp(B, i / 160) + face + Vector((0, 0, deck(i / 160) + z)) for i in range(161)], r, far, res=2)
for i in range(62):
    t = i / 61
    p = A.lerp(B, t) + face
    box(p + Vector((0, 0, deck(t) + 0.55)), (0.20, 0.20, 1.15), far, 0.02)
    if i % 5 == 3:
        lathe([(0, -0.3), (0.24, -0.22), (0.30, 0), (0.24, 0.22), (0, 0.3)], lamp, seg=14, bevel=0, outline=False).location = p + Vector((0, 0, deck(t) + 1.55))
        if i < 24: light(p - across * -0.4 + Vector((0, 0, deck(t) + 1.5)), 40)
if len(sys.argv) > 6:             # 试样：只画一块，左、下、右、上
    s.render.use_border = True
    s.render.border_min_x, s.render.border_min_y, s.render.border_max_x, s.render.border_max_y = map(float, sys.argv[6].split(","))
render()

# 远近图：越远越白，留给后面上雾
m = bpy.data.materials.new("far")
m.use_nodes = True
nd, ln = m.node_tree.nodes, m.node_tree.links
cd, mr, em = nd.new("ShaderNodeCameraData"), nd.new("ShaderNodeMapRange"), nd.new("ShaderNodeEmission")
mr.inputs["From Min"].default_value, mr.inputs["From Max"].default_value = 12, 92
ln.new(cd.outputs["View Distance"], mr.inputs["Value"])
ln.new(mr.outputs["Result"], em.inputs["Color"])
ln.new(em.outputs["Emission"], nd["Material Output"].inputs["Surface"])
s.view_layers[0].material_override = m
s.render.use_freestyle = False
s.cycles.samples = 4
s.cycles.use_denoising = False
s.view_settings.view_transform = "Raw"
s.render.filepath = OUT[:-4] + "_far.png"
bpy.ops.render.render(write_still=True)
