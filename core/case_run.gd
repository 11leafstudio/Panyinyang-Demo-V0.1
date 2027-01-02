extends RefCounted
## 一局：一卷两案。先破一桩旧案，再办判官失魂案。双扉选路、勘案、奖励，以及两案之间怎么接，都在这里。
## 案子自己的事（真相、口供、定案）在 case_file.gd。不碰画面。

const EventLog := preload("res://core/event_log.gd")
const SeededRng := preload("res://core/seeded_rng.gd")
const Duel := preload("res://core/duel.gd")
const CaseFile := preload("res://core/case_file.gd")
const THEN := 500009                ## 后案的种子比前案多这么多。两案的真凶各抽各的

var log := EventLog.new()
var rng: SeededRng
var t: Dictionary
var tables: Dictionary
var cards: Dictionary
var trigrams: Dictionary            ## 八卦表
var foes: Dictionary
var people: Dictionary
var marks: Dictionary

var file: CaseFile                  ## 正在办的案子
var past: CaseFile                  ## 前案的卷宗。还在办前案，就是空的
var steps: Array = []               ## 这桩案子要过的门
var step := 0
var path: Array = []                ## 走过的门：1 阳，-1 阴
var lamp := 1                       ## 这桩案子的夜行，哪一扇门通向夜访
var met: Array = []                 ## 这一局交过手的敌人
var heart := 0
var spirit: int
var deck: Array = []
var signs: Array = []               ## 得到的卦签，记的是卦的 id
var grown := {}                     ## 越打越重的牌，各长了多少
var spoils: Array = []              ## 前案判决之后进了牌组的牌
var duel: Duel
var over := ""                      ## 这一局的结局：倒下了，或者后案已经定案


## book 是前案的结果（见 book()）：前案已经判过，这一局直接从后案开始
func _init(seed_value: int, tuning: Dictionary, p_tables: Dictionary, start_deck: Array, doc: Dictionary, case_seed: int, known: Array = [], book := {}) -> void:
	rng = SeededRng.new(seed_value)
	t = tuning
	tables = p_tables
	cards = tables.cards
	trigrams = tables.trigrams
	foes = tables.foes
	people = tables.people
	marks = tables.marks
	deck = start_deck.duplicate()
	spirit = int(t.spirit)
	if not book.is_empty():
		past = CaseFile.new(tables, tables.cases[book.case], int(book.seed), seed_value, book.known, null, t)
		past.accuse(book.picks[0], book.picks[1])
		spoils = book.cards.duplicate()
		deck.append_array(spoils)
	log.push("run_start", {"seed": seed_value, "deck": deck})
	_open(doc, case_seed, known, 0)


## 翻开一桩案子。入局那道门一局只过一次，后案从第二道开始
func _open(doc: Dictionary, case_seed: int, known: Array, from: int) -> void:
	file = CaseFile.new(tables, doc, case_seed, rng.seed_value, known, past, t)
	steps = doc.get("route_ids", []).map(func(id): return tables.route[id]).slice(from)
	step = 0
	path = []
	lamp = SeededRng.new(rng.seed_value * 13 + case_seed).next_int(0, 1) * 2 - 1
	log.push("case", {"case": doc.case.id, "seed": case_seed, "known": known})


# ---------- 双扉 ----------

## 两扇门后各是什么。最后一步没有门，直接是首领。有的行程另有一个去处，占去其中一扇门
func doors() -> Dictionary:
	if step >= steps.size(): return {}
	var out := {1: _door(steps[step].yang), -1: _door(steps[step].yin)}
	if steps[step].has("aside"): out[lamp] = {"kind": steps[step].aside}
	return out


## 现场照案件表的次序：阳门通第一处，阴门通第二处。去过的不开第二次，换成门后备着的另一处
func _door(d: Dictionary) -> Dictionary:
	if d.kind == "duel": return {"kind": "duel", "pool_ids": _pool(d)}
	if d.kind != "desk": return d
	var id: String = file.doc.scenes[int(d.scene)].id
	return {"kind": d.instead} if file.been.has(id) else {"kind": "desk", "scene_id": id}


