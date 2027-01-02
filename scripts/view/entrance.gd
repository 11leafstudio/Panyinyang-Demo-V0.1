class_name Entrance
extends Limelight
## 首领登场，四秒，每个首领各有一出：先只看见光，再看见轮廓，近景出名字，最后镜头拉远，
## 正好落在对决里它站的地方。分镜见 docs/扩充方案。

const JUDGE := Rect2(496, 318, 364, 288)      ## 判官坐在观星祠那幅画（宽 1344）的哪里，由 tools/art/props/judge.py 抠出
const MEND := 3.62                            ## 终卷：镜面化成的墨在这一刻铺满画面，前一半是近景，后一半已经站定

var id := ""
var art := ""
var boss: TextureRect
var hero: TextureRect
var twin: TextureRect              ## 镜子里的那一个，还没变脸的时候
var extra: Array = []


static func of(duel: DuelScreen) -> Entrance:
	var e := Entrance.new()
	e.page = duel
	e.id = duel.foe_id
	e.art = duel.foe_art()
	e.cue = "enter_" + e.id
	return e


func _ready() -> void:
	super()
	match id:
		"wuchang": extra.append(spark("vfx_array"))
		"self": hero = figure("hero_calm")
	boss = figure(art, id == "self")
	match id:
		"censer": for i in 3: extra.append(spark("vfx_mist"))
		"wuchang":
			extra.append(_sheet(stage, load(ART % "judge_seated"), false))
			extra.append(Pal.pic(stage, load(ART % "hero_calm"), Rect2(), TextureRect.STRETCH_SCALE))
			extra[2].material = Pal.shader("res://shaders/reflect.gdshader")
		"self":
			twin = figure("hero_calm", true)
			extra.append(flood())
	stage.add_child(paint)
	paint.draw.connect(_paint)
	var f: Dictionary = page.d.foe
	title(f.name, f.en, Pal.side(page.d.pol if id == "self" else f.pol))


func pose(t: float) -> void:
	page.stage.modulate.a = ramp(t, 3.55, 3.95)
	page.hero.modulate.a = 1.0 if id == "self" else 0.0
	bars(t, 3.4, 3.9)
	write(t, 2.3, 3.55)
	near(boss, window(t, 2.26, 3.75, 0.1))
	match id:
		"cauldron": _cauldron(t)
		"censer": _censer(t)
		"froststring": _froststring(t)
		"wuchang": _wuchang(t)
		"self": _self(t)
	paint.queue_redraw()


func _paint() -> void:
	match id:
		"cauldron": if now > 0.3: sparks(now, 46, Rect2(boss.position + boss.size * Vector2(0.28, 0.30), boss.size * Vector2(0.44, 0.24)), 420.0, Color(2.6, 0.7, 0.3, 0.9 * (1.0 - ramp(now, 3.4, 3.9))), 4.0)
		"censer": _incense(now)
		"froststring": _string(now)
		"self": _mirror(now)


# ---------- 赤鼎力士：库房全黑，鼎口和双眼先亮；冷光扫过，铁链绷紧 ----------

