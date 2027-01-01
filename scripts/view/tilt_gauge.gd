class_name TiltGauge
extends Control
## 天平标尺：把倾斜画成一把尺，左阳右阴，和天平一致。
## 指针进入亮的一端是倾覆，进入暗的一端是失衡，停在正中是太极。

const W := 920.0
const H := 104.0
const Y := 54.0                    ## 刻度条的中线

var limit := 5
var pol := 1
var form := 0
var start := 0                     ## 出牌之前指针在哪
var tilt := 0                      ## 照现在的布局落定，指针会在哪
var result := "carry"
var taiji := true                  ## 正中标“太极”还是标 0
var bare := false                  ## 规则页上的小图：不写字，不加底板
var _x := 0.0                      ## 指针当前画在哪
var _tw: Tween


func _ready() -> void:
	if not bare: size = Vector2(W, H)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_x = tilt
	if not bare: Pal.panel(self, "panel_tip", Rect2(0, 0, W, H), 40, 0.8).show_behind_parent = true


func _process(_dt: float) -> void:
	queue_redraw()


func reach() -> int:
	return limit + 4


func unit() -> float:
	return (size.x - 48.0) / (2 * reach() + 1)


func at(v: float) -> float:
	return size.x / 2.0 - clampf(v, -reach() - 0.3, reach() + 0.3) * unit()


## 倒向这一侧算不算倾覆
func goal(side: int) -> bool:
	return form != 0 or side != pol


## 某一侧越线之后的那一段，引导层用来打光
func zone(side: int) -> Rect2:
	var a := at(side * (limit - 0.5))
	var b := at(side * (reach() + 0.5))
	return Rect2(position + Vector2(minf(a, b) - 8, 6), Vector2(absf(a - b) + 16, H - 12))


func show_tilt(p_start: int, p_tilt: int, p_result: String) -> void:
	start = p_start
	tilt = p_tilt
	result = p_result
	if _tw: _tw.kill()
	_tw = create_tween()
	_tw.tween_property(self, "_x", float(tilt), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _draw() -> void:
	var u := unit()
	var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.004)
	for i in range(-reach(), reach() + 1):
		var side := signi(i)
		var c := Color(Pal.DIM, 0.26)
		if absi(i) >= limit: c = Color(Pal.side(side), 0.72 + 0.28 * beat) if goal(side) else Color(Pal.side(side).darkened(0.55), 0.85)
		elif i == 0: c = Color(Pal.FROST, 0.6)
		draw_rect(Rect2(at(i) - u * 0.44, Y - 8, u * 0.88, 16), c)
	for side in [1, -1]:
		var x := at(side * (limit - 0.5))
		var c: Color = Pal.side(side) if goal(side) else Pal.side(side).darkened(0.35)
		draw_line(Vector2(x, Y - 18), Vector2(x, Y + 18), c, 3.0)
		if bare: continue
		_text("%s %d" % ["倾覆" if goal(side) else "失衡", limit], at(side * (limit + 0.9)), 34, 25, c, Pal.DISPLAY)
		if goal(side): _text("+1 印", at(side * (limit + 3.4)), 33, 18, c, Pal.BOLD)
	if taiji and not bare: _text("太极", at(0), 34, 23, Color(Pal.FROST * (1.4 if result == "taiji" else 0.72), 1.0), Pal.DISPLAY)
	elif not bare: _text("0", at(0), 34, 20, Pal.DIM, Pal.NUM)
	# 出牌前的位置、这一手推了多远、落定时的位置
	var from := at(start)
	var x := at(_x)
	if absf(from - x) > 3.0:
		draw_line(Vector2(from, Y), Vector2(x, Y), Color(Pal.FROST, 0.95), 5.0)
		draw_circle(Vector2(from, Y), 7.0, Pal.INK)
		draw_arc(Vector2(from, Y), 7.0, 0.0, TAU, 24, Pal.FROST, 2.0, true)
	draw_line(Vector2(x, Y - 15), Vector2(x, Y + 15), Pal.INK, 9.0)
	draw_line(Vector2(x, Y - 14), Vector2(x, Y + 14), Color.WHITE, 4.0)
	draw_colored_polygon(PackedVector2Array([Vector2(x - 10, Y + 24), Vector2(x + 10, Y + 24), Vector2(x, Y + 11)]), Color.WHITE)
	if not bare: _text(amount(tilt), x, 97, 23, Pal.side(signi(tilt)), Pal.NUM)


static func amount(v: int) -> String:
	return "0" if v == 0 else "%s %d" % [Pal.side_name(signi(v)), absi(v)]


func _text(t: String, x: float, y: float, px: int, c: Color, font: Font) -> void:
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var p := Vector2(clampf(x - w / 2.0, 22.0, size.x - 22.0 - w), y)
	draw_string_outline(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 8, Pal.INK)
	draw_string(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)
