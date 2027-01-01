class_name HeartBar
extends Control
## 心劫盘：中间是常心，左极走火入魔，右极冰心化傀。

const W := 800.0
const STEP := 50.0

var orb: TextureRect
var pips: Array = []
var num: Label


func _ready() -> void:
	Pal.panel(self, "panel_tip", Rect2(0, 0, W, 96), 40, 0.8)
	Pal.label(self, "走火入魔", Vector2(18, 30), 24, Pal.DISPLAY, Pal.YANG_TEXT)
	Pal.label(self, "冰心化傀", Vector2(W - 116, 30), 24, Pal.DISPLAY, Pal.YIN)
	for i in range(-6, 7):
		var c := ColorRect.new()
		c.size = Vector2(40, 14)
		c.position = Vector2(W / 2 - i * STEP * 0.84 - 20, 40)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.visible = i != 0
		add_child(c)
		pips.append({"at": i, "node": c})
	orb = Pal.pic(self, Pal.tex("orb_taiji"), Rect2(W / 2 - 40, 7, 80, 80))
	orb.pivot_offset = Vector2(40, 40)
	num = Pal.label(self, "", Vector2(0, 62), 20, Pal.NUM, Pal.DIM, W, HORIZONTAL_ALIGNMENT_CENTER)
	num.visible = false
	create_tween().set_loops().tween_property(orb, "rotation", TAU, 24.0).from(0.0)


func show_value(v: int, anim := true) -> void:
	for p in pips:
		var on: bool = signi(p.at) == signi(v) and absi(p.at) <= absi(v)
		p.node.color = Pal.side(signi(p.at)) * 1.25 if on else Color(Pal.side(signi(p.at)).lerp(Pal.INK, 0.78), 1.0)
	create_tween().tween_property(orb, "position:x", W / 2 - 40 - v * STEP * 0.84, 0.35 if anim else 0.01).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