func _cauldron(t: float) -> void:
	var flick := 1.0 + 0.10 * sin(t * 31.0) + 0.07 * sin(t * 53.0 + 1.0)
	lit(page.art, key(t, [[0.0, 0.0], [1.0, 0.10], [2.15, 0.34], [2.4, 0.72], [3.4, 0.72], [4.0, 1.0]]), key(t, [[0.9, 0.0], [2.2, 0.35], [2.4, 1.0]]), key(t, [[1.0, 0.0], [2.2, 0.5], [3.4, 1.0]]))
	zoom(key(t, [[0.0, 1.34], [2.25, 1.28], [2.4, 1.2], [3.4, 1.17], [4.0, 1.0]]), Vector2(1060, 560))
	lit(boss, key(t, [[0.9, 0.0], [2.15, 0.40], [2.4, 1.0]]), flick * key(t, [[0.1, 0.0], [0.45, 1.25], [1.0, 1.05], [3.4, 1.05], [4.0, 1.0]]), key(t, [[1.3, 0.0], [1.9, 0.9], [2.4, 1.0]]))
	set_on(boss, {"from": HEART[art], "reach": key(t, [[0.1, 0.0], [0.5, 0.20], [0.72, 0.24], [0.95, 0.62], [1.2, 1.5]]), "beam": key(t, [[1.0, -0.5], [2.1, 1.5]])})
	camera(boss, page.foe, t, [[0.0, 1420.0, Vector2(0.5, 0.42), Vector2(1050, 560)], [2.22, 1480.0, Vector2(0.5, 0.42), Vector2(1050, 560)],
		[2.42, 1720.0, EYE[art], Vector2(1190, 505)], [3.4, 1780.0, EYE[art], Vector2(1190, 505)]], 4.0)
	boss.position += Vector2(window(t, 1.75, 2.2, 0.1) * sin(t * 150.0) * 4.0, 0) + jolt(t, 2.3)       # 铁链绷紧，整个人跟着一颤


# ---------- 焚香机灯：黑里一圈香火亮起；烟往下沉，炉身浮出；炉眼睁开；烟散进雨里 ----------

func _censer(t: float) -> void:
	lit(page.art, key(t, [[0.0, 0.0], [1.0, 0.08], [2.15, 0.36], [2.4, 0.7], [3.4, 0.7], [4.0, 1.0]]), key(t, [[1.0, 0.0], [2.2, 0.4], [3.4, 1.0]]), key(t, [[1.0, 0.0], [2.2, 0.4], [3.4, 1.0]]))
	zoom(key(t, [[0.0, 1.3], [2.25, 1.24], [2.4, 1.16], [3.4, 1.13], [4.0, 1.0]]), Vector2(1060, 520))
	boss.modulate.a = ramp(t, 1.05, 1.3)
	lit(boss, key(t, [[1.15, 0.0], [2.15, 0.5], [2.4, 1.0]]), key(t, [[1.2, 0.0], [2.1, 0.35], [2.32, 0.35], [2.5, 1.5], [2.9, 1.0]]), key(t, [[1.1, 0.0], [1.7, 1.0]]))
	set_on(boss, {"from": HEART[art], "reach": key(t, [[2.3, 0.05], [2.6, 0.12], [2.95, 1.6]]) if t >= 2.3 else 1.6, "fog": key(t, [[1.1, 0.25], [2.1, 1.3]])})
	camera(boss, page.foe, t, [[0.0, 880.0, Vector2(0.43, 0.46), Vector2(1010, 470)], [2.22, 930.0, Vector2(0.43, 0.46), Vector2(1010, 560)],
		[2.42, 1560.0, EYE[art], Vector2(1190, 560)], [3.4, 1620.0, EYE[art], Vector2(1190, 560)]], 4.0)
	boss.position += jolt(t, 2.3)
	for i in extra.size():
		var s: Sprite2D = extra[i]
		s.flip_h = i == 1
		s.position = Vector2(760 + i * 290, lerpf(-160.0, 660.0, ramp(t, 0.75 + i * 0.1, 2.3)) + sin(t * 1.3 + i * 2.0) * 24.0)
		s.rotation = [0.5, -0.5, 2.7][i] + t * 0.16 * (1 if i % 2 else -1)
		s.scale = Vector2.ONE * (3.4 + t * 0.5)
		s.modulate.a = 0.62 * window(t, 0.7, 2.55, 0.5) + 0.35 * window(t, 3.2, 4.0, 0.25)


