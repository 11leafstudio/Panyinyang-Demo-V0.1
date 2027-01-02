"""木箱：开了一条缝，锁片是阴阳鱼"""
import math
from kit import *
scene(az=-34, el=30, span=3.15, look=(0, 0, 0.62), line=3.2)
wood = mat("wood", lin("6a3d2a"), lin("3a1f17"), lin("95603f"), rough=0.5, scale=2.2, stretch=(0.7, 6, 6), bump=0.25)
wood2 = mat("wood2", lin("5a3225"), lin("2e1813"), lin("83523a"), rough=0.5, scale=2.2, stretch=(6, 0.7, 6), bump=0.25)
dark = mat("dark", lin("1a1210"), rough=0.9, bump=0)
brz = mat("brz", lin("a07a3c"), lin("5d431f"), lin("dcb670"), rough=0.34, metal=0.55, scale=5, bump=0.06, wear=0.7)
iron = mat("iron", lin("4b525c"), lin("2a2f37"), lin("8d98a6"), rough=0.4, metal=0.5, scale=6, bump=0.05, wear=0.6)
cy = mat("cy", lin("49c7d6"), rough=0.4, glow=1.3, bump=0, wear=0)
W, D, H = 2.0, 1.3, 0.92
# 箱身：前后左右各三块板
for i in range(3):
    z = 0.1 + H / 6 + i * H / 3
    for s in (-1, 1):
        box((0, s * (D / 2 - 0.04), z), (W - 0.06, 0.08, H / 3 - 0.012), wood, 0.014)
        box((s * (W / 2 - 0.04), 0, z), (0.08, D - 0.06, H / 3 - 0.012), wood2, 0.014)
box((0, 0, 0.14), (W - 0.1, D - 0.1, 0.06), dark, 0)
# 底座和脚
box((0, 0, 0.06), (W + 0.06, D + 0.06, 0.10), wood2, 0.02)
# 包角：四条立边
for sx in (-1, 1):
    for sy in (-1, 1):
        box((sx * (W / 2 - 0.085), sy * (D / 2 + 0.006), 0.1 + H / 2), (0.20, 0.03, H), brz, 0.01)
        box((sx * (W / 2 + 0.006), sy * (D / 2 - 0.085), 0.1 + H / 2), (0.03, 0.20, H), brz, 0.01)
        for z in (0.24, 0.1 + H / 2, H - 0.04):
            disc((sx * (W / 2 - 0.09), sy * (D / 2 + 0.026), z), 0.028, 0.02, iron, rot=(math.pi / 2, 0, 0), seg=16, bevel=0.006)
            disc((sx * (W / 2 + 0.026), sy * (D / 2 - 0.09), z), 0.028, 0.02, iron, rot=(0, math.pi / 2, 0), seg=16, bevel=0.006)
# 箱盖：绕后沿掀开一条缝
hinge = empty((0, D / 2, 0.1 + H), (math.radians(-10), 0, 0))
lh = 0.30
for i in range(3):
    box((0, -D + D / 6 + i * D / 3, lh / 2 + 0.01), (W + 0.02, D / 3 - 0.012, lh), wood, 0.02, hinge)
for s in (-1, 1):
    box((s * (W / 2 + 0.016), -D / 2, lh / 2 + 0.01), (0.03, D + 0.03, lh + 0.02), wood2, 0.01, hinge)
    for y in (-0.02, -D + 0.02):
        box((s * (W / 2 - 0.07), y, lh / 2 + 0.012), (0.24, 0.24, lh + 0.035), brz, 0.016, hinge)
    box((s * 0.46, -D / 2, lh / 2 + 0.01), (0.12, D + 0.035, lh + 0.03), brz, 0.012, hinge)
box((0, -D / 2, 0.0), (W - 0.1, D - 0.1, 0.03), dark, 0, hinge)
# 缝里漏出来的冷光
box((0, 0, 0.1 + H - 0.10), (W - 0.18, D - 0.18, 0.02), mat("well", lin("16333c"), lin("0c171d"), lin("2f8b97"), rough=0.9, scale=1.6, glow=0.55, bump=0, wear=0), 0)
# 正面的锁片：圆铜牌、阴阳鱼、搭扣
f = -D / 2
disc((0, f - 0.02, 0.1 + H * 0.60), 0.255, 0.04, brz, rot=(math.pi / 2, 0, 0))
disc((0, f - 0.045, 0.1 + H * 0.60), 0.19, 0.03, iron, rot=(math.pi / 2, 0, 0))
pale = mat("pale", lin("d9d2bd"), rough=0.6, bump=0.03, wear=0)
disc((0, f - 0.062, 0.1 + H * 0.60), 0.16, 0.012, pale, rot=(math.pi / 2, 0, 0), bevel=0)
# 阴鱼
R, zc = 0.16, 0.1 + H * 0.60
pts = [(R * math.cos(math.pi / 2 + math.pi * i / 40), R * math.sin(math.pi / 2 + math.pi * i / 40)) for i in range(41)]
pts += [(R / 2 * math.cos(-math.pi / 2 + math.pi * i / 30), -R / 2 + R / 2 * math.sin(-math.pi / 2 + math.pi * i / 30)) for i in range(1, 31)]
pts += [(-R / 2 * math.cos(-math.pi / 2 + math.pi * i / 30), R / 2 + R / 2 * math.sin(-math.pi / 2 + math.pi * i / 30)) for i in range(1, 30)]
mesh("yin", [(x, f - 0.0695, zc + z) for x, z in pts], [tuple(range(len(pts)))], mat("inkm", lin("20242c"), rough=0.5, bump=0, wear=0))
disc((0, f - 0.0705, zc + R / 2), 0.026, 0.006, mat("ink2", lin("20242c"), bump=0, wear=0), rot=(math.pi / 2, 0, 0), bevel=0, seg=24)
disc((0, f - 0.0715, zc - R / 2), 0.026, 0.006, pale, rot=(math.pi / 2, 0, 0), bevel=0, seg=24)
# 搭扣从盖上垂下来
box((0, -D - 0.035, -0.02), (0.15, 0.04, 0.34), brz, 0.014, hinge)
# 电路走线，嵌在正面和侧面
def trace(ps, ax="y"):
    q = [(x, f - 0.006, z) if ax == "y" else (-W / 2 - 0.006, x, z) for x, z in ps]
    tube(q, 0.011, cy, res=2)
    for p in (q[0], q[-1]): disc(p, 0.026, 0.012, cy, rot=(math.pi / 2, 0, 0) if ax == "y" else (0, math.pi / 2, 0), seg=20, bevel=0)
for s in (-1, 1):
    trace([(s * 0.27, 0.80), (s * 0.44, 0.80), (s * 0.56, 0.92), (s * 0.70, 0.92)])
    trace([(s * 0.27, 0.62), (s * 0.40, 0.62), (s * 0.52, 0.48), (s * 0.52, 0.30), (s * 0.66, 0.30)])
    trace([(s * 0.16, 0.40), (s * 0.16, 0.28), (s * 0.34, 0.20)])
# 侧面的提环
sx = W / 2 + 0.03
disc((sx, 0, 0.66), 0.10, 0.03, brz, rot=(0, math.pi / 2, 0))
tube([(sx + 0.05, 0.20 * math.cos(a), 0.60 + 0.16 * math.sin(a)) for a in [math.pi + math.pi * i / 16 for i in range(17)]], 0.024, iron)
tube([(sx + 0.05, 0.20, 0.60), (sx + 0.05, 0.10, 0.66), (sx + 0.05, -0.10, 0.66), (sx + 0.05, -0.20, 0.60)], 0.02, iron)
render()
