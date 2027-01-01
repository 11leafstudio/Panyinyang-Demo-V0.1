extends RefCounted
## 从头打完一局的机器人：前案、后案各走一遍。door: 1 一路阳门，-1 一路阴门，0 随机，2 两处现场都查。
## level 0 乱打乱连；1 以上会认痕迹，定案时照口供和交汇去推，推不出来的一栏就空着。
const Tables := preload("res://scripts/tables.gd")
const Rng := preload("res://core/seeded_rng.gd")
const Bot := preload("res://tests/bot.gd")

static func play(seed_value: int, level: int, door := 0, path := Tables.FRONT, book := {}):
	var r = Tables.new_run(seed_value, [], path, 0, book)
	var q := Rng.new(seed_value + 99)
	_case(r, level, door, q)
	while r.over == "" and r.file.over != "":
		r.sentence()
		var gift: Array = r.favors()
		if not gift.is_empty(): r.accept(gift[q.next_int(0, gift.size() - 1)])
		r.next()
		_case(r, level, door, q)
	return r


static func _case(r, level: int, door: int, q) -> void:
	while not r.doors().is_empty():
		var doors: Dictionary = r.doors()
		var side: int = door if absi(door) == 1 else q.next_int(0, 1) * 2 - 1
		if door == 2 and doors[1].kind == "desk" and doors[-1].kind != "desk": side = 1
		if door == 2 and doors[-1].kind == "desk" and doors[1].kind != "desk": side = -1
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
			"pawnshop":
				r.pawn(r.offers(side, "pawnshop")[0])
				if r.deck.has("wronged"): r.remove("wronged")
			"pavilion":
				if r.spirit < 3: r.mend()
				else: r.rest()
	if _duel(r, r.boss(), level, q):
		var who := deduce(r.file)
		r.accuse(who[0], who[1])


static func _duel(r, foe: String, level: int, q) -> bool:
	Bot.play(r.start_duel(foe), level, q)
	return r.end_duel()


## 照桌上摆着的东西，还说得通的真凶组合：[[阳凶, 阴凶]…]。f 是一桩案子的卷宗。
## 只用玩家看得到的：同色真证都要经过他；开过口的人里，说谎的恰好就是真凶；已经入狱的不会是。
static func suspects(f) -> Array:
	var out: Array = []
	var liars: Array = f.heard().filter(f.lies)
	for x in f.doc.cast_ids:
		for y in f.doc.cast_ids:
			var ok: bool = not f.caught.has(x) and not f.caught.has(y)
			for a in f.truth_list(true): ok = ok and a.to_ids.has(x if a.pol > 0 else y)
			for who in f.heard(): ok = ok and liars.has(who) == (who in [x, y])
			if ok: out.append([x, y])
	return out


## 推得出唯一一个名字的才写
static func deduce(f) -> Array:
	var all := suspects(f)
	var out: Array = []
	for i in 2:
		var names := {}
		for s in all: names[s[i]] = true
		var who: String = names.keys()[0]
		out.append(who if names.size() == 1 and f.backed(1 if i == 0 else -1, who) else "")
	return out
