"""渡口：一条没有人的乌篷船系在木栈头上，竿上一盏灯，岸边的小屋半开着门，水面没有一丝波纹。

出两张图：画面本身，和一张远近图（文件名加 _far，越远越白）。天、山和雾由 scenes.py 叠上去。
"""
import math
from kit import *

W, H = PX, PX * 9 // 16
s = scene(line=1.7)
s.render.resolution_x, s.render.resolution_y = W, H
eye, aim = Vector((-1.2, -12.5, 2.35)), Vector((0.35, 0, 1.28))
cam = s.camera
cam.data.type, cam.data.lens, cam.location = "PERSP", 40, eye
cam.rotation_euler = (aim - eye).to_track_quat("-Z", "Y").to_euler()
bg = s.world.node_tree.nodes["Background"].inputs
bg[0].default_value, bg[1].default_value = (0.30, 0.37, 0.43, 1), 0.40
for o, v, p, a in zip([o for o in s.collection.objects if o.type == "LIGHT"], ((-0.55, -0.72, 0.60), (-0.70, 0.55, 0.62)), (1.1, 4.4), (16, 3)):      # 左前补光，左后是月亮
    o.data.energy, o.data.angle, o.data.color = p, math.radians(a), (0.80, 0.92, 1.0)
    o.rotation_euler = (-Vector(v)).to_track_quat("-Z", "Y").to_euler()

wood = mat("wood", lin("4a3f38"), lin("25201d"), lin("7d6a5c"), rough=0.7, scale=1.6, stretch=(3, 3, 0.7), bump=0.2, wear=0.5)
plank = mat("plank", lin("454240"), lin("232220"), lin("726b64"), rough=0.75, scale=1.4, stretch=(0.7, 6, 1), bump=0.2, wear=0.4)
hull = mat("hull", lin("2c2b2d"), lin("141416"), lin("55524f"), rough=0.5, scale=1.5, stretch=(0.6, 5, 5), bump=0.2, wear=0.6)
mat_reed = mat("reed", lin("33322f"), lin("191817"), lin("5d5a52"), rough=0.9, scale=5, stretch=(1, 6, 6), bump=0.4, wear=0.3)
thatch = mat("thatch", lin("3d3c38"), lin("1d1d1b"), lin("6a675e"), rough=0.95, scale=4, stretch=(7, 1, 1), bump=0.5, wear=0.3)
lamp = mat("lamp", lin("ff4630"), lin("e82c22"), lin("ff8a5c"), rough=1.0, glow=1.7, scale=1.5, bump=0, wear=0)
red = mat("red", lin("a31c24"), lin("6a1017"), lin("d2454c"), rough=0.7, bump=0, wear=0)
ink = mat("ink", lin("14171c"), rough=0.7, bump=0, wear=0)
pale = mat("pale", lin("c9c2ae"), rough=0.9, bump=0.1, wear=0.2)


def grid(fn, n, k, m, outline=True, thick=0.0, parent=None):
    v = [fn(i / n, j / k) for j in range(k + 1) for i in range(n + 1)]
    f = [(j * (n + 1) + i, j * (n + 1) + i + 1, (j + 1) * (n + 1) + i + 1, (j + 1) * (n + 1) + i) for j in range(k) for i in range(n)]
    o = mesh("grid", v, f, m, parent, outline)
    for p in o.data.polygons: p.use_smooth = True
    if thick:
        t = o.modifiers.new("t", "SOLIDIFY")
        t.thickness = thick
    return o


def light(at, power, color=(1.0, 0.22, 0.10), r=0.2):
    o = bpy.data.objects.new("lamp", bpy.data.lights.new("lamp", "POINT"))
    o.data.energy, o.data.color, o.data.shadow_soft_size = power, color, r
    o.location = at
    s.collection.objects.link(o)


