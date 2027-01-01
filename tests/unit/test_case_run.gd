extends "res://tests/test_case.gd"
const Tables := preload("res://scripts/tables.gd")
const OLD := "res://data/guide/casebook.json"

const RED := {"pol": 1, "from": "p_poison", "to": "pawnbroker"}
const SILVER := {"pol": -1, "from": "p_mask", "to": "songstress"}
const BAD_RED := {"pol": 1, "from": "p_wire", "to": "coroner"}
const BAD_SILVER := {"pol": -1, "from": "p_wire", "to": "coroner"}


func test_desk_rewards_right_links_only() -> void:
	var r = Tables.new_run(1)
	var out: Array = r.submit("alley", [RED, {"pol": 1, "from": "p_mask", "to": "songstress"}])
	expect_true(out[0].ok)
	expect_eq(out[0].took, "ev_poison")
	expect_true(not out[1].ok, "线的颜色错了也算错")
	expect_eq(r.truths, ["t_poison"])
	expect_true(r.deck.has("ev_poison"), "连对的证物成为手牌")
	expect_eq(r.heart, 2)


func test_wrong_links_never_cancel_out() -> void:
	for start in [0, 3, -3, 1, -1]:
		var r = Tables.new_run(1)
		r.heart = start
		var out: Array = r.submit("alley", [BAD_RED, BAD_SILVER])
		var side: int = signi(start) if start != 0 else 1
		expect_eq(r.heart, side * mini(5, absi(start) + 4), "从 %d 开始连错两条" % start)
		expect_eq(out[0].move + out[1].move, r.heart - start, "报出来的偏移和实际的一致")
	var r = Tables.new_run(1)
	r.submit("alley", [BAD_SILVER])
	expect_eq(r.heart, -2, "居中时，银线连错偏阴")


func test_one_more_try_per_desk() -> void:
	var r = Tables.new_run(1)
	r.submit("alley", [RED, BAD_SILVER])
	expect_true(r.can_retry("alley"), "错了一条，还能重连一次")
	expect_eq(r.unsolved("alley"), [-1], "只剩银线")
	r.submit("alley", [SILVER])
	expect_eq(r.truths, ["t_poison", "t_mask"])
	expect_true(not r.can_retry("alley"), "两条都对了，没有可重连的")
	expect_true(not r.submit("alley", [RED])[0].ok or r.truths.size() == 2, "同一条真证不会记两遍")
	r = Tables.new_run(1)
	r.submit("shrine", [])
	r.submit("shrine", [])
	expect_true(not r.can_retry("shrine"), "最多盖两次印")
	expect_true(r.can_retry("alley"), "两处现场分开算")


func test_desk_order_changes_between_runs() -> void:
	for id in ["alley", "shrine"]:
		var rows := {}
		var same := 0
		for s in range(1, 61):
			var p: Dictionary = Tables.new_run(s).puzzle(id)
			expect_eq(p, Tables.new_run(s).puzzle(id), "同一个种子排出来要一样")
			var ev: Array = p.evidence.map(func(e): return e.id)
			rows[str(ev, p.suspect_ids)] = true
			for a in p.answers: same += int(ev.find(a.from_id) == p.suspect_ids.find(a.to_id))
		expect_true(rows.size() > 20, "60 局只排出 %d 种次序" % rows.size())
		expect_true(same < 72, "答案落在同一行的次数太多：%d / 120" % same)


func test_every_puzzle_has_one_red_one_silver() -> void:
	for path in ["res://data/case/yuansheng.json", OLD]:
		var r = Tables.new_run(1, [], path)
		for p in r.doc.puzzles:
			expect_eq(p.answers.map(func(a): return int(a.pol)).reduce(func(a, b): return a + b), 0, p.id)
			for k in ["ask_yang", "ask_yin", "hint_yang", "hint_yin"]: expect_true(p.has(k), p.id + " 缺 " + k)
			for a in p.answers:
				expect_true(p.suspect_ids.has(a.to_id) and p.evidence.any(func(e): return e.id == a.from_id), a.id)
		for v in r.doc.verdicts:
			expect_true(r.doc.suspects.any(func(s): return s.id == v.suspect_id), v.suspect_id)
			for t in v.need_ids: expect_true(r.doc.puzzles.any(func(p): return p.answers.any(func(a): return a.id == t)), t)


func test_truth_weakens_boss_and_gates_endings() -> void:
	var r = Tables.new_run(1)
	expect_eq(r.start_duel("wuchang").seals, 10)
	r.truths = ["t_chip", "t_scroll"]
	expect_eq(r.start_duel("wuchang").seals, 6)
	expect_eq(r.accuse("judge"), "end_yin")
	r.truths = []
	expect_eq(r.accuse("judge"), "end_wrong", "没有真证撑着，蒙对名字也不算")
	expect_eq(r.accuse("monk"), "end_wrong")


func test_verdict_page_tells_the_truth() -> void:
	# 定案页说“足以定案”，盖印就一定不是错案；说“不足”，就一定是
	for truths in [[], ["t_poison"], ["t_mask"], ["t_chip"], ["t_scroll"], ["t_chip", "t_scroll"], ["t_poison", "t_mask"], ["t_poison", "t_chip", "t_scroll"]]:
		var any := false
		for s in Tables.new_run(1).doc.suspects:
			var r = Tables.new_run(1, truths)
			var c: Dictionary = r.against(s.id)
			any = any or c.enough
			expect_eq(r.accuse(s.id) != "end_wrong", c.enough, "%s 指认 %s" % [truths, s.id])
		expect_eq(Tables.new_run(1, truths).can_convict(), any, str(truths))
	var r = Tables.new_run(1, ["t_chip", "t_mask"])
	expect_eq(r.against("judge").have, ["t_chip"], "少一条时也要说出手上有哪条")
	expect_eq(r.against("songstress").have, ["t_mask"])
	expect_eq(r.against("monk").have, [])


func test_known_truth_carries_over() -> void:
	var r = Tables.new_run(1, ["t_poison"])
	expect_eq(r.accuse("pawnbroker"), "end_yang")
	expect_eq(r.start_duel("wuchang").seals, 10, "跨局线索只帮定案，不白送首领的印")


func test_old_case_works_as_told() -> void:
	var r = Tables.new_run(7, [], OLD)
	var links: Array = r.doc.puzzles[0].answers.map(func(a): return {"pol": a.pol, "from": a.from_id, "to": a.to_id})
	expect_true(r.submit("ferry", links).all(func(o): return o.ok))
	expect_true(not r.against("old_monk").enough and r.against("old_monk").have.size() == 1, "苦行僧只是说了谎")
	expect_eq(r.accuse("old_songstress"), "end_old")


func test_doors_never_trigger_form() -> void:
	var r = Tables.new_run(3)
	r.heart = 5
	r.enter(1)
	expect_eq(r.heart, 5)
