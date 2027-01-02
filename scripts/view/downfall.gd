class_name Downfall
extends Limelight
## 首领落败，三秒：最后一枚定印压在胸口，碎开；身上的光一处处灭掉，只剩当中一点；人化成墨，散在原处。
## 各人灭法不同：鼎火熄了，一圈香头挨个暗下去，弦断了，光轮掉下来，镜里的人变回原来的脸。

const AT := Vector2(1080, 520)

var id := ""
var art := ""
var boss: TextureRect
var twin: TextureRect
var wheel: Sprite2D
var boom: Sprite2D
var shards: Array = []
var words: Control


static func of(duel: DuelScreen, line: String) -> Downfall:
	var e := Downfall.new()
	e.page = duel
	e.id = duel.foe_id
	e.art = duel.foe_art()
	e.long = 3.0
	e.cue = "downfall"
	e.cues = {"froststring": [[1.0, "snap"]], "wuchang": [[1.53, "press"]]}.get(e.id, [])
	if line != "": e.words = e.caption("「%s」" % line, Pal.SERIF, 42, Vector2(1080, 950))
	return e


func _ready() -> void:
	super()
	if id == "wuchang": wheel = spark("vfx_array")
	if id == "self": twin = figure("hero_calm", true)
	boss = figure(art, id == "self")
	stage.add_child(paint)
	paint.draw.connect(_paint)
	boom = spark("vfx_burst")
	boom.position = AT
	_seal()
	title("定印尽破", "SEALS BROKEN", Pal.YANG_TEXT)
	if words: stage.move_child(words, -1)


func pose(t: float) -> void:
	page.stage.modulate.a = 1.0 - ramp(t, 0.0, 0.14)
	write(t, 0.42, 2.75, 0.06)
	if words: words.modulate.a = window(t, 1.2, 2.9, 0.15)
	var dark: float = key(t, [[0.0, 1.0], [0.3, 0.5], [0.9, 0.5], [1.9, 0.16], [2.4, 0.2], [3.0, 0.5]])
	lit(page.art, dark, key(t, [[0.0, 1.0], [0.3, 0.6], [1.0, 0.6], [1.8, 0.0], [3.0, 0.25]]), dark)
	zoom(key(t, [[0.0, 1.0], [0.32, 1.2], [3.0, 1.28]]), Vector2(1080, 540))
	var eye: Vector2 = EYE[art]
	var h: float = {"cauldron": 1500.0, "censer": 1280.0, "froststring": 1900.0, "wuchang": 2000.0, "self": 1900.0}[id]
	for n in [boss, twin]:
		if n: stand(n, key(t, [[0.0, page.foe.tall], [0.32, h], [3.0, h * 1.05]]), eye if n == boss else EYE.hero_calm, key(t, [[0.0, _home(n)], [0.32, AT], [1.6, AT], [3.0, AT + Vector2(0, 26)]]))
	boss.position += jolt(t, 0.34) * 1.6
	near(boss, window(t, 0.1, 3.0, 0.1))
	# 光往当中那一点收，收到底就灭；身子跟着暗成剪影，再化掉
	var flick := 1.0 + 0.16 * sin(t * 43.0) * window(t, 0.8, 1.9, 0.2)
	var left := (1.0 + 0.9 * window(t, 0.34, 0.7, 0.1)) * flick
	var out := 1.0 - ramp(t, 1.75, 1.95)
	lit(boss, key(t, [[0.3, 1.0], [0.9, 0.9], [1.8, 0.2]]), left * out, left * out)
	set_on(boss, {"from": HEART[art], "reach": key(t, [[0.85, 1.5], [1.35, 0.42], [1.75, 0.07]])})
	if twin:                                         # 火灭了，镜里的人变回原来的脸，再散
		set_on(boss, {"ink": ramp(t, 1.0, 1.7)})
		lit(twin, key(t, [[0.9, 0.2], [1.5, 0.85], [2.2, 0.6]]), 1.0, 1.0)
		set_on(twin, {"ink": ramp(t, 2.0, 2.85)})
		twin.visible = t > 0.95
	else: set_on(boss, {"ink": ramp(t, 1.7, 2.75)})
	if wheel:
		var fall := maxf(0.0, t - 1.05)
		wheel.position = boss.position + boss.size * Vector2(0.5, 0.205) + Vector2(fall * 90.0, 1500.0 * fall * fall)
		wheel.scale = Vector2(1.0 - 0.35 * ramp(t, 1.05, 1.6), 1.0) * boss.size.x * 0.00186
		wheel.rotation = 1.6 * ramp(t, 0.0, 1.0) + fall * 1.9
		wheel.modulate.a = key(t, [[0.1, 0.0], [0.35, 0.5], [1.0, 0.9], [1.7, 0.0]])
	boom.scale = Vector2.ONE * lerpf(1.0, 4.6, ramp(t, 0.34, 0.72))
	boom.modulate = Color(Pal.YANG * 1.7, window(t, 0.33, 0.8, 0.08))
	for s in shards:
		var k := maxf(0.0, t - 0.36)
		var way: Vector2 = s.get_meta("way")
		s.position = AT + Vector2(way.x * 1500.0 * k, way.y * 1300.0 * k + 1500.0 * k * k)
		s.rotation = way.x * 5.0 * k
		s.scale = Vector2.ONE * (1.9 - 0.9 * ramp(t, 0.02, 0.2))
		s.modulate.a = ramp(t, 0.02, 0.14) * (1.0 - ramp(t, 0.72, 1.05))
	paint.queue_redraw()


