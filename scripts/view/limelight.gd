class_name Limelight
extends Cutscene
## 对决页上的演出：登场、化形、落败共用的几样东西。场景借用对决页的那张画，立绘另画一份套上追光，
## 上下各一道墨，名字竖着写。放完以后，画面和对决页原来的样子严丝合缝。

const ART := "res://assets/02_Characters_and_Enemies/%s.webp"
## 近景另有大图的立绘，各留了上面几分之几。图由 tools/art/props/closeup.py 放大
const NEAR := {"censer": 1.0, "hero_yang": 0.48, "hero_yin": 0.48, "wuchang": 0.54, "froststring": 0.46}
## 近景盯着画上的哪一点：眼睛、面甲、炉眼、鼎口
const EYE := {"cauldron": Vector2(0.5, 0.30), "censer": Vector2(0.45, 0.58), "froststring": Vector2(0.485, 0.15), "wuchang": Vector2(0.5, 0.30),
	"hero_calm": Vector2(0.575, 0.105), "hero_yang": Vector2(0.576, 0.161), "hero_yin": Vector2(0.448, 0.145)}
## 光从画上的哪一点亮起来，也在哪一点最后灭掉
const HEART := {"cauldron": Vector2(0.5, 0.44), "censer": Vector2(0.5, 0.615), "froststring": Vector2(0.485, 0.14), "wuchang": Vector2(0.5, 0.20),
	"hero_yang": Vector2(0.576, 0.161), "hero_yin": Vector2(0.448, 0.145)}

static var _halo: GradientTexture2D

var page: Screen
var word := Control.new()          ## 竖排的名字
var paint := Node2D.new()          ## 逐帧画的小东西：火星、琴弦、裂纹
var _swash: TextureRect
var _chars: Array = []
var _bars: Array = []


func _ready() -> void:
	super()
	page.art.material = light(page.art.texture, 1.0)
	paint.material = Pal.add_material()
	for up in [false, true]: _bars.append(Pal.wash(stage, Rect2(-600, 1080 - 210 if up else 0, 3120, 210), 0.97, up))


func _exit_tree() -> void:
	if is_instance_valid(page) and page.art: page.art.material = null


# ---------- 光 ----------

static func light(texture: Texture2D, gain := 1.45) -> ShaderMaterial:
	return Pal.shader("res://shaders/limelight.gdshader", {"noise": Pal.NOISE, "gain": gain, "ratio": float(texture.get_width()) / texture.get_height(), "lin": _linear()})


static func _linear() -> bool:
	return RenderingServer.get_current_rendering_method() != "gl_compatibility"


## 身子、朱砂色、寒银色各亮几分
static func lit(n: CanvasItem, body: float, hot: float, cold: float) -> void:
	set_on(n, {"body": body, "hot": hot, "cold": cold})


static func set_on(n: CanvasItem, params: Dictionary) -> void:
	for x in [n] + n.get_children():
		if x is TextureRect and x.material is ShaderMaterial:
			for k in params: x.material.set_shader_parameter(k, params[k])


## 场景本来就压着一层暗。从场景里抠出来、摆到前面的东西，要跟着暗这么多
func murk() -> float:
	var a: float = page.murk.color.a if page.murk else 0.0
	return pow(1.0 - a, 0.4545) if _linear() else 1.0 - a


# ---------- 人和镜头 ----------

## 追光下的一个人。有近景大图的，叠在上头，要用时再亮出来
func figure(art: String, flip := false) -> TextureRect:
	var t := _sheet(stage, load(ART % art), flip)
	if NEAR.has(art):
		var n := _sheet(t, load(ART % ("near_" + art)), flip)
		n.anchor_right = 1.0
		n.anchor_bottom = NEAR[art]
		set_on(n, {"part": NEAR[art], "ratio": float(t.texture.get_width()) / t.texture.get_height()})
		n.visible = false
	return t


func _sheet(parent: Node, texture: Texture2D, flip: bool) -> TextureRect:
	var t := Pal.pic(parent, texture, Rect2(), TextureRect.STRETCH_SCALE)
	t.flip_h = flip
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	t.material = light(texture)
	return t


## 近景大图露出几分
static func near(n: TextureRect, a: float) -> void:
	for c in n.get_children():
		c.visible = a > 0.0
		c.modulate.a = a


## 摆人：高 h，让画上的 focus（横竖各几分之几）落在画面的 at
static func stand(n: TextureRect, h: float, focus: Vector2, at: Vector2) -> void:
	var s := Vector2(h * n.texture.get_width() / n.texture.get_height(), h)
	n.size = s
	n.position = at - s * (Vector2(1.0 - focus.x, focus.y) if n.flip_h else focus)


