class_name InkButton
extends Button
## 墨笔按钮：底下一笔墨。悬停时朱砂从左扫到右，按下转寒银。不用金属框。

var base: TextureRect
var sweep: TextureRect
var on := false                     ## 选中的页签、画笔：那一笔留着
var tone := Pal.SEAL
var cue := "tap"                   ## 按下响哪一声。翻页的钮换成 page

var _tw: Tween


func _init() -> void:
	add_theme_font_override("font", Pal.HEAD)
	for s in ["normal", "hover", "pressed", "disabled", "focus"]: add_theme_stylebox_override(s, StyleBoxEmpty.new())
	add_theme_color_override("font_color", Pal.FROST)
	add_theme_color_override("font_hover_color", Color.WHITE)
	add_theme_color_override("font_pressed_color", Pal.INK)
	add_theme_color_override("font_hover_pressed_color", Pal.INK)
	add_theme_color_override("font_disabled_color", Color(Pal.DIM, 0.5))
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _ready() -> void:
	# 笔触的实心段要托住字，飞白甩到按钮外面去
	var long := size.x > size.y * 3.6
	var r := Rect2(-0.07 * size.x, -0.2 * size.y, size.x * (1.5 if long else 1.28), size.y * 1.4)
	base = Pal.ink(self, "stroke" if long else "stroke_s", r, Color("272c36", 0.96))
	sweep = Pal.ink(self, "stroke" if long else "stroke_s", r, tone)
	sweep.material = Pal.shader("res://shaders/sweep.gdshader", {"noise": Pal.NOISE, "fill": 0.0})
	for t in [base, sweep]: t.show_behind_parent = true
	mouse_entered.connect(_flow.bind(1.0))
	mouse_exited.connect(_flow.bind(0.0))
	button_down.connect(func(): sweep.modulate = Pal.YIN)
	button_up.connect(func(): sweep.modulate = tone)
	pressed.connect(func(): Sound.play(cue))
	mark(on)


func _flow(to: float) -> void:
	if disabled: return
	if on: to = 1.0
	if _tw: _tw.kill()
	_tw = create_tween()
	_tw.tween_method(Pal.uniform.bind(sweep.material, "fill"), sweep.material.get_shader_parameter("fill"), to, 0.2 if to > 0.0 else 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## 选中与否。选中的那一笔一直留着。
func mark(yes: bool, color := tone) -> void:
	on = yes
	tone = color
	if not sweep: return
	sweep.modulate = tone
	_flow(1.0 if yes else 0.0)


func _process(_dt: float) -> void:
	modulate.a = 0.45 if disabled else 1.0
