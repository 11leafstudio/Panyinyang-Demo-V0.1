extends RefCounted
## 测试和画面共用：把 data/ 里的表读成字典。

const FRONTS := ["changsheng", "tingyu", "changqiao"]             ## 前案：几桩旧案，开卷时挑一桩
const FRONT := "res://data/case/changsheng.json"
const SPLIT := "res://data/case/tingyu.json"
const CROWD := "res://data/case/changqiao.json"
const CASE := "res://data/case/yuansheng.json"       ## 后案：判官失魂案
const CASES := [FRONT, SPLIT, CROWD, CASE]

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
## book 是前案的结果：前案已经判过，直接从后案接着办。watch 是第几更，0 是平常的夜里
static func new_run(seed_value: int, known: Array = [], case_path := CASE, case_seed := 0, book := {}, watch := 0):
	var who := doc("res://data/case/people.json")
	var tables := {"cards": table("res://data/cards/cards.json"), "trigrams": table("res://data/cards/trigrams.json"), "foes": table("res://data/foes/foes.json"),
		"people": rows(who.people), "marks": rows(who.marks), "endings": table("res://data/case/endings.json"), "route": table("res://data/case/route.json"), "cases": cases()}
	return load("res://core/case_run.gd").new(seed_value, tuning(watch), tables, start_deck(tables.cards), doc(case_path), case_seed if case_seed != 0 else seed_value, known, book)
