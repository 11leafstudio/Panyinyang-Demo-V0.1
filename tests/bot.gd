extends RefCounted
## 会打牌的机器人：把每种摆法都试一遍，挑眼前最划算的。level 0 乱打，1 只看这一步，2 也想着下一步。

static func play(d, level: int, r) -> void:
	while d.over == "" and d.turn < 60:
		turn(d, level, r)


static func turn(d, level: int, r) -> void:
	var best: Array = []
	var top := -INF
	for plan in plans(d):
		if not apply(d, plan): undo(d); continue
		var s: float = r.next_int(0, 1000) if level == 0 else score(d, level) + r.next_int(0, 9) * 0.01
		if s > top:
			top = s
			best = plan
		undo(d)
	apply(d, best)
	d.settle()


static func plans(d) -> Array:          ## 一种摆法 = [[牌, 槽, 翻不翻], …]
	var out: Array = [[]]
	for s in d.slots.size():
		if s == d.jammed: continue
		var more: Array = []
		var seen := {}
		for p in out:
			for id in d.hand:
				if p.reduce(func(n, x): return n + int(x[0] == id), 0) >= d.hand.count(id): continue
				for turned in ([false, true] if d.cards[id].effect == "flip" else [false]):
					var q: Array = p + [[id, s, turned]]
					if seen.has(str(q)): continue
					seen[str(q)] = true
					more.append(q)
		out += more
	return out


static func apply(d, plan: Array) -> bool:
	var ok := true
	for x in plan:
		ok = d.place(d.hand.find(x[0]), x[1]) and ok
		if x[2]: ok = d.flip(x[1]) and ok
	return ok


static func undo(d) -> void:
	for s in d.slots.size(): d.take_back(s)


static func score(d, level: int) -> float:
	var v: Dictionary = d.preview()
	var s := 0.0
	var used := 0
	for x in d.slots:
		if x != null: used += 1
	match v.result:
		"overturn": s = 80.0 if d.form != 0 else 60.0 - 4.0 * maxi(0, d.heart * signi(v.tilt))
		"taiji": s = 24.0 + 3.0 * absi(d.heart)
		"struck": s = -30.0 - 6.0 * maxi(0, d.heart * d.pol)
		"carry":
			if d.form != 0: s = 2.0 * absi(v.tilt)
			elif level > 1: s = 3.0 * -d.pol * v.tilt
	return s - used * 0.4
