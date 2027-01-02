extends "res://tests/test_case.gd"
const Tables := preload("res://scripts/tables.gd")
const Truth := preload("res://core/truth.gd")
const RunBot := preload("res://tests/runbot.gd")
const Bot := preload("res://tests/bot.gd")
const Rng := preload("res://core/seeded_rng.gd")
const OLD := "res://data/guide/casebook.json"


## 某处现场的标准答案；bad 里的颜色故意连错：item 连到别的证物，who 连错一个人
func _links(r, scene: String, pols := [1, -1], bad := {}) -> Array:
	var out: Array = []
	for a in r.file.desk(scene).answers:
		if not pols.has(a.pol): continue
		var l := {"pol": a.pol, "from": a.from_id, "to": a.to_ids.duplicate()}
		match bad.get(a.pol, ""):
			"item": l.from = r.file.desk(scene).evidence.filter(func(e): return e.pol == 0)[0].id
			"who": l.to[1] = r.file.doc.cast_ids.filter(func(x): return r.people[x].wing == "right" and x != a.to_ids[1])[0]
		out.append(l)
	return out


## 一桩案子全部真证的 id
func _all(f) -> Array:
	return f.truth_list(false).map(func(a): return a.id)


## 前案已经摆在面前、真证齐全，照 picks 定案
func _judged(case_seed: int, picks: Callable, seed_value := 1):
	var r = Tables.new_run(seed_value, [], Tables.FRONT, case_seed)
	r.file.known = _all(r.file)
	var p: Array = picks.call(r.file)
	r.accuse(p[0], p[1])
	return r


# ---------- 真相 ----------

func test_truth_stays_with_the_case() -> void:
	for path in Tables.CASES:
		expect_eq(Tables.new_run(1, [], path, 42).file.truth, Tables.new_run(2, [], path, 42).file.truth, "同一桩案子，换一局也是同一个真相")
		var pairs := {}
		var fours := {}
		var doc := Tables.doc(path)
		var marks := Tables.rows(Tables.doc("res://data/case/people.json").marks)
		for s in range(1, 401 if path != Tables.CROWD else 1001):
			var t: Dictionary = Truth.draw(s, doc, marks)
			if t.has("crowd_ids"): fours[str(t.crowd_ids) + t.yin_id] = true
			else: pairs[t.yang_id + t.yin_id] = true
		expect_eq(pairs.size(), 36, "六个人两两搭配，都抽得到")
		expect_eq(fours.size(), 54 if path == Tables.CROWD else 0, "四人同谋只在长桥案，九种四个人配六个布局的人")


## 原来六人开一局；paths 里有专属嫌疑人的，换了人再各开一局
func _casts(paths: Array) -> Array:
	return [Tables.new_run(1)] + paths.filter(func(p): return Tables.doc(p).has("guest_id")).map(func(p): return Tables.new_run(1, [], p, 1 + Truth.GUEST))


## 每一种真相、每一种留痕的摆法：查两处能只凭交汇认准，查一处加上口供也能认准。
func test_every_truth_can_be_worked_out() -> void:
	for r in _casts([Tables.FRONT, Tables.CASE]):
		var n := 0
		for x in r.file.doc.cast_ids:
			for y in r.file.doc.cast_ids:
				for d in Truth.deals(x, y, 2, r.file.marks):
					n += 1
					var fit := {"both": 0, "one0": 0, "one1": 0}
					for p in r.file.doc.cast_ids:
						for q in r.file.doc.cast_ids:
							var ok: Array = [0, 1].map(func(i): return _can(r, p, d[0][i]) and _can(r, q, d[1][i]))
							if ok[0] and ok[1]: fit.both += 1
							for i in 2:
								var heard := _who(r, d[0][i]) + _who(r, d[1][i])
								if ok[i] and heard.all(func(w): return (w in [x, y]) == (w in [p, q])): fit["one%d" % i] += 1
					if fit != {"both": 1, "one0": 1, "one1": 1}: return expect_true(false, "%s / %s 推不出唯一的真凶：%s" % [x, y, fit])
		expect_eq(n, 1044, "摆法的总数")


## 听雨亭案：每处现场只查得到一种颜色。两种颜色各查一处，凭口供认得出两个名字；同一种颜色查两处，凭交汇认得出那一个
func test_split_questions_can_be_worked_out() -> void:
	for r in _casts([Tables.SPLIT]):
		var n := 0
		for x in r.file.doc.cast_ids:
			for y in r.file.doc.cast_ids:
				for d in Truth.deals(x, y, 2, r.file.marks, true):
					n += 1
					var got := {"阳阳": {}, "阴阴": {}, "阳阴": {}, "阴阳": {}}
					for p in r.file.doc.cast_ids:
						for q in r.file.doc.cast_ids:
							if _can(r, p, d[0][0]) and _can(r, p, d[0][1]): got.阳阳[p] = true
							if _can(r, q, d[1][0]) and _can(r, q, d[1][1]): got.阴阴[q] = true
							for i in 2:
								var seen: Array = _who(r, d[0][i]) + _who(r, d[1][1 - i])
								if _can(r, p, d[0][i]) and _can(r, q, d[1][1 - i]) and seen.all(func(w): return (w in [x, y]) == (w in [p, q])): got[["阳阴", "阴阳"][i]][[p, q]] = true
					if got != {"阳阳": {x: true}, "阴阴": {y: true}, "阳阴": {[x, y]: true}, "阴阳": {[x, y]: true}}: return expect_true(false, "%s / %s：%s" % [x, y, got])
		expect_eq(n, 900, "摆法的总数")


## 长桥案：动手的或是一人，或是四人。查过两处，红线有没有交点一看便知，90 种真相各有唯一的答案。
## 只查一处时，一条红线上的两个人若只有一人说谎，也认得准；两人都说谎，就分不清是一人还是四人
func test_four_hands_can_be_worked_out() -> void:
	for seat in [1, 1 + Truth.GUEST]:                   # 原来六人一遍，素面妆师入座再一遍
		var f = Tables.new_run(1, [], Tables.CROWD, seat).file
		var n := 0
		var sure := [0, 0]
		for truth in _every_truth(f):
			n += 1
			f.truth = truth
			_lay_out(f)
			f.known = _all(f)
			var want: Array = [f.culprits(1), f.culprits(-1)]
			if RunBot.suspects(f) != [want]: return expect_true(false, "%s 推出了 %s" % [want, RunBot.suspects(f)])
			for i in [0, 2]:
				f.known = _all(f).slice(i, i + 2)
				var all: Array = RunBot.suspects(f)
				var pair: Array = f.truth_list(true)[0].to_ids
				if not all.has(want): return expect_true(false, "只查一处，把真相排除掉了")
				expect_eq(all.size() == 1, pair.filter(f.lies).size() == 1, "%s 只查第 %d 处，还剩 %s" % [want, i / 2 + 1, all])
				sure[int(all.size() == 1)] += 1
		expect_eq(n, 1044 + 1008, "摆法的总数")
		expect_true(sure[1] > sure[0] / 4, "只查一处也常有把握：%s" % [sure])


