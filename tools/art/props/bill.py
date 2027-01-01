"""半张戏单：攥皱的半张纸，左边是撕口，底下压着一支入场的竹筹"""
import math
from kit import *
scene(az=-9, el=60, span=2.72, look=(0.02, -0.02, 0.1), line=3.4)
bamboo = mat("bamboo", lin("bfa46c"), lin("8d7443"), lin("e6d3a0"), rough=0.6, scale=5, stretch=(9, 0.6, 9), bump=0.12, wear=0.5)
red = mat("red", lin("a8242a"), lin("6b141a"), lin("dc5a56"), rough=0.7, scale=9, stretch=(8, 8, 0.7), bump=0.2)
ink = mat("ink", lin("20242c"), rough=0.6, bump=0, wear=0)
brz = mat("brz", lin("a8803e"), lin("604620"), lin("e4c079"), rough=0.32, metal=0.55, scale=6, bump=0.06, wear=0.8)
cy = mat("cy", lin("3fb2c4"), rough=0.5, glow=0.7, bump=0, wear=0)
W, H = 1.50, 1.98


def tear(v):
    """和 paint.py 里的是同一条撕口"""
    return 0.120 + 0.034 * math.sin(v * 9.0 + 0.4) + 0.020 * math.sin(v * 23.0 + 1.0) + 0.012 * math.sin(v * 61.0) + 0.006 * math.sin(v * 149.0)


def fold(x, at, w): return max(0.0, 1 - abs(x - at) / w)


def lift(a, b):
    # 竖着折过两道，横着折过一道，右下角攥得卷起来；撕口以左的全收到撕口上
    t = tear(b)
    x = max(a, t)
    k = max(0.0, (x - 0.66) / 0.34 + (0.24 - b) / 0.24 - 0.50)
    z = 0.09 + 0.085 * fold(x, 0.37, 0.16) - 0.055 * fold(x, 0.68, 0.14) + 0.075 * fold(b, 0.52, 0.10) - 0.05 * fold(x * 0.8 + b * 0.6, 0.78, 0.09)
    z += 0.05 * fold(x * 0.9 - b * 0.5, 0.20, 0.10) + 0.018 * math.sin(x * 19 + b * 11) + 0.10 * max(0.0, 1 - (x - t) / 0.16) * (0.6 + 0.4 * math.sin(b * 17))
    z += 0.36 * k ** 1.5 + 0.14 * max(0.0, (b - 0.84) / 0.16) * max(0.0, (x - 0.6) / 0.4)
    return ((x - a) * W - 0.16 * k ** 2, 0.16 * k ** 2, z)


o = sheet(W, H, f"{TEX}/t_bill.png", lift, rough=0.006, nx=150, ny=160, name="bill")
o.rotation_euler, o.location = (0, 0, math.radians(7)), (-0.06, 0.04, 0)
# 竹筹：从右上斜到左下，两头露在外面
e = empty((0.16, -0.02, -0.12), (0, 0, math.radians(-38)))
box((0, 0, 0), (0.25, 2.72, 0.05), bamboo, 0.018, e)
box((0, 1.22, 0.028), (0.262, 0.05, 0.02), brz, 0.006, e)
box((0, -1.10, 0.028), (0.262, 0.05, 0.02), brz, 0.006, e)
text("看", FONT, 0.20, 0.004, ink, (0, 1.06, 0.028), (0, 0, 0), e)
text("戏", FONT, 0.20, 0.004, ink, (0, -0.94, 0.028), (0, 0, 0), e)
disc((0, 1.305, 0.024), 0.026, 0.012, ink, e, seg=20, bevel=0)
# 筹头的穗子
bpy.context.view_layer.update()
at = lambda x, y, z=0.0: e.matrix_world @ Vector((x, y, z))
p = at(0, 1.31, 0.03)
tube(curve([p, p + Vector((0.10, 0.02, 0.05)), p + Vector((0.14, -0.13, 0.03)), p + Vector((0.10, -0.26, 0.02))], 10), 0.016, red, res=2)
q = p + Vector((0.10, -0.26, 0.02))
disc(q, 0.050, 0.06, brz, rot=(math.pi / 2, 0, 0), seg=24, bevel=0.01)
for i in range(9):
    d = (i - 4) * 0.017
    tube(curve([q + Vector((d * 0.6, -0.02, 0.01)), q + Vector((d * 1.2, -0.20, 0.03 - abs(d) * 0.3)), q + Vector((d * 1.7 + 0.01 * math.sin(i * 2.1), -0.42 + 0.02 * math.cos(i * 1.7), 0))], 8), 0.013, red, res=2)
# 竹筹尾上的走线
for s in (-1, 1): tube([at(s * 0.06, -1.15, 0.030), at(s * 0.06, -1.24, 0.030), at(s * 0.02, -1.30, 0.030)], 0.008, cy, outline=False, res=1)
render()
