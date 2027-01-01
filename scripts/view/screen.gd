class_name Screen
extends Control
## 每一页的底子。plate 跟着背景图铺满窗口；stage 固定 1920×1080 居中，放界面。

signal done(result)

var plate := Control.new()
var stage := Control.new()
var main


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	for c in [plate, stage]:
		c.size = Vector2(1920, 1080)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)


func _ready() -> void:
	resized.connect(_fit)
	_fit()
	build()


func build() -> void:
	pass


func _fit() -> void:
	var k := maxf(size.x / 1920.0, size.y / 1080.0)
	plate.scale = Vector2.ONE * k
	plate.position = (size - plate.size * k) / 2
	stage.position = ((size - stage.size) / 2).floor()


func backdrop(texture: Texture2D, shade := 0.0, rain := false) -> TextureRect:
	var t := Pal.pic(plate, texture, Rect2(0, 0, 1920, 1080), TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	if shade > 0.0: Pal.dark(plate, shade)
	if rain:
		var r := ColorRect.new()
		r.size = plate.size
		r.material = Pal.shader("res://shaders/rain.gdshader")
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plate.add_child(r)
	return t


func wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func shake(power := 14.0) -> void:
	var home := ((size - stage.size) / 2).floor()
	var tw := create_tween()
	for i in 6:
		tw.tween_property(stage, "position", home + Vector2(power if i % 2 else -power, power * 0.4 * (1 if i % 3 else -1)) * (1.0 - i / 6.0), 0.035)
	tw.tween_property(stage, "position", home, 0.05)


## 盖在画面中央的大字：倾覆、太极、走火入魔。
func banner(text: String, color: Color, hold := 0.55) -> void:
	var l := Pal.label(stage, text, Vector2(0, 330), 190, Pal.DISPLAY, Color.WHITE, 1920, HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.z_index = 50
	l.pivot_offset = Vector2(960, 130)
	l.add_theme_color_override("font_outline_color", Pal.INK)
	l.add_theme_constant_override("outline_size", 34)
	l.scale = Vector2.ONE * 1.9
	l.self_modulate = Color(color * 1.5, 0.0)
	var tw := create_tween()
	tw.tween_property(l, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(l, "self_modulate:a", 1.0, 0.1)
	tw.tween_callback(shake.bind(9.0))
	tw.tween_interval(hold)
	tw.tween_property(l, "self_modulate:a", 0.0, 0.25)
	tw.parallel().tween_property(l, "scale", Vector2(1.12, 0.9), 0.25)
	tw.tween_callback(l.queue_free)
	await tw.finished


func vfx(name: String, pos: Vector2, size_px: float, turn := 0.0, tint := Color(1.5, 1.5, 1.5), time := 0.42, parent: Node = stage) -> void:
	var s := Sprite2D.new()
	s.texture = Pal.tex("vfx_" + name)
	s.material = Pal.add_material()
	s.position = pos
	s.rotation = turn
	s.modulate = tint
	s.z_index = 20
	var k := size_px / 400.0
	s.scale = Vector2(k * 0.5, k * 0.8)
	parent.add_child(s)
	var tw := s.create_tween()
	tw.tween_property(s, "scale", Vector2(k, k), time * 0.35).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(s, "rotation", turn + (0.25 if name != "array" else 1.4), time)
	tw.parallel().tween_property(s, "modulate:a", 0.0, time * 0.65).set_delay(time * 0.35)
	tw.tween_callback(s.queue_free)