## 一桩案子的每一种真相、每一种摆法
func _every_truth(f) -> Array:
	var out: Array = []
	var scenes: Array = f.doc.scenes.map(func(s): return s.id)
	for y in f.doc.cast_ids:
		for x in f.doc.cast_ids:
			for d in Truth.deals(x, y, 2, f.marks): out.append({"yang_id": x, "yin_id": y, "marks": {scenes[0]: [d[0][0], d[1][0]], scenes[1]: [d[0][1], d[1][1]]}})
		for d in Truth.crowds(y, f.marks):
			var four: Array = f.doc.cast_ids.filter(func(w): return d[0].any(func(m): return w in [f.marks[m].left_id, f.marks[m].right_id]))
			out.append({"yang_id": "", "crowd_ids": four, "yin_id": y, "marks": {scenes[0]: [d[0][0], d[1][0]], scenes[1]: [d[0][1], d[1][1]]}})
	return out


## 真相换过之后，照它重新摆一遍现场
func _lay_out(f) -> void:
	for s in f.doc.scenes: f._desks[s.id] = f._desk(s, s.items)


## 从哪扇门进去，就只有哪种颜色的一问；另一种颜色的证物还在桌上，只是看不出痕迹
func test_each_door_opens_on_one_question() -> void:
	for s in range(1, 41):
		for first in [1, -1]:
			for second in [1, -1]:
				var r = Tables.new_run(s, [], Tables.SPLIT)
				var t: Dictionary = r.file.truth
				for side in [first, second]:
					r.enter(1)
					expect_eq(r.doors()[1], r.doors()[-1], "两扇门通向同一处，差的是时辰")
					var scene: String = r.enter(side).scene
					var d: Dictionary = r.file.desk(scene)
					expect_eq(d.answers.map(func(a): return a.pol), [side], scene)
					for e in d.evidence:
						expect_eq(e.trace != "", int(e.pol) == side, e.name)
						expect_eq(e.note == r.file.item(e.id).note, int(e.pol) != -side, e.name + " 的记录随时辰而变")
					r.submit(scene, _links(r, scene))
					expect_true(not r.can_retry(scene), "另一种颜色查不到，不算没解开")
				expect_eq(r.file.truths.size(), 2)
				var want: Array = [[t.yang_id] if 1 in [first, second] else [], [t.yin_id] if -1 in [first, second] else []]
				expect_eq(RunBot.deduce(r.file), want, "种子 %d，%d 然后 %d" % [s, first, second])


func _who(r, mark: String) -> Array:
	return [r.file.marks[mark].left_id, r.file.marks[mark].right_id]


func _can(r, who: String, mark: String) -> bool:
	return _who(r, mark).has(who)


func test_only_the_guilty_lie() -> void:
	for path in Tables.CASES:
		for s in range(1, 21):
			var f = Tables.new_run(s, [], path).file
			for who in f.doc.cast_ids:
				expect_eq(f.say(who), f.part(who).lie if who in f.culprits(1) + f.culprits(-1) else f.part(who).truth, who)


func test_marks_link_left_to_right() -> void:
	var r = Tables.new_run(1)
	var seen := {}
	for m in r.file.marks.values():
		expect_eq([r.people[m.left_id].wing, r.people[m.right_id].wing], ["left", "right"], m.id)
		seen[m.left_id + m.right_id] = true
	expect_eq(seen.size(), 9, "九道痕迹，左右每一对恰好一道")


# ---------- 轮流入座 ----------

## 种子过了线，专属嫌疑人坐进他那一席，接过那一席的三种痕迹，该说的话、该写的段落一样不缺；线以下仍是原来六人
func test_a_guest_takes_over_a_seat() -> void:
	var base := Tables.rows(Tables.doc("res://data/case/people.json").marks)
	for path in Tables.CASES:
		var doc := Tables.doc(path)
		if not doc.has("guest_id"): continue
		for s in range(1, 41):
			expect_eq(Tables.new_run(s, [], path, s).file.seats, {}, "早先的存档接着办，不会换人")
			var f = Tables.new_run(s, [], path, s + Truth.GUEST).file
			var g: Dictionary = f.people[doc.guest_id]
			expect_eq([f.seats, f.guest()], [{g.seat_id: g.id}, g.id])
			expect_eq(f.doc.cast_ids, doc.cast_ids.map(func(id): return g.id if id == g.seat_id else id), "只换这一席")
			expect_eq([g.wing, Truth.of(g.id, f.marks)], [f.people[g.seat_id].wing, Truth.of(g.seat_id, base)], "坐谁的席，留谁的痕迹")
			expect_eq(f.tell("intro")[0], doc.case.intro[0] + doc.guest_lines[g.id], "开场报明换了谁")
			for who in f.doc.cast_ids: expect_eq(f.say(who), f.part(who).lie if f.lies(who) else f.part(who).truth, who)
			if f.crowd(): continue
			f.known = _all(f)
			if not doc.get("split", false): expect_eq(RunBot.deduce(f), [[f.truth.yang_id], [f.truth.yin_id]])


## 一局之内席位不变：前案来的人不管是不是真凶，都留到后案，光看座次分不出来。前案有人漏网，后案就不再添新人
func test_seats_hold_through_the_run() -> void:
	for path in Tables.FRONTS.map(func(id): return "res://data/case/%s.json" % id):
		if not Tables.doc(path).has("guest_id"): continue
		var fresh := {}
		for s in range(1, 41):
			for miss in [false, true]:
				var r = Tables.new_run(s, [], path, s + Truth.GUEST)
				r.file.known = _all(r.file)
				r.accuse("" if miss else r.file.culprits(1), r.file.culprits(-1))
				r.next(s + Truth.GUEST)
				expect_eq(r.past.seats.keys().all(func(x): return r.file.seats.get(x) == r.past.seats[x]), true, "前案来的人走了")
				for who in r.file.doc.cast_ids: expect_ne(r.file.part(who).plot, "", who)
				if not r.file.loose.is_empty(): expect_eq(r.file.seats, r.past.seats, "有人漏网，不添新人")
				if r.file.guest() != "": fresh[r.file.guest()] = true
				var both: Array = r.file.culprits(1) + r.file.culprits(-1)
				expect_true(r.file.loose.all(func(w): return w in both) if r.file.loose.size() <= 2 else both.all(func(w): return w in r.file.loose), "漏掉的人必在后案；四人同谋一个也没判中，后案的真凶便从他们里头出")
		expect_eq(fresh.size(), int(Tables.doc(Tables.CASE).has("guest_id")), "后案也有自己的专属嫌疑人")


