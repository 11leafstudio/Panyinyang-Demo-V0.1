class_name CardView
extends Control
## 一张牌。设计尺寸 270×382，手牌按 0.7 显示，悬停放大。

signal picked(card: CardView)
signal dropped(card: CardView, at: Vector2)

var id := ""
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
	v.size = Vector2(270, 382)
	v.pivot_offset = Vector2(135, 191)
	var p := int(card.pol)
	var ev: bool = card.kind == "evidence"
	var f := NinePatchRect.new()
	f.texture = Pal.tex("frame_taiji" if p == 0 else ("frame_yang" if p > 0 else "frame_yin"))
	f.patch_margin_left = 60
	f.patch_margin_right = 60
	f.patch_margin_top = 72
	f.patch_margin_bottom = 60
	f.size = v.size
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(f)
	var has_text: bool = card.text != ""
	var art := Rect2(37, 74, 196, 190 if has_text else 266)
	if ev: Pal.pic(v, Pal.tex(card.art), Rect2(47, 78, 176, 180))
	else:
		var box := Control.new()
		box.position = art.position
		box.size = art.size
		box.clip_contents = true
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(box)
		Pal.pic(box, Pal.tex(card.art), Rect2(-10, -14, 216, 277), TextureRect.STRETCH_SCALE)
	Pal.label(v, card.name, Vector2(66, 27), 26 if card.name.length() < 5 else 24, Pal.DISPLAY, Pal.PAPER_INK if p < 0 or p == 0 else Pal.FROST, 168, HORIZONTAL_ALIGNMENT_CENTER).autowrap_mode = TextServer.AUTOWRAP_OFF
	var w := "＝" if card.effect == "echo" else str(int(card.weight))
	var gem := Pal.label(v, w, Vector2(0, 2), 54, Pal.NUM, Color.WHITE, 70, HORIZONTAL_ALIGNMENT_CENTER)
	gem.add_theme_color_override("font_outline_color", Pal.YANG.darkened(0.55) if p > 0 else Pal.INK)
	gem.add_theme_constant_override("outline_size", 20)
	if has_text:
		var l := Pal.label(v, card.text, Vector2(42, 266), 22, Pal.UI, Pal.PAPER_INK, 186, HORIZONTAL_ALIGNMENT_LEFT)
		l.size.y = 76
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_constant_override("line_spacing", -4)
	v.mouse_entered.connect(v._hover.bind(true))
	v.mouse_exited.connect(v._hover.bind(false))
	return v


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
	sb.border_color = Color(Pal.FROST * 1.5, 1.0)
	sb.shadow_color = Color(Pal.FROST, 0.5)
	sb.shadow_size = 24
	sb.set_border_width_all(7)
	sb.set_corner_radius_all(16)
	_glow = Panel.new()
	_glow.position = Vector2(-7, -7)
	_glow.size = size + Vector2(14, 14)
	_glow.show_behind_parent = true
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow.add_theme_stylebox_override("panel", sb)
	add_child(_glow)
	var tw := _glow.create_tween().set_loops()
	tw.tween_property(_glow, "modulate:a", 0.45, 0.55).from(1.0)
	tw.tween_property(_glow, "modulate:a", 1.0, 0.55)


func _hover(on: bool) -> void:
	if _down: return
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
			global_position = to
			rotation = clampf(e.relative.x * 0.01, -0.2, 0.2)
