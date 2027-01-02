class_name CardView
extends Control
## 一张牌。设计尺寸 270×382，手牌按 0.7 显示，悬停放大。

const BOX := Vector2(270, 382)
const STAMP := {"evidence": "seal_proof", "person": "seal_verdict"}      ## 右上角的小印：证物盖“证”，判决得来的盖“判”

signal picked(card: CardView)
signal dropped(card: CardView, at: Vector2)

var id := ""
var pol := 0
var proof := false                  ## 写在一页纸上的：证物，还有冤案
var line := 0.0                     ## 名字底下那道线的高度
var words: Array = []
var num: Label
var drop: TextureRect
var relic: TextureRect              ## 证物的图
var small := false                  ## 躺在卦槽里：只留画和重量
var home := Vector2.ZERO
var home_turn := 0.0
var rest_scale := 0.7
var draggable := true
var locked := false
var _grab := Vector2.ZERO
var _down := false
var _moved := false
var _tw: Tween
var _glow: Panel


static func make(card: Dictionary, can_drag := true) -> CardView:
	var v := CardView.new()
	v.id = card.id
	v.draggable = can_drag
	v.size = BOX
	v.pivot_offset = BOX / 2
	v.pol = int(card.pol)
	v.proof = card.kind in ["evidence", "wrong"]
	var fg := Pal.PAPER_INK if v.proof else Pal.FROST
	# 招式和判决是一整幅画，证物是一页纸。画和纸都垫在本节点的细线底下
	if v.proof:
		Pal.paper(v, Rect2(Vector2.ZERO, BOX), 7.0).show_behind_parent = true
		if card.kind == "wrong": v.relic = Pal.ink(v, card.art, Rect2(44, 40, 176, 176), Pal.SEAL)
		else: v.relic = Pal.pic(v, Pal.tex(card.art), Rect2(44, 40, 182, 176))
		v.relic.show_behind_parent = true
	else:
		var art := Pal.pic(v, Pal.tex(card.art), Rect2(Vector2.ZERO, BOX), TextureRect.STRETCH_KEEP_ASPECT_COVERED)
		art.show_behind_parent = true
		art.material = Pal.shader("res://shaders/card.gdshader", {"noise": Pal.NOISE, "size": BOX, "ink_from": 0.48 if card.text != "" else 0.62, "seed": fposmod(card.id.hash() * 0.013, 1.0)})
	if STAMP.has(card.kind): Pal.ink(v, STAMP[card.kind], Rect2(214, 18, 38, 38), Pal.SEAL)
	v.drop = Pal.ink(v, "blot", Rect2(-12, -12, 104, 104), Color(Pal.INK, 0.94))
	v.drop.show_behind_parent = true
	v.num = Pal.label(v, "=" if card.effect in ["echo", "mirror", "fever", "rest"] else str(int(card.weight)), Vector2(0, 2), 58, Pal.BOLD, Color.WHITE, 80, HORIZONTAL_ALIGNMENT_CENTER)
	for c in [v.drop, v.num]: c.visible = card.effect != "dead"
	var low: bool = card.text == ""
	v.line = 322.0 if low else 272.0
	v.words.append(Pal.label(v, card.name, Vector2(24, v.line - 56), 48 if card.name.length() < 5 else 44, Pal.DISPLAY, fg))
	if not low:
		var l := Pal.label(v, Words.plain(card.text), Vector2(24, v.line + 8), 22, Pal.UI, fg, 226)
		l.add_theme_constant_override("line_spacing", -3)
		v.words.append(l)
	if v.pol == 0: v.words.append(Pal.pic(v, Pal.tex("orb_taiji"), Rect2(BOX.x - 57, v.line - 20, 40, 40)))
	v.mouse_entered.connect(v._hover.bind(true))
	v.mouse_exited.connect(v._hover.bind(false))
	return v


## 细线框、名字底下那道线、右下角的卦
func _draw() -> void:
	if small: return
	var c := Color(Pal.side(pol), 0.85)
	if proof: c = Color(Pal.YANG.darkened(0.25) if pol > 0 else (Color("2f6e8c") if pol < 0 else Pal.PAPER_INK), 0.8)
	Hairline.draw_corners(self, Rect2(Vector2(11, 11), BOX - Vector2(22, 22)), 34.0, c, 2.0)
	draw_line(Vector2(24, line), Vector2(BOX.x - 62, line), c, 2.0, true)
	if pol != 0: Hairline.draw_gua(self, Rect2(BOX.x - 50, line - 11, 26, 22), 7 if pol > 0 else 0, c)


func brief(on: bool) -> void:
	small = on
	for w in words: w.visible = not on
	num.scale = Vector2.ONE * (2.0 if on else 1.0)
	drop.scale = num.scale
	if relic: relic.position = Vector2(64, 172) if on else Vector2(44, 40)      # 给放大的重量让开
	queue_redraw()


func place_at(pos: Vector2, turn := 0.0, time := 0.28) -> void:
	home = pos
	home_turn = turn
	if _tw: _tw.kill()
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tw = tw
	tw.tween_property(self, "position", pos, time)
	tw.tween_property(self, "rotation", turn, time)
	tw.tween_property(self, "scale", Vector2.ONE * rest_scale, time)


func lock(on: bool) -> void:
	locked = on
	modulate = Color(0.42, 0.42, 0.48) if on else Color.WHITE


## 引导和指点用的提示光：牌边一圈呼吸的亮边。
func glow(on: bool) -> void:
	if on == (_glow != null): return
	if not on:
		_glow.queue_free()
		_glow = null
		return
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = Color(Pal.FROST * 1.4, 1.0)
	sb.shadow_color = Color(Pal.FROST, 0.45)
	sb.shadow_size = 26
	sb.set_border_width_all(3)
	_glow = Panel.new()
	_glow.position = Vector2(-3, -3)
	_glow.size = size + Vector2(6, 6)
	_glow.show_behind_parent = true
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow.add_theme_stylebox_override("panel", sb)
	add_child(_glow)
	move_child(_glow, 0)              # 光在牌的最底下
	var tw := _glow.create_tween().set_loops()
	tw.tween_property(_glow, "modulate:a", 0.45, 0.55).from(1.0)
	tw.tween_property(_glow, "modulate:a", 1.0, 0.55)


## 拔不动：左右晃一下
func nudge() -> void:
	Sound.play("tap", 0.7)
	var tw := create_tween()
	for a in [0.09, -0.09, 0.05, 0.0]: tw.tween_property(self, "rotation", a, 0.05)


func _hover(on: bool) -> void:
	if _down or small: return
	z_index = 30 if on else 0
	if _tw: _tw.kill()
	var tw := create_tween().set_parallel()
	_tw = tw
	var up := Vector2(0, -74 if draggable else -8)
	tw.tween_property(self, "position", home + up if on else home, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "scale", Vector2.ONE * rest_scale * (1.32 if on and draggable else (1.05 if on else 1.0)), 0.14)
	tw.tween_property(self, "rotation", 0.0 if on else home_turn, 0.14)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed and not locked:
			_down = true
			_moved = false
			Sound.play("lift")
			_grab = get_global_mouse_position() - global_position
		elif not e.pressed and _down:
			_down = false
			if _moved and draggable: dropped.emit(self, get_global_mouse_position())
			else: picked.emit(self)
		accept_event()
	elif e is InputEventMouseMotion and _down and draggable:
		var to := get_global_mouse_position() - _grab
		if _moved or to.distance_to(global_position) > 14.0:
			_moved = true
			if small: z_index = 40
			global_position = to
			rotation = clampf(e.relative.x * 0.01, -0.2, 0.2)
