extends RefCounted
## 判录：一桩案子结了以后写成的那一页。开头和结尾每案固定，中间照两名真凶拼起来。
## 只写查实的事：漏掉的那一名，整段标成 hidden，由画面用墨盖住，文字里不许漏出他是谁。
## 前案漏掉的人若在后案落网，那一段补写出来，标成 late，由画面把墨渍褪开。

## f 是一桩案子的卷宗。返回一列段落：{"head" 两个字的题头, "text", "hidden" 盖着墨, "late" 后来才补上}
static func compose(f) -> Array:
	var out: Array = [_part("案由", f.tell("premise"))]
	if not f.closed() and f.later.is_empty(): return out + [_part("判词", f.ending().text)]
	var ok := {1: f.solved(1), -1: f.solved(-1)}
	var was := {1: f.named(1), -1: f.named(-1)}
	var x := special(f)
	# 特别的真相只有一整段，两名都归案才读得到；只判中一名时，照旧拼成两段
	if not x.is_empty() and ok[1] == ok[-1]: out.append(_part("始末", x.text, not ok[1], not (was[1] and was[-1])))
	else:
		out.append(_part("缘起", f.part(f.truth.yin_id).plot, not ok[-1], not was[-1]))
		out.append(_part("始末", hand(f), not ok[1], not was[1]))
	if ok[1] or ok[-1]: out.append(_part("破绽", flaws(f, ok)))
	out.append(_part("判词", f.ending().text + ("" if f.later.is_empty() else ("漏掉的人，其后归案。" if ok[1] and ok[-1] else "漏掉的人，其后归案一名。"))))
	if ok[1] or ok[-1]: out.append(_part("余墨", f.doc.case.echo))
	return out


static func _part(head: String, text: String, hidden := false, late := false) -> Dictionary:
	return {"head": head, "text": text, "hidden": hidden, "late": late and not hidden}


## 动手的那一段，以信物接上布局的那一段。一人独揽时，它转了一圈又回到自己手里
static func hand(f) -> String:
	var p: Dictionary = f.part(f.truth.yang_id)
	return (f.doc.case.alone if f.truth.yang_id == f.truth.yin_id else p.link) + p.hand


## 特别的真相另有一整段，代替缘起和始末
static func special(f) -> Dictionary:
	for x in f.doc.get("specials", []):
		if x.yang_id == f.truth.yang_id and x.yin_id == f.truth.yin_id: return x
	return {}


## 怎么看穿的：两条同色真证交在他身上，还有他说的那句假话
static func flaws(f, ok: Dictionary) -> String:
	var out := ""
	var told: Array = []
	for pol in [1, -1]:
		var who: String = f.culprit(pol)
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
