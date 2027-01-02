class_name BoardScreen
extends Screen
## 勘案、夜访和定案共用的桌面：左右两列人物，中间是证物，红线和银线把它们连起来。

const ROW := 250.0                 ## 人物一行的高
const TOP := 140.0
const FACE := 216.0
const PAPER := Rect2(700, TOP, 520, FACE)
const WORD := {1: "红线", -1: "银线"}
## 两问怎么问，证物不对时怎么说，定案那一页的题目。案件表里可以另写一套（终卷）
const SAYS := {"ask": ["红线查死因：谁动的手", "银线查作伪：谁布的局"], "off": ["死因", "作伪"], "write": "写下名字：谁动的手，谁布的局"}
const HOUR := {1: "子时之前", -1: "子时之后"}       ## 听雨亭案：阳门、阴门各通向哪个时辰
const TINT := {1: Pal.SEAL, -1: Color("3f7f9c")}

var run
var file                           ## 桌上摊开的是哪桩案子的卷宗。不写就是正在办的这一桩
var steps: Array = []              ## 序章旧卷的步骤，由 CaseLesson 一步步带着做
var coach: CaseLesson
var wires := Node2D.new()
var pins := {}                     ## 人物 -> 端点；证物 -> {"left": 端点, "right": 端点}
var boxes := {}                    ## id -> 可点的框，界面坐标
var nodes := {}                    ## id -> 那一块画面
var faces := {}                    ## 人物 -> 画像
var dead := {}                     ## 替谁查的案：画像放在页眉左边。死者本来就坐在桌边的（失魂案的判官），印盖在他的画像上，见 _person
var alive := false                 ## 眼前这一处，他还在世：听雨亭案子时之前的桥头
var _known := Rect2()              ## 「已知」那一行在哪，指点时要圈它
var _head := 0.0                   ## 标题写到哪里为止
var _cols := {}                    ## 人物 -> 画像旁边那一栏字
var _talk: Array = []              ## 已经摆出口供的人
var _memo: Control                 ## 翻出来的夜访答话
var _note_tw: Tween


func table(word: String, place: Texture2D = null, shade := 0.94, rain := false) -> void:
	if file == null: file = run.file
	backdrop(place if place else load("res://assets/04_Detective_and_Tabletop/desk.webp"), shade, rain)
	Hairline.corners(stage, Rect2(30, 124, 1860, 752), 40.0)
	Pal.label(stage, word, Vector2(84, 4), 104, Pal.DISPLAY)
	dead = Victim.of(file.doc)
	if file.doc.cast_ids.has(dead.get("id", "")): dead = {}
	if not dead.is_empty(): Victim.put(stage, dead, Rect2(304, 10, 108, 108), alive)


## 页眉：标题一行。左边有死者的画像时，往右让一让
func heading(text: String) -> void:
	_head = _from() + Pal.label(stage, text, Vector2(_from(), 26), 38, Pal.HEAD).get_minimum_size().x


func _from() -> float:
	return 310.0 if dead.is_empty() else 432.0


func says(key: String, pol := 0) -> String:
	var x = file.doc.get("words", SAYS)[key]
	return x if pol == 0 else x[0 if pol > 0 else 1]


## 这桩案子已经坐实的事。真凶的口供一定和其中一条对不上
func facts(y := 84.0) -> void:
	var x := _from() + 2
	if not dead.is_empty(): x = _fact("此刻尚在" if alive else "死者", dead.name, x, y) + 40
	_known = Rect2(x - 12, y - 8, _fact("已知", "　·　".join(file.doc.facts), x, y) - x + 24, 46)


func _fact(head: String, text: String, x: float, y: float) -> float:
	x += Pal.label(stage, head, Vector2(x, y), 24, Pal.UI, Pal.DIM).get_minimum_size().x + 24
	return x + Pal.label(stage, text, Vector2(x, y), 24, Pal.BOLD).get_minimum_size().x


## 后案的桌上，标题后面写着前案判得怎样；前案的卷宗也随时能翻。一行写不到 button 那么远，就在逗号处折一行
func history(button: float) -> void:
	if run.past == null or file == run.past: return
	var l := Pal.label(stage, Words.past(run), Vector2(_head + 44, 40), 24, Pal.UI, Pal.DIM)
	if l.position.x + l.get_minimum_size().x > button - 16:
		l.text = l.text.replace("，", "\n")
		l.position.y = 16
		l.add_theme_font_size_override("font_size", 22)
		l.add_theme_constant_override("line_spacing", -3)
	Pal.button(stage, "前卷", Rect2(button, 24, 130, 56), open_past).cue = "page"


func persons() -> void:
	for wing in ["left", "right"]:
		var ids: Array = file.doc.cast_ids.filter(func(id): return run.people[id].wing == wing)
		for i in ids.size(): _person(run.people[ids[i]], wing == "left", TOP + i * ROW)