## 这一局交过手的不再来，首领也不会先出来。都打过了，就从备着的里面挑；再没有别人，才许重样
func _pool(d: Dictionary) -> Array:
	for ids in [d.pool_ids, d.get("spare_ids", [])]:
		var fresh: Array = ids.filter(func(id): return not met.has(id) and id != boss())
		if not fresh.is_empty(): return fresh
	return d.pool_ids.filter(func(id): return id != boss())


## 过门。返回 {"kind", "foe" / "scene"}。
func enter(side: int) -> Dictionary:
	var d: Dictionary = doors()[side]
	file.redeem(step)
	path.append(side)
	step += 1
	_heart(side * int(t.door_heart))
	var out := {"kind": d.kind, "side": side}
	if d.kind == "duel": out["foe"] = d.pool_ids[rng.next_int(0, d.pool_ids.size() - 1)]
	if d.kind == "desk":
		out["scene"] = d.scene_id
		file.been.append(d.scene_id)
		if file.doc.get("split", false): file.hours[d.scene_id] = side
	log.push("door", out)
	return out


func _heart(d: int) -> void:
	## 过门和连错线最多把心劫推到临界前一格，失控只会发生在对决中
	var top := int(t.heart_max) - 1
	var was := heart
	heart = clampi(heart + d, -top, top)
	if heart != was: log.push("heart", {"now": heart, "move": heart - was})


# ---------- 天平对决 ----------

func boss() -> String:
	return file.doc.boss.foe_id


## 首领战：定印、倾覆线和施压，案件表里写了的照它的；这桩案子的真证先破掉几枚。入了更，敌方的定印和施压还要再添
func start_duel(foe_id: String) -> Duel:
	var foe: Dictionary = foes[foe_id]
	var broken := 0
	if foe_id == boss():
		foe = foe.merged(file.doc.boss, true)
		broken = int(t.truth_seals) * file.truths.size()
	foe = foe.merged({"seals": int(foe.seals) + int(t.foe_seals), "push": foe.push.map(func(n): return int(n) + int(t.foe_push))}, true)
	met.append(foe_id)
	duel = Duel.new(log, rng, t, cards, foe, deck, heart, spirit, broken, [], trigrams, signs, grown)
	return duel


## 序章的教学对决：敌方、心劫和手牌都是排定的。敌方照搬 foes 表里的一个，再改几项。讲到成卦才把八卦表给它。
func start_lesson(l: Dictionary) -> Duel:
	duel = Duel.new(log, rng, t, cards, foes[l.foe_id].merged(l.foe, true), deck, int(l.heart), spirit, 0, l.hand_ids, trigrams if l.show.has("gua") else {})
	return duel


func end_duel() -> bool:
	heart = duel.heart
	spirit = duel.spirit
	grown = duel.grown
	if duel.over == "lose":
		file.over = "end_lost"
		over = "end_lost"
	return duel.over == "win"


## 刚打完的这一场里失控过几回：[{"case", "foe", "turn" 第几回合, "pol" 1 走火入魔，-1 冰心化傀}]。终卷拿它们作证物
func falls() -> Array:
	var out: Array = []
	var turn := 1
	for e in log.events:
		match e.type:
			"duel_start":
				out = []
				turn = 1
			"turn": turn = e.payload.turn
			"form": out.append({"case": file.doc.case.id, "foe": duel.foe.id, "turn": turn, "pol": e.payload.form})
	return out


# ---------- 奖励 ----------

## 三选一。阳门多给阳牌，阴门多给阴牌；已经有的不再出现。战后的第三样是一支卦签。
func offers(side: int, place := "reward") -> Array:
	var near: Array = []
	var far: Array = []
	for id in cards:
		var c: Dictionary = cards[id]
		if int(c.start) > 0 or c.kind not in (["evidence"] if place == "vault" else ["move", "evidence"]): continue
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


# ---------- 夜访 ----------