func _home(n: TextureRect) -> Vector2:
	var eye: Vector2 = EYE[art] if n == boss else EYE.hero_calm
	var off := Vector2(0.5 - eye.x if n.flip_h else eye.x - 0.5, eye.y - 1.0)
	return page.foe.home - Vector2(0, page.foe.lift) + off * Vector2(page.foe.tall * n.texture.get_width() / n.texture.get_height(), page.foe.tall)


## 一枚大大的「定」，事先切成九瓣，碎的时候各飞各的
func _seal() -> void:
	var t := Pal.kit("seal_ding")
	var px := 400.0
	var hub := Vector2(0.56, 0.44)
	var rim: Array = [Vector2(0, 0), Vector2(0.38, 0), Vector2(0.8, 0), Vector2(1, 0.16), Vector2(1, 0.7), Vector2(0.86, 1), Vector2(0.45, 1), Vector2(0, 1), Vector2(0, 0.42)]
	for i in rim.size():
		var tri := [hub, rim[i], rim[(i + 1) % rim.size()]]
		var s := Polygon2D.new()
		s.texture = t
		s.polygon = PackedVector2Array(tri.map(func(p): return (p - Vector2(0.5, 0.5)) * px))
		s.uv = PackedVector2Array(tri.map(func(p): return p * t.get_size()))
		s.color = Color(Pal.SEAL * 1.5, 1.0)
		var mid: Vector2 = (tri[0] + tri[1] + tri[2]) / 3.0 - Vector2(0.5, 0.5)
		s.set_meta("way", mid.normalized() * (0.55 + 0.5 * dice(i, 1.0)))
		stage.add_child(s)
		shards.append(s)


func _paint() -> void:
	var t := now
	var eye: Vector2 = HEART[art]
	var core := boss.position + boss.size * (Vector2(1.0 - eye.x, eye.y) if boss.flip_h else eye)
	var tone := Pal.YANG if page.d.pol > 0 else Pal.YIN
	match id:
		"cauldron": sparks(t, 40, Rect2(boss.position + boss.size * Vector2(0.28, 0.34), boss.size * Vector2(0.44, 0.2)), 460.0, Color(2.6, 0.7, 0.3, 0.9 * window(t, 0.2, 2.1, 0.5)), 4.0)
		"censer":
			for i in 18:
				var on := ramp(t, 0.15, 0.35) * (1.0 - ramp(t, 0.9 + i * 0.05, 0.98 + i * 0.05))
				var a := i * TAU / 18.0 - 1.2
				var p := boss.position + boss.size * Vector2(0.43, 0.40) + Vector2(cos(a) * boss.size.x * 0.24, sin(a) * boss.size.x * 0.055)
				glow(p, 34.0, Color(Pal.YANG, 0.8 * on))
				glow(p, 11.0, Color(2.8, 1.0, 0.5, on))
		"froststring":
			var gone := maxf(0.0, t - 1.0)
			wire(ramp(t, 0.1, 0.3), 10.0 * sin(t * 70.0) * window(t, 0.34, 1.0, 0.1), 0.0, 1.0 - ramp(t, 1.25, 1.75), 1.0 + 2.0 * window(t, 0.95, 1.2, 0.05), 0.58 if gone > 0.0 else -1.0, 420.0 * (1.0 - exp(-gone * 3.0)))
			if gone > 0.0: glow(Vector2(-60.0 + 2040.0 * 0.58, 742.0 - 300.0 * 0.58), 150.0, Color(2.0, 2.6, 3.0, exp(-gone * 9.0)))
		"self": cracks(AT, 1.0 - ramp(t, 0.45, 1.5), window(t, 0.1, 1.5, 0.2), tone)
	# 最后灭掉的那一点
	var last := window(t, 1.3, 2.1, 0.25) * (1.0 + 0.3 * sin(t * 37.0))
	if id != "self": glow(core, 120.0, Color(tone, 0.55 * last))
	sparks(t, 26, Rect2(boss.position + boss.size * Vector2(0.2, 0.15), boss.size * Vector2(0.6, 0.4)), 300.0, Color(tone * 1.6, 0.7 * window(t, 1.8, 3.0, 0.3)), 3.0)
