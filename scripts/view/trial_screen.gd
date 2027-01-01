class_name TrialScreen
extends Screen
## 试牌：所有不在起手牌组里的牌都摆在这一页，点哪张就去试哪张。

const Tables := preload("res://scripts/tables.gd")
const ROWS := [["证物", "evidence"], ["手段", "person"], ["招式", "move"]]


func build() -> void:
	backdrop(load("res://assets/04_Detective_and_Tabletop/scroll_map.webp"), 0.95)
	Pal.label(stage, "试牌", Vector2(84, 4), 104, Pal.DISPLAY)
	Pal.label(stage, "点选一张，对决中它每回合必在手里，心劫可以直接拨动。新牌排在最前。", Vector2(312, 54), 30, Pal.HEAD)
	var cards: Array = Tables.table("res://data/cards/cards.json").values()
	var at := Vector2(214, 170)
	for r in ROWS:
		var mine: Array = cards.filter(func(c): return c.kind == r[1] and int(c.start) == 0)
		mine.reverse()
		if at.x > 214 and at.x + mine.size() * 150 > 1880: at = Vector2(214, at.y + 252)
		Pal.label(stage, r[0], Vector2(at.x - 130, at.y + 76), 52, Pal.DISPLAY)
		for c in mine:
			if at.x > 1770: at = Vector2(214, at.y + 252)
			_card(c, at)
			at.x += 150
		at.x += 170
	Pal.button(stage, "返回动作台", Rect2(790, 986, 340, 64), func(): done.emit(""))


func _card(c: Dictionary, at: Vector2) -> void:
	var v := CardView.make(c, false)
	v.rest_scale = 0.52
	v.picked.connect(func(x): done.emit(x.id))
	stage.add_child(v)
	v.place_at(at + (CardView.BOX * 0.52 - CardView.BOX) / 2, 0.0, 0.0)
