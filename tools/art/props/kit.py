"""证物的三维底稿：建模、打光、勾线。渲染出来再过一遍放大模型，画风就和原有证物一致。

每件证物一个脚本，由 make.py 调用：脚本 输出.png 贴图目录 行书字体 采样数 像素
"""
import math
import random
import sys

import bpy
from mathutils import Matrix, Vector

OUT, TEX, FONT = sys.argv[1:4]
SAMPLES, PX = int(sys.argv[4]), int(sys.argv[5])
INK = (0.018, 0.02, 0.028)


def lin(h):
    """#rrggbb 转线性"""
    h = h.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c)


def scene(az=35, el=32, span=3.2, look=(0, 0, 0), line=3.2):
    """平行投影的镜头，左上主光，右后冷色轮廓光；line 是 1024 像素时的描边粗细"""
    line *= PX / 1024
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.samples = SAMPLES
    s.cycles.use_denoising = True
    s.render.resolution_x = s.render.resolution_y = PX
    s.render.film_transparent = True
    s.view_settings.view_transform = "Standard"
    w = bpy.data.worlds.new("w")
    s.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.42, 0.47, 0.55, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.55
    a, e = math.radians(az), math.radians(el)
    d = Vector((-math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e)))
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = span
    cam.location = Vector(look) + d * 12
    cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
    s.collection.objects.link(cam)
    s.camera = cam
    right = cam.rotation_euler.to_matrix() @ Vector((1, 0, 0))
    up = cam.rotation_euler.to_matrix() @ Vector((0, 1, 0))
    def sun(v, power, color, ang):
        o = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
        o.data.energy = power
        o.data.color = color
        o.data.angle = math.radians(ang)
        o.rotation_euler = (-v).to_track_quat("-Z", "Y").to_euler()
        s.collection.objects.link(o)
    sun(d * 0.55 + up * 1.0 - right * 0.75, 3.1, (1.0, 0.96, 0.9), 14)     # 主光：左上
    sun(-d * 0.55 + right * 1.0 + up * 0.35, 2.4, (0.55, 0.8, 1.0), 10)    # 轮廓光：右后，偏冷
    if line:
        s.render.use_freestyle = True
        fs = s.view_layers[0].freestyle_settings
        fs.crease_angle = math.radians(140)
        ls = fs.linesets[0] if fs.linesets else fs.linesets.new("l")
        ls.select_silhouette = ls.select_border = ls.select_crease = True
        ls.linestyle = ls.linestyle or bpy.data.linestyles.new("ink")
        st = ls.linestyle
        st.color = INK
        st.thickness = line
        m = st.thickness_modifiers.new("t", "CALLIGRAPHY")
        m.thickness_min, m.thickness_max = line * 0.45, line * 1.25
        m.orientation = math.radians(50)
    return s


