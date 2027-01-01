extends "res://tests/test_case.gd"
const Tables := preload("res://scripts/tables.gd")
const Truth := preload("res://core/truth.gd")
const RunBot := preload("res://tests/runbot.gd")
const OLD := "res://data/guide/casebook.json"


## 某处现场的标准答案；bad 里的颜色故意连错：item 连到别的证物，who 连错一个人
func _links(r, scene: String, pols := [1, -1], bad := {}) -> Array:
	var out: Array = []
	for a in r.desk(scene).answers:
		if not pols.has(a.pol): continue
		var l := {"pol": a.pol, "from": a.from_id, "to": a.to_ids.duplicate()}
		match bad.get(a.pol, ""):
			"item": l.from = r.desk(scene).evidence.filter(func(e): return e.pol == 0)[0].id
			"who": l.to[1] = r.doc.cast_ids.filter(func(x): return r.people[x].wing == "right" and x != a.to_ids[1])[0]
		out.append(l)
	return out


# ---------- 真相 ----------

func test_truth_stays_with_the_case() -> void:
	var a = Tables.new_run(1, [], Tables.CASE, 42)
	var b = Tables.new_run(2, [], Tables.CASE, 42)
	expect_eq(a.truth, b.truth, "同一桩案子，换一局也是同一个真相")
	var pairs := {}
	for s in range(1, 601):
		var t: Dictionary = Tables.new_run(1, [], Tables.CASE, s).truth
		pairs[t.yang_id + t.yin_id] = true
	expect_eq(pairs.size(), 36, "六个人两两搭配，都抽得到")


## 每一种真相、每一种留痕的摆法：查两处能只凭交汇认准，查一处加上口供也能认准。
func test_every_truth_can_be_worked_out() -> void:
	var r = Tables.new_run(1)
	var n := 0
	for x in r.doc.cast_ids:
		for y in r.doc.cast_ids:
			for d in Truth.deals(x, y, 2, r.marks):
				n += 1
				var fit := {"both": 0, "one0": 0, "one1": 0}
				for p in r.doc.cast_ids:
					for q in r.doc.cast_ids:
						var ok: Array = [0, 1].map(func(i): return _can(r, p, d[0][i]) and _can(r, q, d[1][i]))
						if ok[0] and ok[1]: fit.both += 1
						for i in 2:
							var heard := _who(r, d[0][i]) + _who(r, d[1][i])
							if ok[i] and heard.all(func(w): return (w in [x, y]) == (w in [p, q])): fit["one%d" % i] += 1
				if fit != {"both": 1, "one0": 1, "one1": 1}: return expect_true(false, "%s / %s 推不出唯一的真凶：%s" % [x, y, fit])
	expect_eq(n, 1044, "摆法的总数")


func _who(r, mark: String) -> Array:
	return [r.marks[mark].left_id, r.marks[mark].right_id]


func _can(r, who: String, mark: String) -> bool:
	return _who(r, mark).has(who)


func test_only_the_guilty_lie() -> void:
	for s in range(1, 41):
		var r = Tables.new_run(s)
		for who in r.doc.cast_ids:
			var guilty: bool = who in [r.truth.yang_id, r.truth.yin_id]
			expect_eq(r.say(who), r.part(who).lie if guilty else r.part(who).truth, who)


func test_marks_link_left_to_right() -> void:
	var r = Tables.new_run(1)
	var seen := {}
	for m in r.marks.values():
		expect_eq([r.people[m.left_id].wing, r.people[m.right_id].wing], ["left", "right"], m.id)
		seen[m.left_id + m.right_id] = true
	expect_eq(seen.size(), 9, "九道痕迹，左右每一对恰好一道")


# ---------- 勘案 ----------

func test_desk_rewards_right_links_only() -> void:
	var r = Tables.new_run(1)
	var out: Array = r.submit("alley", _links(r, "alley", [1, -1], {-1: "who"}))
	expect_true(out[0].ok)
	expect_eq(out[0].took, "ev_poison")
	expect_eq([out[1].ok, out[1].item, out[1].who], [false, true, 1], "证物对了，人错了一个")
	expect_eq(r.truths, ["alley_yang"])
	expect_true(r.deck.has("ev_poison"), "连对的证物收入牌组")
	expect_eq(r.heart, -2, "居中时，银线连错偏阴")
	out = r.submit("shrine", _links(r, "shrine", [1], {1: "item"}))
	expect_eq([out[0].ok, out[0].item, out[0].who], [false, false, 2], "人对了，证物不对")


func test_wrong_links_never_cancel_out() -> void:
	for start in [0, 3, -3, 1, -1]:
		var r = Tables.new_run(1)
		r.heart = start
		var out: Array = r.submit("alley", _links(r, "alley", [1, -1], {1: "item", -1: "who"}))
		var side: int = signi(start) if start != 0 else 1
		expect_eq(r.heart, side * mini(5, absi(start) + 4), "从 %d 开始连错两条" % start)
		expect_eq(out[0].move + out[1].move, r.heart - start, "报出来的偏移和实际的一致")


func test_one_more_try_per_desk() -> void:
	var r = Tables.new_run(1)
	r.submit("alley", _links(r, "alley", [1, -1], {-1: "who"}))
	expect_true(r.can_retry("alley"), "错了一条，还能重连一次")
	expect_eq(r.unsolved("alley"), [-1], "只剩银线")
	r.submit("alley", _links(r, "alley", [-1]))
	expect_eq(r.truths, ["alley_yang", "alley_yin"])
	expect_true(not r.can_retry("alley"), "两条都对了，没有可重连的")
	r.submit("alley", _links(r, "alley", [1]))
	expect_eq(r.truths.size(), 2, "同一条真证不会记两遍")
	r = Tables.new_run(1)
	for i in 2: r.submit("shrine", _links(r, "shrine", [1], {1: "who"}))
	expect_true(not r.can_retry("shrine"), "最多盖两次印")
	expect_true(r.can_retry("alley"), "两处现场分开算")