def lantern(at, k, power, drop=0.3):
    at = Vector(at)
    c = at - Vector((0, 0, drop + 0.42 * k))
    tube([at, c + Vector((0, 0, 0.42 * k))], 0.012, ink, outline=False, res=1)
    o = lathe([(0.13, -0.42), (0.27, -0.36), (0.33, -0.18), (0.345, 0), (0.33, 0.18), (0.27, 0.36), (0.13, 0.42)], lamp, seg=28, bevel=0)
    o.location, o.scale, o.visible_shadow = c, (k, k, k), False
    for z in (-0.43, 0.43): disc(c + Vector((0, 0, z * k)), 0.17 * k, 0.07 * k, ink, seg=24)
    for i in range(6):
        a = math.pi * 2 * i / 6 + 0.3
        tube([c + Vector((r * 1.02 * k * math.cos(a), r * 1.02 * k * math.sin(a), z * k)) for r, z in ((0.27, -0.36), (0.33, -0.18), (0.345, 0), (0.33, 0.18), (0.27, 0.36))], 0.010 * k, red, outline=False, res=1)
    tube([c - Vector((0, 0, 0.46 * k)), c - Vector((0, 0, 0.62 * k))], 0.020 * k, ink, res=1)
    tube([c - Vector((0, 0, 0.62 * k)), c - Vector((0, 0, 1.02 * k))], 0.045 * k, red, res=2)
    light(c, power)


# ---------- 乌篷船 ----------
b = empty((-2.25, 1.15, 0.02), (0, 0, math.radians(13)))
HALF = 2.85


def side(u): return 0.60 * max(0.0, 1 - abs(u) ** 2.8) ** 0.62 + 0.03
def rim(u): return 0.36 + 0.62 * abs(u) ** 3.2


def shell(u, v):
    u, a = 2 * u - 1, (v - 0.5) * math.pi
    z = rim(u) - (rim(u) + 0.10 - 0.34 * abs(u) ** 4) * math.cos(a) ** 0.55
    return Vector((u * HALF * (1 + 0.05 * (1 - math.cos(a))), side(u) * math.sin(a), z))


grid(shell, 48, 18, hull, thick=0.05, parent=b)
for k in (-1, 1): tube([Vector((u * HALF * 1.05, k * side(u) * 1.03, rim(u) + 0.02)) for u in [-1 + 2 * i / 40 for i in range(41)]], 0.045, wood, b, res=2)
for u in (-0.72, -0.50, 0.50, 0.66): box((u * HALF, 0, rim(u) - 0.10), (0.30, 2 * side(u) * 0.94, 0.05), plank, 0.01, b)


def hood(x0, x1, r, tall):
    """篾篷：几块半圆的篷接在一起"""
    grid(lambda u, v: Vector((x0 + (x1 - x0) * u, r * math.cos(math.pi * v), 0.34 + tall * math.sin(math.pi * v) ** 0.8)), 16, 22, mat_reed, thick=0.035, parent=b)
    for x in (x0, (x0 + x1) / 2, x1): tube([Vector((x, (r + 0.02) * math.cos(math.pi * i / 22), 0.34 + (tall + 0.02) * math.sin(math.pi * i / 22) ** 0.8)) for i in range(23)], 0.026, wood, b, res=2)


hood(-1.15, 0.05, 0.60, 0.70)
hood(0.00, 1.15, 0.64, 0.76)
tube([Vector((-3.3, 0.14, 0.98)), Vector((3.1, 0.30, 1.17))], 0.028, wood, b, res=2)      # 一根竹篙横在篷上
tube([Vector((2.72, 0.05, 0.84)), Vector((3.15, -0.15, 0.50)), Vector((3.75, -0.55, 0.62))], 0.022, pale, b, kind="NURBS", res=2)      # 缆绳

# ---------- 栈头 ----------
A, B = Vector((4.6, -9.0, 0.52)), Vector((0.95, 1.9, 0.52))
d = (B - A).normalized()
turn = math.atan2(d.y, d.x)
n = 30
for i in range(n):
    p = A.lerp(B, (i + 0.5) / n)
    jut = 0.05 * math.sin(i * 2.7)
    box(p + Vector((-d.y, d.x, 0)) * jut, ((B - A).length / n * 0.90, 1.52 + 0.06 * math.sin(i * 1.9), 0.07), plank, 0.012, rot=(0.012 * math.sin(i * 3.1), 0, turn))
