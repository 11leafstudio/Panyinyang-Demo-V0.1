class_name Screen
extends Control
## 每一页的底子。plate 跟着背景图铺满窗口；stage 固定 1920×1080 居中，放界面。
## 两层中间是心劫的染色：越靠近失控，画面四边越红或越冷。

signal done(result)

var plate := Control.new()
var stage := Control.new()
var main
var hush := false                  ## 有人正在讲解：悬停词条先不出来


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	for c in [plate, stage]:
		c.size = Vector2(1920, 1080)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)


func _ready() -> void:
	var edge := ColorRect.new()
	edge.set_anchors_preset(Control.PRESET_FULL_RECT)
	edge.material = main.edge
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(edge)
	move_child(edge, 1)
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


## 用补间计时：页面中途关掉时，等着的动作跟着一起停。
func wait(sec: float) -> void:
	var tw := create_tween()
	tw.tween_interval(sec)
	await tw.finished


## 各页面报出自己身上的位置，引导层按名字打光。
func _spots() -> Dictionary:
	return {}


## 跟着背景图缩放的位置，换算成界面坐标
func on_plate(r: Rect2) -> Rect2:
	return Rect2(plate.position + r.position * plate.scale - stage.position, r.size * plate.scale)


func spots(names: Array) -> Array:
	var all := _spots()
	return names.map(func(n): return all[n])


## 第一次遇到某样东西时讲解一次，讲过就记进存档。文字在 data/guide/tips.json。
func teach(id: String) -> void:
	if main.seen.has(id): return
	main.learn(id)
	var g := Guide.new()
	stage.add_child(g)
	for x in Words.find("tips", id).steps:
		g.say(x.title, x.text, spots(x.focus), x.at, "点击继续")
		await g.tapped
	g.queue_free()


func shake(power := 14.0) -> void:
	var home := ((size - stage.size) / 2).floor()
	var tw := create_tween()
	for i in 6:
		tw.tween_property(stage, "position", home + Vector2(power if i % 2 else -power, power * 0.4 * (1 if i % 3 else -1)) * (1.0 - i / 6.0), 0.035)
	tw.tween_property(stage, "position", home, 0.05)


## 盖在画面中央的大字：倾覆、太极、走火入魔。sub 是底下那行小字，说明后果。
func banner(text: String, color: Color, hold := 0.55, sub := "") -> void:
	var l := Pal.label(stage, text, Vector2(0, 330), 190, Pal.DISPLAY, Color.WHITE, 1920, HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.z_index = 50
	l.pivot_offset = Vector2(960, 130)
	l.add_theme_color_override("font_outline_color", Pal.INK)
	l.add_theme_constant_override("outline_size", 34)
	l.scale = Vector2.ONE * 1.9
	l.self_modulate = Color(color * 1.5, 1.0)
	l.modulate.a = 0.0
	if sub != "": Pal.rim(Pal.label(l, sub, Vector2(0, 262), 44, Pal.BOLD, Pal.FROST, 1920, HORIZONTAL_ALIGNMENT_CENTER), 20)
	var tw := create_tween()
	tw.tween_property(l, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(l, "modulate:a", 1.0, 0.1)
	tw.tween_callback(shake.bind(9.0))
	tw.tween_interval(hold)
	tw.tween_property(l, "modulate:a", 0.0, 0.25)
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