# ---------- 勘案 ----------

func test_desk_rewards_right_links_only() -> void:
	var r = Tables.new_run(1)
	var out: Array = r.submit("alley", _links(r, "alley", [1, -1], {-1: "who"}))
	expect_true(out[0].ok)
	expect_eq(out[0].took, "ev_poison")
	expect_eq([out[1].ok, out[1].item, out[1].who], [false, true, 1], "证物对了，人错了一个")
	expect_eq(r.file.truths, ["alley_yang"])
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
	expect_eq(r.file.unsolved("alley"), [-1], "只剩银线")
	r.submit("alley", _links(r, "alley", [-1]))
	expect_eq(r.file.truths, ["alley_yang", "alley_yin"])
	expect_true(not r.can_retry("alley"), "两条都对了，没有可重连的")
	r.submit("alley", _links(r, "alley", [1]))
	expect_eq(r.file.truths.size(), 2, "同一条真证不会记两遍")
	r = Tables.new_run(1)
	for i in 2: r.submit("shrine", _links(r, "shrine", [1], {1: "who"}))
	expect_true(not r.can_retry("shrine"), "最多盖两次印")
	expect_true(r.can_retry("alley"), "两处现场分开算")


func test_desk_order_changes_between_runs() -> void:
	for id in ["alley", "shrine"]:
		var rows := {}
		for s in range(1, 41):
			var a: Dictionary = Tables.new_run(s, [], Tables.CASE, 9).file.desk(id)
			expect_eq(a, Tables.new_run(s, [], Tables.CASE, 9).file.desk(id), "同一个种子排出来要一样")
			rows[str(a.evidence.map(func(e): return e.id))] = true
		expect_eq(rows.size(), 6, "三件证物的次序都排得到")


func test_every_desk_has_one_red_one_silver() -> void:
	for path in Tables.CASES + [OLD]:
		var f = Tables.new_run(1, [], path).file
		for s in f.doc.scenes:
			var d: Dictionary = f.desk(s.id)
			expect_eq(d.answers.map(func(a): return a.pol), [1, -1], s.id)
			for a in d.answers:
				expect_true(a.to_ids.all(func(x): return f.doc.cast_ids.has(x)), a.id + " 牵出了不在场的人")
			for e in d.evidence: expect_eq(e.trace != "", int(e.pol) != 0, e.id + "：无关的证物上没有痕迹")


func test_a_visited_scene_does_not_open_twice() -> void:
	var r = Tables.new_run(1)
	r.step = 1
	expect_eq(r.enter(1).scene, "alley")
	r.step = 3
	expect_eq(r.doors()[1].kind, "pawnshop", "雨巷查过了，这扇门后换成当铺")
	expect_eq(r.doors()[-1].kind, "desk", "没查过的还在")
	expect_eq(r.enter(-1).scene, "shrine")


## 同一个敌人，一局里尽量不见第二次
func test_foes_do_not_come_back() -> void:
	for s in range(1, 21):
		var r = Tables.new_run(s, [], Tables.FRONT)
		r.step = 2
		r.lamp = -1                     # 夜访在另一扇门后
		var first: String = r.enter(1).foe
		r.start_duel(first)
		r.next()
		r.step = 1
		r.lamp = -1
		expect_ne(r.enter(1).foe, first, "前后两案的夜行，遇到了同一个敌人")
		r = Tables.new_run(s, [], Tables.SPLIT)
		r.step = 2
		r.lamp = -1
		expect_true(not r.doors()[1].pool_ids.has(r.boss()), "首领先在夜行里出来了")
		for id in ["hound", "censer", "froststring"]: r.start_duel(id)
		r.next()
		r.step = 1
		r.lamp = -1
		expect_true(r.enter(1).foe in ["swarm", "cauldron"], "都交过手了，就换备着的")
		r.step = 3
		expect_eq(r.enter(-1).foe, "puppet", "会过霜弦，重关里换成无面戏傀")
		r.start_duel("puppet")
		r.step = 3
		expect_true(r.enter(-1).foe in ["umbrella", "talisman"], "两个都会过了，也换备着的")


# ---------- 夜访 ----------

## 夜行的两扇门，总有一扇通向夜访，哪一扇由种子定
func test_one_of_the_night_doors_is_a_visit() -> void:
	var sides := {}
	for path in Tables.CASES:
		for s in range(1, 21):
			var r = Tables.new_run(s, [], path)
			r.step = r.steps.find(r.steps.filter(func(x): return x.name == "夜行")[0])
			var kinds: Array = [1, -1].map(func(k): return r.doors()[k].kind)
			expect_eq(kinds.count("visit"), 1, "%s 种子 %d：%s" % [path, s, kinds])
			expect_eq(kinds.count("duel"), 1)
			expect_eq(r.lamp, Tables.new_run(s, [], path).lamp, "同一个种子，同一扇门")
			sides[r.lamp] = true
	expect_eq(sides.size(), 2, "两边都轮得到")


func test_each_question_costs_one_heart() -> void:
	for start in [0, 2, -2, 4, -5]:
		for side in [1, -1]:
			var r = Tables.new_run(1)
			r.path = [side]
			r.heart = start
			expect_ne(r.ask("monk", "self"), "")
			var way: int = signi(start) if start != 0 else side
			expect_eq(r.heart, way * mini(5, absi(start) + 1), "从 %d 问第一句" % start)
			expect_eq(r.ask("monk", "self"), "", "同一句话不问第二遍")
			expect_eq(r.ask("coroner", "self"), "", "一趟只登一家的门")
			expect_ne(r.ask("monk", "yin"), "")
			expect_eq(r.heart, way * mini(5, absi(start) + 2), "从 %d 问第二句" % start)
			expect_eq(r.file.asked, {"monk": ["self", "yin"]})


