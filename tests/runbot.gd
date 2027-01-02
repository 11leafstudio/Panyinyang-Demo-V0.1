extends RefCounted
## 从头打完一局的机器人：前案、后案各走一遍。door: 1 一路阳门，-1 一路阴门，0 随机，2 两处现场都查。
## level 0 乱打乱连；1 以上会认痕迹，定案时照口供和交汇去推，推不出来的一栏就空着。
const Tables := preload("res://scripts/tables.gd")
const Rng := preload("res://core/seeded_rng.gd")
const Bot := preload("res://tests/bot.gd")

static var night := 0               ## 粗测难度时用：1 逢夜访必去，-1 从不去，0 照 door 走

static func play(seed_value: int, level: int, door := 0, path := Tables.FRONT, book := {}):
	var r = Tables.new_run(seed_value, [], path, 0, book)
	var q := Rng.new(seed_value + 99)
	_case(r, level, door, q)
	while r.over == "" and r.file.over != "":
		r.sentence()
		var gift: Array = r.favors()
		for i in mini(r.gifts(), gift.size()): r.accept(gift.pop_at(q.next_int(0, gift.size() - 1)))
		r.next()
		_case(r, level, door, q)
	return r


static func _case(r, level: int, door: int, q) -> void:
	while not r.doors().is_empty():
		var doors: Dictionary = r.doors()
		var side: int = door if absi(door) == 1 else q.next_int(0, 1) * 2 - 1
		if door == 2 and doors[1].kind == "desk" and doors[-1].kind != "desk": side = 1
		if door == 2 and doors[-1].kind == "desk" and doors[1].kind != "desk": side = -1
		if night != 0 and doors[r.lamp].kind == "visit": side = r.lamp * night
		var to: Dictionary = r.enter(side)
		match to.kind:
			"duel":
				if not _duel(r, to.foe, level, q): return
				r.take(r.offers(side)[q.next_int(0, 2)])
			"vault": r.take(r.offers(side, "vault")[0])
			"desk":
				var links: Array = []
				for a in r.file.desk(to.scene).answers:
					links.append({"pol": a.pol, "from": a.from_id, "to": a.to_ids if level > 0 else [["pawnbroker", "coroner", "diviner"][q.next_int(0, 2)], ["songstress", "monk", "judge"][q.next_int(0, 2)]]})
				r.submit(to.scene, links)
			"visit":
				var who: String = _call_on(r, level, q)
				for what in ["self", "yin"]: r.ask(who, what)
			"pawnshop":
				r.pawn(r.offers(side, "pawnshop")[0])
				if r.deck.has("wronged"): r.remove("wronged")
			"pavilion":
				if r.spirit < 3: r.mend()
				else: r.rest()
	if _duel(r, r.boss(), level, q):
		var who := deduce(r.file)
		r.accuse(who[0], who[1])


## 登谁的门。会推的人去问问过之后剩得最少的那一个，乱打的随便敲一家
static func _call_on(r, level: int, q) -> String:
	var open: Array = r.file.doc.cast_ids.filter(r.can_visit)
	if level == 0: return open[q.next_int(0, open.size() - 1)]
	var left := {}
	for who in open:
		r.file.asked = {who: ["self", "yin"]}
		left[who] = suspects(r.file).size()
	r.file.asked = {}
	open.sort_custom(func(a, b): return left[a] < left[b])
	return open[0]


static func _duel(r, foe: String, level: int, q) -> bool:
	Bot.play(r.start_duel(foe), level, q)
	return r.end_duel()


## 照桌上摆着的东西，还说得通的真凶组合：[[阳凶几个人, 阴凶一个人]…]。f 是一桩案子的卷宗。
## 只用玩家看得到的：同色真证都要经过他；开过口的人里，说谎的恰好就是真凶；夜访时指的那一列，说谎的人指反了；已经入狱的不会是。
## 动手的可能是四个人的案子，还要试四人同谋：两条红线各牵着其中两个，没有重样的。
static func suspects(f) -> Array:
	var out: Array = []
	var liars: Array = f.told().filter(f.lies)
	var red: Array = f.truth_list(true).filter(func(a): return a.pol > 0)
	var hands: Array = f.doc.cast_ids.map(func(x): return [x])
	if f.doc.get("crowd", false): hands += fours(f)
	for x in hands:
		for y in f.doc.cast_ids:
			var ok: bool = not f.caught.has(y) and not x.any(func(w): return f.caught.has(w))
			for a in f.truth_list(true): ok = ok and (a.to_ids.has(y) if a.pol < 0 else (a.to_ids.has(x[0]) if x.size() == 1 else a.to_ids.all(func(w): return x.has(w))))
			if x.size() == 4 and red.size() == 2: ok = ok and red[0].to_ids.all(func(w): return not red[1].to_ids.has(w))
			for who in f.told(): ok = ok and liars.has(who) == (who == y or x.has(who))
			for who in f.asked:
				var side: String = f.points(who) if "yin" in f.asked[who] else ""
				if side != "": ok = ok and (f.people[y].wing == side) != (who == y or x.has(who))
			if ok: out.append([x, [y]])
	return out


## 左右两列各出两个人，一共九种
static func fours(f) -> Array:
	var left: Array = f.doc.cast_ids.filter(func(x): return f.people[x].wing == "left")
	var right: Array = f.doc.cast_ids.filter(func(x): return f.people[x].wing == "right")
	var out: Array = []
	for a in 3: for b in 3: out.append(f.doc.cast_ids.filter(func(x): return x != left[a] and x != right[b]))
	return out


## 推得准的名字才写：每一种说得通的组合里都有他
static func deduce(f) -> Array:
	var all := suspects(f)
	return [0, 1].map(func(i): return all[0][i].filter(func(who): return f.backed(1 if i == 0 else -1, who) and all.all(func(s): return s[i].has(who))))
