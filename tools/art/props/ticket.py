"""当票：铜夹夹着的旧票，右下角卷起"""
import math
from kit import *
scene(az=-10, el=62, span=2.62, look=(0.0, 0.02, 0.1), line=3.4)
brz = mat("brz", lin("a8803e"), lin("604620"), lin("e4c079"), rough=0.32, metal=0.55, scale=6, bump=0.06, wear=0.8)
iron = mat("iron", lin("5b636f"), lin("333944"), lin("a7b2c0"), rough=0.36, metal=0.5, scale=7, bump=0.06, wear=0.8)
red = mat("red", lin("b5262c"), lin("7a171d"), lin("e26a62"), rough=0.35, scale=5, bump=0.04)
def ss(a, b, x):
    t = max(0, min(1, (x - a) / (b - a))); return t * t * (3 - 2 * t)
def lift(a, b):
    # 右下角卷起来，左下角微翘，纸面略有起伏
    k = max(0, (a - 0.62) / 0.38 + (0.26 - b) / 0.26 - 0.55)
    c = 0.34 * k ** 1.6
    z = 0.05 + 0.05 * math.sin(b * 7.5 + 0.6) + 0.03 * math.sin(a * 5) + c + 0.10 * ss(0.30, 0.0, a) * ss(0.25, 0.0, b)
    return (-0.34 * k ** 2 * 0.5, 0.30 * k ** 2 * 0.5, z)
sheet(1.24, 2.14, f"{TEX}/t_ticket.png", lift)
o = bpy.context.scene.collection.objects["sheet"]
o.rotation_euler = (0, 0, math.radians(-9))
# 顶上的铜夹
c = empty((0.0, 0.0, 0.0), (0, 0, math.radians(-9)))
box((0, 1.00, 0.10), (0.62, 0.20, 0.17), brz, 0.05, c)
box((0, 0.90, 0.13), (0.70, 0.07, 0.15), iron, 0.03, c)
disc((0, 1.03, 0.20), 0.105, 0.05, iron, c)
disc((0, 1.03, 0.225), 0.072, 0.03, red, c)
tube([(0.15 * math.cos(a), 1.17 + 0.13 * math.sin(a), 0.10) for a in [math.pi * i / 20 - 0.2 for i in range(25)]], 0.030, iron, c)
for x in (-0.24, 0.24): disc((x, 1.03, 0.19), 0.028, 0.03, iron, c, seg=20, bevel=0.006)
render()
