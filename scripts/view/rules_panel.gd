class_name RulesPanel
extends Screen
## 对决、八卦、探案、两案、夜行、痕迹谱与要诀。对决和勘案中随时能盖在上面翻看；序章打完时单独成一页，先看要诀。

const Tables := preload("res://scripts/tables.gd")
const MAXIM := Vector2i(790, 25)   ## 一条要诀多宽、多大的字。都写在一行之内

var page := "rules"
var close_word := "返回对决"
var signs: Array = []              ## 这一局已有的卦签
var body := Control.new()
var tabs := {}


func build() -> void:
	z_index = 80
	backdrop(load("res://assets/04_Detective_and_Tabletop/scroll_map.webp"), 0.97)
	Hairline.corners(stage, Rect2(90, 120, 1740, 830), 40.0)
	stage.add_child(body)
	var x := 180
	for t in [["rules", "对决"], ["gua", "八卦"], ["case", "探案"], ["pair", "两案"], ["night", "夜行"], ["marks", "痕迹谱"], ["maxims", "要诀"]]:
		tabs[t[0]] = Pal.button(stage, t[1], Rect2(x, 36, 200, 62), open.bind(t[0]))
		tabs[t[0]].cue = "page"
		x += 226
	Pal.button(stage, close_word, Rect2(790, 976, 340, 64), func(): done.emit(null))
	VolumeBar.make(stage, main, Vector2(1572, 986))
	open(page)


func open(p: String) -> void:
	page = p
	for k in tabs: tabs[k].mark(k == p)
	for c in body.get_children(): c.queue_free()
	match p:
		"rules": _rules()
		"gua": _gua()
		"case": _case()
		"pair": _pair()
		"night": _night()
		"marks": _marks()
		"maxims": _maxims()


