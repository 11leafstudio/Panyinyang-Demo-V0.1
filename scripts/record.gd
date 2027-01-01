extends RefCounted
## 判录：一桩案子结了以后写成的那一页。开头和结尾每案固定，中间照两名真凶拼起来。
## 只写查实的事：漏掉的那一名，整段标成 hidden，由画面用墨盖住，文字里不许漏出他是谁。

## 返回一列段落：{"head" 两个字的题头, "text", "hidden" 盖着墨}
static func compose(run) -> Array:
	var doc: Dictionary = run.doc
	var out: Array = [_part("案由", doc.case.premise)]
	if not run.closed(): return out + [_part("判词", ending(run).text)]
	var ok := {1: run.named(1), -1: run.named(-1)}
	var x := special(run)
	# 特别的真相只有一整段，两名都判中才读得到；只判中一名时，照旧拼成两段
	if not x.is_empty() and ok[1] == ok[-1]: out.append(_part("始末", x.text, not ok[1]))
	else:
		out.append(_part("缘起", plot(run), not ok[-1]))
		out.append(_part("始末", hand(run), not ok[1]))
	if ok[1] or ok[-1]: out.append(_part("破绽", flaws(run, ok)))
	out.append(_part("判词", ending(run).text))
	if ok[1] or ok[-1]: out.append(_part("余墨", doc.case.echo))
	return out


static func _part(head: String, text: String, hidden := false) -> Dictionary:
	return {"head": head, "text": text, "hidden": hidden}


static func plot(run) -> String:
	return run.part(run.truth.yin_id).plot


## 判词是两段之间的信物。一人独揽时，它转了一圈又回到自己手里
static func hand(run) -> String:
	var p: Dictionary = run.part(run.truth.yang_id)
	return (run.doc.case.alone if run.truth.yang_id == run.truth.yin_id else p.link) + p.hand


## 特别的真相另有一整段，代替缘起和始末
static func special(run) -> Dictionary:
	for x in run.doc.get("specials", []):
		if x.yang_id == run.truth.yang_id and x.yin_id == run.truth.yin_id: return x
	return {}


## 怎么看穿的：两条同色真证交在他身上，还有他说的那句假话
static func flaws(run, ok: Dictionary) -> String:
	var out := ""
	var told: Array = []
	for pol in [1, -1]:
		var who: String = run.culprit(pol)
		if not ok[pol] or told.has(who): continue
		told.append(who)
		var m: Array = run.truth_list(true).filter(func(a): return a.pol == pol).map(func(a): return run.marks[a.mark_id].name)
		if m.size() > 1: out += "%s，只有%s一人都留得下。" % ["与".join(m), run.people[who].short]
		out += run.part(who).flaw
	return out


static func ending(run) -> Dictionary:
	for e in run.doc.endings:
		if e.id == run.over: return e
	return {}


## 这一局的结局叫什么：两名都判中的特别真相，用它自己的名字
static func title(run) -> String:
	var x := special(run)
	return x.name if not x.is_empty() and run.named(1) and run.named(-1) else ending(run).name
