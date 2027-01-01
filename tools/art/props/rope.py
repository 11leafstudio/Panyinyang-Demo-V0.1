"""钟绳：铜环垂下来的粗麻绳，十三个结，末一个是新系的"""
import math
from kit import *
scene(az=0, el=70, span=3.05, look=(0.03, -0.02, 0), line=2.6)
hemp = mat("hemp", lin("a58a5e"), lin("6c5636"), lin("d6bd8c"), rough=0.9, scale=16, bump=0.35, wear=0.35)
fresh = mat("fresh", lin("e0cfa6"), lin("b39c6b"), lin("fbf1d4"), rough=0.9, scale=16, bump=0.35, wear=0.35)
brz = mat("brz", lin("a8803e"), lin("604620"), lin("e4c079"), rough=0.32, metal=0.55, scale=6, bump=0.06, wear=0.8)
iron = mat("iron", lin("5b636f"), lin("333944"), lin("a7b2c0"), rough=0.36, metal=0.5, scale=7, bump=0.06, wear=0.8)
red = mat("red", lin("b5262c"), lin("7a171d"), lin("e26a62"), rough=0.6, scale=9, bump=0.15)
cy = mat("cy", lin("49c7d6"), rough=0.4, glow=1.3, bump=0, wear=0)
R = 0.066
path = curve([(-0.86, 1.12, 0.10), (-0.52, 1.02, 0.08), (0.22, 1.16, 0.08), (0.92, 0.92, 0.08), (1.02, 0.50, 0.08), (0.52, 0.34, 0.08), (-0.20, 0.50, 0.08),
              (-0.88, 0.34, 0.08), (-1.06, -0.10, 0.08), (-0.60, -0.34, 0.08), (0.14, -0.20, 0.08), (0.80, -0.36, 0.08), (0.92, -0.78, 0.08),
              (0.40, -0.98, 0.08), (-0.16, -0.94, 0.08)], 30)
dist, fr = rope(path, R, hemp)


def knot(s, m, k=1.0):
    """绳上打的一个结：三道绕圈叠在一起"""
    i = min(range(len(dist)), key=lambda j: abs(dist[j] - s))
    t, u, w = fr[i]
    for off, tilt, big in ((-0.070, 0.42, 0.90), (0.070, 0.42, 0.90), (0.0, -0.46, 1.16)):
        n = (t + u * tilt).normalized()
        a = n.orthogonal().normalized()
        b = n.cross(a)
        c = path[i] + t * off * k
        q = [c + (a * math.cos(x) + b * math.sin(x)) * R * 1.34 * big * k for x in [2 * math.pi * j / 24 for j in range(24)]]
        tube(q, R * 0.72 * k, m, closed=True, res=3)


L = dist[-1]
gap = (L - 0.52) / 12
for i in range(13): knot(0.36 + gap * i * 0.985, fresh if i == 12 else hemp, 1.14 if i == 12 else 1.0)
# 铜环与挂钩
a = Vector((-1.06, 1.14, 0.10))
tube([(a.x + 0.21 * math.cos(x), a.y + 0.21 * math.sin(x), 0.10) for x in [2 * math.pi * j / 40 for j in range(40)]], 0.048, brz, closed=True)
disc((-0.80, 1.11, 0.10), 0.115, 0.20, iron, rot=(0, math.pi / 2, math.radians(-14)), seg=40)
disc((-0.72, 1.09, 0.10), 0.125, 0.05, brz, rot=(0, math.pi / 2, math.radians(-14)), seg=40)
disc((-0.89, 1.13, 0.10), 0.125, 0.05, brz, rot=(0, math.pi / 2, math.radians(-14)), seg=40)
# 绳头：铜帽、散开的麻丝
e = path[-1]
disc((e.x - 0.05, e.y, 0.08), 0.105, 0.16, brz, rot=(0, math.pi / 2, math.radians(6)), seg=40)
disc((e.x - 0.14, e.y - 0.01, 0.08), 0.115, 0.04, red, rot=(0, math.pi / 2, math.radians(6)), seg=40)
import random
r = random.Random(3)
for i in range(30):
    k = (i - 14.5) / 14.5
    x0, y0 = e.x - 0.15, e.y - 0.01 + k * 0.085
    l = 0.52 * (1 - 0.30 * k * k) * r.uniform(0.86, 1.08)
    q = curve([(x0, y0, 0.08), (x0 - l * 0.45, y0 + k * 0.06 - 0.01, 0.10 + 0.03 * math.cos(k * 2)), (x0 - l, y0 + k * 0.17 - 0.05 + r.uniform(-0.02, 0.02), 0.05)], 8)
    tube(q, r.uniform(0.014, 0.020), hemp if i % 4 else fresh, res=2, outline=(i % 5 == 0 or i in (1, 29)))
render()
