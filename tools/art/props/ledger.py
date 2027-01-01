"""缺页账本：线装蓝布面，书口露出撕剩的半页"""
import math
from kit import *
scene(az=30, el=50, span=3.0, look=(-0.12, -0.10, 0.12), line=3.3)
cloth = mat("cloth", lin("2a3b52"), lin("1f2e42"), lin("3b526e"), rough=0.8, scale=7, stretch=(1, 7, 1), bump=0.12, wear=0.6)
pages = mat("pages", lin("d8c79f"), lin("a98f5f"), lin("efe3c4"), rough=0.85, scale=2.5, stretch=(0.6, 0.6, 26), bump=0.5, wear=0.1)
thread = mat("thread", lin("dcd6c6"), lin("a49d8c"), lin("f6f2e6"), rough=0.7, scale=20, bump=0.1)
brz = mat("brz", lin("a8803e"), lin("604620"), lin("e4c079"), rough=0.32, metal=0.55, scale=6, bump=0.06, wear=0.8)
cy = mat("cy", lin("3f9fb0"), rough=0.5, glow=0.25, bump=0, wear=0)
W, H, T = 1.46, 2.0, 0.34
box((0, 0, T / 2), (W - 0.05, H - 0.06, T - 0.05), pages, 0.012)
box((0, 0, 0.02), (W, H, 0.045), cloth, 0.016)
box((0, 0, T), (W, H, 0.05), cloth, 0.018)
# 线装：右侧四道线
x0 = W / 2 - 0.15
zt = T + 0.030
tube([(x0, -H / 2 + 0.01, zt), (x0, H / 2 - 0.01, zt)], 0.018, thread, res=2, outline=False)
for y in (-0.82, -0.28, 0.28, 0.82):
    tube([(x0, y, zt), (W / 2 + 0.008, y, zt), (W / 2 + 0.012, y, zt - 0.02), (W / 2 + 0.012, y, 0.0)], 0.018, thread, res=2, outline=False)
    disc((x0, y, zt), 0.030, 0.016, thread, seg=16, bevel=0, outline=False)
for y in (-H / 2 - 0.008, H / 2 + 0.008): tube([(x0, y, zt), (x0, y, 0.0)], 0.018, thread, res=2, outline=False)
# 铜包角（左边两只）
for sy in (-1, 1):
    v = [(-W / 2 - 0.012, sy * (H / 2 + 0.012), 0), (-W / 2 + 0.30, sy * (H / 2 + 0.012), 0), (-W / 2 - 0.012, sy * (H / 2 - 0.30), 0)]
    v = [(a, b, z) for z in (T - 0.032, T + 0.040) for a, b, _ in v]
    o = mesh("corner", v, [(2, 1, 0), (3, 4, 5), (0, 1, 4, 3), (1, 2, 5, 4), (2, 0, 3, 5)], brz)
    b = o.modifiers.new("b", "BEVEL"); b.width, b.segments = 0.012, 3; smooth(o)
# 签条
def flat(w, h, z, loc, path, name, rot=0.0):
    o = sheet(w, h, path, lambda a, b: (0, 0, 0), rough=0.006, nx=40, ny=60, name=name)
    o.location = (*loc, z); o.rotation_euler = (0, 0, rot); return o
flat(0.44, 1.30, T + 0.030, (-0.34, 0.20), f"{TEX}/t_strip.png", "strip")
# 走线
for p in ([(0.14, 0.86), (0.14, 0.56), (0.30, 0.38), (0.30, 0.10)], [(0.30, -0.18), (0.30, -0.46), (0.10, -0.64), (-0.12, -0.64)], [(0.04, 0.16), (0.04, -0.22), (0.14, -0.34)]):
    q = [(x, y, T + 0.026) for x, y in p]
    tube(q, 0.010, cy, res=2, outline=False)
    for e in (q[0], q[-1]): disc(e, 0.026, 0.014, cy, seg=20, bevel=0, outline=False)
# 撕剩的半页，从书口支出来
def ragged(a, b):
    tear = 0.10 * math.sin(a * 21) + 0.06 * math.sin(a * 47 + 1) + 0.05 * math.sin(a * 83 + 2)
    return (0.0, (tear if b < 0.10 else 0.0) * (1 - b / 0.10), 0.05 * math.sin(a * 3.0 + 0.4) + 0.14 * max(0, 0.45 - b) ** 1.4)
o = sheet(1.06, 0.94, f"{TEX}/t_page.png", ragged, rough=0.012, nx=90, ny=70, name="torn")
o.location = (-0.10, -H / 2 - 0.14, T - 0.085); o.rotation_euler = (math.radians(3), 0, math.radians(-7))
o = sheet(0.72, 0.80, f"{TEX}/t_page.png", ragged, rough=0.012, nx=70, ny=60, name="torn2", seed=8)
o.location = (-W / 2 - 0.08, 0.30, T - 0.13); o.rotation_euler = (0, math.radians(-4), math.radians(-94))
render()
