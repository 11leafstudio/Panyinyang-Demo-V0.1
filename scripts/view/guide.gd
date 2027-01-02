class_name Guide
extends Control
## 引导层：四周压暗，只亮出正在讲的地方，旁边放一张说明牌。
## 讲解时点任意处继续；等玩家操作时（acting）不拦鼠标，说明牌随局面换字。

signal tapped

const PAD := Vector2(38, 26)
const PX := 27
const LEFT := Vector2(800, 600)     ## 压暗层往四周多铺这么多，窗口比例不是 16:9 也盖得住

var veil := ColorRect.new()
var box := Control.new()
var acting := true
var shown := ""
var _since := 0
var _tw: Tween


func _init() -> void:
	add_to_group("guide")
	z_index = 60
	size = Vector2(1920, 1080)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.position = -LEFT
	veil.size = size + LEFT * 2
	veil.material = Pal.shader("res://shaders/spotlight.gdshader", {"dim": 0.0, "count": 0})
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed: tap())
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)
	add_child(box)


func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_pressed() and not e.is_echo() and e.is_action("ui_accept"): tap()


## 刚换的牌先留四分之一秒，免得连点时一眼没看就翻过去。
func tap() -> void:
	if acting or Time.get_ticks_msec() - _since <= 250: return
	Sound.play("tap")
	tapped.emit()


func say(title: String, text: String, holes: Array, at: Array, prompt: String, act := false) -> void:
	acting = act
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE if act else Control.MOUSE_FILTER_STOP
	light(holes, 0.45 if act else 0.84, 0.35 if act else 1.0)
	if title + text == shown: return
	shown = title + text
	_since = Time.get_ticks_msec()
	for c in box.get_children(): c.queue_free()
	var lines := Words.plain(text).split("\n")
	var head := Pal.DISPLAY.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x
	var w := head + (190.0 if prompt != "" else 60.0)
	for l in lines: w = maxf(w, Pal.BOLD.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, PX).x)
	w += 12.0
	Pal.slab(box, Rect2(0, 0, w + PAD.x * 2, 62.0 + lines.size() * 43.0 + PAD.y * 2), 0.97)
	Pal.label(box, title, PAD + Vector2(0, -16), 46, Pal.DISPLAY)
	if prompt != "": Pal.label(box, prompt, Vector2(PAD.x, PAD.y + 4), 21, Pal.UI, Pal.DIM, w, HORIZONTAL_ALIGNMENT_RIGHT)
	Hairline.rule(box, PAD + Vector2(head + 16, 22), maxf(w - head - (128.0 if prompt != "" else 16.0), 24.0))
	Pal.rich(box, text, PAD + Vector2(0, 56), PX, w + 8)
	_slide(Vector2(at[0], at[1]), Vector2(0, 14))


func _slide(to: Vector2, from: Vector2) -> void:
	if _tw: _tw.kill()
	box.position = to + from
	box.modulate.a = 0.0
	_tw = create_tween().set_parallel()
	_tw.tween_property(box, "position", to, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tw.tween_property(box, "modulate:a", 1.0, 0.14)


## 还不能这么做：说明牌晃一下
func bump() -> void:
	Sound.play("tap", 0.7)
	_slide(box.position, Vector2(-26, 0))


func light(holes: Array, dim: float, line := 0.0) -> void:
	var m: ShaderMaterial = veil.material
	var list := PackedVector4Array()
	for r in holes: list.append(Vector4(r.position.x + LEFT.x, r.position.y + LEFT.y, r.size.x, r.size.y))
	m.set_shader_parameter("count", mini(4, list.size()))
	list.resize(4)
	m.set_shader_parameter("holes", list)
	m.set_shader_parameter("line", line)
	create_tween().tween_method(Pal.uniform.bind(m, "dim"), m.get_shader_parameter("dim"), dim, 0.2)


## 演出时收起来
func rest() -> void:
	shown = ""
	acting = true
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	light([], 0.0)
	for c in box.get_children(): c.queue_free()
