extends RefCounted
## 测试和画面共用：把 data/ 里的表读成字典。

const FRONTS := ["changsheng", "tingyu", "changqiao"]             ## 前案：几桩旧案，开卷时挑一桩
const FRONT := "res://data/case/changsheng.json"
const SPLIT := "res://data/case/tingyu.json"
const CROWD := "res://data/case/changqiao.json"
const CASE := "res://data/case/yuansheng.json"       ## 后案：判官失魂案
const CASES := [FRONT, SPLIT, CROWD, CASE]
const LAST := "zishen"                               ## 终卷·自审：四桩案子的真凶俱归案才开
const LAST_CASE := "res://data/case/zishen.json"
const COUNT := ["", "一", "二", "三", "四", "五", "六", "七", "八", "九"]

static func table(path: String) -> Dictionary:
	return rows(doc(path).values()[0])


static func rows(list: Array) -> Dictionary:
	var out := {}
	for r in list: out[r.id] = r
	return out


## 调参表。watch 是第几更：前面几更改动的数依次叠上去
static func tuning(watch := 0) -> Dictionary:
	var out := {"watch": watch}
	var all := table("res://data/tuning/tuning.json")
	for id in all: out[id] = int(all[id].value)
	for w in watches().slice(0, watch):
		for id in w.set: out[id] = int(w.set[id])
	return out


## 五更：一档比一档难的规则
static func watches() -> Array:
	return doc("res://data/tuning/watches.json").watches


## 人物表：原来六人，加上各桩案子的专属嫌疑人
static func people() -> Dictionary:
	var who := doc("res://data/case/people.json")
	return rows(who.people + who.guests)


static func start_deck(cards: Dictionary) -> Array:
	var out: Array = []
	for id in cards:
		for i in int(cards[id].start): out.append(id)
	return out


static func doc(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


static func cases() -> Dictionary:
	var out := {}
	for path in CASES:
		var d := doc(path)
		out[d.case.id] = d
	return out


## 从 case_path 这桩案子开局。known 是这桩案子以前几局得到的真证；case_seed 定真凶是谁，不写就跟着本局的种子走。
## book 是前案的结果：前案已经判过，直接从后案接着办。watch 是第几更，0 是平常的夜里。falls 是玩家失控过的回合，只有终卷用得上
static func new_run(seed_value: int, known: Array = [], case_path := CASE, case_seed := 0, book := {}, watch := 0, falls: Array = []):
	var who := doc("res://data/case/people.json")
	var d := doc(case_path)
	var tables := {"cards": table("res://data/cards/cards.json"), "trigrams": table("res://data/cards/trigrams.json"), "foes": table("res://data/foes/foes.json"),
		"people": people().merged(rows(d.get("people", []))), "marks": rows(who.marks), "endings": table("res://data/case/endings.json"), "route": table("res://data/case/route.json"), "cases": cases()}
	var deck := start_deck(tables.cards)
	if d.has("self"):
		tables.marks = rows(d.marks)
		_recall(d, falls, tables)
		for p in who.people: deck.append(p.card_id)      # 六个人各留下一张牌
	return load("res://core/case_run.gd").new(seed_value, tuning(watch), tables, deck, d, case_seed if case_seed != 0 else seed_value, known, book)


## 终卷的证物：玩家自己失控过的回合，红线那件取走火入魔，银线那件取冰心化傀，都取最近的一回。没有失控过，就照原文写
static func _recall(d: Dictionary, falls: Array, tables: Dictionary) -> void:
	for e in d.scenes[0].items:
		var had: Array = falls.filter(func(f): return int(f.pol) == int(e.pol))
		if int(e.pol) == 0 or had.is_empty(): continue
		var f: Dictionary = had[-1]
		e.name = "第%s回合" % count(int(f.turn))
		e.note = e.fall.format({"case": tables.cases[f.case].case.short, "foe": tables.foes[f.foe].name})
	var told: Array = []
	for f in falls.slice(-3): told.append("%s第%s回合" % [tables.cases[f.case].case.short, count(int(f.turn))])
	d.case.flaw = d.case.calm if told.is_empty() else d.case.flaw.format({"falls": "，".join(told)})


## 判录里的数用汉字写，到九十九为止
static func count(n: int) -> String:
	if n < 10: return COUNT[n]
	return ("" if n < 20 else COUNT[n / 10]) + "十" + COUNT[n % 10]
