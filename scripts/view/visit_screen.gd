class_name VisitScreen
extends BoardScreen
## 夜访：六个人仍分列左右，点谁的画像，就登谁的门。一趟只问一个人，最多两句，每问一句心劫加剧。
## 答话记在他画像的「访」字印上，往后的桌上随时能翻看。

const ASKS := [["self", "问随身之物"], ["yin", "问布局之人"]]
const ROOM := Rect2(750, TOP, 420, 420)

var who := ""
var house := Control.new()         ## 中间那一家：半身像和答话
var ask_btn := {}
var state: RichTextLabel
var words: Array = []              ## 已经问到的答话，[题头, 话]


func build() -> void:
	table("夜访", Pal.tex("loc_alley"), 0.87, true)
	Pal.label(stage, "登门问一名嫌疑人，最多两句", Vector2(310, 26), 38, Pal.HEAD)
	facts()
	history(Vector2(960, 40), 1394)
	persons()
	speak()
	tally()
	house.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(house)
	_street()
	state = Pal.rich(stage, "", Vector2(90, 894), 25, 1300)
	for i in ASKS.size():
		ask_btn[ASKS[i][0]] = Pal.button(stage, ASKS[i][1], Rect2(90 + i * 470, 950, 400, 66), put.bind(ASKS[i][0]))
	Pal.button(stage, "告辞", Rect2(1420, 950, 320, 66), func(): done.emit(null))
	Pal.button(stage, "痕迹谱", Rect2(1556, 24, 150, 56), open_rules.bind("marks")).cue = "page"
	Pal.button(stage, "规则", Rect2(1738, 24, 130, 56), open_rules.bind("night")).cue = "page"
	_tell()
	await teach("tip_visit")


func _spots() -> Dictionary:
	return {"left": Rect2(38, TOP - 10, 456, 744), "right": Rect2(1426, TOP - 10, 458, 744), "asks": Rect2(66, 884, 960, 140), "facts": Rect2(300, 76, 1040, 46)}


## 画像旁边不连线，用不着端点
func _pin(_id: String, _at: Vector2) -> void:
	pass


func _input_on(e: InputEvent, id: String) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: knock(id)


## 还没敲门：巷子里一盏灯
func _street() -> void:
	_art(Pal.tex("loc_alley"), 0.62)
	Pal.label(house, "夜已深。点选一幅画像，\n登门问话。", Vector2(700, 640), 30, Pal.SERIF, Pal.FROST, 520, HORIZONTAL_ALIGNMENT_CENTER)


func _art(t: Texture2D, from: float) -> TextureRect:
	var art := Pal.pic(house, t, ROOM, TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	art.material = Pal.shader("res://shaders/card.gdshader", {"noise": Pal.NOISE, "size": ROOM.size, "ink_from": from, "seed": 0.37})
	return art


## 敲谁的门。开口问过之后，这一趟就不再换人
func knock(id: String) -> void:
	if id == who: return
	if file.caught.has(id): return note("%s已在狱中，问不到他。" % run.people[id].name)
	if not run.can_visit(id): return note("一趟只登一家的门。")
	who = id
	Sound.play("knock")
	for x in faces: faces[x].modulate = Color.WHITE if x == id else Color(0.5, 0.5, 0.55)
	for c in house.get_children(): c.queue_free()
	var art := _art(Pal.tex("hd_" + id), 0.84)
	art.modulate.a = 0.0
	create_tween().tween_property(art, "modulate:a", 1.0, 0.25)
	Pal.rim(Pal.label(house, run.people[id].name, Vector2(700, 498), 62, Pal.DISPLAY, Pal.FROST, 520, HORIZONTAL_ALIGNMENT_CENTER), 14)
	Pal.paper(house, Rect2(700, 592, 520, 284), 9.0)
	_tell()


## 问一句，写一句
func put(what: String) -> void:
	if who == "": return note("先点选一幅画像，再问话。")
	var said: String = run.ask(who, what)
	if said == "": return
	main.set_heart(run.heart)
	Sound.heart(run.heart)
	var y := 610.0 + words.size() * 130.0
	words.append(said)
	var head := Pal.label(house, ASKS.filter(func(x): return x[0] == what)[0][1].substr(1), Vector2(730, y), 22, Pal.HEAD, Color(Pal.PAPER_INK, 0.62))
	var line := Pal.label(house, quote(said), Vector2(730, y + 32), 26, Pal.SERIF, Pal.PAPER_INK, 462)
	for l in [head, line]:
		l.modulate.a = 0.0
		create_tween().tween_property(l, "modulate:a", 1.0, 0.5)
	_tell()


func _tell() -> void:
	for x in ASKS: ask_btn[x[0]].disabled = who != "" and x[0] in file.asked.get(who, [])
	if words.size() == ASKS.size():
		state.text = Words.fill("所答与随身之物不符，便是谎话。说谎的人，指的是反的一边。答话已记在画像上。")
		return
	var top: int = int(run.t.heart_max) - 1
	var next: int = (signi(run.heart) if run.heart != 0 else run.path[-1]) * mini(top, absi(run.heart) + int(run.t.ask_heart))
	state.text = Words.fill("当前心劫[k]%s[/k]。" % Words.amount(run.heart) + ("再问一句，心劫加剧为[k]%s[/k]。" % Words.amount(next) if next != run.heart else "已临失控，再问也不会加剧。"))