## 一圈香头挨个点着，末了收拢到炉肩上
func _incense(t: float) -> void:
	var close := ramp(t, 1.1, 2.1)
	var mid := Vector2(1010, 560).lerp(boss.position + boss.size * Vector2(0.43, 0.40), close)
	var r := Vector2(400, 118).lerp(Vector2(boss.size.x * 0.24, boss.size.x * 0.055), close)
	for i in 18:
		var on := ramp(t, 0.1 + i * 0.045, 0.16 + i * 0.045) * (1.0 - ramp(t, 2.15, 2.3))
		if on <= 0.0: continue
		var a := i * TAU / 18.0 - 1.2 + t * 0.12
		var p := mid + Vector2(cos(a), sin(a)) * r
		var heat := on * (0.8 + 0.2 * sin(t * 9.0 + i * 1.7))
		glow(p, 34.0, Color(Pal.YANG, 0.8 * heat))
		glow(p, 11.0, Color(2.8, 1.0, 0.5, heat))
		for j in 5: paint.draw_line(p + _wisp(t, i, j), p + _wisp(t, i, j + 1), Color(Pal.YIN, 0.13 * on * (1.0 - j / 5.0)), 2.0, true)


func _wisp(t: float, i: int, j: int) -> Vector2:
	return Vector2(sin(t * 2.4 + i + j * 0.9) * j * 3.2, -j * 15.0)


# ---------- 霜弦：满桥红灯同时熄灭；只剩一根银青色的弦，颤了一下；面甲的竖缝亮起；灯重新亮起 ----------

func _froststring(t: float) -> void:
	var gutter := 1.0 - 0.55 * window(t, 0.28, 0.40, 0.04)               # 灭之前先暗一暗
	lit(page.art, key(t, [[0.0, 1.0], [0.42, 0.95], [0.62, 0.20], [2.2, 0.16], [2.4, 0.45], [3.4, 0.45], [4.0, 1.0]]), gutter * key(t, [[0.0, 1.5], [0.44, 1.4], [0.52, 0.0], [3.4, 0.0], [3.5, 1.5], [3.58, 0.3], [3.68, 1.3], [4.0, 1.0]]), key(t, [[0.5, 1.0], [0.7, 0.2], [3.4, 0.4], [4.0, 1.0]]))
	zoom(key(t, [[0.0, 1.0], [0.6, 1.02], [2.25, 1.12], [2.4, 1.28], [3.4, 1.31], [4.0, 1.0]]), Vector2(1130, 520))
	boss.modulate.a = ramp(t, 0.62, 0.95)               # 灯亮着的时候，台前没有人
	lit(boss, key(t, [[1.5, 0.0], [2.2, 0.16], [2.5, 0.95], [3.4, 1.0]]), key(t, [[2.3, 0.0], [2.7, 1.0]]), key(t, [[1.6, 0.0], [2.2, 0.4], [2.34, 0.4], [2.5, 1.9], [2.9, 1.15], [4.0, 1.0]]))
	set_on(boss, {"from": HEART[art], "reach": key(t, [[2.3, 0.02], [2.5, 0.07], [3.0, 1.6]]) if t >= 2.3 else 1.6})
	camera(boss, page.foe, t, [[0.0, 1180.0, Vector2(0.5, 0.30), Vector2(1010, 400)], [2.22, 1240.0, Vector2(0.5, 0.30), Vector2(1010, 400)],
		[2.42, 2350.0, EYE[art], Vector2(1210, 470)], [3.4, 2450.0, EYE[art], Vector2(1210, 470)]], 4.0)
	boss.position += jolt(t, 2.3)


## 一根弦横过整个画面，第 1.5 秒被拨了一下
func _string(t: float) -> void:
	var since := maxf(0.0, t - 1.5)
	var on := ramp(t, 1.5, 1.53)
	wire(ramp(t, 0.95, 1.3), 46.0 * exp(-since * 3.2) * sin(since * 62.0) * on, 14.0 * exp(-since * 2.2) * sin(since * 101.0) * on, (1.0 - ramp(t, 3.35, 3.7)), 1.0 + 1.6 * exp(-since * 4.0) * on)


# ---------- 无常机傀：星盘上方光轮先转；它从判官身后站起；银色面甲映出主角；光轮停住 ----------

