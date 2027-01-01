extends RefCounted
## 一局一案：双扉选路、勘案连线、奖励、定案。不碰画面。

const EventLog := preload("res://core/event_log.gd")
const SeededRng := preload("res://core/seeded_rng.gd")
const Duel := preload("res://core/duel.gd")
const Truth := preload("res://core/truth.gd")
const BOSS := "wuchang"

var log := EventLog.new()
var rng: SeededRng
var t: Dictionary
var cards: Dictionary
var trigrams: Dictionary            ## 八卦表
var foes: Dictionary
var doc: Dictionary                 ## 案件表
var people: Dictionary              ## 人物表
var marks: Dictionary               ## 痕迹表
var truth: Dictionary               ## 这桩案子的真相，见 core/truth.gd

var step := 0
var heart := 0
var spirit: int
var deck: Array = []
var signs: Array = []               ## 得到的卦签，记的是卦的 id
var truths: Array = []              ## 本局连对的线，也就是真证
var known: Array = []               ## 这桩案子以前几局得到的真证
var tries := {}                     ## 每处现场盖过几次印
var been: Array = []                ## 去过的现场
var picks: Array = ["", ""]         ## 定案写下的名字：[阳凶, 阴凶]，空着就是没写
var path: Array = []                ## 走过的门：1 阳，-1 阴
var duel: Duel
var over := ""
var _desks := {}                    ## 每处现场。证物的次序每局重排


func _init(seed_value: int, case_seed: int, tuning: Dictionary, tables: Dictionary, case_doc: Dictionary, start_deck: Array, p_known: Array = []) -> void:
	rng = SeededRng.new(seed_value)
	t = tuning
	cards = tables.cards
	trigrams = tables.trigrams
	foes = tables.foes
	people = tables.people
	marks = tables.marks
	doc = case_doc
	deck = start_deck.duplicate()
	known = p_known.duplicate()
	spirit = int(t.spirit)
	truth = Truth.draw(case_seed, doc, marks)
	# 证物的次序若是固定的，答案总在同一行。另起一串随机数来排，不搅动别处
	var q := SeededRng.new(seed_value * 31 + 7)
	for s in doc.scenes: _desks[s.id] = _desk(s, q.shuffled(s.items))
	log.push("run_start", {"seed": seed_value, "case": case_seed, "deck": deck, "known": known})


## 一处现场：真凶在哪件证物上留了痕，这道痕迹左右各是谁留得下
func _desk(s: Dictionary, items: Array) -> Dictionary:
	var desk := {"id": s.id, "name": s.name, "evidence": [], "answers": []}
	for e in items:
		var out: Dictionary = e.duplicate()
		out.trace = ""
		if int(e.pol) != 0:
			var m: Dictionary = marks[truth.marks[s.id][0 if int(e.pol) > 0 else 1]]
			out.trace = "%s%s。" % [e.spot, m.trace]
			desk.answers.append({"id": "%s_%s" % [s.id, "yang" if int(e.pol) > 0 else "yin"], "pol": int(e.pol), "from_id": e.id, "card_id": e.card_id, "mark_id": m.id, "to_ids": [m.left_id, m.right_id]})
		desk.evidence.append(out)
	desk.answers.sort_custom(func(a, b): return a.pol > b.pol)
	return desk


# ---------- 双扉 ----------

## 两扇门后各是什么。最后一步没有门，直接是首领。
func doors() -> Dictionary:
	if step >= doc.steps.size(): return {}
	return {1: _door(doc.steps[step].yang), -1: _door(doc.steps[step].yin)}


## 去过的现场不再开第二次，换成门后备着的另一处
func _door(d: Dictionary) -> Dictionary:
	return {"kind": d.instead} if d.has("instead") and been.has(d.scene_id) else d


## 过门。返回 {"kind", "foe" / "scene"}。
func enter(side: int) -> Dictionary:
	var d: Dictionary = doors()[side]
	path.append(side)
	step += 1
	_heart(side * int(t.door_heart))
	var out := {"kind": d.kind, "side": side}
	if d.kind == "duel": out["foe"] = d.pool_ids[rng.next_int(0, d.pool_ids.size() - 1)]
	if d.kind == "desk":
		out["scene"] = d.scene_id
		been.append(d.scene_id)
	log.push("door", out)
	return out


func _heart(d: int) -> void:
	## 过门和连错线最多把心劫推到临界前一格，失控只会发生在对决中
	var top := int(t.heart_max) - 1
	var was := heart
	heart = clampi(heart + d, -top, top)
	if heart != was: log.push("heart", {"now": heart, "move": heart - was})


# ---------- 天平对决 ----------

func start_duel(foe_id: String) -> Duel:
	var broken := int(t.truth_seals) * truths.size() if foe_id == BOSS else 0
	duel = Duel.new(log, rng, t, cards, foes[foe_id], deck, heart, spirit, broken, [], trigrams, signs)
	return duel


## 序章的教学对决：敌方、心劫和手牌都是排定的。敌方照搬 foes 表里的一个，再改几项。讲到成卦才把八卦表给它。
func start_lesson(l: Dictionary) -> Duel:
	var foe: Dictionary = foes[l.foe_id].duplicate()
	foe.merge(l.foe, true)
	duel = Duel.new(log, rng, t, cards, foe, deck, int(l.heart), spirit, 0, l.hand_ids, trigrams if l.show.has("gua") else {})
	return duel


func end_duel() -> bool:
	heart = duel.heart
	spirit = duel.spirit
	if duel.over == "lose": over = "end_lost"
	return duel.over == "win"


# ---------- 奖励 ----------

