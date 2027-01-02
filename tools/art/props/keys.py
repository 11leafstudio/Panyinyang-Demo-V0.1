"""三把钥匙：铜、铁、玉，红绳系着库房的木牌"""
import math
from kit import *
scene(az=-7, el=66, span=2.9, look=(0.10, -0.14, 0), line=3.4)
brz = mat("brz", lin("b0863f"), lin("654920"), lin("e9c67c"), rough=0.32, metal=0.55, scale=6, bump=0.06, wear=0.8)
iron = mat("iron", lin("5b636f"), lin("333944"), lin("a7b2c0"), rough=0.36, metal=0.5, scale=7, bump=0.06, wear=0.8)
ring = mat("ring", lin("474d57"), lin("2a2e36"), lin("97a1ae"), rough=0.36, metal=0.5, scale=7, bump=0.06, wear=0.8)
jade = mat("jade", lin("3f9468"), lin("1f5a3f"), lin("8fd6ab"), rough=0.28, scale=3, bump=0.04, wear=0.7)
wood = mat("wood", lin("a77a4c"), lin("744e2d"), lin("d1a873"), rough=0.6, scale=2.4, stretch=(6, 0.7, 6), bump=0.2)
ink = mat("ink", lin("1f1a18"), rough=0.7, bump=0, wear=0)
rope = mat("rope", lin("8c2a2c"), lin("571a1d"), lin("c65a55"), rough=0.8, scale=14, bump=0.3)
cy = mat("cy", lin("49c7d6"), rough=0.4, glow=1.3, bump=0, wear=0)
red = mat("red", lin("b5262c"), lin("7a171d"), lin("e26a62"), rough=0.35, scale=5, bump=0.04)


def arc(cx, cy_, r, z, a0=0, a1=2 * math.pi, n=48):
    return [(cx + r * math.cos(a0 + (a1 - a0) * i / n), cy_ + r * math.sin(a0 + (a1 - a0) * i / n), z) for i in range(n + (0 if abs(a1 - a0 - 2 * math.pi) < 1e-6 else 1))]


def key(at, rot, z, body, head, kind, core):
    """一把钥匙：头在原点，杆朝 -y"""
    e = empty((at[0], at[1], z), (0, 0, rot))
    # 钥匙头
    if kind == 0:
        tube(arc(0, -0.22, 0.25, 0), 0.062, head, e, closed=True)
        disc((0, -0.22, 0), 0.155, 0.05, core, e)
        disc((0, -0.22, 0.03), 0.055, 0.03, head, e)
    elif kind == 1:
        for x, y in ((0, -0.02), (-0.15, -0.24), (0.15, -0.24)): tube(arc(x, y - 0.06, 0.13, 0), 0.055, head, e, closed=True)
        disc((0, -0.23, 0), 0.07, 0.07, core, e)
    else:
        q = [(0, 0.05), (0.27, -0.22), (0, -0.49), (-0.27, -0.22)]
        tube([(x, y, 0) for x, y in q], 0.058, head, e, closed=True)
        tube(arc(0, -0.22, 0.11, 0), 0.032, head, e, closed=True)
        disc((0, -0.22, 0), 0.06, 0.05, core, e)
    # 颈、杆、尖
    for y, r, h in ((-0.53, 0.092, 0.07), (-0.62, 0.072, 0.05), (-1.28, 0.072, 0.05)):
        disc((0, y, 0), r, h, head, e, rot=(math.pi / 2, 0, 0), seg=32)
    disc((0, -1.06, 0), 0.052, 1.02, body, e, rot=(math.pi / 2, 0, 0), seg=32)
    disc((0, -1.60, 0), 0.062, 0.05, body, e, rot=(math.pi / 2, 0, 0), seg=32)
    # 齿
    teeth = [[(-1.36, 0.30), (-1.52, 0.22)], [(-1.34, 0.20), (-1.44, 0.30), (-1.54, 0.20)], [(-1.35, 0.26), (-1.53, 0.30)]][kind]
    for y, w in teeth: box((w / 2 + 0.03, y, 0), (w, 0.085, 0.07), body, 0.012, e)
    box((0.10, -1.45, 0), (0.12, 0.24, 0.05), body, 0.01, e)
    # 杆上的走线
    tube([(0, -0.70, 0.056), (0, -0.86, 0.056), (0.022, -0.92, 0.050), (0.022, -1.14, 0.050)], 0.010, cy, e, res=2)
    disc((0.022, -1.14, 0.052), 0.018, 0.012, cy, e, seg=16, bevel=0)
    return e


R = 0.36
top = (-0.10, 0.86)
key((top[0] - 0.27, top[1] - 0.20), math.radians(-27), 0.03, brz, brz, 0, red)
key((top[0] + 0.02, top[1] - 0.34), math.radians(1), 0.16, iron, iron, 2, jade)
key((top[0] + 0.30, top[1] - 0.17), math.radians(29), 0.06, brz, jade, 1, brz)
# 大铁环，从三个钥匙头里穿过去
tube(arc(top[0], top[1], R, 0.10), 0.05, ring, closed=True)
disc((top[0], top[1] + R, 0.10), 0.085, 0.13, ring, rot=(0, math.pi / 2, 0), seg=32)
# 木牌，红绳系着
t = empty((0.92, 0.66, -0.06), (0, 0, math.radians(-15)))
v = [(-0.32, 0.24), (-0.19, 0.40), (0.19, 0.40), (0.32, 0.24), (0.32, -0.60), (-0.32, -0.60)]
o = mesh("tag", [(x, y, z) for z in (-0.035, 0.035) for x, y in v], [tuple(range(5, -1, -1)), tuple(range(6, 12))] + [(i, (i + 1) % 6, 6 + (i + 1) % 6, 6 + i) for i in range(6)], wood, t)
b = o.modifiers.new("b", "BEVEL"); b.width, b.segments = 0.02, 3; smooth(o)
disc((0, 0.26, 0.0), 0.05, 0.09, ink, t, seg=24, bevel=0)
text("库", FONT, 0.66, 0.003, ink, (0.0, -0.20, 0.038), (0, 0, 0), t)
tube([(0.23, 1.02, 0.13), (0.40, 1.12, 0.12), (0.60, 1.12, 0.12), (0.80, 1.04, 0.10), (0.97, 0.92, 0.05), (0.985, 0.90, -0.03)], 0.026, rope, kind="NURBS")
tube([(0.22, 1.00, 0.17), (0.38, 1.04, 0.17), (0.58, 1.05, 0.15), (0.80, 0.98, 0.12), (0.99, 0.90, 0.06), (1.0, 0.89, -0.03)], 0.024, rope, kind="NURBS")
disc((0.26, 1.03, 0.14), 0.06, 0.10, rope, seg=20)
render()