## 立绘照这几个镜头走：[[第几秒, 多高, 画上的哪一点, 落在画面哪里], …]，末了在第 end 秒退到 who 在对决里的位置。
## 退的时候还盯着近景里的那一点，脸就不会甩出画面
static func camera(n: TextureRect, who: Actor, t: float, shots: Array, end: float) -> void:
	var eye: Vector2 = shots[-1][2]
	var off := Vector2((0.5 - eye.x) if n.flip_h else (eye.x - 0.5), eye.y - 1.0)
	var s := shots + [[end, who.tall, eye, who.home - Vector2(0, who.lift) + off * Vector2(who.tall * n.texture.get_width() / n.texture.get_height(), who.tall)]]
	var pick := func(i): return s.map(func(x): return [x[0], x[i]])
	stand(n, key(t, pick.call(1)), key(t, pick.call(2)), key(t, pick.call(3)))


## 场景推近：以 center 为中心放大到 k 倍
func zoom(k: float, center: Vector2) -> void:
	page.art.pivot_offset = center
	page.art.scale = Vector2.ONE * k


## 近景压过来的那一下
static func jolt(t: float, a: float) -> Vector2:
	var k := maxf(0.0, 1.0 - absf(t - a - 0.12) / 0.16)
	return Vector2(sin(t * 130.0), cos(t * 97.0)) * 9.0 * k


# ---------- 字 ----------

## 竖排的名字，2 到 4 个字。英文小标顺着写在旁边
func title(text: String, en: String, color: Color, x := 262.0) -> void:
	word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(word)
	var px := 236 if text.length() > 2 else 330
	var step := px * 0.94
	var top := 540.0 - step * text.length() / 2.0
	_swash = Pal.ink(word, "swash", Rect2(x + px * 0.86, top - px * 0.42, step * text.length() * 1.5 + 260.0, px * 1.72), Pal.INK)
	_swash.rotation = PI / 2
	_swash.material = Pal.shader("res://shaders/sweep.gdshader", {"noise": Pal.NOISE, "fill": 0.0})
	for i in text.length():
		var l := Pal.label(word, text[i], Vector2(x - px, top + step * (i + 0.5) - px * 0.652), px, Pal.DISPLAY, Color.WHITE, px * 2.0, HORIZONTAL_ALIGNMENT_CENTER)
		l.self_modulate = Color(color * 1.35, 1.0)
		l.pivot_offset = Vector2(px, px * 0.652)
		_chars.append(Pal.rim(l, 20))
	var e := Pal.sub(word, en, Vector2(x + px * 0.82, top + 12), Pal.FROST, 0.0, HORIZONTAL_ALIGNMENT_LEFT, 20)
	e.rotation = PI / 2
	_chars.append(e)


## 名字从第 a 秒写出来，第 b 秒收走
func write(t: float, a: float, b: float, pace := 0.075) -> void:
	_swash.material.set_shader_parameter("fill", ramp(t, a, a + pace * 6.6))
	for i in _chars.size():
		var k := ramp(t, a + 0.06 + i * pace, a + 0.2 + i * pace)
		_chars[i].modulate.a = k
		if i < _chars.size() - 1: _chars[i].scale = Vector2.ONE * (1.35 - 0.35 * k)
	word.modulate.a = 1.0 - ramp(t, b - 0.25, b)
	word.position.x = (t - a) * 9.0


## 底下横着的一行字，垫一笔墨
func caption(text: String, font: Font, px: int, mid: Vector2) -> Control:
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.modulate.a = 0.0
	stage.add_child(box)
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	Pal.slab(box, Rect2(mid.x - wide / 2 - 30, mid.y - px * 0.85, wide + 60, px * 1.7))
	Pal.label(box, text, Vector2(mid.x - 800, mid.y - px * 0.72), px, font, Pal.FROST, 1600, HORIZONTAL_ALIGNMENT_CENTER)
	return box


## 上下两道墨，第 a 秒到第 b 秒收走
func bars(t: float, a: float, b: float) -> void:
	for c in _bars: c.modulate.a = 1.0 - ramp(t, a, b)


# ---------- 逐帧画的小东西 ----------

## 一团柔光
func glow(p: Vector2, r: float, color: Color) -> void:
	if _halo == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.16, 0.45, 1.0])
		g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.62), Color(1, 1, 1, 0.16), Color(1, 1, 1, 0)])
		_halo = GradientTexture2D.new()
		_halo.gradient = g
		_halo.fill = GradientTexture2D.FILL_RADIAL
		_halo.fill_from = Vector2(0.5, 0.5)
		_halo.fill_to = Vector2(1.0, 0.5)
		_halo.width = 128
		_halo.height = 128
	if color.a > 0.0: paint.draw_texture_rect(_halo, Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), false, color)