## 三选一。阳门多给阳牌，阴门多给阴牌；已经有的不再出现。战后的第三样是一支卦签。
func offers(side: int, place := "reward") -> Array:
	var near: Array = []
	var far: Array = []
	for id in cards:
		var c: Dictionary = cards[id]
		if int(c.start) > 0 or (place == "vault" and c.kind != "evidence"): continue
		if deck.has(id): continue
		(near if int(c.pol) in [side, 0] else far).append(id)
	near = rng.shuffled(near)
	far = rng.shuffled(far)
	var out: Array = near.slice(0, 2)
	for id in far + near.slice(2):
		if out.size() < 3: out.append(id)
	if place == "reward": out = out.slice(0, 2) + _sign(side)
	log.push("offers", {"cards": out})
	return out


## 一支还没有的卦签。阳门多给阳爻多的卦，阴门多给阴爻多的。
func _sign(side: int) -> Array:
	var left: Array = rng.shuffled(trigrams.keys().filter(func(id): return not signs.has(id)))
	left.sort_custom(func(a, b): return _leans(a, side) and not _leans(b, side))
	return left.slice(0, 1)


func _leans(gua: String, side: int) -> bool:
	return (trigrams[gua].lines.count("1") > 1) == (side > 0)


func take(id: String) -> void:
	(signs if trigrams.has(id) else deck).append(id)
	log.push("take", {"card": id})


func remove(id: String) -> void:
	deck.erase(id)
	log.push("remove", {"card": id})


func rest() -> void:
	heart = 0
	log.push("rest", {"what": "heart"})


func mend() -> void:
	spirit = mini(spirit + 1, int(t.spirit))
	log.push("rest", {"what": "spirit", "spirit": spirit})


## 当铺：拿心劫换牌。越往阳偏越危险。
func pawn(id: String) -> void:
	_heart(1)
	take(id)


# ---------- 勘案桌 ----------

func desk(id: String) -> Dictionary:
	return _desks.get(id, {})


## 还没得出真证的那几问，返回线的颜色
func unsolved(scene: String) -> Array:
	return desk(scene).answers.filter(func(a): return not truths.has(a.id)).map(func(a): return a.pol)


func can_retry(scene: String) -> bool:
	return tries.get(scene, 0) < int(t.desk_tries) and not unsolved(scene).is_empty()


## 盖印。links = [{"pol", "from": 证物, "to": [左列的人, 右列的人]}]，返回每条线的结果：
## {"ok", "answer", "item" 证物对不对, "who" 对了几个人, "took" 收入牌组的证物, "move" 心劫动了几格}。
## 连对的成为真证；连错的让心劫朝已经偏向的一侧加剧，居中时看线的颜色。两条错线不会互相抵消。
func submit(scene: String, links: Array) -> Array:
	var out: Array = []
	tries[scene] = tries.get(scene, 0) + 1
	for l in links:
		var a: Dictionary = desk(scene).answers.filter(func(x): return x.pol == int(l.pol))[0]
		var who: int = l.to.filter(func(x): return a.to_ids.has(x)).size()
		var ok: bool = a.from_id == l.from and who == 2
		var was := heart
		var took := ""
		if not ok: _heart((signi(heart) if heart != 0 else a.pol) * int(t.wrong_heart))
		elif not truths.has(a.id):
			truths.append(a.id)
			if not deck.has(a.card_id):
				took = a.card_id
				take(took)
		out.append({"ok": ok, "answer": a, "item": a.from_id == l.from, "who": who, "took": took, "move": heart - was})
	log.push("desk", {"scene": scene, "right": truths.duplicate()})
	return out


## 真凶必说谎，旁人说的都是实话
func say(who: String) -> String:
	return part(who)["lie" if lies(who) else "truth"]


func lies(who: String) -> bool:
	return who in [truth.yang_id, truth.yin_id]


func part(who: String) -> Dictionary:
	return doc.parts.filter(func(x): return x.who_id == who)[0]


# ---------- 定案 ----------

func has_truth(id: String) -> bool:
	return truths.has(id) or known.has(id)


## 整桩案子的真证，照案卷的次序排；got 只要已经到手的
func truth_list(got: bool) -> Array:
	var out: Array = []
	for s in doc.scenes: out.append_array(desk(s.id).answers.filter(func(a): return not got or has_truth(a.id)))
	return out


## 真证牵出来的人，都已经录过口供
func heard() -> Array:
	var out: Array = []
	for a in truth_list(true):
		for who in a.to_ids: if not out.has(who): out.append(who)
	return out


## 同色的真证里有没有这个人。没有，名字就写不上去
func backed(pol: int, who: String) -> bool:
	return truth_list(true).any(func(a): return a.pol == pol and a.to_ids.has(who))


## 写下两个名字，盖印。空着的一栏传空字符串。两栏都空是悬案，不算结案。
func accuse(yang: String, yin: String) -> String:
	picks = [yang, yin]
	var n := int(named(1)) + int(named(-1))
	over = "end_open" if yang + yin == "" else ["end_wrong", "end_one", "end_alone" if yang == yin else "end_both"][n]
	log.push("verdict", {"yang": yang, "yin": yin, "ending": over})
	return over


## 这一栏写对了没有
func named(pol: int) -> bool:
	var who: String = picks[0 if pol > 0 else 1]
	return who != "" and who == culprit(pol) and backed(pol, who)


func culprit(pol: int) -> String:
	return truth.yang_id if pol > 0 else truth.yin_id


## 结了案，下一桩才换真凶。倒在半路和悬案都不算。
func closed() -> bool:
	return over in ["end_both", "end_alone", "end_one", "end_wrong"]