## 画像靠里，连线从它身上出去；名字、随身之物和口供写在外侧
func _person(s: Dictionary, left: bool, y: float) -> void:
	var box := _box(s.id, Rect2(46 if left else 1442, y, 432, FACE + 14))
	var col := Control.new()
	col.position.x = 0.0 if left else FACE + 14
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(col)
	_cols[s.id] = col
	Pal.label(col, s.name, Vector2(0, -4), 30, Pal.HEAD)
	Pal.label(col, s.look, Vector2(0, 42), 21, Pal.UI, Pal.DIM, 202)
	faces[s.id] = Pal.pic(box, Pal.tex(s.face), Rect2(FACE if left else 0.0, 0, FACE, FACE))
	faces[s.id].flip_h = file.same() and not left             # 终卷：左右两列照镜子一样对着
	_zoom(box, faces[s.id], 0.0 if left else 1.0)
	_pin(s.id, Vector2(486 if left else 1434, y + FACE / 2))
	if s.id == file.doc.get("dead_id", ""): Victim.mark(faces[s.id], FACE)
	if file.asked.has(s.id): _visited(s.id)
	if not file.caught.has(s.id): return
	# 前案判中的人还在牢里：画像暗下去，盖一方囚印
	faces[s.id].self_modulate = Color(0.42, 0.42, 0.48)
	Pal.ink(faces[s.id], "seal_jailed", Rect2(30, 22, 156, 156), Color(Pal.SEAL, 0.92))


## 口供：真证牵出来的人才会开口。不肯开口的那一个，一开始就标明
func speak() -> void:
	for id in file.heard() + ([file.mute] if file.mute != "" else []):
		if _talk.has(id) or not _cols.has(id): continue
		_talk.append(id)
		var l := Pal.label(_cols[id], quote(file.say(id)), Vector2(0, 120), 24, Pal.SERIF, Pal.FROST, 206)
		l.modulate.a = 0.0
		create_tween().tween_property(l, "modulate:a", 1.0, 0.5)


## 说出口的话加引号；画像不语之类的旁白不加
static func quote(say: String) -> String:
	return say if say.begins_with("（") else "「%s」" % say


## 夜访问过的人，画像上盖一方「访」字印。点开它，再看一遍当时的答话
func _visited(id: String) -> void:
	var b := TextureButton.new()
	b.texture_normal = Pal.kit("seal_visit")
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	b.self_modulate = Color("d3d8de")
	b.position = Vector2(8, 8)
	b.size = Vector2(50, 50)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(recall.bind(id))
	faces[id].add_child(b)


func recall(id: String) -> void:
	var was := _memo != null and is_instance_valid(_memo)
	if was: _memo.queue_free()
	_memo = null
	Sound.play("lift")
	if was: return
	_memo = Control.new()
	_memo.z_index = 6
	_memo.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed: recall(id))
	stage.add_child(_memo)
	var text := Control.new()
	Pal.label(text, "夜访", Vector2(30, 6), 44, Pal.DISPLAY, Pal.PAPER_INK)
	Pal.label(text, run.people[id].name, Vector2(124, 20), 26, Pal.HEAD, Color(Pal.PAPER_INK, 0.62))
	var y := 74.0
	for what in file.asked[id]: y += Pal.label(text, quote(file.reply(id, what)), Vector2(30, y), 24, Pal.SERIF, Pal.PAPER_INK, 462).get_minimum_size().y + 8.0
	_memo.size = Vector2(520, y + 20.0)
	_memo.position = Vector2(700, clampf(boxes[id].position.y - 20.0, TOP, 860.0 - _memo.size.y))
	Pal.slab(_memo, Rect2(Vector2(-10, -14), _memo.size + Vector2(20, 28)))      # 底下垫一层墨，和桌上的证物分开
	Pal.paper(_memo, Rect2(Vector2.ZERO, _memo.size), 9.0)
	_memo.add_child(text)


## 每条真证在它牵出的两个人身上各留一方小印。同一个人身上有两方同色的，就是真凶
func tally() -> void:
	for n in get_tree().get_nodes_in_group("tally"): n.queue_free()
	var count := {}
	for a in file.truth_list(true):
		for who in a.to_ids:
			if not faces.has(who): continue
			var s := Pal.ink(faces[who], "seal_proof", Rect2(FACE - 46 - count.get(who, 0) * 44, FACE - 48, 42, 42), Pal.SEAL if a.pol > 0 else TINT[-1])
			s.add_to_group("tally")
			count[who] = count.get(who, 0) + 1