## 一把火星，从 box 里往上飘 up 那么高。每一粒在哪里照时间算，停在哪一刻都对得上
func sparks(t: float, n: int, box: Rect2, up: float, color: Color, size := 3.0) -> void:
	for i in n:
		var age := fposmod(t * (0.3 + 0.5 * dice(i, 3.0)) + dice(i, 1.0), 1.0)
		var p := box.position + box.size * Vector2(dice(i, 2.0), dice(i, 4.0)) + Vector2(sin(age * 7.0 + i) * 16.0, -up * age)
		var lean := Vector2(cos(age * 7.0 + i) * 0.5, -1.0) * size * (1.0 + 2.0 * dice(i, 6.0))
		paint.draw_line(p, p + lean, Color(color, color.a * sin(age * PI)), size * (1.0 - age) * (0.5 + dice(i, 5.0)) + 0.6, true)


## 从 mid 往外裂的纹。k 是裂到多远，零到一；far 是最远裂到多少像素
func cracks(mid: Vector2, k: float, a: float, tone: Color, far := 1320.0, n := 13) -> void:
	if k <= 0.0 or a <= 0.0: return
	var rays: Array = []
	for i in n:
		var dir := i * TAU / n + (dice(i, 1.0) - 0.5) * 0.34
		var line := PackedVector2Array([mid])
		var p := mid
		for j in 7:
			dir += (dice(i * 7 + j, 2.0) - 0.5) * 0.55
			p += Vector2.from_angle(dir) * far * (0.041 + 0.035 * j * (0.6 + dice(i, 3.0)))
			line.append(p)
		rays.append(line)
	for i in rays.size():
		var line: PackedVector2Array = rays[i]
		var upto := k * (line.size() - 1)
		for j in line.size() - 1:
			if j >= upto: break
			var to := line[j].lerp(line[j + 1], minf(1.0, upto - j))
			var wide := 3.4 - j * 0.38
			paint.draw_line(line[j], to, Color(tone, 0.13 * a), wide * 6.0, true)
			paint.draw_line(line[j], to, Color(1.5, 1.7, 1.8, 0.85 * a), wide, true)
		# 环着裂心的几道短裂纹，把放射的裂纹连成碎片
		for j in [1, 3, 5]:
			if j + 0.4 >= upto or dice(i * 3 + j, 4.0) < 0.3: continue
			paint.draw_line(line[j], rays[(i + 1) % rays.size()][j], Color(1.3, 1.5, 1.6, 0.5 * a), 1.8, true)


## 一根弦斜着横过整个画面：drawn 是拉出了几分，swing 和 ripple 是这一刻荡开多远，cut 是从哪里断开（不写就没断）
func wire(drawn: float, swing: float, ripple: float, a: float, hit := 1.0, cut := -1.0, gap := 0.0) -> void:
	for half in [0, 1] if cut >= 0.0 else [0]:
		var line := PackedVector2Array()
		for i in 73:
			var x := i / 72.0
			if x > drawn: break
			if cut >= 0.0 and (x > cut) != (half == 1): continue
			var off := Vector2.ZERO
			if cut >= 0.0:                              # 断了以后，两截各自往两头缩，断口卷下去
				var near_cut := 1.0 - absf(x - cut) / maxf(cut, 1.0 - cut)
				off = Vector2((gap if half == 1 else -gap) * (0.4 + near_cut), gap * gap * 0.0016 * near_cut * near_cut)
			line.append(Vector2(-60.0 + 2040.0 * x, 742.0 - 300.0 * x + swing * sin(PI * x) + ripple * sin(3.0 * PI * x)) + off)
		if line.size() < 2 or a <= 0.0: continue
		paint.draw_polyline(line, Color(Pal.YIN, 0.10 * a * hit), 22.0, true)
		paint.draw_polyline(line, Color(Pal.YIN, 0.28 * a * hit), 8.0, true)
		paint.draw_polyline(line, Color(1.5, 2.2, 2.6, a), 2.6, true)


## 铺满整个画面的一片墨，用 fill 管洇了几分
func flood() -> ColorRect:
	var c := ColorRect.new()
	c.position = Vector2(-600, -360)
	c.size = Vector2(3120, 1800)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.material = Pal.shader("res://shaders/wipe.gdshader", {"noise": Pal.NOISE, "fill": 0.0})
	stage.add_child(c)
	return c


## 特效小件，叠着亮
func spark(name: String) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = Pal.tex(name)
	s.material = Pal.add_material()
	stage.add_child(s)
	return s


## 第 i 粒的第 k 个零到一之间的数，每次问都一样
static func dice(i: int, k: float) -> float:
	return fposmod(sin(i * 12.9898 + k * 78.233) * 43758.5453, 1.0)
