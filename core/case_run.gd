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
var truths: Array = []              ## 本局连对的线
var known: Array = []               ## 以前几局验过的线，跨局保留
var path: Array = []                ## 走过的门：1 阳，-1 阴
var duel: Duel
var over := ""


func _init(seed_value: int, tuning: Dictionary, card_table: Dictionary, foe_table: Dictionary, case_doc: Dictionary, start_deck: Array, p_known: Array = []) -> void:
	rng = SeededRng.new(seed_value)
	t = tuning
	cards = card_table
	foes = foe_table
	doc = case_doc
	deck = start_deck.duplicate()
	known = p_known.duplicate()
	spirit = int(t.spirit)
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
	var broken := 2 * truths.size() if foe_id == "wuchang" else 0     # 每条真证先破首领 2 印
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
	for p in doc.puzzles:
		if p.id == id: return p
	return {}


## links = [{"pol", "from", "to"}]。返回每条线对不对。连对的证物进牌组。
func submit(puzzle_id: String, links: Array) -> Array:
	var p := puzzle(puzzle_id)
	var out: Array = []
	for l in links:
		var hit := {}
		for a in p.answers:
			if int(a.pol) == int(l.pol) and a.from_id == l.from and a.to_id == l.to: hit = a
		if hit.is_empty():
			_heart(int(l.pol) * int(t.wrong_heart))
		else:
			truths.append(hit.id)
			for e in p.evidence:
				if e.id == hit.from_id and not deck.has(e.card_id): take(e.card_id)
		out.append({"ok": not hit.is_empty(), "answer": hit})
	log.push("desk", {"puzzle": puzzle_id, "right": truths.duplicate()})
	return out


# ---------- 定案 ----------

func has_truth(id: String) -> bool:
	return truths.has(id) or known.has(id)


## 名字要有证据撑着才算数：阳面要凶器，阴面要时辰和落款两条都在。
func accuse(suspect: String) -> String:
	over = "end_wrong"
	if suspect == "pawnbroker" and has_truth("t_poison"): over = "end_yang"
	if suspect == "judge" and has_truth("t_chip") and has_truth("t_scroll"): over = "end_yin"
	log.push("verdict", {"suspect": suspect, "ending": over})
	return over
