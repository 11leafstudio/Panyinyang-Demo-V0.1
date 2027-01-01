class_name HeartBar
extends Control
## 心劫盘：正中是常心，左端走火入魔，右端冰心化傀。虚线圈是落定后会到的位置。

const W := 470.0
const H := 76.0
const STEP := 25.0
const MID := Vector2(235, 38)

var orb: TextureRect
var word: RichTextLabel
var pips: Array = []
var value := 0
var ghost := 0


func _ready() -> void:
	size = Vector2(W, H)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Pal.panel(self, "panel_tip", Rect2(0, 0, W, H), 40, 0.66).show_behind_parent = true
	Pal.label(self, "入魔", Vector2(20, 22), 24, Pal.DISPLAY, Pal.YANG_TEXT)
	Pal.label(self, "化傀", Vector2(W - 70, 22), 24, Pal.DISPLAY, Pal.YIN)
	word = Pal.rich(self, "", Vector2(8, -36), 25, W)
	Pal.rim(word)
	for i in range(-6, 7):
		var c := ColorRect.new()
		c.size = Vector2(21, 12)
		c.position = MID - Vector2(i * STEP + 10.5, 6)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.visible = i != 0
		c.show_behind_parent = true
		add_child(c)
		pips.append({"at": i, "node": c})
	orb = Pal.pic(self, Pal.tex("orb_taiji"), Rect2(MID - Vector2(29, 29), Vector2(58, 58)))
	orb.pivot_offset = Vector2(29, 29)
	orb.show_behind_parent = true
	create_tween().set_loops().tween_property(orb, "rotation", TAU, 24.0).from(0.0)


func show_value(v: int, anim := true) -> void:
	value = v
	show_next(v)
	for p in pips:
		var on: bool = signi(p.at) == signi(v) and absi(p.at) <= absi(v)
		p.node.color = Pal.side(signi(p.at)) * 1.25 if on else Color(Pal.side(signi(p.at)).lerp(Pal.INK, 0.78), 1.0)
	create_tween().tween_property(orb, "position:x", MID.x - 29 - v * STEP, 0.35 if anim else 0.01).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func show_next(v: int) -> void:
	ghost = v
	word.text = Words.fill("[k]心劫　%s[/k]" % Words.amount(value) + ("" if v == value else "　落定后 [k]%s[/k]" % Words.amount(v)))


func _process(_dt: float) -> void:
	queue_redraw()


func _draw() -> void:
	if ghost == value: return
	var c := Color(Pal.side(signi(ghost - value)) * 1.3, 0.65 + 0.35 * sin(Time.get_ticks_msec() * 0.006))
	var at := MID - Vector2(ghost * STEP, 0)
	for i in 8: draw_arc(at, 22.0, i * TAU / 8.0, i * TAU / 8.0 + 0.5, 6, c, 3.5, true)
