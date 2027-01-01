extends RefCounted
## 从头打完一局的机器人。door: 1 一路阳门，-1 一路阴门，0 随机。
const Tables := preload("res://scripts/tables.gd")
const Rng := preload("res://core/seeded_rng.gd")
const Bot := preload("res://tests/bot.gd")

static func play(seed_value: int, level: int, door := 0, known: Array = []):
	var r = Tables.new_run(seed_value, known)
	var q := Rng.new(seed_value + 99)
	while r.over == "" and not r.doors().is_empty():
		var side: int = door if door != 0 else q.next_int(0, 1) * 2 - 1
		var to: Dictionary = r.enter(side)
		match to.kind:
			"duel":
				if not _duel(r, to.foe, level, q): break
				r.take(r.offers(side)[q.next_int(0, 2)])
			"vault": r.take(r.offers(side, "evidence")[0])
			"desk":
				var links: Array = []
				for a in r.puzzle(to.puzzle).answers:
					links.append({"pol": a.pol, "from": a.from_id, "to": a.to_id if level > 0 else r.puzzle(to.puzzle).suspect_ids[q.next_int(0, 2)]})
				r.submit(to.puzzle, links)
			"pawnshop": r.pawn(r.offers(side)[0])
			"pavilion":
				if r.spirit < 3: r.mend()
				else: r.rest()
	if r.over == "" and _duel(r, "wuchang", level, q):
		r.accuse("judge" if r.has_truth("t_chip") else "pawnbroker")
	return r


static func _duel(r, foe: String, level: int, q) -> bool:
	Bot.play(r.start_duel(foe), level, q)
	return r.end_duel()