## 真凶说谎，旁人说实话：随身之物对不上，指的也是反的一列。判官死了以后，画像只在他是真凶时开口
func test_a_visit_tells_the_truth_or_its_opposite() -> void:
	for path in Tables.CASES:
		for s in range(1, 61):
			var f = Tables.new_run(s, [], path).file
			var wing: String = f.people[f.truth.yin_id].wing
			for who in f.doc.cast_ids:
				var guilty: bool = who in f.culprits(1) + f.culprits(-1)
				var l: Dictionary = f.doc.get("visits", {}).get(who, f.people[who].visit)
				expect_eq(f.reply(who, "self"), l.lie if guilty else l.truth)
				if path == Tables.CASE and who == "judge" and not guilty:
					expect_eq([f.points(who), f.reply(who, "yin")], ["", "（画像不语。）"])
					continue
				expect_eq(f.points(who) == wing, not guilty, "%s 指的那一列" % who)
				expect_true(f.reply(who, "yin").contains("左边" if f.points(who) == "left" else "右边") and not f.reply(who, "yin").contains("{"), f.reply(who, "yin"))


## 问来的话从不会把真相排除掉；只查了一处、只连对一条线，问过人之后也常能认准
func test_a_visit_narrows_it_down() -> void:
	for path in Tables.CASES:
		var was := 0
		var now := 0
		for s in range(1, 41):
			var f = Tables.new_run(s, [], path).file
			f.known = [_all(f)[s % 4]]
			was += RunBot.suspects(f).size()
			var best := 99
			for who in f.doc.cast_ids:
				f.asked = {who: ["self", "yin"]}
				var all: Array = RunBot.suspects(f)
				expect_true(all.has([f.culprits(1), f.culprits(-1)]), "问过%s，真相反而被排除了" % who)
				best = mini(best, all.size())
			now += best
		expect_true(now * 3 < was, "%s：问过之后还剩 %d，原先 %d" % [path, now, was])


func test_the_jailed_take_no_visitors() -> void:
	var r = _judged(3, func(f): return [f.truth.yang_id, f.truth.yin_id])
	r.next()
	r.path = [1]
	for who in r.file.caught: expect_eq(r.ask(who, "self"), "", "狱中的人问不到")
	expect_eq(r.heart, 0)


# ---------- 五更 ----------

## 第五更开的卷，几条规矩一起上
func _late(path: String, s: int):
	return Tables.new_run(s, [], path, 0, {}, 5)


func test_watches_stack_up() -> void:
	var base := Tables.tuning()
	var all := Tables.watches()
	expect_eq(all.size(), 5)
	for i in all.size():
		var t := Tables.tuning(i + 1)
		for k in base: if k != "watch": expect_eq(t[k], int(_last(all.slice(0, i + 1), k, base[k])), "%s 的 %s" % [all[i].name, k])
		for k in all[i].set:
			expect_ne(t[k], base[k], "%s 什么也没有改" % all[i].name)
			if k not in ["plant", "mute"]: expect_true(all[i].text.contains(str(int(all[i].set[k]))), "写明的数和表里的对不上：" + all[i].text)


func _last(rows: Array, k: String, value: int) -> int:
	for w in rows: value = w.set.get(k, value)
	return value


func test_later_watches_toughen_every_foe() -> void:
	for path in Tables.CASES:
		var a = Tables.new_run(1, [], path)
		var b = _late(path, 1)
		for id in ["inkmite", "umbrella", a.boss()]:
			var x: Dictionary = a.start_duel(id).foe
			var y: Dictionary = b.start_duel(id).foe
			expect_eq([int(y.seals), y.push], [int(x.seals) + 2, x.push.map(func(n): return int(n) + 1)], id)
		b.file.truths = _all(b.file).slice(0, 2)
		expect_eq(b.start_duel(b.boss()).seals, int(b.duel.foe.seals) - 4, "真证照样先破印")


## 栽赃：恰有一件无关的证物留着痕迹，指的是清白的人；真证还是原来那几条，连到它身上就是连错
func test_one_planted_item_points_at_the_innocent() -> void:
	for path in Tables.CASES:
		var spared := 0
		for s in range(1, 61):
			var f = _late(path, s).file
			var plain = Tables.new_run(s, [], path).file
			expect_eq([f.truth, f.truth_list(false), f.due], [plain.truth, plain.truth_list(false), plain.due], "入更不改真相")
			var marked: Array = []
			for d in f.doc.scenes: marked.append_array(f.desk(d.id).evidence.filter(func(e): return e.pol == 0 and e.trace != "").map(func(e): return [d.id, e]))
			expect_eq(marked.size(), 1, "栽赃的证物应当只有一件")
			var e: Dictionary = marked[0][1]
			expect_true(e.id == f.planted and not f.due.has(e.id), "还没看见就会被赎走")
			var m: Dictionary = f.marks.values().filter(func(x): return e.trace == "%s%s。" % [e.spot, x.trace])[0]
			expect_true(not f.truth.marks[marked[0][0]].has(m.id), "和同一处的真痕迹重了样")
			spared += int(not f.lies(m.left_id) and not f.lies(m.right_id))
		expect_true(spared == 60 or path == Tables.CROWD, "%s 有 %d 次指到了真凶" % [path, 60 - spared])
	var r = _late(Tables.CASE, 3)
	var at: String = r.file.doc.scenes.filter(func(x): return x.items.any(func(e): return e.id == r.file.planted))[0].id
	var out: Array = r.submit(at, _links(r, at, [1], {1: "item"}))
	expect_eq([out[0].ok, out[0].item], [false, false], "连到栽赃的证物上，就是连错")


## 缄口：不肯开口的人没有口供；登门问过，就和听过口供一样推得准
func test_the_silent_one_speaks_at_his_door() -> void:
	for path in Tables.CASES:
		var guilty := 0
		for s in range(1, 41):
			var f = _late(path, s).file
			expect_true(f.truth_list(false).any(func(a): return a.to_ids.has(f.mute)), "不肯开口的人，总是真证牵得出来的")
			expect_true(f.mute != "judge" or path != Tables.CASE, "画像本来就不说话")
			guilty += int(f.lies(f.mute))
			expect_eq(f.say(f.mute), "（闭口不答。）")
			f.known = _all(f)
			expect_true(not f.told().has(f.mute) and f.heard().has(f.mute))
			f.asked = {f.mute: ["self"]}
			expect_true(f.told().has(f.mute))
			expect_eq(f.say(f.mute), f.reply(f.mute, "self"), "问来的话，也写在画像旁边")
			if path == Tables.CROWD: continue
			for i in [[0, 1], [2, 3], [0, 3], [1, 2]]:      # 只查一处；听雨亭案两种颜色各查一处
				if path != Tables.SPLIT and i[0] + i[1] == 3: continue
				f.known = i.map(func(k): return _all(f)[k])
				expect_eq(RunBot.deduce(f), [[f.truth.yang_id], [f.truth.yin_id]], "%s 种子 %d，第 %s 条真证" % [path, s, i])
		expect_true(guilty > 0 and guilty < 40, "闭口不答的，未必是真凶，也未必不是：%d" % guilty)