func _wuchang(t: float) -> void:
	var sit := Vector2(1015, 700)                       # 判官坐的地方，镜头盯着这里
	var k: float = key(t, [[0.0, 1.46], [2.25, 1.36], [2.4, 1.30], [3.4, 1.27], [4.0, 1.0]])
	var dim: float = key(t, [[0.0, 0.0], [0.5, 0.46], [2.15, 0.6], [2.4, 0.6], [3.4, 0.6], [4.0, 1.0]])
	var red: float = key(t, [[0.2, 0.0], [2.2, 0.6], [4.0, 1.0]])
	var ice: float = key(t, [[0.2, 0.0], [2.2, 0.6], [4.0, 1.0]])
	lit(page.art, dim, red, ice)
	zoom(k, sit)
	# 判官另抠了一张，叠在它前头，跟着场景一起推
	var judge: TextureRect = extra[1]
	var r := Rect2(JUDGE.position * 1920.0 / 1344.0, JUDGE.size * 1920.0 / 1344.0)
	r = page.on_plate(Rect2(sit + (r.position - sit) * k, r.size * k))
	judge.position = r.position
	judge.size = r.size
	judge.visible = t < 2.3
	lit(judge, dim * murk(), red * murk(), ice * murk())
	boss.modulate.a = ramp(t, 1.0, 1.25)
	lit(boss, key(t, [[1.0, 0.0], [2.15, 0.72], [2.4, 1.0]]), key(t, [[1.1, 0.0], [2.1, 1.0]]), key(t, [[1.1, 0.0], [2.1, 1.0]]))
	set_on(boss, {"fog": key(t, [[2.26, 0.60], [2.42, 1.3]])})
	camera(boss, page.foe, t, [[1.0, 1230.0, Vector2(0.5, 0.205), Vector2(1015, 690)], [2.15, 1260.0, Vector2(0.5, 0.205), Vector2(1015, 262)], [2.24, 1262.0, Vector2(0.5, 0.205), Vector2(1015, 262)],
		[2.42, 2700.0, EYE[art], Vector2(1200, 540)], [3.4, 2820.0, EYE[art], Vector2(1200, 540)]], 4.0)
	boss.position += jolt(t, 2.3)
	# 光轮转在它脑后，镜头拉远时停住，和画上的那一圈合在一起
	var wheel: Sprite2D = extra[0]
	var nape := boss.position + boss.size * Vector2(0.5, 0.205)
	wheel.position = nape if t > 2.15 else Vector2(1015, 262)
	wheel.scale = Vector2.ONE * (boss.size.x * 0.00186 if t > 2.15 else 1.78 - 0.25 * (1.0 - ramp(t, 0.1, 0.9)))
	wheel.rotation = 3.4 * (minf(t, 3.4) - 0.32 * sin(minf(t, 3.4) * 1.4)) + 0.5 * ramp(t, 3.4, 3.75)
	wheel.modulate.a = key(t, [[0.1, 0.0], [0.5, 1.0], [2.2, 0.85], [2.42, 0.28], [3.4, 0.28], [3.5, 0.9], [4.0, 0.0]])
	# 面甲里映着主角，跟着面甲走
	var face: TextureRect = extra[2]
	face.size = boss.size * Vector2(0.074, 0.082)
	face.position = boss.position + boss.size * Vector2(0.4985, 0.300) - face.size / 2
	face.modulate.a = window(t, 2.45, 3.6, 0.3)


# ---------- 织墨行者：主角抬手，镜里的人也抬手；主角停了，镜里的人还在动；镜面裂开；化成墨 ----------

