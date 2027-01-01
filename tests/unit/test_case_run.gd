extends "res://tests/test_case.gd"
const Tables := preload("res://scripts/tables.gd")


func test_desk_rewards_right_links_only() -> void:
	var r = Tables.new_run(1)
	var out: Array = r.submit("alley", [{"pol": 1, "from": "p_poison", "to": "pawnbroker"}, {"pol": 1, "from": "p_mask", "to": "songstress"}])
	expect_true(out[0].ok)
	expect_true(not out[1].ok, "线的颜色错了也算错")
	expect_eq(r.truths, ["t_poison"])
	expect_true(r.deck.has("ev_poison"), "连对的证物成为手牌")
	expect_eq(r.heart, 2)


func test_every_puzzle_has_one_red_one_silver() -> void:
	var r = Tables.new_run(1)
	for p in r.doc.puzzles:
		expect_eq(p.answers.map(func(a): return int(a.pol)).reduce(func(a, b): return a + b), 0, p.id)
		for a in p.answers:
			expect_true(p.suspect_ids.has(a.to_id) and p.evidence.any(func(e): return e.id == a.from_id), a.id)


func test_truth_weakens_boss_and_gates_endings() -> void:
	var r = Tables.new_run(1)
	expect_eq(r.start_duel("wuchang").seals, 10)
	r.truths = ["t_chip", "t_scroll"]
	expect_eq(r.start_duel("wuchang").seals, 6)
	expect_eq(r.accuse("judge"), "end_yin")
	r.truths = []
	expect_eq(r.accuse("judge"), "end_wrong", "没有证据撑着，蒙对名字也不算")
	expect_eq(r.accuse("monk"), "end_wrong")


func test_known_truth_carries_over() -> void:
	var r = Tables.new_run(1, ["t_poison"])
	expect_eq(r.accuse("pawnbroker"), "end_yang")
	expect_eq(r.start_duel("wuchang").seals, 10, "跨局线索只帮定案，不白送首领的印")


func test_doors_never_trigger_form() -> void:
	var r = Tables.new_run(3)
	r.heart = 5
	r.enter(1)
	expect_eq(r.heart, 5)
