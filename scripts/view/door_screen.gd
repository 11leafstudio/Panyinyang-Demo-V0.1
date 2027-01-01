class_name DoorScreen
extends Screen
## 阴阳双扉：每一步只做一次二选一。

const WHAT := {
	"duel": ["对决", "胜出后，三选一获得新牌"],
	"desk": ["勘案", "指认正确的证物收入牌组，并削弱首领"],
	"vault": ["经脉秘库", "无需交手，直接获得一件证物"],
	"pawnshop": ["当铺", "以心劫换取新牌，或舍弃一张旧牌"],
	"pavilion": ["香炉亭", "平复心劫，或恢复 1 点神识"]}
const SPOT := {1: Rect2(392, 528, 252, 392), -1: Rect2(1296, 542, 268, 376)}

var run


func build() -> void:
	backdrop(load("res://assets/04_Detective_and_Tabletop/gates.webp"))
	var doors: Dictionary = run.doors()
	for side in SPOT: _door(side, doors[side])
	# 心劫徽记
	var v: int = run.heart
	var state := "心劫　" + _heart(v)
	var l := Pal.label(plate, state, Vector2(660, 420), 30, Pal.BOLD, Pal.side(signi(v)), 600, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_color_override("font_outline_color", Pal.INK)
	l.add_theme_constant_override("outline_size", 14)
	SpiritRow.make(plate, Vector2(872, 462)).show_left(run.spirit, int(run.t.spirit))
	# 行程：五道门，再加首领。窗口偏方时跟着门往下让，偏扁时收窄，排进两块门牌之间。
	var n: int = run.doc.steps.size()
	var y := minf(maxf(1012.0, on_plate(Rect2(0, 1006, 0, 0)).position.y), size.y - stage.position.y - 56.0)
	var gap := 150.0 if y > on_plate(Rect2(0, 990, 0, 0)).position.y else 84.0
	for i in n + 1:
		var name: String = run.doc.steps[i].name if i < n else "无常"
		var c := Pal.DIM
		if i < run.step: c = Pal.side(run.path[i])
		elif i == run.step: c = Pal.FROST
		var t := Pal.label(stage, name, Vector2(895 + (i - n / 2.0) * gap, y), 30 if i == run.step else 24, Pal.DISPLAY, c, 130, HORIZONTAL_ALIGNMENT_CENTER)
		t.add_theme_color_override("font_outline_color", Pal.INK)
		t.add_theme_constant_override("outline_size", 14)
	await teach("tip_doors")


func _spots() -> Dictionary:
	return {"left": on_plate(Rect2(232, 516, 536, 492)), "right": on_plate(Rect2(1152, 516, 536, 492)), "heart": on_plate(Rect2(800, 408, 320, 92))}


func _heart(v: int) -> String:
	return "居中" if v == 0 else TiltGauge.amount(v)


func _door(side: int, to: Dictionary) -> void:
	var r: Rect2 = SPOT[side]
	var col: Color = Pal.YANG if side > 0 else Pal.YIN
	var swirl := ColorRect.new()
	swirl.position = r.position
	swirl.size = r.size
	swirl.material = Pal.shader("res://shaders/vortex.gdshader", {"noise": Pal.NOISE, "tint": col, "gain": 0.7, "spin": 0.22 * side})
	swirl.mouse_filter = Control.MOUSE_FILTER_STOP
	swirl.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	plate.add_child(swirl)
	var sign := Pal.plaque(plate, "阳门" if side > 0 else "阴门", Vector2(r.position.x + (-148 if side > 0 else r.size.x + 48), 560), 62, Pal.side(side))
	sign.add_theme_color_override("font_outline_color", Pal.INK)
	sign.add_theme_constant_override("outline_size", 20)
	var w: Array = WHAT[to.kind]
	var title: String = w[0]
	if to.kind == "duel":
		var names: Array = to.pool_ids.map(func(id): return run.foes[id].name)
		title = "对决·" + " 或 ".join(names)
	elif to.kind == "desk": title = "勘案·" + run.puzzle(to.puzzle_id).name
	var x := 250.0 if side > 0 else 1170.0
	Pal.panel(plate, "panel_dialog", Rect2(x, 868, 500, 128), 50, 0.6)
	Pal.label(plate, title, Vector2(x + 30, 884), 28, Pal.BOLD, Pal.side(side), 440)
	Pal.label(plate, w[1], Vector2(x + 30, 920), 22, Pal.UI, Pal.FROST, 440)
	var top: int = int(run.t.heart_max) - 1
	var next := clampi(run.heart + side * int(run.t.door_heart), -top, top)
	Pal.label(plate, "入门后，心劫由%s变为%s" % [_heart(run.heart) + (" " if run.heart != 0 else ""), _heart(next)] if next != run.heart else "心劫不再偏移", Vector2(x + 30, 954), 20, Pal.UI, Pal.DIM, 440)
	var m: ShaderMaterial = swirl.material
	swirl.mouse_entered.connect(func(): create_tween().tween_method(Pal.uniform.bind(m, "gain"), m.get_shader_parameter("gain"), 1.7, 0.2))
	swirl.mouse_exited.connect(func(): create_tween().tween_method(Pal.uniform.bind(m, "gain"), m.get_shader_parameter("gain"), 0.7, 0.3))
	swirl.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed: choose(side))


var _gone := false

func choose(side: int) -> void:
	if _gone: return
	_gone = true
	var c := SPOT[side].get_center() as Vector2
	plate.pivot_offset = c
	vfx("burst", c, 700, 0.0, Pal.side(side) * 1.4, 0.6, plate)
	var tw := create_tween().set_parallel()
	tw.tween_property(plate, "scale", plate.scale * 3.2, 0.55).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.tween_property(stage, "modulate:a", 0.0, 0.3)
	await tw.finished
	done.emit(side)