## 判官独自犯案、牵出来的又都在狱中，就没有人可以缄口了
func test_no_one_left_to_keep_silent() -> void:
	for s in range(1, 200):
		var r = Tables.new_run(s, [], Tables.FRONT, s, {}, 5)
		r.file.known = _all(r.file)
		r.accuse(r.file.truth.yang_id, r.file.truth.yin_id)
		r.next()
		expect_true(not r.file.caught.has(r.file.mute))


# ---------- 当期 ----------

## 先查哪一处都行：查完两处，总有三条真证，而且推得出唯一的两个名字
func test_redeemed_items_never_block_the_case() -> void:
	var orders := {}
	for s in range(1, 41):
		for first in [1, -1]:
			var r = Tables.new_run(s, [], Tables.FRONT)
			expect_eq(r.file.due.size(), 3)
			orders[str(r.file.due)] = true
			r.enter(1)
			var scene: String = r.enter(first).scene
			expect_eq(r.file.desk(scene).answers.size(), 2, "第一处现场，两问都还查得到")
			r.submit(scene, _links(r, scene))
			expect_eq(RunBot.deduce(r.file), [[r.file.truth.yang_id], [r.file.truth.yin_id]], "只查一处，听口供也推得出")
			r.enter(1)
			scene = r.enter(-first).scene
			expect_eq(r.file.gone.size(), 3)
			expect_eq(r.file.desk(scene).answers.size(), 1, "第二处现场少了一件证物")
			expect_eq(r.file.desk(scene).evidence.size(), 3, "赎走的证物仍占着位置")
			r.submit(scene, _links(r, scene))
			expect_true(not r.can_retry(scene), "赎走的那一问，不算没解开")
			expect_eq(r.file.truths.size(), 3)
			expect_eq(RunBot.deduce(r.file), [[r.file.truth.yang_id], [r.file.truth.yin_id]], "种子 %d 先走 %d" % [s, first])
	expect_eq(orders.size(), 8, "当期的排法，八种都抽得到")


func test_only_the_pawnshop_case_has_terms() -> void:
	expect_eq(Tables.new_run(1).file.due, [])


# ---------- 首领和定案 ----------

func test_truth_weakens_boss() -> void:
	for path in Tables.CASES:
		var r = Tables.new_run(1, [], path)
		var full := int(r.file.doc.boss.get("seals", r.foes[r.boss()].seals))
		expect_eq(r.start_duel(r.boss()).seals, full)
		r.file.truths = _all(r.file).slice(0, 2)
		expect_eq(r.start_duel(r.boss()).seals, full - 4)
		r = Tables.new_run(1, _all(r.file).slice(0, 1), path)
		expect_eq(r.start_duel(r.boss()).seals, full, "上一局的真证只帮定案，不白送首领的印")


## 拾遗：两张新牌、一支卦签。取走的卦签不进牌组，也不会再出第二支。
func test_signs_stay_out_of_the_deck() -> void:
	var r = Tables.new_run(4)
	for i in 8:
		var size: int = r.deck.size()
		var got: Array = r.offers([1, -1][i % 2])
		expect_eq(got.size(), 3)
		expect_eq(got.filter(func(id): return r.trigrams.has(id)).size(), 1, "每次恰好一支卦签")
		expect_true(got.all(func(id): return r.trigrams.has(id) or r.cards[id].kind in ["move", "evidence"]), "判决牌和冤案，不从拾遗里出")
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
		var t: Dictionary = r.file.truth
		var solo: bool = t.yang_id == t.yin_id
		expect_eq(r.accuse(t.yang_id, t.yin_id), "end_alone" if solo else "end_both")
		expect_eq(r.accuse(t.yang_id, ""), "end_one")
		expect_eq(r.accuse("", t.yin_id), "end_one")
		expect_eq(r.accuse("", ""), "end_open")
		expect_true(not r.file.closed(), "两栏都空，不算结案")
		var wrong: String = r.file.doc.cast_ids.filter(func(x): return not x in [t.yang_id, t.yin_id])[0]
		expect_eq(r.accuse(wrong, wrong), "end_wrong")
		expect_true(r.file.closed())


func test_names_need_a_line_of_their_colour() -> void:
	var r = Tables.new_run(3, ["alley_yang"])
	var t: Dictionary = r.file.truth
	expect_true(r.file.backed(1, t.yang_id))
	expect_true(not r.file.backed(-1, t.yin_id), "没有银线真证，阴凶写不上")
	expect_eq(r.accuse("", t.yin_id), "end_wrong", "没有真证撑着，蒙对名字也不算")
	expect_eq(Tables.new_run(3).accuse(t.yang_id, t.yin_id), "end_wrong")


func test_bot_solves_what_it_has_seen() -> void:
	# 查过任意一处，机器人照桌上的线和口供就推得出两个名字。长桥案要两处都查，另有一条测试
	for path in Tables.CASES.filter(func(p): return p != Tables.CROWD):
		for s in range(1, 41):
			for i in [0, 2]:
				var f = Tables.new_run(s, [], path).file
				f.known = _all(f).slice(i, i + 2)
				expect_eq(RunBot.deduce(f), [[f.truth.yang_id], [f.truth.yin_id]], "种子 %d 只查第 %d 处" % [s, i / 2 + 1])


func test_old_case_works_as_told() -> void:
	var r = Tables.new_run(7, [], OLD)
	expect_true(r.submit("ferry", _links(r, "ferry")).all(func(o): return o.ok))
	expect_eq(RunBot.deduce(r.file), [["pawnbroker"], ["pawnbroker"]], "两条线加口供，说谎的只有掌柜")
	expect_eq(r.accuse("pawnbroker", "pawnbroker"), "end_alone")


