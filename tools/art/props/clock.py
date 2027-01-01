"""漏壶：铜壶盖着木盖，刻箭从盖心穿出来，壶嘴往盏里滴水"""
import math
from kit import *
scene(az=-28, el=19, span=3.10, look=(-0.10, 0, 1.36), line=3.2)
brz = mat("brz", lin("8c7244"), lin("4a3a20"), lin("d6b878"), rough=0.36, metal=0.5, scale=3.4, bump=0.10, wear=0.75)
deep = mat("deep", lin("5a4a30"), lin("32291b"), lin("947c50"), rough=0.5, metal=0.4, scale=4, bump=0.10, wear=0.6)
jade = mat("jade", lin("4d8d78"), lin("2b594c"), lin("8fcab4"), rough=0.6, scale=5, bump=0.2, wear=0.4)
wood = mat("wood", lin("7d5232"), lin("4b2f1c"), lin("b37f52"), rough=0.6, scale=2.4, stretch=(7, 0.8, 7), bump=0.25)
bamboo = mat("bamboo", lin("cdb27a"), lin("9a8150"), lin("eddcae"), rough=0.6, scale=5, stretch=(9, 9, 0.6), bump=0.12, wear=0.4)
ink = mat("ink", lin("20242c"), rough=0.6, bump=0, wear=0)
pale = mat("pale", lin("d9d2bd"), rough=0.6, bump=0.03, wear=0)
cy = mat("cy", lin("49c7d6"), rough=0.4, glow=1.3, bump=0, wear=0)
water = mat("water", lin("7fe0ea"), lin("49c7d6"), lin("d8fbff"), rough=0.1, glow=0.9, scale=3, bump=0, wear=0)
red = mat("red", lin("b5262c"), lin("7a171d"), lin("e26a62"), rough=0.5, scale=5, bump=0.04)
R, Z0, Z1 = 0.66, 0.34, 1.72
# 壶身：直筒，上下各一道宽箍
lathe([(0.50, Z0 - 0.04), (R - 0.02, Z0), (R, Z0 + 0.06), (R, Z1 - 0.06), (R + 0.03, Z1), (R + 0.03, Z1 + 0.05), (R - 0.05, Z1 + 0.05), (R - 0.05, Z1 - 0.02), (0, Z1 - 0.02)], brz)
for z, h in ((Z0 + 0.14, 0.13), (Z1 - 0.16, 0.15)):
    lathe([(R, z - h / 2), (R + 0.035, z - h / 2), (R + 0.035, z + h / 2), (R, z + h / 2)], deep)
# 箍上的乳钉
for z, k in ((Z0 + 0.14, 22), (Z1 - 0.16, 22)):
    for i in range(k):
        a = 2 * math.pi * i / k
        disc(((R + 0.038) * math.cos(a), (R + 0.038) * math.sin(a), z), 0.030, 0.026, brz, rot=(0, math.pi / 2, a), seg=16, bevel=0.010, outline=False)
# 三足
for a in (-150, -30, 90):
    c, s = math.cos(math.radians(a + 28)), math.sin(math.radians(a + 28))
    tube([(0.50 * c, 0.50 * s, Z0 + 0.02), (0.62 * c, 0.62 * s, 0.24), (0.60 * c, 0.60 * s, 0.10)], 0.095, brz, kind="NURBS")
    disc((0.60 * c, 0.60 * s, 0.05), 0.12, 0.10, deep, seg=32, bevel=0.03)
# 木盖：两层，中间开孔
disc((0, 0, Z1 + 0.08), R + 0.06, 0.09, wood, bevel=0.02)
disc((0, 0, Z1 + 0.15), 0.40, 0.07, wood, bevel=0.02)
box((0, 0, Z1 + 0.20), (0.27, 0.27, 0.05), deep, 0.012)
# 刻箭：竹片，一侧刻度，红线标着子时
ah = 0.80
box((0, 0, Z1 + 0.20 + ah / 2), (0.20, 0.06, ah), bamboo, 0.012)
mesh("tip", [(-0.10, -0.03, Z1 + 0.20 + ah), (0.10, -0.03, Z1 + 0.20 + ah), (0.10, 0.03, Z1 + 0.20 + ah), (-0.10, 0.03, Z1 + 0.20 + ah), (0, -0.03, Z1 + 0.34 + ah), (0, 0.03, Z1 + 0.34 + ah)],
     [(0, 1, 4), (2, 3, 5), (1, 2, 5, 4), (3, 0, 4, 5)], bamboo)
for i in range(9):
    l = 0.20 if i == 5 else 0.115 if i % 2 == 0 else 0.07
    box((0.10 - l / 2, -0.032, Z1 + 0.32 + i * 0.080), (l, 0.008, 0.030 if i == 5 else 0.018), red if i == 5 else ink, 0)
