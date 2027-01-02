"""半截香：三足铜炉盛着香灰，当中一炷烧到一半"""
import math
import random
from kit import *
scene(az=-24, el=22, span=3.05, look=(-0.03, 0, 1.24), line=3.2)
brz = mat("brz", lin("8f7142"), lin("4d3a1e"), lin("d9b673"), rough=0.36, metal=0.5, scale=4, bump=0.10, wear=0.75)
deep = mat("deep", lin("5c4a2f"), lin("33291a"), lin("94794c"), rough=0.5, metal=0.4, scale=4, bump=0.10, wear=0.6)
ash = mat("ash", lin("c3c2bd"), lin("8d8c89"), lin("edece6"), rough=0.95, scale=7, bump=0.6, wear=0.1)
stick = mat("stick", lin("9c5a34"), lin("6c3a20"), lin("cf8f5e"), rough=0.85, scale=20, bump=0.3, wear=0.2)
red = mat("red", lin("b5262c"), lin("7a171d"), lin("e26a62"), rough=0.5, scale=5, bump=0.04)
ember = mat("ember", lin("ff6a3a"), lin("ff4a2a"), lin("ffd08a"), rough=0.5, glow=3.2, scale=14, bump=0, wear=0)
smoke = mat("smoke", lin("a9c9d6"), lin("7fb2c6"), lin("d9eef4"), rough=0.9, glow=0.35, scale=2, bump=0, wear=0)
cy = mat("cy", lin("49c7d6"), rough=0.4, glow=1.3, bump=0, wear=0)
pale = mat("pale", lin("d9d2bd"), rough=0.6, bump=0.03, wear=0)
ink = mat("inkm", lin("20242c"), rough=0.5, bump=0, wear=0)
# 炉身：鼓腹、收颈、平沿
lathe([(0.34, 0.30), (0.58, 0.34), (0.78, 0.46), (0.86, 0.62), (0.83, 0.78), (0.71, 0.88), (0.71, 0.94), (0.83, 0.97), (0.86, 1.04), (0.83, 1.08), (0.69, 1.08), (0.67, 1.00), (0.0, 1.00)], brz)
tube([(0.855 * math.cos(a), 0.855 * math.sin(a), 0.62) for a in [2 * math.pi * i / 90 for i in range(90)]], 0.022, deep, closed=True)
# 三足：兽蹄形
for a in (-130, -10, 110):
    c, s = math.cos(math.radians(a - 24)), math.sin(math.radians(a - 24))
    tube([(0.56 * c, 0.56 * s, 0.40), (0.68 * c, 0.68 * s, 0.24), (0.66 * c, 0.66 * s, 0.10)], 0.115, brz, kind="NURBS")
    disc((0.66 * c, 0.66 * s, 0.05), 0.145, 0.10, deep, seg=32, bevel=0.03)
# 两只立耳
for s in (-1, 1):
    tube([(s * 0.77, -0.16, 1.05), (s * 0.87, -0.16, 1.25), (s * 0.87, 0.16, 1.25), (s * 0.77, 0.16, 1.05)], 0.050, brz)
# 炉灰：中间堆高
n, rings = 48, 9
v = [(0, 0, 1.16)]
r = random.Random(7)
for j in range(1, rings + 1):
    q = j / rings
    for i in range(n): v.append((0.675 * q * math.cos(2 * math.pi * i / n), 0.675 * q * math.sin(2 * math.pi * i / n), 1.045 + 0.115 * math.cos(q * math.pi / 2) ** 1.3 + (r.uniform(-0.012, 0.012) if j < rings else 0)))
f = [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)]
f += [(1 + (j - 1) * n + i, 1 + j * n + i, 1 + j * n + (i + 1) % n, 1 + (j - 1) * n + (i + 1) % n) for j in range(1, rings) for i in range(n)]
o = mesh("ash", v, f, ash, outline=False)
for p in o.data.polygons: p.use_smooth = True
# 当中一炷香，略斜，烧到一半；旁边两截早就灭了的香脚
def joss(x, y, lean, l, lit):
    d = Vector((math.sin(lean), 0.05, math.cos(lean))).normalized()
    a = Vector((x, y, 1.08))
    tube([a, a + d * l * 0.34], 0.036, red, res=3)
    tube([a + d * l * 0.30, a + d * l], 0.060, stick, res=4)
    if not lit:
        tube([a + d * l, a + d * (l + 0.05)], 0.054, ink, res=3)
        return
    b = a + d * l
    tube([b, b + d * 0.10], 0.064, ember, res=4, outline=False)
    c = curve([b + d * 0.09, b + d * 0.19 + Vector((0.012, 0, 0)), b + d * 0.29 + Vector((0.055, 0, -0.006)), b + d * 0.35 + Vector((0.135, 0, -0.045))], 8)
    tube(c, 0.054, ash, res=3)
    return b + d * 0.14
