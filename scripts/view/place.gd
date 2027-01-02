class_name Place
extends RefCounted
## 一处地方：叫什么，用哪张画，下不下雨，听见什么。都写在 data/case/places.json，id 就是画的文件名。
## air 是几层环境声，编号见 data/sound/sounds.json。dim 是对决时压多暗，desk 是勘案时压多暗，focus 是从门里望进去时，取画上从左数几分之几的那一段。

const Tables := preload("res://scripts/tables.gd")
const BRIDGE := "stage_bridge"      ## 序章、试牌和动作台都在长桥上

static var _all := {}


static func of(id: String) -> Dictionary:
	_read()
	return _all[id]


static func all() -> Array:
	_read()
	return _all.values()


static func _read() -> void:
	if _all.is_empty(): _all = Tables.table("res://data/case/places.json")


static func art(id: String) -> Texture2D:
	return load("res://assets/03_Stages_and_Scenes/%s.webp" % id)