func _rules() -> void:
	var y := 160.0
	for id in ["term_goal", "term_turn"]:
		_entry(id, Vector2(160, y), 130, 1400)
		y += 44.0
	for x in [["落定时的四种结果", 160.0, 770.0], ["心劫与失控", 1046.0, 720.0]]:
		Pal.label(body, x[0], Vector2(x[1], 268), 32, Pal.HEAD)
		var w := Pal.HEAD.get_string_size(x[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x + 18
		Hairline.rule(body, Vector2(x[1] + w, 292), x[2] - w)
	y = 346.0
	for x in [["term_overturn", -6], ["term_taiji", 0], ["term_carry", -3], ["term_struck", 6]]:
		var g := TiltGauge.new()
		g.bare = true
		g.start = 2
		g.tilt = x[1]
		g.position = Vector2(140, y - 22)
		g.size = Vector2(276, 80)
		body.add_child(g)
		_entry(x[0], Vector2(438, y), 76, 484)
		y += 142.0
	y = 346.0
	for id in ["term_heart", "term_form", "term_yang", "term_yin", "term_spirit"]:
		_entry(id, Vector2(1046, y), 130, 590)
		y += 114.0


## 八卦：左边讲怎么成卦，右边八种效果。有卦签的卦，数字已经翻倍
func _gua() -> void:
	Pal.label(body, "八卦", Vector2(160, 156), 64, Pal.DISPLAY)
	var y := 268.0
	for id in ["term_gua", "term_order", "term_sign"]:
		var t := Words.find("terms", id)
		Pal.label(body, t.name, Vector2(162, y), 30, Pal.HEAD)
		y += 84.0 + Pal.rich(body, t.text, Vector2(162, y + 46), 24, 400).get_content_height()
	Hairline.rule(body, Vector2(640, 202), 1120)
	GuaTable.draw(body, Vector2(660, 262), Vector2(576, 166), 30, signs, true)


func _entry(id: String, at: Vector2, gap: float, width: float) -> void:
	var t := Words.find("terms", id)
	Pal.label(body, t.name, at + Vector2(0, -3), 26, Pal.HEAD, {"term_yang": Pal.YANG_TEXT, "term_yin": Pal.YIN}.get(id, Pal.FROST))
	Pal.rich(body, t.text, at + Vector2(gap, 0), 23, width)


## 探案：左边是怎么查，右边是怎么认出真凶
func _case() -> void:
	for side in [["查证", 160.0, ["term_culprit", "term_desk", "term_trace", "term_stamp"]], ["定案", 1010.0, ["term_cross", "term_say", "term_verdict", "term_casebook"]]]:
		Pal.label(body, side[0], Vector2(side[1], 156), 64, Pal.DISPLAY)
		Hairline.rule(body, Vector2(side[1] + 150, 202), 590)
		var y := 268.0
		for id in side[2]:
			var t := Words.find("terms", id)
			Pal.label(body, t.name, Vector2(side[1], y), 30, Pal.HEAD)
			y += 78.0 + Pal.rich(body, t.text, Vector2(side[1], y + 46), 24, 740).get_content_height()


## 一卷两案：左边讲两桩案子怎么相连，右边是六个人的手段，判决和人情得来的就是这些牌
func _pair() -> void:
	Pal.label(body, "一卷两案", Vector2(160, 156), 64, Pal.DISPLAY)
	Hairline.rule(body, Vector2(440, 202), 300)
	var y := 268.0
	for id in ["term_pair", _own(), "term_sentence", "term_wronged"]:
		var t := Words.find("terms", id)
		Pal.label(body, t.name, Vector2(162, y), 30, Pal.HEAD)
		y += 72.0 + Pal.rich(body, t.text, Vector2(162, y + 44), 24, 590).get_content_height()
	Pal.label(body, "六人手段", Vector2(840, 156), 64, Pal.DISPLAY)
	Hairline.rule(body, Vector2(1120, 202), 640)
	var cards := Tables.table("res://data/cards/cards.json")
	var people := _cast()
	for i in people.size():
		var at := Vector2(842 + (i % 2) * 470, 272 + (i / 2) * 222)
		var c: Dictionary = cards[people[i].card_id]
		Pal.pic(body, Pal.tex(people[i].face), Rect2(at, Vector2(124, 124)))
		Pal.label(body, people[i].short, at + Vector2(0, 130), 24, Pal.HEAD, Pal.DIM, 124, HORIZONTAL_ALIGNMENT_CENTER)
		Pal.label(body, c.name, at + Vector2(144, -6), 30, Pal.HEAD, Pal.side(int(c.pol)))
		Pal.label(body, "%s　重 %d" % [Pal.side_name(int(c.pol)), int(c.weight)] if int(c.pol) != 0 else "不分阴阳", at + Vector2(258, 2), 22, Pal.UI, Pal.DIM)
		Pal.rich(body, c.text.replace("\n", ""), at + Vector2(144, 42), 23, 300)


## 眼下坐在桌边的六个人：手上这桩案子换了席位，就照换过的。还没开卷，是原来六人
func _cast() -> Array:
	var all := Tables.people()
	var at: Dictionary = main.run.file.seats if main.run and not main.open.is_empty() else {}
	return Tables.doc("res://data/case/people.json").people.map(func(p): return all[at.get(p.id, p.id)])


## 夜行：左边是夜访和终卷，右边是五更。眼下这一卷用着的几更写得亮，没用的写得淡
func _night() -> void:
	Pal.label(body, "夜访", Vector2(160, 156), 64, Pal.DISPLAY)
	Hairline.rule(body, Vector2(310, 202), 480)
	var y := 268.0
	for id in ["term_visit", "term_ask"]:
		var t := Words.find("terms", id)
		Pal.label(body, t.name, Vector2(162, y), 30, Pal.HEAD)
		y += 78.0 + Pal.rich(body, t.text, Vector2(162, y + 46), 24, 620).get_content_height()
	Pal.label(body, "终卷", Vector2(160, 686), 64, Pal.DISPLAY)
	Hairline.rule(body, Vector2(310, 732), 480)
	Pal.rich(body, Words.find("terms", "term_last").text, Vector2(162, 796), 24, 620)
	Pal.label(body, "五更", Vector2(900, 156), 64, Pal.DISPLAY)
	Hairline.rule(body, Vector2(1050, 202), 710)
	Pal.rich(body, Words.find("terms", "term_watch").text, Vector2(902, 262), 24, 850)
	var now: int = main.run.t.watch if main.run and not main.open.is_empty() else 0
	var all := Tables.watches()
	for i in all.size():
		var on := i < now
		var at := Vector2(902, 366 + i * 112)
		Pal.ink(body, "stroke_s", Rect2(at + Vector2(-16, -8), Vector2(150, 64)), Color(Pal.SEAL, 0.9) if on else Color("272c36"))
		Pal.label(body, all[i].name, at, 32, Pal.HEAD, Pal.FROST, 110, HORIZONTAL_ALIGNMENT_CENTER)
		Pal.label(body, all[i].word, at + Vector2(160, -12), 50, Pal.DISPLAY, Pal.FROST if on else Pal.DIM)
		Pal.label(body, all[i].text, at + Vector2(290, 2), 24, Pal.UI, Pal.FROST if on else Pal.DIM, 610)


## 手上这桩旧案自己的规矩。还没开卷，就讲头一桩的
func _own() -> String:
	var run = main.run
	if run == null or not run.file.doc.has("then_id") and run.past == null: return Tables.doc(Tables.FRONT).rule_id
	return (run.past if run.past else run.file).doc.rule_id


## 痕迹谱：横竖各三人，格子里是两人都留得下的那道痕迹。认出过的才写上
func _marks() -> void:
	var doc := Tables.doc("res://data/case/people.json")
	Pal.label(body, "痕迹谱", Vector2(160, 156), 64, Pal.DISPLAY)
	Pal.label(body, "已认出 %d / %d" % [main.marks.size(), doc.marks.size()], Vector2(162, 246), 24, Pal.UI, Pal.DIM)
	Pal.rich(body, "每道痕迹，左右两列各有一人留得下。连对一条线，便录入此谱，往后的案子同样适用。\n\n有的案子另有一名专属嫌疑人，与原来的某一人轮流入座。坐谁的席，便留谁的痕迹。", Vector2(162, 300), 24, 330)
	var at := {}
	var n := {"left": 0, "right": 0}
	for p in _cast():
		var i: int = n[p.wing]
		n[p.wing] += 1
		at[p.get("seat_id", p.id)] = i
		var c := Vector2(600, 326 + i * 200) if p.wing == "left" else Vector2(840 + i * 300, 142)
		Pal.pic(body, Pal.tex(p.face), Rect2(c, Vector2(128, 128)))
		Pal.label(body, p.name, c + Vector2(-60, 128), 24, Pal.HEAD, Pal.FROST, 248, HORIZONTAL_ALIGNMENT_CENTER)
	for m in doc.marks:
		var r := Rect2(778 + at[m.right_id] * 300, 326 + at[m.left_id] * 200, 252, 150)
		var got: bool = main.marks.has(m.id)
		Hairline.corners(body, r, 20.0, Color(Pal.DIM, 0.6 if got else 0.25))
		Pal.label(body, m.name if got else "未识", Vector2(r.position.x, r.get_center().y - 24), 32 if got else 24, Pal.HEAD if got else Pal.SERIF, Pal.FROST if got else Color(Pal.DIM, 0.5), r.size.x, HORIZONTAL_ALIGNMENT_CENTER)


func _maxims() -> void:
	for part in [["对决要诀", 130.0], ["探案要诀", 584.0]]:
		Pal.label(body, part[0], Vector2(160, part[1]), 64, Pal.DISPLAY)
		Hairline.rule(body, Vector2(440, part[1] + 46), 1320)
		var i := 0
		for m in Words.list("maxims").filter(func(x): return x.part == part[0]):
			var at := Vector2(160 + (i % 2) * 830, part[1] + 90 + (i / 2) * 88)
			Pal.label(body, m.name, at, 30, Pal.HEAD)
			Pal.rich(body, m.text, at + Vector2(0, 42), MAXIM.y, MAXIM.x)
			i += 1
