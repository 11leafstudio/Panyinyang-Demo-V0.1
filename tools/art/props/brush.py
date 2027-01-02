"""毛笔：玄漆的杆，铜箍，杆上嵌一道细电路；笔头吃饱了墨。笔尖在原点，朝下。定案落笔时用，由 strokes.py 收尾"""
import math
from kit import *
scene(az=0, el=6, span=6.3, look=(0, 0, 3.0), line=3.0)
lac = mat("lac", lin("3a3f4b"), lin("1c1f27"), lin("7f8797"), rough=0.30, metal=0.1, scale=3, stretch=(1, 1, 0.25), bump=0.05, wear=0.7)
brz = mat("brz", lin("8f7142"), lin("4d3a1e"), lin("d9b673"), rough=0.36, metal=0.5, scale=5, bump=0.08, wear=0.75)
hair = mat("hair", lin("c6c2b6"), lin("85817a"), lin("efece2"), rough=0.55, scale=16, stretch=(1, 1, 0.06), bump=0.5, wear=0.1)
cy = mat("cy", lin("49c7d6"), rough=0.4, glow=1.6, bump=0, wear=0)
red = mat("red", lin("b5262c"), lin("7a171d"), lin("e26a62"), rough=0.6, scale=9, bump=0.15)


def tuft(z0, z1, k=1.0, n=26):
    """笔头的剖面：尖，腹部最鼓，到箍口收一点"""
    out = []
    for i in range(n + 1):
        z = z0 + (z1 - z0) * i / n
        t = z / 1.12
        out.append((max(0.002, k * 0.205 * (math.sin(min(t, 1.0) * math.pi * 0.72) ** 0.85) * (1 - 0.22 * t * t)), z))
    return out


lathe(tuft(0.0, 1.12), hair, seg=64, bevel=0)
# 笔头吃了墨，墨顺着笔毛往上洇，边上长短不齐
n, l = hair.node_tree.nodes, hair.node_tree.links
b = n["Principled BSDF"]
tc = n.new("ShaderNodeTexCoord")
mp = n.new("ShaderNodeMapping")
mp.inputs["Scale"].default_value = (1, 1, 0.03)
l.new(tc.outputs["Object"], mp.inputs["Vector"])
no = n.new("ShaderNodeTexNoise")
no.inputs["Scale"].default_value = 17
l.new(mp.outputs["Vector"], no.inputs["Vector"])
xyz = n.new("ShaderNodeSeparateXYZ")
l.new(tc.outputs["Object"], xyz.inputs["Vector"])
at = n.new("ShaderNodeMath")
at.operation = "MULTIPLY_ADD"
at.inputs[1].default_value, at.inputs[2].default_value = 0.55, -0.27
l.new(no.outputs["Fac"], at.inputs[0])
up = n.new("ShaderNodeMath")
l.new(at.outputs[0], up.inputs[0])
l.new(xyz.outputs["Z"], up.inputs[1])
edge = n.new("ShaderNodeValToRGB")
edge.color_ramp.elements[0].position, edge.color_ramp.elements[0].color = 0.78, (1, 1, 1, 1)
edge.color_ramp.elements[1].position, edge.color_ramp.elements[1].color = 0.90, (0, 0, 0, 1)
l.new(up.outputs[0], edge.inputs["Fac"])
ink = n.new("ShaderNodeMixRGB")
old = b.inputs["Base Color"].links[0].from_socket
l.new(edge.outputs["Color"], ink.inputs["Fac"])
l.new(old, ink.inputs["Color1"])
ink.inputs["Color2"].default_value = (*lin("171a21"), 1)
l.new(ink.outputs["Color"], b.inputs["Base Color"])
lathe([(0.150, 1.08), (0.176, 1.10), (0.176, 1.20), (0.158, 1.22), (0.158, 1.40), (0.172, 1.42), (0.172, 1.50), (0.128, 1.54)], brz, seg=48)
lathe([(0.118, 1.52), (0.124, 1.7), (0.118, 3.4), (0.108, 5.16)], lac, seg=48)
lathe([(0.108, 5.14), (0.136, 5.17), (0.136, 5.27), (0.100, 5.31), (0.100, 5.40), (0.060, 5.46), (0, 5.47)], brz, seg=48)
for z in (2.02, 4.72): lathe([(0.120, z - 0.03), (0.132, z - 0.02), (0.132, z + 0.02), (0.120, z + 0.03)], brz, seg=48, bevel=0.004)
# 杆上的细电路
y = -0.128
tube([(0.02, y, 2.16), (0.02, y, 3.05), (-0.035, y + 0.003, 3.14), (-0.035, y + 0.003, 3.74)], 0.011, cy, res=2, outline=False)
tube([(-0.045, y + 0.006, 2.30), (-0.045, y + 0.006, 2.78)], 0.009, cy, res=2, outline=False)
disc((-0.035, y + 0.006, 3.80), 0.026, 0.02, cy, rot=(math.pi / 2, 0, 0), seg=20, bevel=0, outline=False)
# 顶上一圈红绳
tube(curve([(0.0, -0.02, 5.42), (0.09, -0.05, 5.50), (0.15, -0.05, 5.62), (0.13, -0.03, 5.76), (0.02, 0.0, 5.84), (-0.10, 0.0, 5.78), (-0.14, 0.02, 5.64), (-0.09, 0.02, 5.50), (0.0, 0.0, 5.42)], 12), 0.024, red, res=3)
render()