func test_desk_order_changes_between_runs() -> void:
	for id in ["alley", "shrine"]:
		var rows := {}
		for s in range(1, 41):
			var a: Dictionary = Tables.new_run(s, [], Tables.CASE, 9).desk(id)
			expect_eq(a, Tables.new_run(s, [], Tables.CASE, 9).desk(id), "同一个种子排出来要一样")
			rows[str(a.evidence.map(func(e): return e.id))] = true
		expect_eq(rows.size(), 6, "三件证物的次序都排得到")


func test_every_desk_has_one_red_one_silver() -> void:
	for path in [Tables.CASE, OLD]:
		var r = Tables.new_run(1, [], path)
		for s in r.doc.scenes:
			var d: Dictionary = r.desk(s.id)
			expect_eq(d.answers.map(func(a): return a.pol), [1, -1], s.id)
			for a in d.answers:
				expect_true(a.to_ids.all(func(x): return r.doc.cast_ids.has(x)), a.id + " 牵出了不在场的人")
			for e in d.evidence: expect_eq(e.trace != "", int(e.pol) != 0, e.id + "：无关的证物上没有痕迹")


func test_a_visited_scene_does_not_open_twice() -> void:
	var r = Tables.new_run(1)
	r.step = 1
	expect_eq(r.enter(1).scene, "alley")
	r.step = 3
	expect_eq(r.doors()[1].kind, "pawnshop", "雨巷查过了，这扇门后换成当铺")
	expect_eq(r.doors()[-1].kind, "desk", "没查过的还在")
	expect_eq(r.enter(-1).scene, "shrine")


# ---------- 首领和定案 ----------

func test_truth_weakens_boss() -> void:
	var full := int(Tables.table("res://data/foes/foes.json").wuchang.seals)
	var r = Tables.new_run(1)
	expect_eq(r.start_duel(r.BOSS).seals, full)
	r.truths = ["alley_yang", "shrine_yin"]
	expect_eq(r.start_duel(r.BOSS).seals, full - 4)
	r = Tables.new_run(1, ["alley_yang"])
	expect_eq(r.start_duel(r.BOSS).seals, full, "上一局的真证只帮定案，不白送首领的印")


## 拾遗：两张新牌、一支卦签。取走的卦签不进牌组，也不会再出第二支。
func test_signs_stay_out_of_the_deck() -> void:
	var r = Tables.new_run(4)
	for i in 8:
		var size: int = r.deck.size()
		var got: Array = r.offers([1, -1][i % 2])
		expect_eq(got.size(), 3)
		expect_eq(got.filter(func(id): return r.trigrams.has(id)).size(), 1, "每次恰好一支卦签")
		expect_true(not r.signs.has(got[2]), "已有的卦签又出了一次")
		r.take(got[2])
		expect_eq(r.deck.size(), size)
	expect_eq(r.signs.size(), 8)
	expect_eq(r.offers(1).size(), 2, "八支都有了，便只剩两张新牌")
	expect_true(r.offers(1, "vault").all(func(id): return r.cards[id].kind == "evidence"), "秘库只出证物")


func test_endings() -> void:
	var all := ["alley_yang", "alley_yin", "shrine_yang", "shrine_yin"]
	for s in range(1, 31):
		var r = Tables.new_run(s, all)
		var t: Dictionary = r.truth
		var solo: bool = t.yang_id == t.yin_id
		expect_eq(r.accuse(t.yang_id, t.yin_id), "end_alone" if solo else "end_both")
		expect_eq(r.accuse(t.yang_id, ""), "end_one")
		expect_eq(r.accuse("", t.yin_id), "end_one")
		expect_eq(r.accuse("", ""), "end_open")
		expect_true(not r.closed(), "两栏都空，不算结案")
		var wrong: String = r.doc.cast_ids.filter(func(x): return not x in [t.yang_id, t.yin_id])[0]
		expect_eq(r.accuse(wrong, wrong), "end_wrong")
		expect_true(r.closed())


func test_names_need_a_line_of_their_colour() -> void:
	var r = Tables.new_run(3, ["alley_yang"])
	var t: Dictionary = r.truth
	expect_true(r.backed(1, t.yang_id))
	expect_true(not r.backed(-1, t.yin_id), "没有银线真证，阴凶写不上")
	expect_eq(r.accuse("", t.yin_id), "end_wrong", "没有真证撑着，蒙对名字也不算")
	expect_eq(Tables.new_run(3).accuse(t.yang_id, t.yin_id), "end_wrong")


func test_bot_solves_what_it_has_seen() -> void:
	# 查过任意一处，机器人照桌上的线和口供就推得出两个名字
	for s in range(1, 41):
		for ids in [["alley_yang", "alley_yin"], ["shrine_yang", "shrine_yin"]]:
			var r = Tables.new_run(s, ids)
			expect_eq(RunBot.deduce(r), [r.truth.yang_id, r.truth.yin_id], "种子 %d 只查 %s" % [s, ids[0]])


func test_old_case_works_as_told() -> void:
	var r = Tables.new_run(7, [], OLD)
	expect_true(r.submit("ferry", _links(r, "ferry")).all(func(o): return o.ok))
	expect_eq(RunBot.deduce(r), ["pawnbroker", "pawnbroker"], "两条线加口供，说谎的只有掌柜")
	expect_eq(r.accuse("pawnbroker", "pawnbroker"), "end_alone")


func test_doors_never_trigger_form() -> void:
	var r = Tables.new_run(3)
	r.heart = 5
	r.enter(1)
	expect_eq(r.heart, 5)