def mat(name, base, dark=None, light=None, rough=0.55, metal=0.0, scale=3.0, stretch=(1, 1, 1), bump=0.12, glow=0.0, grain=0.0, wear=0.35):
    """一种画出来的质感：三种颜色按噪声混开，边棱提亮"""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links
    b = n["Principled BSDF"]
    dark = dark or tuple(x * 0.45 for x in base)
    light = light or tuple(min(1, x * 1.55) for x in base)
    tc = n.new("ShaderNodeTexCoord")
    mp = n.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = stretch
    l.new(tc.outputs["Object"], mp.inputs["Vector"])
    no = n.new("ShaderNodeTexNoise")
    no.inputs["Scale"].default_value = scale
    no.inputs["Detail"].default_value = 5
    no.inputs["Roughness"].default_value = 0.62
    l.new(mp.outputs["Vector"], no.inputs["Vector"])
    r = n.new("ShaderNodeValToRGB")
    e = r.color_ramp.elements
    e[0].position, e[0].color = 0.30, (*dark, 1)
    e[1].position, e[1].color = 0.72, (*light, 1)
    k = e.new(0.50)
    k.color = (*base, 1)
    l.new(no.outputs["Fac"], r.inputs["Fac"])
    col = r.outputs["Color"]
    # 边棱磨亮
    bev = n.new("ShaderNodeBevel")
    bev.samples = 6
    bev.inputs["Radius"].default_value = 0.035
    geo = n.new("ShaderNodeNewGeometry")
    dot = n.new("ShaderNodeVectorMath")
    dot.operation = "DOT_PRODUCT"
    l.new(bev.outputs["Normal"], dot.inputs[0])
    l.new(geo.outputs["Normal"], dot.inputs[1])
    er = n.new("ShaderNodeValToRGB")
    er.color_ramp.elements[0].position, er.color_ramp.elements[0].color = 0.80, (wear, wear, wear, 1)
    er.color_ramp.elements[1].position, er.color_ramp.elements[1].color = 0.985, (0, 0, 0, 1)
    l.new(dot.outputs["Value"], er.inputs["Fac"])
    mix = n.new("ShaderNodeMixRGB")
    mix.blend_type = "SCREEN"
    l.new(er.outputs["Color"], mix.inputs["Fac"])
    l.new(col, mix.inputs["Color1"])
    mix.inputs["Color2"].default_value = (*light, 1)
    l.new(mix.outputs["Color"], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if bump:
        bp = n.new("ShaderNodeBump")
        bp.inputs["Strength"].default_value = bump
        bp.inputs["Distance"].default_value = 0.05
        l.new(no.outputs["Fac"], bp.inputs["Height"])
        l.new(bp.outputs["Normal"], b.inputs["Normal"])
    if glow:
        b.inputs["Emission Color"].default_value = (*base, 1)
        b.inputs["Emission Strength"].default_value = glow
    return m


def image_mat(name, path, rough=0.8):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links
    b = n["Principled BSDF"]
    t = n.new("ShaderNodeTexImage")
    t.image = bpy.data.images.load(path)
    t.extension = "EXTEND"
    l.new(t.outputs["Color"], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = rough
    return m


def bare():
    """不描边的物件放在这个集合里：细线描了边会糊成一团黑"""
    c = bpy.data.collections.get("bare")
    if c: return c
    c = bpy.data.collections.new("bare")
    s = bpy.context.scene
    s.collection.children.link(c)
    for ls in s.view_layers[0].freestyle_settings.linesets:
        ls.select_by_collection = True
        ls.collection = c
        ls.collection_negation = "EXCLUSIVE"
    return c


def put(o, m=None, parent=None, outline=True):
    (bpy.context.scene.collection if outline else bare()).objects.link(o)
    if m: o.data.materials.append(m)
    if parent: o.parent = parent
    return o


def mesh(name, verts, faces, m=None, parent=None, outline=True):
    d = bpy.data.meshes.new(name)
    d.from_pydata(verts, [], faces)
    d.update()
    return put(bpy.data.objects.new(name, d), m, parent, outline)


def box(loc, size, m, bevel=0.03, parent=None, rot=(0, 0, 0), seg=3):
    x, y, z = (s / 2 for s in size)
    v = [(sx * x, sy * y, sz * z) for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
    f = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    o = mesh("box", v, f, m, parent)
    o.location = loc
    o.rotation_euler = rot
    if bevel:
        b = o.modifiers.new("b", "BEVEL")
        b.width, b.segments = bevel, seg
        smooth(o)
    return o


def smooth(o):
    for p in o.data.polygons: p.use_smooth = True
    w = o.modifiers.new("w", "WEIGHTED_NORMAL")
    w.keep_sharp = True


def disc(loc, r, h, m, parent=None, rot=(0, 0, 0), seg=64, bevel=0.015, outline=True):
    v, f = [], []
    for z in (-h / 2, h / 2):
        v += [(r * math.cos(2 * math.pi * i / seg), r * math.sin(2 * math.pi * i / seg), z) for i in range(seg)]
    f = [tuple(range(seg - 1, -1, -1)), tuple(range(seg, 2 * seg))]
    f += [(i, (i + 1) % seg, seg + (i + 1) % seg, seg + i) for i in range(seg)]
    o = mesh("disc", v, f, m, parent, outline)
    o.location = loc
    o.rotation_euler = rot
    if bevel:
        b = o.modifiers.new("b", "BEVEL")
        b.width, b.segments, b.limit_method = bevel, 3, "ANGLE"
    smooth(o)
    return o


def tube(points, r, m, parent=None, closed=False, kind="POLY", flat=1.0, res=4, outline=True):
    """沿着折线或曲线的一根管子：铁环、绳、电路走线"""
    c = bpy.data.curves.new("tube", "CURVE")
    c.dimensions = "3D"
    c.bevel_depth = r
    c.bevel_resolution = res
    c.use_fill_caps = True
    s = c.splines.new(kind)
    s.points.add(len(points) - 1)
    for p, q in zip(s.points, points): p.co = (*q, 1)
    s.use_cyclic_u = closed
    if kind == "NURBS":
        s.order_u = 4
        s.use_endpoint_u = not closed
        s.resolution_u = 16
    return put(bpy.data.objects.new("tube", c), m, parent, outline)


def lathe(profile, m, parent=None, seg=72, bevel=0.012, outline=True):
    """剖面绕着中轴转一圈：壶、香炉。profile 是一串（半径, 高度），从下往上"""
    v, f = [], []
    for r, z in profile: v += [(r * math.cos(2 * math.pi * i / seg), r * math.sin(2 * math.pi * i / seg), z) for i in range(seg)]
    for j in range(len(profile) - 1):
        for i in range(seg):
            a, b = j * seg + i, j * seg + (i + 1) % seg
            f.append((a, b, b + seg, a + seg))
    if profile[0][0] > 0: f.append(tuple(range(seg - 1, -1, -1)))
    if profile[-1][0] > 0: f.append(tuple((len(profile) - 1) * seg + i for i in range(seg)))
    o = mesh("lathe", v, f, m, parent, outline)
    if bevel:
        b = o.modifiers.new("b", "BEVEL")
        b.width, b.segments, b.limit_method, b.angle_limit = bevel, 2, "ANGLE", math.radians(35)
    smooth(o)
    return o


def curve(points, n=24):
    """过每个点的平滑曲线，取密一些"""
    p = [Vector(q) for q in points]
    p = [2 * p[0] - p[1]] + p + [2 * p[-1] - p[-2]]
    out = []
    for i in range(1, len(p) - 2):
        a, b, c, d = p[i - 1:i + 3]
        for k in range(n):
            t = k / n
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return out + [p[-2]]


def frames(path):
    """沿路径平移过去的一对法线，绳股和绳结都绕着它排"""
    t = [(path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized() for i in range(len(path))]
    u = t[0].orthogonal().normalized()
    out = []
    for k in t:
        u = (u - k * u.dot(k)).normalized()
        out.append((k, u, k.cross(u)))
    return out


def rope(path, r, m, pitch=0.34, strands=3, parent=None, outline=True):
    """几股拧成的绳，股与股之间的暗线就是描边"""
    fr, s, d = frames(path), 0.0, []
    for i, p in enumerate(path):
        if i: s += (p - path[i - 1]).length
        d.append(s)
    for k in range(strands):
        q = []
        for p, (t, u, w), s in zip(path, fr, d):
            a = 2 * math.pi * (k / strands + s / pitch)
            q.append(p + (u * math.cos(a) + w * math.sin(a)) * r * 0.54)
        tube(q, r * 0.56, m, parent, outline=outline, res=3)
    return d, fr


def text(body, font, size, depth, m, loc, rot, parent=None, outline=True):
    c = bpy.data.curves.new("text", "FONT")
    c.body = body
    c.font = bpy.data.fonts.load(font)
    c.size = size
    c.extrude = depth
    c.align_x = "CENTER"
    c.align_y = "CENTER"
    o = put(bpy.data.objects.new("text", c), m, parent, outline)
    o.location = loc
    o.rotation_euler = rot
    return o


def empty(loc=(0, 0, 0), rot=(0, 0, 0), parent=None):
    o = bpy.data.objects.new("e", None)
    o.location = loc
    o.rotation_euler = rot
    bpy.context.scene.collection.objects.link(o)
    o.parent = parent
    return o


def sheet(w, h, path, lift, rough=0.018, nx=60, ny=100, seed=3, name="sheet"):
    """lift(u, v) 给出每一点离桌面多高；四边按噪声参差"""
    r = random.Random(seed)
    wob = [r.uniform(-1, 1) for _ in range(400)]

    def n(t, k):
        s = t * 97 + k * 31
        i, f = int(s) % 399, s - int(s)
        return wob[i] * (1 - f) + wob[i + 1] * f

    v, uv, f = [], [], []
    for j in range(ny + 1):
        for i in range(nx + 1):
            a, b = i / nx, j / ny
            x, y = (a - 0.5) * w, (b - 0.5) * h
            e = 6
            if i < e: x += (1 - i / e) * rough * (1 + n(b, 1)) * w
            if i > nx - e: x -= (1 - (nx - i) / e) * rough * (1 + n(b, 2)) * w
            if j < e: y += (1 - j / e) * rough * (1 + n(a, 3)) * h
            if j > ny - e: y -= (1 - (ny - j) / e) * rough * (1 + n(a, 4)) * h
            dx, dy, z = lift(a, b)
            v.append((x + dx, y + dy, z))
            uv.append((a, b))
    for j in range(ny):
        for i in range(nx):
            k = j * (nx + 1) + i
            f.append((k, k + 1, k + nx + 2, k + nx + 1))
    d = bpy.data.meshes.new(name)
    d.from_pydata(v, [], f)
    l = d.uv_layers.new()
    for p in d.polygons:
        p.use_smooth = True
        for li, vi in zip(p.loop_indices, p.vertices): l.data[li].uv = uv[vi]
    return put(bpy.data.objects.new(name, d), image_mat(name, path))


def render():
    bpy.context.scene.render.filepath = OUT
    bpy.ops.render.render(write_still=True)
