class_name Cutscene
extends Control
## 一段演出，从第 0 秒放到第 long 秒。每一刻的样子都由 pose 照时间算出来，不靠前后接力，
## 所以点一下就能直接到末尾，截图也能停在任意一刻。
## plate 跟着窗口铺满，stage 固定 1920×1080 居中，和页面自己的两层对得上。

var long := 4.0
var now := 0.0
var plate := Control.new()
var stage := Control.new()
var _tw: Tween


func _init() -> void:
	add_to_group("cutscene")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	for c in [plate, stage]:
		c.size = Vector2(1920, 1080)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)


func _ready() -> void:
	resized.connect(_fit)
	_fit()


func _fit() -> void:
	var k := maxf(size.x / 1920.0, size.y / 1080.0)
	plate.scale = Vector2.ONE * k
	plate.position = (size - plate.size * k) / 2
	stage.position = ((size - stage.size) / 2).floor()


## 从头放到尾，放完把自己收走
func play() -> void:
	_go(0.0)
	_tw = create_tween()
	_tw.tween_method(_go, 0.0, long, long)
	await _tw.finished
	queue_free()


func _go(t: float) -> void:
	now = t
	pose(t)


func pose(_t: float) -> void:
	pass


## 直接到末尾
func skip() -> void:
	if _tw and _tw.is_running(): _tw.custom_step(long)


## 点一下，或者按回车、空格、退出键。刚开演的一瞬不算，免得上一页点的那一下顺手跳过了
func _input(e: InputEvent) -> void:
	if now < 0.15 or not e.is_pressed() or e.is_echo(): return
	if (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT) or e.is_action("ui_accept") or e.is_action("ui_cancel"):
		get_viewport().set_input_as_handled()
		skip()


## 第 a 秒到第 b 秒之间，由 0 升到 1，两头放缓
static func ramp(t: float, a: float, b: float) -> float:
	return smoothstep(a, b, t)


## 第 a 秒亮起，第 b 秒收走，各用 edge 秒
static func window(t: float, a: float, b: float, edge := 0.25) -> float:
	return smoothstep(a, a + edge, t) * (1.0 - smoothstep(b - edge, b, t))
