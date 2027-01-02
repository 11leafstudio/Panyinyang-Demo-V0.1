extends RefCounted
## 出牌建议：把每种摆法都推演一遍（Duel.forecast），挑一手最稳妥的。
## 界面上的“指点”用 best()；自动测试的机器人也用这里列出的摆法。

## 心劫停在 0 到 5 时各嫌弃多少分：越靠近尽头越不愿意。
const DREAD := [0.0, 0.0, 1.0, 2.0, 6.0, 14.0, 14.0]
## 下回合开场时，天平往敌方那侧每偏 1 点，平均少得这么多分；多抽 0 到 4 张牌，平均多得这么多分。
## 都是拿几百个局面试出来的平均数。
const SLOPE := 6.0
const DRAWS := [0.0, 6.0, 12.0, 13.0, 14.0]


## 所有摆法。一种摆法 = [[牌, 槽, 点几下], …]。点了会变的只试面具，铜钱卦总是挑下一回合；留在槽里的牌不去动它
static func plans(d) -> Array:
	var out: Array = [[]]
	for s in d.slots.size():
		if s == d.jammed or d.slots[s] != null: continue
		var more: Array = []
		var seen := {}
		for p in out:
			for id in d.hand:
				if p.reduce(func(n, x): return n + int(x[0] == id), 0) >= d.hand.count(id): continue
				for turned in ([0, 1] if d.cards[id].effect == "flip" else [0]):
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
		for i in x[2]: ok = d.flip(x[1]) and ok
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
	if f.result == "overturn" and d.guarded(): s += 40.0      # 先把伞掀了，往后的倾覆才破得多
	## 这一手给下回合留下什么：开场时天平偏向哪边，手里多出几张牌
	s -= SLOPE * f.start if f.form == 0 else -2.0 * absi(f.carry)
	s += DRAWS[mini(f.draw, 4)]
	s -= (12.0 if f.spirit > 0 else 40.0) * (f.pledged - d.pledged)      # 押出去的神识，赢了才回得来
	if f.form != 0 and d.form == 0: s -= 45.0 if f.spirit > 0 else 300.0
	elif f.form == 0: s -= DREAD[absi(f.heart)]
	return s
