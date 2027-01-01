extends RefCounted
## 测试和画面共用：把 data/ 里的表读成字典。

const CASE := "res://data/case/yuansheng.json"

static func table(path: String) -> Dictionary:
	return rows(doc(path).values()[0])


static func rows(list: Array) -> Dictionary:
	var out := {}
	for r in list: out[r.id] = r
	return out


static func tuning() -> Dictionary:
	var out := {}
	var all := table("res://data/tuning/tuning.json")
	for id in all: out[id] = int(all[id].value)
	return out


static func start_deck(cards: Dictionary) -> Array:
	var out: Array = []
	for id in cards:
		for i in int(cards[id].start): out.append(id)
	return out


static func doc(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


## known 是这桩案子以前几局得到的真证；case_seed 定真凶是谁，不写就跟着本局的种子走
static func new_run(seed_value: int, known: Array = [], case_path := CASE, case_seed := 0):
	var cards := table("res://data/cards/cards.json")
	var who := doc("res://data/case/people.json")
	var tables := {"cards": cards, "trigrams": table("res://data/cards/trigrams.json"), "foes": table("res://data/foes/foes.json"), "people": rows(who.people), "marks": rows(who.marks)}
	return load("res://core/case_run.gd").new(seed_value, case_seed if case_seed != 0 else seed_value, tuning(), tables, doc(case_path), start_deck(cards), known)
