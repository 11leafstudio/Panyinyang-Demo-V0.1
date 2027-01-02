class_name ChooseScreen
extends Screen
## 开卷：几桩旧案里挑一桩先办，判完随即接办判官失魂案。每桩写明案情、自己的规矩和守在最后的首领。
## 办成过一卷之后，底下多一排更次，越往后越难。

const Tables := preload("res://scripts/tables.gd")
const BOX := Vector2(540, 770)
const PIC := Vector2(540, 304)

var level := 0                     ## 挑了第几更
var nights: Array = []             ## 更次的几颗钮
var rule: RichTextLabel
var _gone := false


func build() -> void:
	backdrop(load("res://assets/04_Detective_and_Tabletop/scroll_map.webp"), 0.95)
	Pal.label(stage, "开卷", Vector2(84, 4), 104, Pal.DISPLAY)
	Pal.label(stage, "挑一桩旧案先办。判定之后，随即接办「判官失魂案」。", Vector2(312, 54), 30, Pal.HEAD)
	var docs := Tables.cases()
	var foes := Tables.table("res://data/foes/foes.json")
	var fresh: Array = Tables.FRONTS.filter(func(id): return not main.fronts.has(id))
	var n := Tables.FRONTS.size()
	for i in n:
		var id: String = Tables.FRONTS[i]
		_case(docs[id], foes[docs[id].boss.foe_id].name, Vector2(960 + (i - (n - 1) / 2.0) * 600 - BOX.x / 2, 168), not fresh.is_empty() and fresh[0] == id)
	var top: int = main.top_watch()
	Pal.button(stage, "返回封面", Rect2(790 if top == 0 else 1500, 978, 340, 64), func(): done.emit(""))
	_last()
	if top == 0: return
	Pal.label(stage, "更次", Vector2(84, 948), 64, Pal.DISPLAY)
	var all := Tables.watches()
	for i in all.size() + 1:
		var b := Pal.button(stage, all[i - 1].name if i > 0 else "入夜", Rect2(230 + i * 142, 956, 126, 52), pick_night.bind(i), 26)
		b.disabled = i > top
		b.cue = ""
		b.pressed.connect(Sound.beat.bind(i))      # 挑第几更，就照那一更打一遍
		nights.append(b)
	rule = Pal.rich(stage, "", Vector2(232, 1026), 24, 1220)
	pick_night(mini(main.night, top))
	await teach("tip_watch")


## 右上角：终卷。四桩案子都破了才翻得开，没破全时写明还差几桩
func _last() -> void:
	var n: int = Tables.cases().keys().filter(func(id): return main.solved.has(id)).size()
	if n == 0 and not main.peek: return
	var b := Pal.button(stage, "终卷·自审", Rect2(1480, 30, 330, 64), choose.bind(Tables.LAST), 30)
	b.disabled = not main.last_open()
	b.mark(main.last_open())
	Pal.label(stage, "四桩案子的真凶俱归案，方可翻开　%d / 4" % n if n < 4 else "四桩案子的真凶俱已归案", Vector2(1240, 104), 22, Pal.UI, Pal.DIM, 590, HORIZONTAL_ALIGNMENT_RIGHT)


func _spots() -> Dictionary:
	return {"nights": Rect2(70, 940, 1400, 128)}


## 挑一更。底下写明这一更添的规矩
func pick_night(i: int) -> void:
	if i > main.top_watch(): return
	level = i
	for k in nights.size(): nights[k].mark(k == i)
	var w: Dictionary = Tables.watches()[i - 1] if i > 0 else {}
	rule.text = Words.fill("平常的夜里，不添别的规矩。" if i == 0 else "[k]%s[/k]　%s" % [w.word, w.text] + ("" if i == 1 else "前面几更的规矩照旧。"))


func _case(doc: Dictionary, boss: String, at: Vector2, first: bool) -> void:
	var box := Control.new()
	box.position = at
	box.size = BOX
	box.pivot_offset = BOX / 2
	box.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	stage.add_child(box)
	Pal.slab(box, Rect2(0, 250, BOX.x, 490), 0.9)
	var art := Pal.pic(box, Place.art(doc.stage_id), Rect2(Vector2.ZERO, PIC), TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	art.material = Pal.shader("res://shaders/card.gdshader", {"noise": Pal.NOISE, "size": PIC, "ink_from": 0.78, "seed": fposmod(doc.case.id.hash() * 0.013, 1.0)})
	art.modulate = Color(0.82, 0.82, 0.82)
	var dead := Victim.of(doc)
	if not dead.is_empty(): Victim.put(box, dead, Rect2(BOX.x - 140, 140, 116, 116))
	Pal.rim(Pal.label(box, doc.case.name, Vector2(28, 262), 40, Pal.HEAD))
	Hairline.rule(box, Vector2(28, 322), BOX.x - 56)
	Pal.label(box, doc.case.intro[1], Vector2(28, 340), 24, Pal.SERIF, Pal.DIM, BOX.x - 56)
	Pal.label(box, "规矩", Vector2(28, 434), 46, Pal.DISPLAY)
	Pal.label(box, doc.brief, Vector2(132, 440), 24, Pal.BOLD, Pal.FROST)
	Pal.label(box, "首领", Vector2(28, 530), 46, Pal.DISPLAY)
	Pal.label(box, boss, Vector2(132, 544), 26, Pal.BOLD, Pal.FROST)
	var times := int(main.fronts.get(doc.case.id, 0))
	Pal.label(box, "已结 %d 次" % times if times > 0 else "尚未办过", Vector2(300, 546), 24, Pal.UI, Pal.DIM, BOX.x - 328, HORIZONTAL_ALIGNMENT_RIGHT)
	if first: Pal.ink(box, "seal_first", Rect2(BOX.x - 118, 20, 92, 92), Pal.SEAL * 1.1)
	elif main.solved.has(doc.case.id): Pal.ink(box, "seal_case", Rect2(BOX.x - 118, 20, 92, 92), Pal.SEAL * 1.1)
	Pal.button(box, "翻开此卷", Rect2(28, 628, BOX.x - 56, 66), choose.bind(doc.case.id))
	box.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: choose(doc.case.id))
	for x in [[box.mouse_entered, 1.0], [box.mouse_exited, 0.82]]: x[0].connect(func(): create_tween().tween_property(art, "modulate", Color(x[1], x[1], x[1]), 0.2))


func choose(id: String) -> void:
	if _gone: return
	_gone = true
	main.night = level
	done.emit(id)