for k in (-1, 1):
    o = Vector((-d.y, d.x, 0)) * k * 0.66
    tube([A + o - Vector((0, 0, 0.10)), B + o - Vector((0, 0, 0.10))], 0.06, wood, res=2)
    for t in (0.30, 0.62, 0.97):
        q = A.lerp(B, t) + o * 1.16
        disc(q + Vector((0, 0, 0.02 if k > 0 or t < 0.9 else 0.20)), 0.085, 1.45 if k > 0 or t < 0.9 else 1.8, wood, seg=18)
        if t > 0.9 and k < 0: tube([q + Vector((0.10 * math.cos(a), 0.10 * math.sin(a), 0.62 + 0.012 * a)) for a in [i * 0.5 for i in range(40)]], 0.020, pale, res=1)
post = A.lerp(B, 0.90) + Vector((-d.y, d.x, 0)) * -0.78
disc(post + Vector((0, 0, 1.15)), 0.055, 3.4, wood, seg=16)
tube([post + Vector((0, 0, 2.78)), post + Vector((-0.66, -0.12, 2.86))], 0.035, wood, res=2)
lantern(post + Vector((-0.60, -0.11, 2.84)), 0.66, 46, 0.14)

# ---------- 岸上的小屋，门开着一半 ----------
h = empty((6.35, 5.6, 0.25), (0, 0, math.radians(-16)))
box((0, 0, -0.25), (5.2, 3.6, 0.5), mat("bank", lin("3b4145"), lin("20252a"), lin("5d666b"), rough=0.9, scale=1.2, bump=0.5, wear=0.2), 0.06, h)
for x in (-1.85, -0.62, 0.62, 1.85): disc((x, -1.3, 1.25), 0.085, 2.6, wood, h, seg=16)
for i in range(13):
    x = -1.78 + 0.29 * i
    if -0.60 < x < 0.56: continue
    box((x, -1.28, 1.2), (0.27, 0.05, 2.35), plank, 0.01, h)
box((0, -1.28, 2.28), (1.25, 0.06, 0.24), wood, 0.01, h)
box((0, -0.35, 1.1), (1.25, 0.05, 2.3), ink, 0, h)
for x in (-1.86, 1.86): box((x, 0, 1.2), (0.06, 2.5, 2.4), plank, 0.01, h)
door = empty((-0.58, -1.28, 0), (0, 0, math.radians(-58)), h)
for i in range(3): box((0.17 + 0.33 * i, 0, 1.06), (0.31, 0.05, 2.06), plank, 0.01, door)
for z in (0.45, 1.70): box((0.50, -0.04, z), (0.98, 0.04, 0.10), wood, 0.01, door)
for k in (-1, 1): grid(lambda u, v: Vector((-2.35 + 4.7 * u, k * 1.95 * (1 - v), 2.34 + 1.25 * v + 0.05 * math.sin(u * 37 + v * 9))), 60, 10, thatch, thick=0.16, parent=h)
tube([Vector((-2.4, 0, 3.64)), Vector((2.4, 0, 3.64))], 0.11, thatch, h, res=3)
lantern(h.matrix_basis @ Vector((-1.05, -1.72, 2.36)), 0.50, 20, 0.10)

# ---------- 水 ----------
mesh("river", [(-120, -12, 0), (120, -12, 0), (120, 140, 0), (-120, 140, 0)], [(0, 1, 2, 3)],
     mat("water", lin("232b31"), lin("171d22"), lin("323d45"), rough=0.10, scale=0.5, stretch=(0.35, 2.2, 1), bump=0.10, wear=0), outline=False)
render()

# 远近图：越远越白，留给后面上雾
m = bpy.data.materials.new("far")
m.use_nodes = True
nd, ln = m.node_tree.nodes, m.node_tree.links
cd, mr, em = nd.new("ShaderNodeCameraData"), nd.new("ShaderNodeMapRange"), nd.new("ShaderNodeEmission")
mr.inputs["From Min"].default_value, mr.inputs["From Max"].default_value = 10, 60
ln.new(cd.outputs["View Distance"], mr.inputs["Value"])
ln.new(mr.outputs["Result"], em.inputs["Color"])
ln.new(em.outputs["Emission"], nd["Material Output"].inputs["Surface"])
s.view_layers[0].material_override = m
s.render.use_freestyle = False
s.cycles.samples = 4
s.cycles.use_denoising = False
s.view_settings.view_transform = "Raw"
s.render.filepath = OUT[:-4] + "_far.png"
bpy.ops.render.render(write_still=True)
