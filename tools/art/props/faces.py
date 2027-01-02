"""一叠画像：五张人像摊开，没有两张相同，最上面那张没有脸；一条铜镇尺压着"""
import math
from kit import *
scene(az=-8, el=60, span=3.35, look=(0.0, 0.10, 0.1), line=3.3)
brz = mat("brz", lin("8f7142"), lin("4d3a1e"), lin("d9b673"), rough=0.34, metal=0.5, scale=5, bump=0.08, wear=0.8)
ink = mat("ink", lin("20242c"), rough=0.5, bump=0, wear=0)
pale = mat("pale", lin("d9d2bd"), rough=0.6, bump=0.03, wear=0)
cy = mat("cy", lin("49c7d6"), rough=0.4, glow=1.1, bump=0, wear=0)
W, H = 1.06, 1.42


def page(name, at, turn, z, seed, curl=0.10):
    def lift(a, b):
        k = max(0.0, (a - 0.70) / 0.30 + (0.20 - b) / 0.20 - 0.55)
        j = max(0.0, (0.25 - a) / 0.25 + (b - 0.82) / 0.18 - 0.75)
        return (-0.05 * k, 0.05 * k, 0.014 * math.sin(a * 6 + seed) + 0.012 * math.sin(b * 7 + seed * 2) + curl * k ** 1.6 + 0.07 * j ** 1.5)
    o = sheet(W, H, f"{TEX}/t_{name}.png", lift, rough=0.005, nx=60, ny=80, seed=seed, name=name)
    o.rotation_euler, o.location = (0, 0, math.radians(turn)), (*at, z)
    return o


page("songstress", (-0.84, 0.16), 31, 0.02, 3)
page("judge", (0.86, 0.17), -30, 0.08, 4)
page("monk", (-0.46, 0.42), 15, 0.14, 5)
page("coroner", (0.48, 0.43), -14, 0.20, 6)
page("blank", (0.01, -0.12), 1.5, 0.27, 7, 0.22)
# 镇尺：兽钮、回纹边、当中一道走线
e = empty((0.0, -0.74, 0.36), (0, 0, math.radians(4)))
box((0, 0, 0), (1.46, 0.20, 0.13), brz, 0.03, e)
box((0, 0, 0.07), (1.30, 0.11, 0.02), ink, 0.006, e)
for s in (-1, 1):
    tube([(s * 0.16, 0, 0.088), (s * 0.34, 0, 0.088), (s * 0.40, 0.026, 0.088), (s * 0.56, 0.026, 0.088)], 0.010, cy, e, outline=False, res=2)
    disc((s * 0.58, 0.026, 0.088), 0.022, 0.012, cy, e, seg=18, bevel=0, outline=False)
    disc((s * 0.69, 0, 0.072), 0.030, 0.018, brz, e, seg=20, bevel=0.005, outline=False)
o = lathe([(0.0, 0.06), (0.105, 0.065), (0.105, 0.10), (0.060, 0.125), (0.055, 0.16), (0.10, 0.20), (0.105, 0.25), (0.06, 0.30), (0, 0.31)], brz, e, seg=32, bevel=0)
render()