# 两侧的铺首衔环
for s in (-1, 1):
    a = math.radians(-62 + s * 72)
    x, y = (R + 0.05) * math.cos(a), (R + 0.05) * math.sin(a)
    disc((x, y, 1.22), 0.105, 0.07, deep, rot=(0, math.pi / 2, a), seg=32, bevel=0.02)
    t = Vector((-math.sin(a), math.cos(a), 0))
    n = Vector((math.cos(a), math.sin(a), 0))
    c = Vector((x, y, 1.08)) + n * 0.06
    tube([c + t * 0.135 * math.cos(q) + Vector((0, 0, 0.135 * math.sin(q))) for q in [2 * math.pi * i / 32 for i in range(32)]], 0.027, brz, closed=True)
# 正面的太极牌
g = math.radians(28)
e = empty(((R + 0.0) * math.sin(g), -(R + 0.0) * math.cos(g), 1.06), (math.pi / 2, 0, g))
disc((0, 0, 0.01), 0.235, 0.05, deep, e)
Q = 0.170
disc((0, 0, 0.041), Q, 0.012, pale, e, bevel=0)
pts = [(Q * math.cos(math.pi / 2 + math.pi * i / 40), Q * math.sin(math.pi / 2 + math.pi * i / 40)) for i in range(41)]
pts += [(Q / 2 * math.cos(-math.pi / 2 + math.pi * i / 30), -Q / 2 + Q / 2 * math.sin(-math.pi / 2 + math.pi * i / 30)) for i in range(1, 31)]
pts += [(-Q / 2 * math.cos(-math.pi / 2 + math.pi * i / 30), Q / 2 + Q / 2 * math.sin(-math.pi / 2 + math.pi * i / 30)) for i in range(1, 30)]
mesh("yin", [(x, y, 0.0485) for x, y in pts], [tuple(range(len(pts)))], ink, e)
disc((0, Q / 2, 0.0495), 0.027, 0.004, ink, e, bevel=0, seg=24)
disc((0, -Q / 2, 0.0505), 0.027, 0.004, pale, e, bevel=0, seg=24)


def line(ps):
    """贴着壶身的走线：角度和高度"""
    fine = []
    for (a0, z0), (a1, z1) in zip(ps, ps[1:]): fine += [(a0 + (a1 - a0) * k / 8, z0 + (z1 - z0) * k / 8) for k in range(8)]
    fine.append(ps[-1])
    q = [((R + 0.010) * math.cos(math.radians(a - 62)), (R + 0.010) * math.sin(math.radians(a - 62)), z) for a, z in fine]
    tube(q, 0.012, cy, res=2)
    for k in (0, -1):
        x, y, z = q[k]
        disc((x, y, z), 0.027, 0.012, cy, rot=(0, math.pi / 2, math.atan2(y, x)), seg=20, bevel=0)
for s in (-1, 1):
    line([(s * 25, 1.16), (s * 36, 1.16), (s * 43, 1.30), (s * 50, 1.30)])
    line([(s * 25, 0.96), (s * 38, 0.96), (s * 46, 0.78), (s * 46, 0.66)])
line([(-8, 0.78), (-8, 0.68), (-16, 0.60)])
# 壶嘴，和接水的小盏
h = math.radians(-62 - 66)
n = Vector((math.cos(h), math.sin(h), 0))
a = n * (R - 0.02) + Vector((0, 0, 0.66))
tube([a, a + n * 0.16, a + n * 0.34 + Vector((0, 0, -0.035)), a + n * 0.42 + Vector((0, 0, -0.10))], 0.052, brz, kind="NURBS")
disc(tuple(n * (R + 0.02) + Vector((0, 0, 0.66))), 0.10, 0.05, deep, rot=(0, math.pi / 2, h), seg=32)
p = a + n * 0.43
for z, k in ((0.47, 0.040), (0.35, 0.030)):
    o = lathe([(0, -1.0), (0.62, -0.72), (0.92, -0.2), (0.80, 0.35), (0.34, 1.0), (0, 1.9)], water, seg=20, bevel=0, outline=False)
    o.location, o.scale = (p.x, p.y, z), (k, k, k)
c = empty((p.x, p.y, 0))
lathe([(0.13, 0.0), (0.15, 0.04), (0.10, 0.07), (0.22, 0.12), (0.285, 0.22), (0.295, 0.265), (0.265, 0.265), (0.25, 0.235), (0, 0.235)], jade, c, seg=48, bevel=0.008)
disc((0, 0, 0.242), 0.245, 0.006, water, c, seg=48, bevel=0, outline=False)
render()
