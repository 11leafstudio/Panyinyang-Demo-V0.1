"""石敢当：镇桥的石碑，顶上一只太极，碑身系着红布"""
import math
from kit import *
scene(az=-22, el=16, span=2.95, look=(0.04, 0, 1.17), line=3.2)
rock = mat("rock", lin("7c8792"), lin("454e59"), lin("b9c3cb"), rough=0.85, scale=3.2, bump=0.55, wear=0.75)
base = mat("base", lin("5f6973"), lin("363e48"), lin("97a2ac"), rough=0.9, scale=3.6, bump=0.6, wear=0.7)
paint = mat("paint", lin("c22b31"), lin("93202a"), lin("e2564f"), rough=0.7, scale=9, bump=0, wear=0)
chisel = mat("chisel", lin("d3dbe1"), rough=0.8, bump=0, wear=0)
ink = mat("ink", lin("22272f"), rough=0.8, bump=0, wear=0)
cloth = mat("cloth", lin("b3262d"), lin("6f151b"), lin("e0564f"), rough=0.75, scale=2.4, stretch=(5, 5, 1), bump=0.30, wear=0.5)
cy = mat("cy", lin("49c7d6"), rough=0.4, glow=1.3, bump=0, wear=0)
W, D, H = 1.16, 0.40, 2.12


def moss(m, top, soft=0.16):
    """石头近地的一截长着青苔：越低越密，按噪声斑驳"""
    n, l = m.node_tree.nodes, m.node_tree.links
    b = n["Principled BSDF"]
    was = b.inputs["Base Color"].links[0].from_socket
    geo, xyz = n.new("ShaderNodeNewGeometry"), n.new("ShaderNodeSeparateXYZ")
    l.new(geo.outputs["Position"], xyz.inputs["Vector"])
    no = n.new("ShaderNodeTexNoise")
    no.inputs["Scale"].default_value, no.inputs["Detail"].default_value = 6.5, 6
    l.new(geo.outputs["Position"], no.inputs["Vector"])
    k = n.new("ShaderNodeMath"); k.operation = "MULTIPLY_ADD"
    l.new(no.outputs["Fac"], k.inputs[0]); k.inputs[1].default_value = 1.5
    low = n.new("ShaderNodeMath"); low.operation = "MULTIPLY_ADD"
    l.new(xyz.outputs["Z"], low.inputs[0]); low.inputs[1].default_value = -1.0; low.inputs[2].default_value = top - 0.78
    l.new(low.outputs["Value"], k.inputs[2])
    ramp = n.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position, ramp.color_ramp.elements[1].position = 0.0, soft
    l.new(k.outputs["Value"], ramp.inputs["Fac"])
    tone = n.new("ShaderNodeValToRGB")
    tone.color_ramp.elements[0].position, tone.color_ramp.elements[0].color = 0.38, (*lin("3a4f45"), 1)
    tone.color_ramp.elements[1].position, tone.color_ramp.elements[1].color = 0.66, (*lin("7f9d7a"), 1)
    l.new(no.outputs["Fac"], tone.inputs["Fac"])
    mix = n.new("ShaderNodeMixRGB")
    l.new(ramp.outputs["Color"], mix.inputs["Fac"])
    l.new(was, mix.inputs["Color1"])
    l.new(tone.outputs["Color"], mix.inputs["Color2"])
    l.new(mix.outputs["Color"], b.inputs["Base Color"])


moss(rock, 0.44)
moss(base, 0.20)


def slab(w, d, h, arch, m, z):
    """碑身：上头收成一个弧"""
    n = 18
    edge = [(-w / 2, 0), (w / 2, 0), (w / 2 * 0.96, h - arch)]
    edge += [(w / 2 * 0.96 * math.cos(math.pi * i / n), h - arch + arch * math.sin(math.pi * i / n)) for i in range(1, n)]
    edge += [(-w / 2 * 0.96, h - arch)]
    k = len(edge)
    v = [(x, y, z + q) for y in (-d / 2, d / 2) for x, q in edge]
    f = [tuple(range(k)), tuple(range(2 * k - 1, k - 1, -1))] + [(i, i + k, (i + 1) % k + k, (i + 1) % k) for i in range(k)]
    o = mesh("slab", v, f, m)
    b = o.modifiers.new("b", "BEVEL")
    b.width, b.segments, b.limit_method, b.angle_limit = 0.035, 3, "ANGLE", math.radians(40)
    smooth(o)
    return o


box((0, 0, 0.13), (1.62, 0.86, 0.26), base, 0.05)
box((0.0, 0, 0.33), (1.36, 0.62, 0.16), rock, 0.04)
slab(W, D, H, 0.42, rock, 0.38)
f = -D / 2
# 碑面凹下去一圈
box((-0.06, f - 0.002, 0.985), (0.70, 0.02, 1.12), base, 0.01)
# 三个字：先垫一层凿痕的亮边，再填朱砂
for i, c in enumerate("石敢当"):
    z = 1.33 - i * 0.345
    text(c, FONT, 0.50, 0.004, chisel, (-0.046, f - 0.016, z - 0.016), (math.pi / 2, 0, 0))
    text(c, FONT, 0.50, 0.004, paint, (-0.06, f - 0.024, z), (math.pi / 2, 0, 0))
