class_name Cutscene
extends Control
## 一段演出，从第 0 秒放到第 long 秒。每一刻的样子都由 pose 照时间算出来，不靠前后接力，
## 所以点一下就能直接到末尾，截图也能停在任意一刻。
## plate 跟着窗口铺满，stage 固定 1920×1080 居中，和页面自己的两层对得上。

var long := 4.0
var now := 0.0
var cue := ""                      ## 配的那一段声音，从第 0 秒放起，和画面一样长
var cues: Array = []               ## 中途另响的几声：[[第几秒, 编号], …]
var plate := Control.new()
var stage := Control.new()
var _tw: Tween
var _tip: Label
var _cut := false                  ## 还没开演就点了跳过


func _init() -> void:
	add_to_group("cutscene")
	z_index = 80                   # 盖过页面上抬高了的字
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


## 从头放到尾，放完把自己收走。有配音的，环境声先让一让
func play() -> void:
	if long > 2.0: _tip = Pal.label(stage, "点击跳过", Vector2(1640, 1024), 24, Pal.UI, Pal.DIM, 240, HORIZONTAL_ALIGNMENT_RIGHT)
	_go(0.0)
	for i in 2: await get_tree().process_frame      # 刚把几幅大图搬上来，这一两帧拖得长。等它过去再开演，声音和画面才对得上
	if _cut: _go(long)
	else:
		if cue != "": Sound.room(Sound.LOW)
		Sound.play(cue)
		_tw = create_tween()
		_tw.tween_method(_go, 0.0, long, long)
		await _tw.finished
		Sound.fade(cue)
		Sound.room()
	queue_free()


func _go(t: float) -> void:
	for c in cues: if now < c[0] and c[0] <= t and t - now < 0.5: Sound.play(c[1])      # 点了跳过，中间的就不响了
	now = t
	pose(t)
	if _tip: _tip.modulate.a = window(t, 0.3, long - 0.4)


func pose(_t: float) -> void:
	pass


## 直接到末尾
func skip() -> void:
	if _tw == null: _cut = true
	elif _tw.is_running(): _tw.custom_step(long)


## 点一下，或者按回车、空格、退出键。刚开演的一瞬不算，免得上一页点的那一下顺手跳过了
func _input(e: InputEvent) -> void:
	if now < 0.15 or not e.is_pressed() or e.is_echo(): return
	if (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT) or e.is_action("ui_accept") or e.is_action("ui_cancel"):
		get_viewport().set_input_as_handled()
		skip()


## 照时间取值。keys 写着第几秒是多少：[[秒, 值], …]，两点之间放缓过渡；值可以是数，也可以是位置
static func key(t: float, keys: Array) -> Variant:
	if t <= keys[0][0]: return keys[0][1]
	for i in range(1, keys.size()):
		if t < keys[i][0]: return lerp(keys[i - 1][1], keys[i][1], smoothstep(keys[i - 1][0], keys[i][0], t))
	return keys[-1][1]


## 第 a 秒到第 b 秒之间，由 0 升到 1，两头放缓
static func ramp(t: float, a: float, b: float) -> float:
	return smoothstep(a, b, t)


## 第 a 秒亮起，第 b 秒收走，各用 edge 秒
static func window(t: float, a: float, b: float, edge := 0.25) -> float:
	return smoothstep(a, a + edge, t) * (1.0 - smoothstep(b - edge, b, t))


## 第 i 粒的第 k 个零到一之间的数，每次问都一样
static func dice(i: int, k: float) -> float:
	return fposmod(sin(i * 12.9898 + k * 78.233) * 43758.5453, 1.0)
