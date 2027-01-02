class_name GuaDial
extends Control
## 横梁转轴外的八卦盘，照先天次序排。平时慢慢转；成了哪一卦，那一卦就转到正上方亮起来，对镜照出来的另一卦在原处跟着亮。有卦签的卦旁边点一点朱砂。

const R := 90.0
const ORDER := ["gua_qian", "gua_dui", "gua_li", "gua_zhen", "gua_kun", "gua_gen", "gua_kan", "gua_xun"]   ## 从正上方起，逆时针
const GLYPH := Rect2(-15, -12, 30, 24)

var trigrams: Dictionary
var signs: Array = []
var now := ""
var glass := ""
var _turn := 0.0
var _glow := 0.0
var _tw: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_gua(id: String, other := "") -> void:
	glass = other
	if id == now: return
	now = id
	if _tw: _tw.kill()
	if id == "": return
	var to := ORDER.find(id) * PI / 4.0
	_tw = create_tween().set_parallel()
	_tw.tween_property(self, "_turn", _turn + angle_difference(_turn, to), 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tw.tween_property(self, "_glow", 1.0, 0.3).from(0.0)


func _process(dt: float) -> void:
	if now == "":
		_turn = fposmod(_turn + dt * 0.05, TAU)
		_glow = move_toward(_glow, 0.0, dt * 3.0)
	queue_redraw()


func _draw() -> void:
	for r in [R - 23.0, R + 21.0]: draw_arc(Vector2.ZERO, r, 0.0, TAU, 72, Color(Pal.FROST, 0.22), 1.5, true)
	for i in ORDER.size():
		var id: String = ORDER[i]
		var a := -PI / 2.0 - i * PI / 4.0 + _turn
		var on := id in [now, glass]
		var c := Color(Pal.FROST, 0.34)
		if signs.has(id): c = Color(Pal.YANG_TEXT, 0.75)
		if on: c = Color(c.lerp(Color.WHITE, 0.7 * _glow) * (1.0 + 0.5 * _glow), 0.4 + 0.6 * _glow)
		draw_set_transform(Vector2.from_angle(a) * R, a + PI / 2.0)
		if on: draw_circle(Vector2.ZERO, 26.0, Color(Pal.FROST, 0.10 * _glow))
		Hairline.draw_gua(self, GLYPH, GuaTable.bits(trigrams[id].lines), c)
	draw_set_transform(Vector2.ZERO)
