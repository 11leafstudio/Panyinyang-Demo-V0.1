class_name HeartBar
extends Control
## 心劫盘：一道细线，正中是常心，左端走火入魔，右端冰心化傀。虚线圈是落定后会到的位置。

const W := 470.0
const H := 76.0
const STEP := 25.0
const MID := Vector2(235, 38)

var orb: TextureRect
var word: RichTextLabel
var value := 0
var ghost := 0
var _x := 0.0                      ## 圆珠当前画在哪
var _ink := Pal.kit("line")


func _ready() -> void:
	size = Vector2(W, H)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Pal.label(self, "入魔", Vector2(4, 22), 24, Pal.HEAD, Pal.YANG_TEXT)
	Pal.label(self, "化傀", Vector2(W - 54, 22), 24, Pal.HEAD, Pal.YIN)
	word = Pal.rich(self, "", Vector2(8, -36), 25, W)
	orb = Pal.pic(self, Pal.tex("orb_taiji"), Rect2(MID - Vector2(24, 24), Vector2(48, 48)))
	orb.pivot_offset = Vector2(24, 24)
	create_tween().set_loops().tween_property(orb, "rotation", TAU, 24.0).from(0.0)


func show_value(v: int, anim := true) -> void:
	value = v
	show_next(v)
	create_tween().tween_property(self, "_x", float(v), 0.35 if anim else 0.01).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func show_next(v: int) -> void:
	ghost = v
	word.text = Words.fill("[k]心劫　%s[/k]" % Words.amount(value) + ("" if v == value else "　落定后 [k]%s[/k]" % Words.amount(v)))


func _process(_dt: float) -> void:
	orb.position.x = MID.x - 24 - _x * STEP
	queue_redraw()


func _draw() -> void:
	var far := 6 * STEP
	draw_line(MID - Vector2(far, 0), MID + Vector2(far, 0), Color(Pal.FROST, 0.4), 1.5)
	for i in range(-6, 7):
		if i == 0: continue
		var long := 11.0 if absi(i) == 6 else 5.0
		draw_line(MID + Vector2(-i * STEP, -long), MID + Vector2(-i * STEP, long), Color(Pal.side(i), 0.95 if absi(i) >= 4 else 0.5), 2.0)
	# 偏了多少：从正中抹出一笔
	var x := MID.x - _x * STEP
	if absf(_x) > 0.05: draw_texture_rect(_ink, Rect2(minf(x, MID.x), MID.y - 9, absf(x - MID.x) * (1 if _x < 0 else -1), 18), false, Pal.side(signi(int(signf(_x)))))
	if ghost == value: return
	var c := Color(Pal.side(signi(ghost - value)), 0.65 + 0.35 * sin(Time.get_ticks_msec() * 0.006))
	for i in 8: draw_arc(MID - Vector2(ghost * STEP, 0), 19.0, i * TAU / 8.0, i * TAU / 8.0 + 0.5, 6, c, 2.5, true)