func test_doors_never_trigger_form() -> void:
	var r = Tables.new_run(3)
	r.heart = 5
	r.enter(1)
	expect_eq(r.heart, 5)


# ---------- 四人同谋 ----------

## 抽到四人同谋的一卷，真证齐全
func _crowd(from := 1):
	for s in range(from, from + 200):
		var r = Tables.new_run(s, [], Tables.CROWD)
		r.file.known = _all(r.file)
		if r.file.crowd(): return r
	return null


## 名字写全才算判中；写进一个无辜的人，整栏作废；只写出几个，算漏网
func test_four_names_must_be_complete() -> void:
	for s in range(1, 120, 7):
		var r = _crowd(s)
		var f = r.file
		var four: Array = f.truth.crowd_ids
		var yin: String = f.truth.yin_id
		var clean: Array = f.doc.cast_ids.filter(func(x): return not four.has(x) and x != yin)
		expect_eq(f.accuse(four, yin), "end_crowd")
		expect_eq([f.jailed(), f.escaped()], [[yin], []], "法不责众，只拿布局的人")
		expect_eq(f.pardoned().size(), 4 - int(four.has(yin)), "其余的具结放还")
		expect_eq(f.accuse(four.slice(0, 2), yin), "end_one")
		expect_eq(f.ending().text, f.doc.ends.end_part)
		expect_eq(f.escaped(), four.slice(2).filter(func(x): return x != yin), "没写出来的，就是漏掉的")
		expect_eq(f.accuse(four, ""), "end_one")
		expect_eq([f.jailed(), f.escaped()], [[], [yin]], "布局的人还在外面，哪怕他也动了手")
		expect_eq(f.accuse(four.slice(0, 1), ""), "end_one", "只写一个也算写中")
		expect_eq(f.accuse(four.slice(0, 3) + clean.slice(0, 1), ""), "end_wrong" if not clean.is_empty() else "end_one", "混进一个无辜的，整栏作废")
		expect_eq(f.accuse([], []), "end_open")
		expect_eq(f.escaped().size(), four.size() + int(not four.has(yin)))


## 写全四个名字：布局的人入狱，留一张罪证；人情可以收两份，放还的人也在送的人里
func test_the_released_four_owe_you() -> void:
	for s in range(1, 120, 11):
		var r = _crowd(s)
		r.accuse(r.file.truth.crowd_ids, r.file.truth.yin_id)
		expect_eq(r.sentence(), [r.people[r.file.truth.yin_id].card_id])
		expect_eq(r.gifts(), 2)
		var gift: Array = r.favors()
		expect_eq(gift.size(), r.file.pardoned().size())
		expect_true(gift.all(func(id): return not r.deck.has(id) and r.file.pardoned().any(func(who): return r.people[who].card_id == id)), "送人情的该是具结放还的人：" + str(gift))
		for id in gift.slice(0, 2): r.accept(id)
		expect_eq(r.spoils.size(), 3)
		r.next()
		expect_eq([r.file.caught, r.file.loose], [[r.past.truth.yin_id], []])


## 漏掉的超过两个，后案的两个名字都从他们里面出；不超过两个，个个都在
func test_many_missing_hands_fill_the_second_case() -> void:
	var sizes := {}
	for s in range(1, 200, 3):
		for keep in [0, 2, 3]:
			var r = _crowd(s)
			r.accuse(r.file.truth.crowd_ids.slice(0, keep), r.file.truth.yin_id if s % 2 else "")
			r.next()
			var t: Dictionary = r.file.truth
			sizes[r.file.loose.size()] = true
			if r.file.loose.size() > 2: expect_true(r.file.loose.has(t.yang_id) and r.file.loose.has(t.yin_id), "两个名字都该是漏掉的人")
			else: expect_true(r.file.loose.all(func(x): return x in [t.yang_id, t.yin_id]), "漏掉的人没有再出现")
			expect_true(not r.file.caught.has(t.yang_id) and not r.file.caught.has(t.yin_id))
			# 后案抓到其中一个，前案就补全了
			r.file.known = _all(r.file)
			var was: bool = r.past.solved(1)
			r.accuse(t.yang_id, t.yin_id)
			expect_eq(r.past.solved(1), was or r.past.later.any(func(x): return r.past.truth.crowd_ids.has(x)))
	expect_true(sizes.size() >= 4, "漏掉几个的情形都见过：%s" % [sizes.keys()])


## 几个名字的判决写进存档，再打开还认得；早先的存档里，每栏只是一个名字
func test_old_and_new_saves_both_load() -> void:
	var r = _crowd()
	r.accuse(r.file.truth.crowd_ids, "")
	r.sentence()
	var book: Dictionary = JSON.parse_string(JSON.stringify(r.book()))
	var b = Tables.new_run(99, [], Tables.CASE, r.file.case_seed + r.THEN, book)
	expect_eq([b.past.over, b.past.picks], [r.file.over, r.file.picks])
	r = _judged(3, func(f): return [f.truth.yang_id, ""])
	book = JSON.parse_string(JSON.stringify(r.book()))
	book.picks = [r.file.truth.yang_id, ""]
	b = Tables.new_run(99, [], Tables.CASE, r.file.case_seed + r.THEN, book)
	expect_eq([b.past.over, b.past.jailed()], [r.file.over, r.file.jailed()])


# ---------- 一卷两案 ----------

## 判中的人入狱，后案一定不是他；漏掉的人，后案两个名字里一定有他。剩下的每一种都抽得到
func test_first_verdict_shapes_the_second_case() -> void:
	for s in range(1, 121):
		for mode in 3:
			var r = _judged(s, func(f): return [[f.truth.yang_id, f.truth.yin_id], [f.truth.yang_id, ""], ["", ""]][mode])
			var front = r.file
			r.next()
			var t: Dictionary = r.file.truth
			for who in front.jailed(): expect_true(not who in [t.yang_id, t.yin_id], "入狱的人又犯了案")
			for who in front.escaped(): expect_true(who in [t.yang_id, t.yin_id], "漏掉的人没有再出现")
	# 固定两种前案，数后案各有几种
	var kinds := {}
	var doc := Tables.doc(Tables.CASE)
	var marks := Tables.rows(Tables.doc("res://data/case/people.json").marks)
	for front in [["pawnbroker", "monk"], ["pawnbroker", "pawnbroker"]]:
		for mode in 3:
			var jail: Array = [front, [front[0]], []][mode]
			var got := {}
			for s in range(1, 401):
				var t: Dictionary = Truth.draw(s, doc, marks, jail, front.filter(func(w): return not jail.has(w)))
				got[t.yang_id + t.yin_id] = true
			kinds["%s%d" % ["独" if front[0] == front[1] else "双", mode]] = got
	expect_eq([kinds["双0"].size(), kinds["双1"].size(), kinds["双2"].size()], [16, 9, 2], "两人都判中、只判中一人、都没判中")
	expect_eq([kinds["独0"].size(), kinds["独1"].size(), kinds["独2"].size()], [25, 25, 11], "一人独揽")


