class_name PickScreen
extends Screen
## 挑东西的页面共用这一张：战后三选一、秘库、当铺、香炉亭，还有前案之后的判决。

signal agreed                       ## 判决看过了

var run
var kind := "reward"
var side := 1
var row := Control.new()
var note: Label
var views: Array = []
var hints := {}                     ## 牌 -> 牌下的用法，收走时一起收
var pawned := false
var owed := 0                       ## 人情还能收几份


func build() -> void:
	if kind == "verdict": backdrop(load("res://assets/04_Detective_and_Tabletop/desk.webp"), 0.94)
	else: backdrop(Pal.tex({"vault": "loc_vault", "pawnshop": "loc_pawnshop", "pavilion": "loc_pavilion", "reward": "loc_alley"}[kind]), 0.5, kind in ["pavilion", "reward"])
	var head: Array = {"vault": ["经脉秘库", "三件证物，择一收入牌组。"], "pawnshop": ["当铺", "每换取一张牌，心劫向阳偏移 1。可随时离开。"],
		"pavilion": ["香炉亭", "两项之中，仅可择一。"], "reward": ["拾遗", "两张新牌，一支卦签，择一取走。"], "verdict": ["判决", ""]}[kind]
	Pal.ink(stage, "swash", Rect2(520, 50, 1080, 270), Pal.INK)
	Pal.label(stage, head[0], Vector2(0, 84), 120, Pal.DISPLAY, Pal.FROST, 1920, HORIZONTAL_ALIGNMENT_CENTER)
	note = Pal.label(stage, head[1], Vector2(0, 236), 28, Pal.UI, Pal.FROST, 1920, HORIZONTAL_ALIGNMENT_CENTER)
	Pal.rim(note)
	stage.add_child(row)
	if kind == "pavilion":
		_choice("relic_burner", "调息", "心劫归零" if run.heart != 0 else "心劫已居中", Vector2(560, 360), run.heart != 0, func(): _leave(func(): run.rest()))
		_choice("relic_lotus", "养神", "神识 +1" if run.spirit < int(run.t.spirit) else "神识已满", Vector2(1020, 360), run.spirit < int(run.t.spirit), func(): _leave(func(): run.mend()))
		Pal.button(stage, "离开", Rect2(790, 900, 340, 64), func(): done.emit(null))
		return
	if kind == "verdict":
		await _sentence()
		return
	_show_cards(run.offers(side, kind))
	if kind == "pawnshop": Pal.button(stage, "舍弃一张旧牌", Rect2(600, 900, 340, 64), _open_pawn)
	Pal.button(stage, "离开" if kind == "pawnshop" else "放弃选取", Rect2(980 if kind == "pawnshop" else 790, 900, 340, 64), func(): done.emit(null))
	if kind == "reward": await teach("tip_reward")
	if views.any(func(v): return v is SignView): await teach("tip_sign")
	elif views.any(func(v): return v.proof): await teach("tip_evidence")


## 前案的判决：判中的人，罪证化作牌，直接收下；写错了名字，多一张冤案。随后挑一份人情
func _sentence() -> void:
	var got: Array = run.sentence()
	if not got.is_empty():
		note.text = "写下的名字俱已判错，牌组添一张冤案。" if got == ["wronged"] else "判中的人已经入狱，罪证收入牌组。"
		_show_cards(got)
		for v in views: v.locked = true          # 这几张由不得挑
		await teach("tip_wronged" if got == ["wronged"] else "tip_sentence")
		var b := Pal.button(stage, "收下", Rect2(790, 900, 340, 64), func(): agreed.emit())
		await agreed
		b.queue_free()
		for v in views: _keep(v)
		await wait(0.7)
	var from: Array = run.favors()
	if from.is_empty(): return done.emit(null)
	owed = mini(run.gifts(), from.size())
	note.text = "牵涉此案、未被写下名字的人，各送来一份人情，择一收下。" if owed == 1 else "具结放还的人，各送来一份人情，择二收下。"
	_show_cards(from)
	Pal.button(stage, "谢绝", Rect2(790, 900, 340, 64), func(): done.emit(null))
	await teach("tip_favor")


func _spots() -> Dictionary:
	return {"row": Rect2(410, 340, 1100, 530), "sign": Rect2(1160, 340, 320, 530)}


