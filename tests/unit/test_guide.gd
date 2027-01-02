extends "res://tests/test_case.gd"
## 引导用到的规则：落定推演、出牌建议、序章的教学对决，以及说明文字本身。

const Tables := preload("res://scripts/tables.gd")
const Rng := preload("res://core/seeded_rng.gd")
const Advisor := preload("res://core/advisor.gd")
const RunBot := preload("res://tests/runbot.gd")


func _state(d) -> String:
	return "%s %s %d" % [d.pack(), d.rng.get_state(), d.log.size()]


func test_forecast_is_exact_and_leaves_no_trace() -> void:
	var foes := Tables.table("res://data/foes/foes.json").keys()
	for s in range(1, 25):
		var r = Tables.new_run(s)
		r.deck.append_array(["stele", "moonshade", "ev_mask", "ev_fan", "ev_wire", "ev_scroll", "ev_compass", "ev_poison"])
		var q := Rng.new(s + 7)
		var d = r.start_duel(foes[s % foes.size()])
		while d.over == "" and d.turn < 10:
			var all := Advisor.plans(d)
			Advisor.apply(d, all[q.next_int(0, all.size() - 1)])
			var before := _state(d)
			var was: int = d.seals
			var f: Dictionary = d.forecast()
			expect_eq(_state(d), before, "推演留下了痕迹，种子 %d" % s)
			d.settle()
			for k in ["seals", "heart", "form", "spirit", "carry", "push", "over"]:
				expect_eq(d.get(k), f[k], "种子 %d 第 %d 回合的 %s" % [s, d.turn, k])
			expect_eq(was - d.seals, f.broken, "破印数")


func test_advice_leaves_the_table_alone() -> void:
	var d = Tables.new_run(3).start_duel("hound")
	d.place(1, 0)
	var before := _state(d)
	var b := Advisor.best(d)
	expect_eq(_state(d), before, "给建议时动了牌")
	Advisor.undo(d)
	expect_true(Advisor.apply(d, b.plan), "建议的牌摆不上去")
	expect_eq(d.forecast(), b.f, "建议和推演对不上")


func test_following_advice_wins() -> void:
	var won := 0
	for s in range(1, 13):
		if RunBot.play(s, 3, [1, -1, 0][s % 3]).over != "end_lost": won += 1
	expect_true(won >= 11, "照着指点打，12 局只赢了 %d 局" % won)


func test_lessons_work_as_told() -> void:
	for l in Tables.doc("res://data/guide/prologue.json").lessons:
		var d = Tables.new_run(1).start_lesson(l)
		for x in l.steps.filter(func(x): return x.has("goal")):
			var who := "%s·%s" % [l.name, x.title]
			expect_eq(d.turn, int(x.turn), who + " 的回合")
			expect_true(not Advisor.meets(x.goal, d.forecast()), who + "：还没出牌就达成了")
			for id in x.play_ids: expect_true(d.place(d.hand.find(id), d.slots.find(null)), who + "：放不上 " + id)
			expect_true(Advisor.meets(x.goal, d.forecast()), who + "：照做也没达成")
			d.settle()
		expect_eq(d.over, "win", l.name + " 照做应当获胜")


## 说明文字里讲的局面，必须是真的。
func test_lesson_texts_are_true() -> void:
	var l: Array = Tables.doc("res://data/guide/prologue.json").lessons
	var d = Tables.new_run(1).start_lesson(l[0])
	_follow(d, l[0], 1)
	expect_true(_every(d).all(func(f): return f.result != "overturn"), "说了阴牌不足以越线，其实能越")
	d = Tables.new_run(1).start_lesson(l[1])
	_follow(d, l[1], 1)
	expect_eq(d.heart, 4)
	expect_true(_every(d).any(func(f): return f.result == "overturn"), "说了还能倾覆，其实不能")
	expect_true(_every(d).all(func(f): return f.result != "overturn" or f.form == 1), "说了再倾覆会失控，其实不会")
	_follow(d, l[1], 2)
	expect_eq(d.heart, 3)
	expect_eq(d.seals, 3)
	expect_true(_every(d).all(func(f): return f.result != "overturn" or f.over == "win"), "说了可以倾覆取胜，其实不行")


func _follow(d, l: Dictionary, turn: int) -> void:
	for x in l.steps:
		if int(x.turn) == turn and x.has("goal"):
			for id in x.play_ids: d.place(d.hand.find(id), d.slots.find(null))
	d.settle()


func _every(d) -> Array:
	var out: Array = []
	for p in Advisor.plans(d):
		if Advisor.apply(d, p): out.append(d.forecast())
		Advisor.undo(d)
	return out


func test_guide_texts_fill_in() -> void:
	for file in ["prologue", "terms", "tips", "maxims", "casebook"]:
		var all := JSON.stringify(Tables.doc("res://data/guide/%s.json" % file).values()[0])
		for text in _texts(Tables.doc("res://data/guide/%s.json" % file)):
			expect_true(not text.format(Tables.tuning()).contains("{"), "没填上的数：" + text)
			for m in ["y", "n", "k"]: expect_eq(text.count("[%s]" % m), text.count("[/%s]" % m), "记号没配对：" + text)
		expect_true(all.length() > 0)


func test_maxims_fit_on_one_line() -> void:
	for m in Words.list("maxims"):
		expect_eq(Words.rows(m.text, RulesPanel.MAXIM.y, RulesPanel.MAXIM.x), 1, "要诀写长了：" + m.name)


func test_trigram_hints_fit_on_one_line() -> void:
	var all := Tables.table("res://data/cards/trigrams.json")
	for id in all:
		var text := "补阴成%s　%s" % [all[id].name, Words.gua(all[id], int(all[id].amount) * 2, "brief")]
		expect_eq(Words.rows(text, 21, GuaMark.BOX.x + 16), 1, "卦槽左边的提示写长了：" + text)


## 牌面的字最多三行，再多就压出牌框；用法最多两行，末行不剩孤零零一两个字
func test_card_texts_fit() -> void:
	for c in Tables.table("res://data/cards/cards.json").values():
		expect_true(_wrap(Words.plain(c.text), 226).size() <= 3, "牌面写长了：" + c.name)
		var hint := _wrap(c.get("hint", ""), 320)
		expect_true(hint.size() <= 2 and (hint.size() < 2 or hint[1].length() > 2), "用法写长了：%s %s" % [c.name, hint])


func _wrap(text: String, width: float) -> Array:
	var out: Array = []
	for l in text.split("\n"):
		var p := TextParagraph.new()
		p.width = width
		p.add_string(l, Pal.UI, 22)
		for i in p.get_line_count(): out.append(l.substr(p.get_line_range(i).x, p.get_line_range(i).y - p.get_line_range(i).x))
	return out


func _texts(v) -> Array:
	if v is String: return [v]
	var out: Array = []
	if v is Array or v is Dictionary:
		for x in (v if v is Array else v.values()): out.append_array(_texts(x))
	return out