func test_jailed_names_cannot_be_written_again() -> void:
	for s in range(1, 21):
		var r = _judged(s, func(f): return [f.truth.yang_id, f.truth.yin_id])
		r.next()
		r.file.known = _all(r.file)
		for who in r.file.caught: expect_true(not r.file.backed(1, who) and not r.file.backed(-1, who), "狱中的人还能写进名栏")
		expect_eq(RunBot.deduce(r.file), [[r.file.truth.yang_id], [r.file.truth.yin_id]])


## 判中谁，得谁的牌；一个都没判中，添一张冤案；两栏空着，什么都没有
func test_verdict_cards() -> void:
	for s in range(1, 31):
		var r = _judged(s, func(f): return [f.truth.yang_id, f.truth.yin_id])
		var names: Array = r.file.jailed()
		expect_eq(r.sentence(), names.map(func(w): return r.people[w].card_id))
		expect_eq(r.deck.size(), 8 + names.size())
		var gift: Array = r.favors()
		expect_true(gift.size() <= 3 and gift.all(func(id): return not r.deck.has(id) and r.cards[id].kind == "person"), "人情不会和罪证重样")
		if not gift.is_empty(): r.accept(gift[0])
		expect_eq(r.spoils.size(), names.size() + int(not gift.is_empty()))
		r = _judged(s, func(f): return ["", ""])
		expect_eq(r.sentence(), [])
		expect_true(r.favors().any(func(id): return id == r.people[r.file.truth.yang_id].card_id) or r.file.heard().size() > 3, "漏掉的人也在送人情的人里")
		r = _judged(s, func(f): return [f.doc.cast_ids.filter(func(w): return not w in [f.truth.yang_id, f.truth.yin_id])[0], ""])
		expect_eq(r.sentence(), ["wronged"])
		expect_eq(r.start_duel("inkmite").can_place("wronged"), false, "冤案打不出去")


## 前案的结果写进存档，凭它接着办后案：真凶、判决牌、前案卷宗都对得上
func test_a_saved_verdict_picks_up_where_it_stopped() -> void:
	for s in range(1, 21):
		var a = _judged(s, func(f): return [f.truth.yang_id, ""])
		a.sentence()
		a.accept(a.favors()[0])
		var book: Dictionary = JSON.parse_string(JSON.stringify(a.book()))
		a.next()
		var b = Tables.new_run(s + 50, [], Tables.CASE, a.file.case_seed, book)
		expect_eq(b.file.truth, a.file.truth, "接着办，真凶不变")
		expect_eq([b.past.truth, b.past.over, b.past.truth_list(true)], [a.past.truth, a.past.over, a.past.truth_list(true)], "前案卷宗")
		expect_eq(b.deck.slice(8), a.spoils, "判决牌还在牌组里")
		expect_eq([a.steps.size(), b.steps.size()], [4, 5], "接着办的这一局，从入局重新开始")


## 前案漏掉的人，到后案判中了，前案也随之补全
func test_catching_him_later_completes_the_first_case() -> void:
	for s in range(1, 21):
		var r = _judged(s, func(f): return [f.truth.yang_id, ""])
		var solo: bool = r.file.truth.yang_id == r.file.truth.yin_id
		r.next()
		r.file.known = _all(r.file)
		expect_true(solo or not r.past.solved(-1))
		r.accuse(r.file.truth.yang_id, r.file.truth.yin_id)
		expect_eq(r.past.solved(-1), not solo)
		expect_true(r.past.solved(1))
		expect_true(r.over != "", "后案判过，这一局就完了")


func test_judge_died_in_his_cell() -> void:
	var seen := {}
	for s in range(1, 200):
		var r = _judged(s, func(f): return [f.truth.yang_id, f.truth.yin_id])
		var jailed: bool = r.file.jailed().has("judge")
		r.next()
		seen[jailed] = true
		expect_eq(r.file.tell("premise").contains("大牢"), jailed, "判官入狱之后，案由要换一种说法")
		if seen.size() == 2: return
	expect_true(false, "两种案由都应当见到")


# ---------- 终卷·自审 ----------

## 六个位置上都是玩家自己：人人说谎；证物连对了，连到谁身上都是真证；两栏写哪两个名字都对，空了一栏就不算写完
func test_the_last_case_is_yourself() -> void:
	var r = Tables.new_run(3, [], Tables.LAST_CASE)
	var f = r.file
	var six: Array = f.doc.cast_ids
	expect_eq(r.deck.size(), Tables.start_deck(r.cards).size() + 6, "六名嫌疑人各留下一张牌")
	expect_true(six.all(func(who): return f.lies(who) and f.say(who) == f.part(who).lie))
	expect_eq(r.doors()[1], r.doors()[-1], "两扇门后是同一处")
	for side in [1, -1]:
		for x in six.slice(0, 3):
			for y in six.slice(3):
				var g = Tables.new_run(3, [], Tables.LAST_CASE)
				var to: Dictionary = g.enter(side)
				var out: Array = g.submit(to.scene, [{"pol": 1, "from": "z_walk", "to": [x, y]}, {"pol": -1, "from": "z_write", "to": [y, x]}])
				expect_eq(out.map(func(o): return [o.ok, o.took, o.move]), [[true, "", 0], [true, "", 0]])
				expect_eq([g.doors(), g.boss(), g.file.heard(), g.deck.size()], [{}, "self", six, r.deck.size()])
	var bad: Array = r.submit("mirror", [{"pol": 1, "from": "z_write", "to": six.slice(2, 4)}, {"pol": -1, "from": "z_mask", "to": six.slice(2, 4)}])
	expect_true(bad.all(func(o): return not o.ok), "证物连错了不算")
	expect_eq(f.accuse(six[0], six[0]), "end_open", "没有真证，名字写了也不算")
	f.known = _all(f)
	for x in six:
		for y in six:
			expect_eq(f.accuse(x, y), "end_alone")
			expect_true(f.closed() and f.solved(1) and f.solved(-1))
	for x in [["", ""], [six[0], ""], ["", six[5]]]:
		expect_eq(f.accuse(x[0], x[1]), "end_open")
		expect_true(not f.closed(), "没有写完")


