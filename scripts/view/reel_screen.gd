class_name ReelScreen
extends Screen
## 演出台：把每一段演出单独放一遍，不必打到那里才看得见。给制作人验收用。
## 传了 place，这一页只放那一处的空镜；传了 sign，只放定案落笔。放完就回来。

const Tables := preload("res://scripts/tables.gd")
const FORMS := {"yang": "走火入魔", "yin": "冰心化傀"}

## 落笔的三种写法：两名真凶，四人同谋，终卷写自己
const SIGN := {"two": ["两名真凶", ["铜臂仵作"], ["机关苦行僧"]], "crowd": ["四人同谋", ["掌柜", "算师", "歌姬", "苦行僧"], ["墨衣判官"]], "self": ["终卷", ["织墨行者"], ["织墨行者"]]}

var place := ""
var sign := ""


## 一共有哪些：行名，再是 [编号, 叫什么]。编号冒号前是哪一种，冒号后是哪桩案子或哪处地方
static func list() -> Array:
	var foes := Tables.table("res://data/foes/foes.json")
	var docs := Tables.cases().values() + [Tables.doc(Tables.LAST_CASE)]
	var boss := func(kind: String) -> Array: return docs.map(func(d): return ["%s:%s" % [kind, d.case.id], foes[d.boss.foe_id].name])
	var spots := Place.all().filter(func(p): return p.has("desk")).map(func(p): return ["place:" + p.id, p.name])
	var out := [["首领登场", boss.call("enter")], ["首领落败", boss.call("fall")],
		["失控化形", FORMS.keys().map(func(k): return ["%s:%s" % [k, Tables.FRONTS[0]], FORMS[k]])],
		["定案落笔", SIGN.keys().map(func(k): return ["sign:" + k, SIGN[k][0]])], ["现场空镜", spots]]
	if not Film.all().is_empty(): out.append(["短片", Film.all().map(func(f): return ["film:" + f.id, f.name])])
	return out


func build() -> void:
	if place != "":
		at_place(place, 0.0)
		murk = Pal.dark(plate, 0.9)
		var a := Arrival.of(self, place, Place.of(place).name, "", true)
		add_child(a)
		await a.play()
		done.emit("")
		return
	if sign != "":
		backdrop(load("res://assets/04_Detective_and_Tabletop/desk.webp"), 0.6)
		var e := Signing.of({1: SIGN[sign][1], -1: SIGN[sign][2]})
		add_child(e)
		await e.play()
		await wait(0.4)
		done.emit("")
		return
	backdrop(load("res://assets/04_Detective_and_Tabletop/scroll_map.webp"), 0.95)
	Pal.label(stage, "演出", Vector2(84, 4), 104, Pal.DISPLAY)
	Pal.label(stage, "点选一段单独放映，放完回到这一页。放映时点击画面，可以直接跳到末尾。", Vector2(312, 54), 30, Pal.HEAD)
	var y := 196.0
	for row in list():
		Pal.label(stage, row[0], Vector2(84, y), 46, Pal.DISPLAY)
		for i in row[1].size():
			if i > 0 and i % 6 == 0: y += 82
			Pal.button(stage, row[1][i][1], Rect2(326 + (i % 6) * 250, y, 232, 62), func(): done.emit(row[1][i][0]))
		y += 112
	Pal.button(stage, "返回动作台", Rect2(790, 986, 340, 64), func(): done.emit(""))