func _self(t: float) -> void:
	var wash: float = key(t, [[0.1, 0.0], [0.5, 0.8], [2.2, 0.3], [4.0, 1.0]])
	lit(page.art, key(t, [[0.0, 0.0], [0.4, 0.62], [1.1, 0.62], [2.2, 0.34], [2.4, 0.46], [MEND, 0.46], [MEND + 0.01, 1.0]]), wash, wash)
	zoom(1.0 if t >= MEND else key(t, [[0.0, 1.12], [2.25, 1.16], [2.4, 1.34], [3.6, 1.38]]), Vector2(960, 520))
	extra[0].material.set_shader_parameter("fill", window(t, 3.36, 3.98, 0.26))
	hero.visible = t < 2.25 or t >= MEND
	twin.visible = t < 2.25
	boss.visible = t > 1.4
	near(boss, 1.0 if t >= 2.25 and t < MEND else 0.0)
	if t >= MEND:
		for x in [[hero, page.hero], [boss, page.foe]]:
			stand(x[0], x[1].tall, Vector2(0.5, 1.0), x[1].home)
			lit(x[0], 1.0, 1.0, 1.0)
		return
	if t >= 2.25:
		lit(boss, 1.0, 1.2, 1.2)
		stand(boss, 1800.0 + 420.0 * ramp(t, 2.25, 2.44) + 60.0 * (t - 2.25), EYE[art], Vector2(1235, 470))
		boss.position += jolt(t, 2.3)
		return
	# 隔着镜面对站：同一个人，左右相反。主角停在第 1.05 秒，镜里的人接着往前走，走着走着变了脸
	var still := 1008.0 + 16.0 * t
	var step := 26.0 * ramp(minf(t, 1.05), 0.2, 1.0)
	stand(hero, still, Vector2(0.5, 0.42), Vector2(560 + step, 610))
	lit(hero, key(t, [[0.1, 0.0], [0.5, 0.95], [1.1, 0.95], [1.5, 0.5], [2.25, 0.4]]), 1.0, 1.0)
	for n in [twin, boss]:
		stand(n, still, Vector2(0.5, 0.42), Vector2(1360 - step - 96.0 * ramp(t, 1.05, 2.15), 610))
	lit(twin, key(t, [[0.1, 0.0], [0.5, 0.95]]), 1.0, 1.0)
	set_on(twin, {"ink": ramp(t, 1.45, 2.15)})
	var fire: float = key(t, [[1.5, 0.3], [2.2, 1.2]])
	lit(boss, key(t, [[1.4, 0.2], [2.2, 0.85]]), fire, fire)


## 镜缝、掌心那一点光，和后来的裂纹
func _mirror(t: float) -> void:
	var tone := Pal.YANG if page.d.pol > 0 else Pal.YIN
	if t >= 2.25: return cracks(Vector2(1235, 470), ramp(t, 2.36, 2.62), (1.0 - ramp(t, 3.5, 3.62)) * (1.0 + 2.0 * (1.0 - ramp(t, 2.4, 2.8))), tone)
	var a := ramp(t, 0.15, 0.45) * (1.0 - ramp(t, 2.1, 2.25))
	paint.draw_line(Vector2(960, -360), Vector2(960, 1440), Color(Pal.YIN, 0.10 * a * (1.0 + ramp(t, 1.1, 2.15) * 2.0)), 26.0, true)
	paint.draw_line(Vector2(960, -360), Vector2(960, 1440), Color(0.9, 1.3, 1.5, 0.5 * a), 2.2, true)
	for i in 4:
		var y := fposmod(t * 260.0 + i * 330.0, 1400.0) - 160.0
		paint.draw_line(Vector2(960, y), Vector2(960, y + 100.0), Color(1.8, 2.3, 2.6, 0.55 * a), 3.0, true)
	var rise := 84.0 * ramp(minf(t, 1.05), 0.25, 1.05)
	var mine := ramp(t, 0.2, 0.5) * (1.0 - ramp(t, 1.05, 1.35))
	var his := ramp(t, 0.2, 0.5)
	var turn := ramp(t, 1.05, 1.6)
	var p := hero.position + hero.size * Vector2(0.925, 0.255) - Vector2(0, rise)
	glow(p, 92.0, Color(Pal.YIN, 0.8 * mine))
	glow(p, 30.0, Color(2.4, 2.7, 2.9, mine))
	p = twin.position + twin.size * Vector2(0.075, 0.255) - Vector2(0, rise + 190.0 * ramp(t, 1.05, 2.1))
	glow(p, 92.0 + 90.0 * turn, Color(Pal.YIN.lerp(tone, turn), 0.85 * his))
	glow(p, 30.0 + 14.0 * turn, Color(Color(2.4, 2.7, 2.9).lerp(tone * 3.0, turn * 0.8), his))
