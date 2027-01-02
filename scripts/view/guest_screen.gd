class_name GuestScreen
extends Screen
## 试案：各桩案子的专属嫌疑人摆在这一页，点谁，就从那桩案子起另开一卷，这人一定在场。给制作人验收用，不动自己的存档。

const Tables := preload("res://scripts/tables.gd")
const BOX := Vector2(420, 760)
const PIC := Vector2(420, 400)


func build() -> void:
	backdrop(load("res://assets/04_Detective_and_Tabletop/scroll_map.webp"), 0.95)
	Pal.label(stage, "试案", Vector2(84, 4), 104, Pal.DISPLAY)
	Pal.label(stage, "挑一名专属嫌疑人，另开一卷：此人必定在场，且多半与案情有关。自己的进度不受影响。", Vector2(312, 54), 30, Pal.HEAD)
	var docs: Array = Tables.cases().values().filter(func(d): return d.has("guest_id"))
	for i in docs.size(): _guest(docs[i], Vector2(960 + (i - (docs.size() - 1) / 2.0) * 456 - BOX.x / 2, 176))
	Pal.button(stage, "返回动作台", Rect2(790, 986, 340, 64), func(): done.emit(""))


func _guest(doc: Dictionary, at: Vector2) -> void:
	var people := Tables.people()
	var who: Dictionary = people[doc.guest_id]
	var card: Dictionary = Tables.table("res://data/cards/cards.json")[who.card_id]
	var box := Control.new()
	box.position = at
	box.size = BOX
	box.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	stage.add_child(box)
	Pal.slab(box, Rect2(0, 340, BOX.x, 400), 0.9)
	var art := Pal.pic(box, Pal.tex("hd_" + who.id), Rect2(Vector2.ZERO, PIC), TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	art.material = Pal.shader("res://shaders/card.gdshader", {"noise": Pal.NOISE, "size": PIC, "ink_from": 0.80, "seed": 0.37})
	art.modulate = Color(0.85, 0.85, 0.85)
	Pal.rim(Pal.label(box, who.name, Vector2(0, 342), 62, Pal.DISPLAY, Pal.FROST, BOX.x, HORIZONTAL_ALIGNMENT_CENTER), 14)
	Hairline.rule(box, Vector2(28, 434), BOX.x - 56)
	Pal.label(box, doc.case.name, Vector2(28, 452), 26, Pal.HEAD)
	Pal.label(box, "与%s轮流入座" % people[who.seat_id].name, Vector2(28, 494), 24, Pal.UI, Pal.DIM)
	Pal.label(box, card.name, Vector2(28, 540), 26, Pal.HEAD, Pal.side(int(card.pol)))
	Pal.rich(box, card.text.replace("\n", ""), Vector2(112, 544), 23, BOX.x - 140)
	Pal.button(box, "试办此案", Rect2(28, 642, BOX.x - 56, 66), func(): done.emit(doc.case.id))
	box.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: done.emit(doc.case.id))
	for x in [[box.mouse_entered, 1.0], [box.mouse_exited, 0.85]]: x[0].connect(func(): create_tween().tween_property(art, "modulate", Color(x[1], x[1], x[1]), 0.2))
