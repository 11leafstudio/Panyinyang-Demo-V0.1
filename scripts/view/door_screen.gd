class_name DoorScreen
extends Screen
## 阴阳双扉：每一步只做一次二选一。

const WHAT := {
	"duel": ["对决", "胜出后，三选一获得新牌"],
	"desk": ["勘案", "每得一条真证，首领的定印减少 {truth_seals} 枚"],
	"visit": ["夜访", "登门问一名嫌疑人，每问一句，心劫加剧 {ask_heart}"],
	"vault": ["经脉秘库", "无需交手，直接获得一件证物"],
	"pawnshop": ["当铺", "以心劫换取新牌，或舍弃一张旧牌"],
	"pavilion": ["香炉亭", "平复心劫，或恢复 1 点神识"]}
const HOURLY := {1: "只查得到红线：谁动的手", -1: "只查得到银线：谁布的局"}      ## 听雨亭案
const SPOT := {1: Rect2(392, 528, 252, 392), -1: Rect2(1296, 542, 268, 376)}

const LOC := {"vault": "loc_vault", "pawnshop": "loc_pawnshop", "pavilion": "loc_pavilion", "visit": "loc_alley"}

var run
var swirls := {}                    ## 哪一侧 -> 门里那层漩涡


func build() -> void:
	backdrop(load("res://assets/04_Detective_and_Tabletop/gates.webp"))
	air = ["wind"]
	leave = ""                    # 推门进去，不是翻页
	var doors: Dictionary = run.doors()
	for side in SPOT: _door(side, doors[side])
	# 心劫徽记
	var v: int = run.heart
	var state := "心劫　" + _heart(v)
	Pal.ink(plate, "blot", Rect2(752, 356, 416, 200) if run.signs.is_empty() else Rect2(728, 344, 464, 256), Color(Pal.INK, 0.96))
	Pal.label(plate, state, Vector2(660, 400), 30, Pal.BOLD, Pal.side(signi(v)), 600, HORIZONTAL_ALIGNMENT_CENTER)
	SpiritRow.make(plate, Vector2(872, 442)).show_left(run.spirit, int(run.t.spirit))
	Pal.label(plate, Words.proofs(run.file), Vector2(660, 484), 24, Pal.HEAD, Pal.DIM, 600, HORIZONTAL_ALIGNMENT_CENTER)
	if not run.signs.is_empty(): Pal.label(plate, "卦签　" + " ".join(run.signs.map(func(id): return run.trigrams[id].name)), Vector2(660, 518), 24, Pal.HEAD, Pal.FROST, 600, HORIZONTAL_ALIGNMENT_CENTER)
	_slip()
	# 行程：几道门，再加首领。窗口偏方时跟着门往下让，偏扁时收窄，排进两块门牌之间。
	var n: int = run.steps.size()
	var y := minf(maxf(1012.0, on_plate(Rect2(0, 1006, 0, 0)).position.y), size.y - stage.position.y - 56.0)
	var gap := 150.0 if y > on_plate(Rect2(0, 990, 0, 0)).position.y else 84.0
	for i in n + 1:
		var name: String = run.steps[i].name if i < n else run.file.doc.boss.word
		var c := Pal.DIM
		if i < run.step: c = Pal.side(run.path[i])
		elif i == run.step: c = Pal.FROST
		Pal.rim(Pal.label(stage, name, Vector2(895 + (i - n / 2.0) * gap, y - (8 if i == run.step else 0)), 38 if i == run.step else 26, Pal.DISPLAY if i == run.step else Pal.HEAD, c, 130, HORIZONTAL_ALIGNMENT_CENTER))
	await teach("tip_doors")
	if _due() != "": await teach("tip_due")
	if run.file.doc.get("split", false) and doors[1].kind == "desk": await teach("tip_hours")


func _spots() -> Dictionary:
	return {"left": on_plate(Rect2(186, 500, 582, 508)), "right": on_plate(Rect2(1152, 500, 620, 508)), "heart": on_plate(Rect2(790, 392, 340, 90)), "due": Rect2(620, 26, 680, 128)}


## 当期：走完这一程，哪一件证物会被赎走。没有就是空的
func _due() -> String:
	if run.step >= run.file.due.size(): return ""
	for s in run.file.doc.scenes:
		for e in s.items: if e.id == run.file.due[run.step]: return "%s的「%s」" % [s.name, e.name]
	return ""


## 门上贴的那张票：案子的名字，和今天到期的证物
func _slip() -> void:
	var due := _due()
	var title: String = run.file.doc.case.name + Words.night(run)
	if due == "":
		Pal.rim(Pal.label(stage, title, Vector2(0, 40), 34, Pal.HEAD, Pal.FROST, 1920, HORIZONTAL_ALIGNMENT_CENTER))
		return
	Pal.paper(stage, Rect2(630, 30, 660, 118), 9.0)
	Pal.label(stage, title, Vector2(630, 44), 26, Pal.HEAD, Pal.PAPER_INK, 560, HORIZONTAL_ALIGNMENT_CENTER)
	Pal.label(stage, "此行之后，%s被赎走。" % due, Vector2(630, 90), 24, Pal.SERIF, Pal.PAPER_INK, 560, HORIZONTAL_ALIGNMENT_CENTER)
	Pal.ink(stage, "seal_redeemed", Rect2(1186, 44, 88, 88), Color(Pal.SEAL, 0.85))


