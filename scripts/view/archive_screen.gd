class_name ArchiveScreen
extends Screen
## 案卷：判录里读过的段落收在这里。每桩案子每人一段缘起、一段始末，另有三篇特别真相；点开一段，可以重读。

const Tables := preload("res://scripts/tables.gd")
const Record := preload("res://scripts/record.gd")
const SHEET := Rect2(1010, 150, 820, 760)
const VIEW := Vector2(772, 262)     ## 段落上头那幅画多大
const WHERE := {"缘起": "plot_place_id", "始末": "hand_place_id"}      ## 哪一段发生在哪里，写在案件表里；特别真相用首领守着的那一处

var at := ""                       ## 翻到哪一桩
var cell := ""                     ## 翻开的那一段
var docs := Tables.cases()
var people := Tables.people()
var tabs := {}
var body := Control.new()
var sheet := Control.new()
var btn := {}


func build() -> void:
	backdrop(load("res://assets/04_Detective_and_Tabletop/scroll_map.webp"), 0.95)
	Pal.label(stage, "案卷", Vector2(84, 4), 104, Pal.DISPLAY)
	for c in [body, sheet]: stage.add_child(c)
	var x := 330.0
	for id in docs:
		var wide: float = 120.0 + docs[id].case.name.length() * 23
		tabs[id] = Pal.button(stage, docs[id].case.name, Rect2(x, 36, wide, 60), open.bind(id), 24)
		tabs[id].cue = "page"
		x += wide + 24.0
	Pal.button(stage, "返回封面", Rect2(790, 986, 340, 64), func(): done.emit(null))
	# 不归哪一桩案子的短片，看过以后在这里重看
	var at_x := 1180.0
	for f in Film.all():
		if docs.has(f.get("case_id", "")) or not main.seen.has(f.id): continue
		Pal.button(stage, f.name, Rect2(at_x, 986, 200, 64), main.show_film.bind(f, true, true))
		at_x += 220
	var had: Array = docs.keys().filter(func(id): return not _got(id).is_empty())
	open(had[-1] if not had.is_empty() else docs.keys()[0])


func _got(id: String) -> Array:
	return Record.shelf(docs[id]).filter(func(c): return main.read.has(c))


## 翻到一桩案子：左边是涉案的人和三篇特别真相，没读过的写着未录。左列右列照席位分，专属嫌疑人排在自己那一列末尾
func open(id: String) -> void:
	at = id
	for k in tabs: tabs[k].mark(k == id)
	for c in body.get_children(): c.queue_free()
	btn = {}
	var doc: Dictionary = docs[id]
	var col := {"left": [], "right": []}
	for p in doc.parts: col[people[p.who_id].wing].append(p)
	var step := 588.0 / maxi(col.left.size(), col.right.size())
	var k := step - 26.0                # 画像多大
	for wing in col:
		for i in col[wing].size():
			var p: Dictionary = col[wing][i]
			var who: Dictionary = people[p.who_id]
			var o := Vector2(84 if wing == "left" else 536, 150 + i * step)
			var face := Pal.pic(body, Pal.tex(who.face), Rect2(o, Vector2(k, k)))
			if not main.read.has(p.id + "/plot") and not main.read.has(p.id + "/hand"): face.self_modulate = Color(0.4, 0.4, 0.46)
			var wide := (432.0 - k - 26.0) / 2
			Pal.label(body, who.name, o + Vector2(k + 20, k / 2 - 50), 28, Pal.HEAD)
			_cell(p.id + "/plot", "缘起", Rect2(o + Vector2(k + 26, k / 2), Vector2(wide - 8, 50)))
			_cell(p.id + "/hand", "始末", Rect2(o + Vector2(k + 26 + wide, k / 2), Vector2(wide - 8, 50)))
	Pal.label(body, "特别真相", Vector2(84, 748), 30, Pal.HEAD)
	Hairline.rule(body, Vector2(226, 771), 720)
	for i in 3: _cell(doc.specials[i].id, doc.specials[i].name, Rect2(92 + i * 302, 808, 262, 58))
	Pal.label(body, "已录 %d / %d 段。未录的段落，开卷时更容易抽到。" % [_got(id).size(), Record.shelf(doc).size()], Vector2(84, 900), 26, Pal.UI, Pal.DIM)
	var f := Film.at("open", id)
	if not f.is_empty() and main.seen.has(f.id): Pal.button(body, "重看开场", Rect2(84, 986, 262, 64), main.show_film.bind(f, true, true))
	show_page(_got(id)[0] if not _got(id).is_empty() else "")


func _cell(id: String, word: String, r: Rect2) -> void:
	var had: bool = main.read.has(id)
	btn[id] = Pal.button(body, word if had else "未录", r, show_page.bind(id), 26)
	btn[id].disabled = not had
	btn[id].cue = "page"


## 右边的纸上写着翻开的那一段
func show_page(id: String) -> void:
	cell = id
	for k in btn: btn[k].mark(k == id)
	for c in sheet.get_children(): c.queue_free()
	if id == "":
		Hairline.corners(sheet, SHEET, 30.0, Color(Pal.DIM, 0.4))
		Pal.label(sheet, "此案还没有录得一段。\n结案时判中了谁，写着他的那一段便收在这里。", SHEET.position + Vector2(60, 330), 28, Pal.SERIF, Pal.DIM, SHEET.size.x - 120, HORIZONTAL_ALIGNMENT_CENTER)
		return
	var p: Dictionary = Record.page(docs[at], id)
	Pal.paper(sheet, SHEET, 12.0)
	# 上半截是那处地方的画，题头压在画上；正文写在底下的纸上
	var view := Pal.pic(sheet, Place.art(docs[at][WHERE.get(p.head, "stage_id")]), Rect2(SHEET.position + Vector2(24, 24), VIEW), TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	view.material = Pal.shader("res://shaders/card.gdshader", {"noise": Pal.NOISE, "size": VIEW, "ink_from": 0.52, "seed": fposmod(id.hash() * 0.013, 1.0)})
	var o := SHEET.position + Vector2(64, 168)
	Pal.rim(Pal.label(sheet, p.head, o, 84, Pal.DISPLAY), 16)
	Pal.rim(Pal.label(sheet, _who(p), o + Vector2(Pal.DISPLAY.get_string_size(p.head, HORIZONTAL_ALIGNMENT_LEFT, -1, 84).x + 26, 50), 27, Pal.HEAD, Pal.FROST, 480), 12)
	var l := Pal.label(sheet, p.text, SHEET.position + Vector2(64, 316), 29, Pal.SERIF, Pal.PAPER_INK, SHEET.size.x - 128)
	l.add_theme_constant_override("line_spacing", 12)
	Pal.ink(sheet, "seal_case", Rect2(SHEET.position + Vector2(SHEET.size.x - 168, 190), Vector2(116, 116)), Pal.SEAL)


func _who(p: Dictionary) -> String:
	if p.yang_ids == [p.yin_id]: return "%s，动手与布局俱是一人" % people[p.yin_id].name
	var hand: String = "" if p.yang_ids.is_empty() else "、".join(p.yang_ids.map(func(id): return people[id].name if p.yang_ids.size() == 1 else people[id].short)) + "动手"
	var plot: String = "" if p.yin_id == "" else people[p.yin_id].name + "布局"
	return "，".join([hand, plot].filter(func(x): return x != ""))
