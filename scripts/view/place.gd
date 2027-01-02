class_name Place
extends RefCounted
## 一处地方：叫什么，用哪张画，下不下雨，对决时压多暗。都写在 data/case/places.json，id 就是画的文件名。

const Tables := preload("res://scripts/tables.gd")
const BRIDGE := "stage_bridge"      ## 序章、试牌和动作台都在长桥上

static var _all := {}


static func of(id: String) -> Dictionary:
	if _all.is_empty(): _all = Tables.table("res://data/case/places.json")
	return _all[id]


static func art(id: String) -> Texture2D:
	return load("res://assets/03_Stages_and_Scenes/%s.webp" % id)
