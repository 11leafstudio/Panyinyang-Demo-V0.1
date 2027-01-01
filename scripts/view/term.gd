class_name Term
extends RefCounted
## 悬停词条：鼠标停在某处，旁边弹出这个词的解释。文字在 data/guide/terms.json。

const DELAY := 0.5
const W := 430.0

## 在界面上划一块看不见的悬停区
static func over(host: Screen, rect: Rect2, id: String) -> void:
	var c := Control.new()
	c.position = rect.position
	c.size = rect.size
	host.stage.add_child(c)
	tie(host, c, id)


## 让已有的控件带上词条
static func tie(host: Screen, c: Control, id: String) -> void:
	var box: Array = [null]
	var close := func():
		if is_instance_valid(box[0]): box[0].queue_free()
	c.mouse_entered.connect(func(): if not host.hush: box[0] = _open(host, c, Words.find("terms", id)))
	c.mouse_exited.connect(close)
	if c is BaseButton: c.pressed.connect(close)


static func _open(host: Screen, c: Control, t: Dictionary) -> Control:
	var box := Control.new()
	box.z_index = 70
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.stage.add_child(box)
	var h := 82.0 + Words.rows(t.text, 23, W) * 38.0
	Pal.panel(box, "panel_dialog", Rect2(0, 0, W + 60, h), 56, 0.56)
	Pal.label(box, t.name, Vector2(30, 18), 28, Pal.DISPLAY)
	Pal.rich(box, t.text, Vector2(30, 62), 23, W)
	var r := Rect2(c.position, c.size)
	box.position = Vector2(clampf(r.get_center().x - W / 2 - 30, 20, 1900 - W - 60), r.end.y + 12 if r.end.y + h + 24 < 1080.0 else r.position.y - h - 12)
	box.modulate.a = 0.0
	box.create_tween().tween_property(box, "modulate:a", 1.0, 0.12).set_delay(DELAY)
	return box