# 顶上的太极
zc, R = 2.12, 0.235
disc((0, f - 0.012, zc), R + 0.055, 0.05, base, rot=(math.pi / 2, 0, 0))
disc((0, f - 0.040, zc), R, 0.03, mat("pale", lin("cdd4d8"), lin("9fa9b0"), lin("edf1f3"), rough=0.7, scale=5, bump=0.1, wear=0), rot=(math.pi / 2, 0, 0), bevel=0)
pts = [(R * math.cos(math.pi / 2 + math.pi * i / 40), R * math.sin(math.pi / 2 + math.pi * i / 40)) for i in range(41)]
pts += [(R / 2 * math.cos(-math.pi / 2 + math.pi * i / 30), -R / 2 + R / 2 * math.sin(-math.pi / 2 + math.pi * i / 30)) for i in range(1, 31)]
pts += [(-R / 2 * math.cos(-math.pi / 2 + math.pi * i / 30), R / 2 + R / 2 * math.sin(-math.pi / 2 + math.pi * i / 30)) for i in range(1, 30)]
mesh("yin", [(x, f - 0.0565, zc + z) for x, z in pts], [tuple(range(len(pts)))], ink)
disc((0, f - 0.058, zc + R / 2), 0.036, 0.006, ink, rot=(math.pi / 2, 0, 0), bevel=0, seg=24)
disc((0, f - 0.059, zc - R / 2), 0.036, 0.006, chisel, rot=(math.pi / 2, 0, 0), bevel=0, seg=24)


# 红布：绕碑一圈的布带，起伏是垂下来的褶
def band(z, h, out):
    n, rows = 120, 7
    hx, hy, r = W / 2 * 0.985 + out, D / 2 + out, 0.07
    side = [2 * (hx - r), 2 * (hy - r)]
    def at(t):
        """绕圆角矩形走一圈"""
        L = 2 * sum(side) + 2 * math.pi * r
        s = t * L
        for k, (cx, cy_, a0) in enumerate([(hx - r, -(hy - r), -90), (hx - r, hy - r, 0), (-(hx - r), hy - r, 90), (-(hx - r), -(hy - r), 180)]):
            l = side[k % 2]
            if s <= l:
                u = s / l
                return [(-(hx - r) + u * side[0], -hy), (hx, -(hy - r) + u * side[1]), (hx - r - u * side[0], hy), (-hx, hy - r - u * side[1])][k]
            s -= l
            q = math.pi * r / 2
            if s <= q:
                a = math.radians(a0) + s / r
                return (cx + r * math.cos(a), cy_ + r * math.sin(a))
            s -= q
        return (-(hx - r), -hy)
    v = []
    for j in range(rows):
        b = j / (rows - 1)
        for i in range(n):
            x, y = at(i / n)
            k = 1 + 0.030 * math.sin(i * 0.9 + b * 5) + 0.05 * math.sin(math.pi * b)
            v.append((x * k, y * (1 + (k - 1) * 2.2), z + (b - 0.5) * h * (1 + 0.10 * math.sin(i * 0.31)) - 0.05 * math.sin(2 * math.pi * i / n * 1.0 + 0.6)))
    f = [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for j in range(rows - 1) for i in range(n)]
    o = mesh("band", v, f, cloth)
    s = o.modifiers.new("s", "SOLIDIFY")
    s.thickness = 0.02
    for p in o.data.polygons: p.use_smooth = True
    return o


band(1.685, 0.20, 0.03)


def tail(x, y, z, w, l, lean, sway, seed):
    """垂下来的布头，末端剪成燕尾"""
    nx, nz = 10, 30
    v = []
    for j in range(nz + 1):
        b = j / nz
        ww = w * (0.50 + 0.62 * b)
        for i in range(nx + 1):
            a = i / nx - 0.5
            notch = 0.13 * max(0, b - 0.72) / 0.28 * (1 - 2 * abs(a))
            v.append((x + a * ww + lean * b + sway * math.sin(b * 4.2 + seed), y - 0.05 * math.sin(a * 9 + seed + b * 3) * b - 0.07 * math.sin(b * 3.1), z - l * b + notch))
    f = [(j * (nx + 1) + i, j * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i) for j in range(nz) for i in range(nx)]
    o = mesh("tail", v, f, cloth)
    s = o.modifiers.new("s", "SOLIDIFY")
    s.thickness = 0.018
    for p in o.data.polygons: p.use_smooth = True
    return o


kx, ky, kz = 0.50, f - 0.09, 1.67
tail(kx + 0.03, ky + 0.01, kz, 0.22, 0.98, 0.10, 0.026, 0.4)
tail(kx - 0.03, ky - 0.03, kz, 0.20, 0.64, -0.06, 0.022, 2.0)
# 布结：两只耳朵和中间的扣
for s, a in ((-1, 24), (1, -20)):
    e = empty((kx + s * 0.13, ky - 0.03, kz + 0.06), (0, math.radians(a), 0))
    tube([(0.13 * s * math.cos(t) + 0, 0.03 * math.sin(2 * t), 0.085 * math.sin(t)) for t in [2 * math.pi * i / 24 for i in range(24)]], 0.045, cloth, e, closed=True)
box((kx, ky - 0.05, kz + 0.01), (0.15, 0.12, 0.17), cloth, 0.05, rot=(0, math.radians(8), 0))
# 碑角的裂纹，里头透出走线
tube([(-0.52, f - 0.012, 0.98), (-0.46, f - 0.012, 0.90), (-0.47, f - 0.012, 0.74), (-0.40, f - 0.012, 0.64), (-0.40, f - 0.012, 0.50)], 0.011, cy, res=2)
disc((-0.40, f - 0.014, 0.50), 0.026, 0.012, cy, rot=(math.pi / 2, 0, 0), seg=20, bevel=0)
tube([(0.52, f - 0.012, 0.62), (0.46, f - 0.012, 0.56), (0.46, f - 0.012, 0.44)], 0.011, cy, res=2)
disc((0.52, f - 0.014, 0.62), 0.026, 0.012, cy, rot=(math.pi / 2, 0, 0), seg=20, bevel=0)
render()