func _heart(v: int) -> String:
	return "居中" if v == 0 else TiltGauge.amount(v)


func _door(side: int, to: Dictionary) -> void:
	var r: Rect2 = SPOT[side]
	var col: Color = Pal.YANG if side > 0 else Pal.YIN
	var swirl := ColorRect.new()
	swirl.position = r.position
	swirl.size = r.size
	swirl.material = Pal.shader("res://shaders/vortex.gdshader", {"noise": Pal.NOISE, "tint": col, "gain": 0.7, "look": 0.0, "spin": 0.22 * side}.merged(_beyond(to, r.size)))
	swirls[side] = swirl.material
	swirl.mouse_filter = Control.MOUSE_FILTER_STOP
	swirl.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	plate.add_child(swirl)
	# 匾挂在门的外侧。窗口偏方时两边会被裁掉，往里让一点
	var cut := -plate.position.x / plate.scale.x + 92.0
	Pal.plaque(plate, "阳门" if side > 0 else "阴门", Vector2(maxf(270.0, cut) if side > 0 else minf(1686.0, 1920.0 - cut), 660), 104, Pal.side(side))
	var w: Array = WHAT[to.kind]
	var title: String = w[0]
	if to.kind == "duel":
		var names: Array = to.pool_ids.map(func(id): return run.foes[id].name)
		title = "对决·" + " 或 ".join(names)
	elif to.kind == "desk": title = "勘案·" + run.file.desk(to.scene_id).name
	var text := Words.plain(w[1])
	if to.kind == "desk" and run.file.doc.get("split", false):
		title += "　" + BoardScreen.HOUR[side]
		text = HOURLY[side]
	var x := 250.0 if side > 0 else 1170.0
	Pal.slab(plate, Rect2(x, 868, 500, 128))
	Pal.label(plate, title, Vector2(x + 30, 880), 29, Pal.HEAD, Pal.side(side), 440)
	Pal.label(plate, text, Vector2(x + 30, 920), 22, Pal.UI, Pal.FROST, 440)
	var top: int = int(run.t.heart_max) - 1
	var next := clampi(run.heart + side * int(run.t.door_heart), -top, top)
	Pal.label(plate, "入门后，心劫由%s变为%s" % [_heart(run.heart) + (" " if run.heart != 0 else ""), _heart(next)] if next != run.heart else "心劫不再偏移", Vector2(x + 30, 954), 20, Pal.UI, Pal.DIM, 440)
	swirl.mouse_entered.connect(_peer.bind(side, 1.0, 0.25))
	swirl.mouse_exited.connect(_peer.bind(side, 0.0, 0.3))
	swirl.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed: choose(side))


## 门后是哪里：现场、对决的场景，或者秘库、当铺这些去处。门框窄，只取画里最要紧的那一条
func _beyond(to: Dictionary, door: Vector2) -> Dictionary:
	var t: Texture2D
	var focus := 0.5
	if LOC.has(to.kind): t = Pal.tex(LOC[to.kind])
	else:
		var id: String = run.file.doc.field_id if to.kind == "duel" else run.file.doc.scenes.filter(func(s): return s.id == to.scene_id)[0].place_id
		t = Place.art(id)
		focus = Place.of(id).get("focus", 0.5)
	var r := Rect2(Vector2.ZERO, t.get_size())
	if t is AtlasTexture:
		r = t.region
		t = t.atlas
	var wide := r.size.y * door.x / door.y
	r = Rect2(r.position.x + clampf(r.size.x * focus - wide / 2, 0.0, r.size.x - wide), r.position.y, wide, r.size.y)
	return {"view": t, "area": Vector4(r.position.x / t.get_width(), r.position.y / t.get_height(), r.size.x / t.get_width(), r.size.y / t.get_height())}


## 停在门前，漩涡退开，看得更清楚
func _peer(side: int, to: float, time: float) -> void:
	var m: ShaderMaterial = swirls[side]
	var tw := create_tween().set_parallel()
	tw.tween_method(Pal.uniform.bind(m, "look"), m.get_shader_parameter("look"), to, time)
	tw.tween_method(Pal.uniform.bind(m, "gain"), m.get_shader_parameter("gain"), 0.7 + to * 0.7, time)


var _gone := false

func choose(side: int) -> void:
	if _gone: return
	_gone = true
	Sound.play("door")
	Sound.play("swap", 0.85, 0.0, 0.1)
	var c := SPOT[side].get_center() as Vector2
	plate.pivot_offset = c
	_peer(side, 1.0, 0.2)
	vfx("burst", c, 700, 0.0, Pal.side(side) * 1.4, 0.6, plate)
	var tw := create_tween().set_parallel()
	tw.tween_property(plate, "scale", plate.scale * 3.2, 0.55).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.tween_property(stage, "modulate:a", 0.0, 0.3)
	await tw.finished
	done.emit(side)
