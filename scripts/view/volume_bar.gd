class_name VolumeBar
extends Control
## 音量：十道竖线，亮几道就是几成。点一下或拖着改；点「音量」两个字，或者随时按 M，静音再放开。

const WORD := 78.0                 ## “音量”两个字占多宽
const GAP := 17.0

var main
var word: Label
var _last := -1


static func make(parent: Node, p_main, at: Vector2) -> VolumeBar:
	var b := VolumeBar.new()
	b.main = p_main
	b.position = at
	b.size = Vector2(WORD + GAP * Sound.TOP, 44)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	parent.add_child(b)
	b.word = Pal.label(b, "", Vector2(0, 4), 24, Pal.HEAD, Pal.DIM)
	return b


func _process(_dt: float) -> void:
	if _last == main.loud: return
	_last = main.loud
	word.text = "音量" if _last > 0 else "静音"
	queue_redraw()


func _draw() -> void:
	for i in Sound.TOP:
		var x := WORD + GAP * (i + 0.5)
		var tall := 9.0 + 1.7 * i
		draw_line(Vector2(x, 32), Vector2(x, 32 - tall), Pal.FROST if i < main.loud else Color(Pal.DIM, 0.4), 3.0, true)


func _gui_input(e: InputEvent) -> void:
	var down: bool = e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed
	if not down and not (e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT): return
	accept_event()
	if e.position.x < WORD:
		if down: main.mute()
		return
	var n := clampi(ceili((e.position.x - WORD) / GAP), 1, Sound.TOP)
	if n == main.loud: return
	main.set_loud(n)
	Sound.play("tap")
