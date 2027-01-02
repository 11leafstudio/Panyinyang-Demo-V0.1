class_name Arrival
extends Cutscene
## 空镜：走进一处现场，先看清这是什么地方，镜头缓缓推近，行书写出地名，再暗下来，摆开桌子。
## 头一回看两秒半，以后只看一眼。底下那一页已经摆好了，只是先藏着。

const FIRST := 2.6
const AGAIN := 1.1

var page: Screen
var word := Control.new()
var swash: TextureRect


## whole：不管看没看过，都从头放完整的一段，也不记成看过
static func of(p_page: Screen, place: String, name_text: String, sub := "", whole := false) -> Arrival:
	var a := Arrival.new()
	a.page = p_page
	var key := "at_" + place
	a.long = AGAIN if p_page.main.seen.has(key) and not whole else FIRST
	if a.long == FIRST and not whole: p_page.main.learn(key)
	a.word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	a.stage.add_child(a.word)
	var wide := 150.0 * name_text.length()
	a.swash = Pal.ink(a.word, "swash", Rect2(60, 742, wide + 420, 300), Pal.INK)
	a.swash.material = Pal.shader("res://shaders/sweep.gdshader", {"noise": Pal.NOISE, "fill": 0.0})
	Pal.label(a.word, name_text, Vector2(150, 782), 150, Pal.DISPLAY)
	if sub != "": Pal.label(a.word, sub, Vector2(168 + wide, 900), 34, Pal.HEAD, Pal.DIM)
	p_page.art.pivot_offset = Vector2(960, 600)
	return a


func pose(t: float) -> void:
	var short := long < FIRST
	page.art.scale = Vector2.ONE * (1.0 + 0.055 * t / FIRST)
	page.murk.modulate.a = ramp(t, long - 0.55, long)
	page.stage.modulate.a = ramp(t, long - 0.4, long)
	word.modulate.a = window(t, 0.05 if short else 0.3, long - 0.15, 0.22)
	swash.material.set_shader_parameter("fill", ramp(t, 0.0 if short else 0.25, 0.35 if short else 0.7))
