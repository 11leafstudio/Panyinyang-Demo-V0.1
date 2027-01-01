extends RefCounted
## 一局一案：双扉选路、勘案连线、奖励、定案。不碰画面。

const EventLog := preload("res://core/event_log.gd")
const SeededRng := preload("res://core/seeded_rng.gd")
const Duel := preload("res://core/duel.gd")

var log := EventLog.new()
var rng: SeededRng
var t: Dictionary
var cards: Dictionary
var foes: Dictionary
var doc: Dictionary                 ## 案件表

var step := 0
var heart := 0
var spirit: int
var deck: Array = []
var truths: Array = []              ## 本局连对的线，也就是真证
var known: Array = []               ## 以前几局得到的真证，跨局保留
var tries := {}                     ## 每处现场盖过几次印
var path: Array = []                ## 走过的门：1 阳，-1 阴
var duel: Duel
var over := ""
var _desks := {}                    ## 每处现场。证物和人物的次序每局重排


func _init(seed_value: int, tuning: Dictionary, card_table: Dictionary, foe_table: Dictionary, case_doc: Dictionary, start_deck: Array, p_known: Array = []) -> void:
	rng = SeededRng.new(seed_value)
	t = tuning
	cards = card_table
	foes = foe_table
	doc = case_doc
	deck = start_deck.duplicate()
	known = p_known.duplicate()
	spirit = int(t.spirit)
	# 次序若是固定的，答案总在同一行。另起一串随机数来排，不搅动别处
	var q := SeededRng.new(seed_value * 31 + 7)
	for p in doc.puzzles:
		var desk: Dictionary = p.duplicate()
		desk.evidence = q.shuffled(p.evidence)
		desk.suspect_ids = q.shuffled(p.suspect_ids)
		_desks[p.id] = desk
	log.push("run_start", {"seed": seed_value, "deck": deck, "known": known})


# ---------- 双扉 ----------

## 两扇门后各是什么。最后一步没有门，直接是首领。
func doors() -> Dictionary:
	if step >= doc.steps.size(): return {}
	return {1: doc.steps[step].yang, -1: doc.steps[step].yin}


## 过门。返回 {"kind", "foe" / "puzzle"}。
func enter(side: int) -> Dictionary:
	var d: Dictionary = doors()[side]
	path.append(side)
	step += 1
	_heart(side * int(t.door_heart))
	var out := {"kind": d.kind, "side": side}
	if d.kind == "duel": out["foe"] = d.pool_ids[rng.next_int(0, d.pool_ids.size() - 1)]
	if d.kind == "desk": out["puzzle"] = d.puzzle_id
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
	var broken := int(t.truth_seals) * truths.size() if foe_id == "wuchang" else 0
	duel = Duel.new(log, rng, t, cards, foes[foe_id], deck, heart, spirit, broken)
	return duel


## 序章的教学对决：敌方、心劫和手牌都是排定的。敌方照搬 foes 表里的一个，再改几项。
func start_lesson(l: Dictionary) -> Duel:
	var foe: Dictionary = foes[l.foe_id].duplicate()
	foe.merge(l.foe, true)
	duel = Duel.new(log, rng, t, cards, foe, deck, int(l.heart), spirit, 0, [l.turn1_ids, l.turn2_ids, l.turn3_ids])
	return duel


func end_duel() -> bool:
	heart = duel.heart
	spirit = duel.spirit
	if duel.over == "lose": over = "end_lost"
	return duel.over == "win"


# ---------- 奖励 ----------

## 三选一。阳门多给阳牌，阴门多给阴牌；已经有的证物不再出现。
func offers(side: int, kind := "") -> Array:
	var near: Array = []
	var far: Array = []
	for id in cards:
		var c: Dictionary = cards[id]
		if int(c.start) > 0 or (kind != "" and c.kind != kind): continue
		if deck.has(id): continue
		(near if int(c.pol) in [side, 0] else far).append(id)
	near = rng.shuffled(near)
	far = rng.shuffled(far)
	var out: Array = near.slice(0, 2)
	for id in far + near.slice(2):
		if out.size() < 3: out.append(id)
	log.push("offers", {"cards": out})
	return out


func take(id: String) -> void:
	deck.append(id)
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

func puzzle(id: String) -> Dictionary:
	return _desks.get(id, {})


## 还没得出真证的那几问，返回线的颜色
func unsolved(puzzle_id: String) -> Array:
	return puzzle(puzzle_id).answers.filter(func(a): return not truths.has(a.id)).map(func(a): return int(a.pol))


func can_retry(puzzle_id: String) -> bool:
	return tries.get(puzzle_id, 0) < int(t.desk_tries) and not unsolved(puzzle_id).is_empty()


## 盖印。links = [{"pol", "from", "to"}]，返回每条线的结果 {"ok", "answer", "took" 收入牌组的证物, "move" 心劫动了几格}。
## 连对的成为真证；连错的让心劫朝已经偏向的一侧加剧，居中时看线的颜色。两条错线不会互相抵消。
func submit(puzzle_id: String, links: Array) -> Array:
	var p := puzzle(puzzle_id)
	var out: Array = []
	tries[puzzle_id] = tries.get(puzzle_id, 0) + 1
	for l in links:
		var hit := {}
		for a in p.answers:
			if int(a.pol) == int(l.pol) and a.from_id == l.from and a.to_id == l.to: hit = a
		var was := heart
		var took := ""
		if hit.is_empty(): _heart((signi(heart) if heart != 0 else int(l.pol)) * int(t.wrong_heart))
		elif not truths.has(hit.id):
			truths.append(hit.id)
			for e in p.evidence:
				if e.id == hit.from_id and not deck.has(e.card_id):
					took = e.card_id
					take(took)
		out.append({"ok": not hit.is_empty(), "answer": hit, "took": took, "move": heart - was})
	log.push("desk", {"puzzle": puzzle_id, "right": truths.duplicate()})
	return out


# ---------- 定案 ----------

func has_truth(id: String) -> bool:
	return truths.has(id) or known.has(id)


## 整桩案子的真证，照案卷的次序排；got 只要已经到手的
func truth_list(got: bool) -> Array:
	var out: Array = []
	for p in doc.puzzles: out.append_array(p.answers.filter(func(a): return not got or has_truth(a.id)))
	return out


## 指认某人时，手上有哪些相关的真证，够不够定案。
func against(suspect: String) -> Dictionary:
	var v := {"need_ids": [], "ending_id": ""}
	for x in doc.verdicts:
		if x.suspect_id == suspect: v = x
	var have: Array = []
	for a in truth_list(true):
		if a.to_id == suspect or v.need_ids.has(a.id): have.append(a.id)
	return {"have": have, "ending": v.ending_id, "enough": v.ending_id != "" and v.need_ids.all(has_truth)}


## 现有的真证，够不够给随便哪一个人定案
func can_convict() -> bool:
	return doc.suspects.any(func(s): return against(s.id).enough)


## 名字要有真证撑着才算数，否则就是错案。
func accuse(suspect: String) -> String:
	var c := against(suspect)
	over = c.ending if c.enough else "end_wrong"
	log.push("verdict", {"suspect": suspect, "ending": over})
	return over