tip = joss(0.0, 0.0, math.radians(4), 0.80, True)
joss(-0.27, 0.12, math.radians(-9), 0.22, False)
joss(0.27, 0.16, math.radians(13), 0.16, False)
# 落在灰里的一段香灰
tube(curve([(0.16, -0.34, 1.13), (0.25, -0.38, 1.13), (0.34, -0.36, 1.12), (0.41, -0.30, 1.10)], 6), 0.050, ash, res=3)
# 烟：两缕，越往上越细
def wisp(ps, w):
    q = curve(ps, 20)
    o = tube(q, w, smoke, res=2, outline=False)
    k = len(o.data.splines[0].points)
    for i, p in enumerate(o.data.splines[0].points): p.radius = 0.25 + 1.0 * math.sin(math.pi * min(1, 0.10 + 0.90 * i / k)) ** 0.8
t = tip
wisp([t, t + Vector((-0.07, 0, 0.13)), t + Vector((-0.01, 0, 0.29)), t + Vector((-0.13, 0, 0.45)), t + Vector((-0.34, 0, 0.53)), t + Vector((-0.51, 0, 0.46)), t + Vector((-0.50, 0, 0.32)), t + Vector((-0.38, 0, 0.31)), t + Vector((-0.35, 0, 0.40))], 0.026)
wisp([t + Vector((-0.02, 0, 0.27)), t + Vector((0.07, 0, 0.42)), t + Vector((0.00, 0, 0.58)), t + Vector((0.08, 0, 0.72)), t + Vector((0.19, 0, 0.74))], 0.019)
# 炉腹的太极和走线
d = Vector((math.sin(math.radians(24)), -math.cos(math.radians(24)), 0))
e = empty((d.x * 0.855, d.y * 0.855, 0.62), (math.pi / 2, 0, math.radians(24)))
disc((0, 0, 0.005), 0.205, 0.05, deep, e)
R = 0.148
disc((0, 0, 0.036), R, 0.012, pale, e, bevel=0)
pts = [(R * math.cos(math.pi / 2 + math.pi * i / 40), R * math.sin(math.pi / 2 + math.pi * i / 40)) for i in range(41)]
pts += [(R / 2 * math.cos(-math.pi / 2 + math.pi * i / 30), -R / 2 + R / 2 * math.sin(-math.pi / 2 + math.pi * i / 30)) for i in range(1, 31)]
pts += [(-R / 2 * math.cos(-math.pi / 2 + math.pi * i / 30), R / 2 + R / 2 * math.sin(-math.pi / 2 + math.pi * i / 30)) for i in range(1, 30)]
mesh("yin", [(x, y, 0.0435) for x, y in pts], [tuple(range(len(pts)))], ink, e)
disc((0, R / 2, 0.0445), 0.025, 0.004, ink, e, bevel=0, seg=24)
disc((0, -R / 2, 0.0455), 0.025, 0.004, pale, e, bevel=0, seg=24)
def on(a, z, out=0.012):
    """炉腹表面上的一点：角度和高度"""
    prof = [(0.46, 0.78), (0.62, 0.86), (0.78, 0.83)]
    for (z0, r0), (z1, r1) in zip(prof, prof[1:]):
        if z0 <= z <= z1: q = r0 + (r1 - r0) * (z - z0) / (z1 - z0)
    a = math.radians(a - 66)
    return ((q + out) * math.cos(a), (q + out) * math.sin(a), z)
for s in (-1, 1):
    for ps in ([(19, 0.70), (28, 0.70), (35, 0.755), (50, 0.755)], [(19, 0.545), (30, 0.545), (38, 0.49), (56, 0.49)]):
        fine = []
        for (a0, z0), (a1, z1) in zip(ps, ps[1:]): fine += [on(s * (a0 + (a1 - a0) * k / 6), z0 + (z1 - z0) * k / 6) for k in range(6)]
        fine.append(on(s * ps[-1][0], ps[-1][1]))
        tube(fine, 0.012, cy, res=2)
        x, y, z = fine[-1]
        disc((x, y, z), 0.028, 0.012, cy, rot=(math.pi / 2, 0, math.atan2(y, x) + math.pi / 2), seg=20, bevel=0)
render()
