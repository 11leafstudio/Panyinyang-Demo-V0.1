extends RefCounted
## 判录：一桩案子结了以后写成的那一页。开头和结尾每案固定，中间照真凶拼起来。
## 只写查实的事：漏掉的那一名，整段标成 hidden，由画面用墨盖住，文字里不许漏出他是谁。
## 前案漏掉的人若在后案落网，那一段补写出来，标成 late，由画面把墨渍褪开。
## 四人同谋时，始末写成四刀，一人一句；只写出几个名字，就只写那几刀。

const CUTS := ["头一刀", "第二刀", "第三刀", "第四刀"]


## f 是一桩案子的卷宗。返回一列段落：{"head" 两个字的题头, "text", "hidden" 盖着墨, "late" 后来才补上}
static func compose(f) -> Array:
	var out: Array = [_part("案由", f.tell("premise"))]
	if not f.closed() and f.later.is_empty(): return out + [_part("判词", f.ending().text)]
	var ok := {1: f.solved(1), -1: f.solved(-1)}
	var was := {1: f.named(1), -1: f.named(-1)}
	var some: bool = f.hit(1) and not ok[1]                       # 四个人只写出几个
	var x := special(f)
	# 特别的真相只有一整段，两名都归案才读得到；只判中一名时，照旧拼成两段
	if not x.is_empty() and ok[1] == ok[-1] and not some: out.append(_part("始末", x.text, not ok[1], not (was[1] and was[-1])))
	else:
		out.append(_part("缘起", f.part(f.truth.yin_id).plot, not ok[-1], not was[-1]))
		out.append(_part("始末", hand(f), not ok[1] and not some, not was[1] and not some))
	if ok[1] or ok[-1] or some: out.append(_part("破绽", flaws(f, ok)))
	out.append(_part("判词", f.ending().text + _later(f, ok)))
	if ok[1] or ok[-1] or some: out.append(_part("余墨", f.doc.case.echo))
	return out


static func _part(head: String, text: String, hidden := false, late := false) -> Dictionary:
	return {"head": head, "text": text, "hidden": hidden, "late": late and not hidden}


static func _later(f, ok: Dictionary) -> String:
	if f.later.is_empty(): return ""
	if f.crowd() and ok[1] and not f.named(1): return "漏掉的人，其后归案，供出了同谋。"
	return "漏掉的人，其后归案。" if ok[1] and ok[-1] else "漏掉的人，其后归案一名。"


## 动手的那一段，以信物接上布局的那一段。一人独揽时，它转了一圈又回到自己手里
static func hand(f) -> String:
	if f.crowd(): return _cuts(f)
	var p: Dictionary = f.part(f.truth.yang_id)
	return (f.doc.case.alone if f.truth.yang_id == f.truth.yin_id else p.link) + p.hand


## 四刀。名字没有写全，只写查实的那几刀
static func _cuts(f) -> String:
	var all: bool = f.solved(1) or not f.hit(1)
	var who: Array = f.culprits(1).filter(func(x): return all or f.written(1).has(x))
	var out: String = f.doc.case.crowd if all else ""
	for i in who.size(): out += "%s，%s。" % [CUTS[i], f.part(who[i]).cut]
	return out if all else out + "余下的刀，不知出自谁手。"


## 特别的真相另有一整段，代替缘起和始末
static func special(f) -> Dictionary:
	for x in f.doc.get("specials", []):
		if x.yin_id == f.truth.yin_id and x.get("crowd_ids", [x.get("yang_id", "")]) == f.culprits(1): return x
	return {}


## 怎么看穿的：两条同色真证交在他身上，还有他说的那句假话。四人同谋没有交点，四个人合写一句
static func flaws(f, ok: Dictionary) -> String:
	var out := ""
	var told: Array = []
	for pol in [1, -1]:
		if pol > 0 and f.crowd():
			if ok[1]: out += f.doc.case.crowd_flaw
			elif f.hit(1):
				for who in f.written(1): out += f.part(who).flaw
				told = f.written(1).duplicate()
			continue
		var who: String = f.culprits(pol)[0]
		if not ok[pol] or told.has(who): continue
		told.append(who)
		var m: Array = f.truth_list(true).filter(func(a): return a.pol == pol).map(func(a): return f.marks[a.mark_id].name)
		if m.size() > 1: out += "%s，只有%s一人都留得下。" % ["与".join(m), f.people[who].short]
		out += f.part(who).flaw
	return out


## 这桩案子的结局叫什么：两名都归案的特别真相，用它自己的名字；后来才补全的，叫补录
static func title(f) -> String:
	if not f.later.is_empty(): return "补录"
	var x := special(f)
	return x.name if not x.is_empty() and f.named(1) and f.named(-1) else f.ending().name