## 还能问谁：一趟只登一家的门，狱中的人问不到
func can_visit(who: String) -> bool:
	return not file.caught.has(who) and (file.asked.is_empty() or file.asked.has(who))


## 问一句，心劫朝已经偏向的一侧加剧；居中时，朝来时的那扇门
func ask(who: String, what: String) -> String:
	if not can_visit(who) or what in file.asked.get(who, []): return ""
	_heart((signi(heart) if heart != 0 else path[-1]) * int(t.ask_heart))
	file.asked[who] = file.asked.get(who, []) + [what]
	var out := file.reply(who, what)
	log.push("ask", {"who": who, "what": what, "reply": out})
	return out


# ---------- 勘案与定案 ----------

func can_retry(scene: String) -> bool:
	return file.can_retry(scene, int(t.desk_tries))


## 盖印。连对的成为真证，证物收入牌组；连错的让心劫朝已经偏向的一侧加剧，居中时看线的颜色。
## 两条错线不会互相抵消。结果照 file.check() 的写，另加 "took" 收入牌组的证物、"move" 心劫动了几格。
func submit(scene: String, links: Array) -> Array:
	var out := file.check(scene, links)
	for o in out:
		var was := heart
		o.took = ""
		if not o.ok: _heart((signi(heart) if heart != 0 else o.answer.pol) * int(t.wrong_heart))
		elif o.fresh and o.answer.card_id != "" and not deck.has(o.answer.card_id):
			o.took = o.answer.card_id
			take(o.took)
		o.move = heart - was
	log.push("desk", {"scene": scene, "right": file.truths.duplicate()})
	return out


## 定案。前案判过，这一局接着办后案；后案判过，这一局就完了。前案漏掉的人在后案落网，前案随之补全
func accuse(yang, yin) -> String:
	file.accuse(yang, yin)
	log.push("verdict", {"yang": file.written(1), "yin": file.written(-1), "ending": file.over})
	if past: past.later = past.escaped().filter(func(who): return file.jailed().has(who))
	if not has_next(): over = file.over
	return file.over


# ---------- 一卷两案 ----------

func has_next() -> bool:
	return file.doc.has("then_id")


## 前案的判决进牌组：判中的人，罪证各化作一张牌；写了名字却一个也没判中，添一张冤案
func sentence() -> Array:
	var out: Array = file.jailed().map(func(who): return people[who].card_id)
	if file.over == "end_wrong": out.append("wronged")
	for id in out: _keep(id)
	return out


## 牵涉前案、又没被写下名字的人，各有一份人情。漏掉的真凶也在其中，不会因此露出来。四人同谋判中时，换成具结放还的人来送
func favors() -> Array:
	var written: Array = file.written(1) + file.written(-1)
	var from: Array = file.pardoned() if file.over == "end_crowd" else file.heard().filter(func(who): return not written.has(who))
	var out: Array = rng.shuffled(from).slice(0, 2 + gifts()).map(func(who): return people[who].card_id)
	log.push("offers", {"cards": out})
	return out


## 人情收几份：四人具结放还，收两份，抵得过少抓的人
func gifts() -> int:
	return 2 if file.over == "end_crowd" else 1


func accept(id: String) -> void:
	_keep(id)


func _keep(id: String) -> void:
	spoils.append(id)
	take(id)


## 收起前案，翻开后案。结案后神识恢复一些，心劫和牌组都带过去。case_seed 定后案的真凶，不写就从前案的种子推
func next(case_seed := 0) -> void:
	past = file
	spirit = mini(spirit + int(t.case_mend), int(t.spirit))
	_open(tables.cases[past.doc.then_id], case_seed if case_seed != 0 else past.case_seed + THEN, [], 1)


## 前案的结果，写进存档。后案倒下了再来，凭它就能接上
func book() -> Dictionary:
	var f := past if past else file
	return {"case": f.doc.case.id, "seed": f.case_seed, "known": f.truth_list(true).map(func(a): return a.id), "picks": f.picks, "cards": spoils}
