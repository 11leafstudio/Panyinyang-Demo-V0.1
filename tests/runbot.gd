extends RefCounted
## 从头打完一局的机器人。door: 1 一路阳门，-1 一路阴门，0 随机，2 两处现场都查。
## level 0 乱打乱连；1 以上会认痕迹，定案时照口供和交汇去推，推不出来的一栏就空着。
const Tables := preload("res://scripts/tables.gd")
const Rng := preload("res://core/seeded_rng.gd")
const Bot := preload("res://tests/bot.gd")

static func play(seed_value: int, level: int, door := 0, known: Array = [], case_seed := 0):
	var r = Tables.new_run(seed_value, known, Tables.CASE, case_seed)
	var q := Rng.new(seed_value + 99)
	while r.over == "" and not r.doors().is_empty():
		var doors: Dictionary = r.doors()
		var side: int = door if absi(door) == 1 else q.next_int(0, 1) * 2 - 1
		if door == 2 and doors[1].kind == "desk" and doors[-1].kind != "desk": side = 1
		if door == 2 and doors[-1].kind == "desk" and doors[1].kind != "desk": side = -1
		var to: Dictionary = r.enter(side)
		match to.kind:
			"duel":
				if not _duel(r, to.foe, level, q): break
				r.take(r.offers(side)[q.next_int(0, 2)])
			"vault": r.take(r.offers(side, "vault")[0])
			"desk":
				var links: Array = []
				for a in r.desk(to.scene).answers:
					links.append({"pol": a.pol, "from": a.from_id, "to": a.to_ids if level > 0 else [["pawnbroker", "coroner", "diviner"][q.next_int(0, 2)], ["songstress", "monk", "judge"][q.next_int(0, 2)]]})
				r.submit(to.scene, links)
			"pawnshop": r.pawn(r.offers(side, "pawnshop")[0])
			"pavilion":
				if r.spirit < 3: r.mend()
				else: r.rest()
	if r.over == "" and _duel(r, r.BOSS, level, q):
		var who := deduce(r)
		r.accuse(who[0], who[1])
	return r


static func _duel(r, foe: String, level: int, q) -> bool:
	Bot.play(r.start_duel(foe), level, q)
	return r.end_duel()


## 照桌上摆着的东西，还说得通的真凶组合：[[阳凶, 阴凶]…]。
## 只用玩家看得到的：同色真证都要经过他；开过口的人里，说谎的恰好就是真凶。
static func suspects(r) -> Array:
	var out: Array = []
	var liars: Array = r.heard().filter(r.lies)
	for x in r.doc.cast_ids:
		for y in r.doc.cast_ids:
			var ok := true
			for a in r.truth_list(true): ok = ok and a.to_ids.has(x if a.pol > 0 else y)
			for who in r.heard(): ok = ok and liars.has(who) == (who in [x, y])
			if ok: out.append([x, y])
	return out


## 推得出唯一一个名字的才写
static func deduce(r) -> Array:
	var all := suspects(r)
	var out: Array = []
	for i in 2:
		var names := {}
		for s in all: names[s[i]] = true
		var who: String = names.keys()[0]
		out.append(who if names.size() == 1 and r.backed(1 if i == 0 else -1, who) else "")
	return out