## 失控过的回合就是终卷的证物，破绽里也写着；没有失控过，就照原文写
func test_falls_become_the_evidence() -> void:
	var r = Tables.new_run(1, [], Tables.LAST_CASE)
	expect_eq(["z_walk", "z_write"].map(func(id): return r.file.item(id).name), ["空白的一页", "另一张空白"])
	expect_eq(r.file.doc.case.flaw, r.file.doc.case.calm)
	var all: Array = []
	for s in range(1, 30):
		r = Tables.new_run(s, [], Tables.CASES[s % 4])
		var d = r.start_duel(["hound", "cauldron", "froststring"][s % 3])
		var q := Rng.new(s)
		var want: Array = []
		while d.over == "" and d.turn < 20:
			var turn: int = d.turn
			var was: int = d.form
			Bot.turn(d, 0, q)
			if was == 0 and d.form != 0: want.append({"case": r.file.doc.case.id, "foe": d.foe.id, "turn": turn, "pol": d.form})
		expect_eq(r.falls(), want, "种子 %d" % s)
		all += want
	all = JSON.parse_string(JSON.stringify(all))                      # 存档里取出来的数带小数点
	expect_true([1, -1].all(func(p): return all.any(func(x): return int(x.pol) == p)), "两种失控都遇得到")
	for n in [1, 3, all.size()]:
		r = Tables.new_run(1, [], Tables.LAST_CASE, 0, {}, 0, all.slice(-n))
		for e in [["z_walk", 1], ["z_write", -1]]:
			var it: Dictionary = r.file.item(e[0])
			var had: Array = all.slice(-n).filter(func(x): return int(x.pol) == e[1])
			if had.is_empty():
				expect_true(it.name.contains("空白"))
				continue
			var x: Dictionary = had[-1]
			expect_eq(it.name, "第%s回合" % Tables.count(int(x.turn)))
			expect_true(it.note.begins_with("%s，对%s。" % [r.tables.cases[x.case].case.short, r.foes[x.foe].name]), it.note)
		for x in all.slice(-mini(n, 3)): expect_true(r.file.doc.case.flaw.contains("%s第%s回合" % [r.tables.cases[x.case].case.short, Tables.count(int(x.turn))]), r.file.doc.case.flaw)
		expect_true(not (r.file.doc.case.flaw + r.file.item("z_walk").note + r.file.item("z_write").note).contains("{"), "占位没有填上")
	expect_eq([1, 9, 10, 11, 20, 35].map(Tables.count), ["一", "九", "十", "十一", "二十", "三十五"])


## 照着指点打，终卷也赢得下来
func test_the_last_duel_can_be_won() -> void:
	var won := 0
	for s in range(1, 9):
		var r = Tables.new_run(s, [], Tables.LAST_CASE)
		r.submit(r.enter(1).scene, _links(r, "mirror"))
		Bot.play(r.start_duel(r.boss()), 3, Rng.new(s))
		won += int(r.end_duel())
	expect_true(won >= 7, "8 场只赢了 %d 场" % won)


## 四桩案子的普通对决各在一处；写到的地方都有画，卷库和当铺里不下雨
func test_places() -> void:
	var places := Tables.table("res://data/case/places.json")
	var fields := {}
	var spots := {}
	for path in Tables.CASES + [Tables.LAST_CASE]:
		var d := Tables.doc(path)
		for k in ["stage_id", "field_id", "plot_place_id", "hand_place_id"]: if d.has(k): expect_true(places.has(d[k]), "%s 写了一处没有登记的地方 %s" % [d.case.name, d[k]])
		if d.has("field_id"): fields[d.field_id] = true
		for s in d.scenes: spots[d.case.id + s.id] = s.place_id
	expect_eq(fields.size(), Tables.CASES.size(), "有两桩案子的普通对决在同一处")
	# 九处现场各有各的画，勘案时压多暗都写明了；教学旧卷的渡口也算一处
	expect_eq(spots.size(), 9)
	for s in Tables.doc("res://data/guide/casebook.json").scenes: spots[s.id] = s.place_id
	var seen := {}
	for s in spots:
		expect_true(places.has(spots[s]) and places[spots[s]].get("desk", 0.0) >= 0.85, s + " 的现场没有画，或者没有压暗")
		seen[spots[s]] = true
	expect_eq(seen.size(), spots.size(), "有两处现场用了同一张画")
	for id in places: expect_true(ResourceLoader.exists("res://assets/03_Stages_and_Scenes/%s.webp" % id), id + " 没有画")
	for id in ["shop", "stage_vault"]: expect_true(not places[id].rain, id + " 在室内，不该下雨")


## 定案落笔要写的每个字都有笔顺：人名，终卷的署名和日期。添了人没有重跑 tools/art/strokes.py，就会在这里报出来
func test_names_can_be_written() -> void:
	var chars: Dictionary = BrushWord.table().chars
	var end: Dictionary = Tables.doc(Tables.LAST_CASE).case
	for word in Tables.doc("res://data/case/people.json").people.map(func(p): return p.name) + [end.sign, end.title]:
		for c in word:
			if not chars.has(c):
				expect_true(false, "「%s」的「%s」没有笔顺" % [word, c])
				continue
			var when: Array = chars[c].path.map(func(p): return p[0])
			expect_true(when[0] == 0.0 and when[-1] == 1.0, c + " 没有从头写到尾")
			expect_true(range(1, when.size()).all(func(i): return when[i] >= when[i - 1]), c + " 的笔往回走了")


## 每桩案子都留着开场短片的位置；片子没到时，到处都当没有这回事
func test_films() -> void:
	var films: Array = Tables.doc("res://data/film/films.json").films
	for path in Tables.CASES + [Tables.LAST_CASE]:
		var id: String = Tables.doc(path).case.id
		expect_eq(films.filter(func(f): return f.at == "open" and f.get("case_id", "") == id).size(), 1, id + " 的开场短片")
	for f in films:
		expect_true(f.at in ["open", "closed", "signed"], f.name + " 没有写明什么时候放")
		expect_true(f.tail <= 0 or f.long == 0 or f.tail < f.long, f.name + " 的末段比整支还长")
		if f.long == 0: expect_true(not Film.there(f), f.name + " 还没到，却当成到了")
