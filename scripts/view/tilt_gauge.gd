class_name TiltGauge
extends Control
## 天平标尺：画成一杆戥秤。左阳右阴，和天平一致。
## 两头各有一笔：亮的一笔是倾覆，暗的一笔是失衡，停在正中是太极。

const W := 920.0
const H := 104.0
const Y := 56.0                    ## 秤杆的中线

var limit := 5
var pol := 1
var form := 0
var start := 0                     ## 出牌之前指针在哪
var tilt := 0                      ## 照现在的布局落定，指针会在哪
var result := "carry"
var taiji := true                  ## 正中标“太极”还是标 0
var bare := false                  ## 规则页上的小图：不写字
var _x := 0.0                      ## 指针当前画在哪
var _tw: Tween
var _rod := Pal.kit("line")
var _ink := Pal.kit("stroke")


func _ready() -> void:
	if not bare: size = Vector2(W, H)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_x = tilt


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
	var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.004)
	draw_texture_rect(_rod, Rect2(at(limit + 0.4), Y - 5, at(-limit - 0.4) - at(limit + 0.4), 10), false, Color(Pal.FROST, 0.7))
	# 秤星：一格一点，正中一道
	for i in range(1 - limit, limit):
		if i == 0: draw_line(Vector2(at(0), Y - 14), Vector2(at(0), Y + 14), Color(Pal.FROST, 0.9), 2.0)
		else: draw_line(Vector2(at(i), Y - 9), Vector2(at(i), Y - 3), Color(Pal.FROST, 0.55), 1.5)
	for side in [1, -1]:
		var x := at(side * (limit - 0.5))
		var far := at(side * (reach() + 0.5))
		var c: Color = Pal.side(side) if goal(side) else Pal.side(side).darkened(0.5)
		var w := absf(far - x) * 1.12
		draw_texture_rect(_ink, Rect2(x - (w if side > 0 else 0.0), Y - 19, w * (-1 if side > 0 else 1), 38), false, Color(c, 0.72 + 0.28 * beat if goal(side) else 0.8))
		draw_line(Vector2(x, Y - 20), Vector2(x, Y + 20), c, 2.0)
		if bare: continue
		var word := "倾覆" if goal(side) else "失衡"
		var mid := at(side * (limit + (1.3 if goal(side) else 1.0)))
		_text(word, mid - 16, 31, 34, c, Pal.DISPLAY)
		_text(str(limit), mid + 30, 30, 24, c, Pal.NUM)
		if goal(side): _text("+1 印", mid + 76, 29, 18, c, Pal.BOLD)
	if taiji and not bare: _text("太极", at(0), 31, 32, Color(Pal.FROST, 1.0 if result == "taiji" else 0.75), Pal.DISPLAY)
	elif not bare: _text("0", at(0), 30, 20, Pal.DIM, Pal.NUM)
	# 出牌前的位置、这一手推了多远、落定时的位置
	var from := at(start)
	var x := at(_x)
	if absf(from - x) > 3.0:
		draw_line(Vector2(from, Y), Vector2(x, Y), Pal.FROST, 3.0)
		draw_arc(Vector2(from, Y), 6.0, 0.0, TAU, 24, Pal.FROST, 2.0, true)
	draw_line(Vector2(x, Y - 20), Vector2(x, Y + 16), Color.WHITE, 2.0)
	draw_colored_polygon(PackedVector2Array([Vector2(x, Y - 9), Vector2(x + 7, Y), Vector2(x, Y + 9), Vector2(x - 7, Y)]), Color.WHITE)
	if not bare: _text(amount(tilt), x, 98, 25, Pal.side(signi(tilt)), Pal.BOLD)


static func amount(v: int) -> String:
	return "0" if v == 0 else "%s %d" % [Pal.side_name(signi(v)), absi(v)]


func _text(t: String, x: float, y: float, px: int, c: Color, font: Font) -> void:
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string(font, Vector2(clampf(x - w / 2.0, 8.0, size.x - 8.0 - w), y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)