## 证物写在宣纸上：图在左，记录在右，痕迹单列一行，底下画一道
func paper(e: Dictionary, r: Rect2, full := true) -> Control:
	var box := _box(e.id, r)
	Pal.paper(box, Rect2(Vector2.ZERO, r.size))
	var art := Pal.pic(box, Pal.tex(e.art if e.has("art") else run.cards[e.card_id].art), Rect2(12, 12, 156, r.size.y - 24))
	if file.same() and e.trace != "":            # 终卷的证物是两张半身像，四边撕毛，才像贴在纸上
		var k := minf(150.0, r.size.y - 32)
		art.position = Vector2(92 - k / 2, (r.size.y - k) / 2)
		art.size = Vector2(k, k)
		art.material = Pal.shader("res://shaders/card.gdshader", {"noise": Pal.NOISE, "size": art.size, "ink_from": 1.2, "seed": 0.3 + e.pol * 0.1})
	_zoom(box, art, 0.5)
	Pal.label(box, e.name, Vector2(184, 16), 30, Pal.HEAD, Pal.PAPER_INK)
	var y := 62.0
	if full: y += Pal.label(box, e.note, Vector2(184, y), 24, Pal.SERIF, Pal.PAPER_INK, r.size.x - 208).get_minimum_size().y + 6
	if e.trace != "":
		Pal.label(box, e.trace, Vector2(184, y), 24, Pal.SERIF, Pal.PAPER_INK)
		Hairline.rule(box, Vector2(184, y + 37), Pal.SERIF.get_string_size(e.trace, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x - 12, Color(Pal.PAPER_INK, 0.6))
	pins[e.id] = {}
	for wing in ["left", "right"]:
		pins[e.id][wing] = Vector2(r.position.x - 6 if wing == "left" else r.end.x + 6, r.get_center().y)
		Hairline.pin(stage, pins[e.id][wing]).z_index = 3
	return box


## 被人赎走的证物，只剩一个空位
func vacant(e: Dictionary, r: Rect2) -> void:
	var c := Control.new()
	c.position = r.position
	c.size = r.size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(c)
	nodes[e.id] = c
	Hairline.corners(c, Rect2(Vector2(6, 6), r.size - Vector2(12, 12)), 26.0, Color(Pal.DIM, 0.4))
	Pal.label(c, "「%s」已被赎走" % e.name, Vector2(60, r.size.y / 2 - 20), 26, Pal.SERIF, Color(Pal.DIM, 0.85), r.size.x - 220)
	Pal.ink(c, "seal_redeemed", Rect2(r.size.x - 164, r.size.y / 2 - 62, 124, 124), Color(Pal.SEAL, 0.7)).rotation = 0.06


func _box(id: String, r: Rect2) -> Control:
	var c := Control.new()
	c.position = r.position
	c.size = r.size
	c.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	c.gui_input.connect(_input_on.bind(id))
	stage.add_child(c)
	boxes[id] = r
	nodes[id] = c
	return c


func _input_on(_e: InputEvent, _id: String) -> void:
	pass


## 停在证物或画像上，图放大细看。at 是不动的那一边：人物往里长，不盖住旁边的字
func _zoom(box: Control, t: TextureRect, at: float) -> void:
	t.pivot_offset = t.size * Vector2(at, 0.5)
	var grow := func(k: float, z: int):
		box.z_index = z
		create_tween().tween_property(t, "scale", Vector2.ONE * k, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	box.mouse_entered.connect(func(): if not busy(): grow.call(1.45, 4))
	box.mouse_exited.connect(grow.bind(1.0, 0))


## 手上正拉着线，就不放大
func busy() -> bool:
	return false


func _pin(id: String, at: Vector2) -> void:
	pins[id] = at
	Hairline.pin(stage, at).z_index = 3


func wing(who: String) -> String:
	return run.people[who].wing


## 从证物到人拉一条线
func wire(pol: int, from: String, who: String) -> Line2D:
	var l := strand(pol)
	var off := Vector2(0, 7 * pol)
	l.points = [pins[from][wing(who)] + off, pins[who] + off]
	return l


func strand(pol: int) -> Line2D:
	var l := Line2D.new()
	l.width = 16
	l.texture_mode = Line2D.LINE_TEXTURE_STRETCH
	l.texture = _white()
	l.material = Pal.shader("res://shaders/flow_line.gdshader", {"tint": Pal.side(pol)})
	wires.add_child(l)
	return l


func _white() -> Texture2D:
	var i := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	i.fill(Color.WHITE)
	return ImageTexture.create_from_image(i)


## 印旁边的一句提醒，过一会儿自己散掉
func note(text: String) -> void:
	Sound.play("tap", 0.7)
	var l := Pal.label(stage, text, Vector2(880, 888), 24, Pal.UI, Pal.FROST, 700, HORIZONTAL_ALIGNMENT_RIGHT)
	if _note_tw and _note_tw.is_valid(): _note_tw.custom_step(9.0)
	_note_tw = create_tween()
	_note_tw.tween_interval(2.2)
	_note_tw.tween_property(l, "modulate:a", 0.0, 0.4)
	_note_tw.tween_callback(l.queue_free)


## 引导要照亮的地方：除了页面自己报的名字，也可以直接写证物或人物的 id
func spots(names: Array) -> Array:
	return names.map(func(n): return boxes[n].grow(10) if boxes.has(n) else _spots()[n])


## 翻开前案的卷宗，只看不改
func open_past() -> void:
	var v := VerdictScreen.new()
	v.main = main
	v.run = run
	v.file = run.past
	v.z_index = 80
	add_child(v)
	await v.done
	v.queue_free()


func open_rules(page := "case") -> void:
	var r := RulesPanel.new()
	r.main = main
	r.page = page
	r.close_word = "返回此案"
	add_child(r)
	await r.done
	r.queue_free()
