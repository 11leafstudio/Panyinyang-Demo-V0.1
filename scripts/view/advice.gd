class_name Advice
extends RefCounted
## 把 core/advisor.gd 挑出的那一手写成两句话：怎么出，以及为什么。

static func text(d, b: Dictionary) -> String:
	var f: Dictionary = b.f
	var names := ""
	for x in b.plan: names += "「%s」%s" % [d.cards[x[0]].name, "并点击翻转" if x[2] > 0 else ""]
	var back := "先收回卦槽中的牌。" if _must_undo(d, b.plan) else ""
	return "%s%s\n%s" % [back, _how(d, f, names), _why(d, f)]


static func _how(d, f: Dictionary, names: String) -> String:
	var lead := "无需出牌，直接落定，\n" if names == "" else ("自左至右置入" if f.gua != "" else ("依次置入" if names.count("「") > 1 else "置入")) + names + "，\n"
	if f.gua != "": lead += "合成[k]%s[/k]卦，" % d.trigrams[f.gua].name
	if f.glass != "": lead += "镜中再成[k]%s[/k]卦，" % d.trigrams[f.glass].name
	match f.result:
		"overturn": return lead + "完成[k]倾覆[/k]，击破 %d 枚定印%s。" % [f.broken, "" if f.carry == 0 or f.over != "" else "，保留%s 的余势" % Words.amount(f.carry)]
		"taiji": return lead + "以[k]太极[/k]击破 %d 枚定印。" % f.broken
		"struck": return lead + "随后落定。本回合无法避免失衡。"
	if names == "": return "本回合不宜出牌，直接落定。"
	return lead + ("击破 %d 枚定印，" % f.broken if f.broken > 0 else "") + ("保留%s 的余势。" % Words.amount(f.carry) if f.carry != 0 else "稳住天平。")


static func _why(d, f: Dictionary) -> String:
	var at := Words.amount(f.heart)
	if f.over == "win": return "此击破尽定印，赢得对决%s。" % ("，并返还 %d 点神识" % (f.spirit - d.spirit) if f.spirit > d.spirit else "")
	if f.form != 0 and d.form == 0: return "落定后将进入失控，神识减 1。"
	if d.form != 0 and f.form == 0 and f.result == "overturn": return "失控随之解除，心劫归零。"
	if f.result == "carry":
		var gap: int = d.limit() - absi(f.carry + f.push) if f.form != 0 else d.limit() + d.pol * (f.carry + f.push)
		return "下回合敌方施压后，距倾覆尚差 %d。" % gap if gap > 0 else "下回合敌方施压后，天平即已越线。"
	if f.draw > 0: return "下回合多抽 %d 张牌。" % f.draw
	if f.strain > 0: return "连用太极，敌方下回合施压 +%d。" % f.strain
	if absi(f.heart) >= 4: return "心劫将至%s，下回合宜以太极回落。" % at
	return "心劫将至%s，仍属安全。" % at if f.heart != 0 else "心劫恰好归零。"


## 槽里现有的牌如果和推荐的摆法对不上，得先收回来。
static func _must_undo(d, plan: Array) -> bool:
	for i in d.slots.size():
		if d.slots[i] != null and d.slots[i].kept == 0 and not plan.any(func(x): return x[0] == d.slots[i].id and x[1] == i and x[2] == d.slots[i].turn): return true
	return false
