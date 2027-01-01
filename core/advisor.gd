extends RefCounted
## 出牌建议：把每种摆法都推演一遍（Duel.forecast），挑一手最稳妥的。
## 界面上的“指点”用 best()；自动测试的机器人也用这里列出的摆法。

## 心劫停在 0 到 5 时各嫌弃多少分：越靠近尽头越不愿意。
const DREAD := [0.0, 0.0, 1.0, 2.0, 6.0, 14.0, 14.0]


## 所有摆法。一种摆法 = [[牌, 槽, 翻不翻], …]
static func plans(d) -> Array:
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


## 这一回合最稳妥的一手。已经置入的牌也算在手里重新考虑，算完一切照旧。
## 返回 {"plan": 摆法, "f": 照它落定的推演结果}
static func best(d) -> Dictionary:
	var keep: Dictionary = d.pack()
	undo(d)
	var out := {}
	var top := -INF
	for p in plans(d):
		if apply(d, p):
			var f: Dictionary = d.forecast()
			var s: float = score(d, f) - p.size() * 0.5
			if s > top:
				top = s
				out = {"plan": p, "f": f}
		undo(d)
	d.unpack(keep)
	return out


## 教学步骤的目标达成没有。goal 里写的是推演结果该有的样子，破印数只要够就行。
static func meets(goal: Dictionary, f: Dictionary) -> bool:
	return goal.keys().all(func(k): return f[k] >= goal[k] if k == "broken" else f[k] == goal[k])


static func score(d, f: Dictionary) -> float:
	if f.over == "win": return 1000.0
	if f.over == "lose": return -1000.0
	var s: float = f.broken * 20.0
	if f.result == "struck": s -= 30.0
	if f.result == "carry":
		## 余势值多少，看下回合开场时还差几点越线：差 3 点以内就比当场取太极划算
		var short: int = d.limit() + d.pol * (f.carry + f.push)
		s += 2.0 * absi(f.tilt) if d.form != 0 else 36.0 - 4.8 * short
	s -= 4.8 * f.strain
	if f.form != 0 and d.form == 0: s -= 45.0 if f.spirit > 0 else 300.0
	elif f.form == 0: s -= DREAD[absi(f.heart)]
	return s