func _show_cards(ids: Array, small := false) -> void:
	for c in row.get_children(): c.queue_free()
	views = []
	hints = {}
	var n := ids.size()
	var gap := 360.0 if not small else minf(200.0, 1700.0 / n)
	for i in n:
		var gua: Dictionary = run.trigrams.get(ids[i], {})
		var c: CardView = CardView.make(run.cards[ids[i]], false) if gua.is_empty() else SignView.cut(gua)
		c.rest_scale = 1.15 if not small else 0.72
		c.position = Vector2(825, 700)
		c.picked.connect(pick)
		row.add_child(c)
		c.place_at(Vector2(960 + (i - (n - 1) / 2.0) * gap - 135, 380), 0.0, 0.3 + i * 0.06)
		views.append(c)
		var hint: String = run.cards[ids[i]].get("hint", "") if gua.is_empty() else "%s卦效果加倍：\n%s" % [gua.name, Words.plain(Words.gua(gua, int(gua.amount) * int(run.t.sign_times)))]
		if small or hint == "": continue
		hints[c] = Pal.label(row, hint, Vector2(960 + (i - (n - 1) / 2.0) * gap - 160, 806), 22, Pal.UI, Pal.FROST, 320, HORIZONTAL_ALIGNMENT_CENTER)
		Pal.rim(hints[c])


var _gone := false

func pick(v: CardView) -> void:
	if _gone: return
	if pawned and v.rest_scale < 1.0:
		_gone = true
		run.remove(v.id)
		await _burn(v)
		done.emit(null)
		return
	if kind == "pawnshop":
		run.pawn(v.id)
		main.set_heart(run.heart)
		Sound.heart(run.heart, 0.3)
		views.erase(v)
		note.text = "获得「%s」。当前心劫：%s。" % [run.cards[v.id].name, "居中" if run.heart == 0 else TiltGauge.amount(run.heart)]
		await _keep(v)
		return
	if kind == "verdict":
		run.accept(v.id)
		owed -= 1
		views.erase(v)
		if owed > 0:
			note.text = "还可再收一份。"
			await _keep(v)
			return
	else: run.take(v.id)
	_gone = true
	await _keep(v)
	done.emit(null)


func _keep(v: CardView) -> void:
	v.locked = true
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.z_index = 40
	if v is SignView: Sound.gua(run.trigrams[v.id].lines)
	else: Sound.play("place")
	vfx("array", v.position + v.size / 2, 620, 0.0, Color(1.3, 1.3, 1.3), 0.6)
	var tw := create_tween()
	tw.tween_property(v, "scale", Vector2.ONE * 1.35, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.18)
	tw.tween_property(v, "position", Vector2(100, 1000), 0.3).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(v, "scale", Vector2.ONE * 0.2, 0.3)
	if hints.has(v): tw.parallel().tween_property(hints[v], "modulate:a", 0.0, 0.3)
	await tw.finished
	v.queue_free()


func _burn(v: CardView) -> void:
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Sound.play("page", 0.75)
	vfx("burst", v.position + v.size / 2, 480, 0.0, Pal.YANG * 1.4, 0.5)
	var tw := create_tween()
	tw.tween_property(v, "modulate", Color(2.0, 0.5, 0.4, 0.0), 0.45)
	tw.parallel().tween_property(v, "position:y", v.position.y - 80, 0.45)
	await tw.finished


func _open_pawn() -> void:
	if pawned: return
	pawned = true
	note.text = "选择一张牌，将其永久移出牌组。"
	_show_cards(run.deck, true)


func _choice(icon: String, title: String, text: String, at: Vector2, on: bool, act: Callable) -> void:
	Pal.ink(stage, "blot", Rect2(at + Vector2(-50, -84), Vector2(440, 440)), Color(Pal.INK, 0.9))
	var ring := Pal.ink(stage, "ring", Rect2(at + Vector2(-8, -42), Vector2(356, 356)), Color(Pal.FROST, 0.85))
	ring.pivot_offset = ring.size / 2
	create_tween().set_loops().tween_property(ring, "rotation", TAU, 40.0).from(0.0)
	Pal.pic(stage, Pal.tex(icon), Rect2(at + Vector2(70, 36), Vector2(200, 200)))
	Pal.rim(Pal.label(stage, title, at + Vector2(0, 254), 68, Pal.DISPLAY, Pal.FROST, 340, HORIZONTAL_ALIGNMENT_CENTER))
	var b := Pal.button(stage, text, Rect2(at + Vector2(40, 330), Vector2(260, 60)), act)
	b.disabled = not on


func _leave(act: Callable) -> void:
	if _gone: return
	_gone = true
	act.call()
	main.set_heart(run.heart)
	Sound.play("truth", 0.75)
	vfx("mist", Vector2(960, 560), 1500, 0.0, Color(1.2, 1.2, 1.2), 1.0)
	await wait(0.8)
	done.emit(null)
