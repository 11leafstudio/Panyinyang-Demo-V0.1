extends RefCounted
## 测试和画面共用：把 data/ 里的表读成字典。

static func table(path: String) -> Dictionary:
	var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var out := {}
	for list in doc.values():
		if list is Array:
			for r in list: out[r.id] = r
	return out


static func tuning() -> Dictionary:
	var out := {}
	var rows := table("res://data/tuning/tuning.json")
	for id in rows: out[id] = int(rows[id].value)
	return out


static func start_deck(cards: Dictionary) -> Array:
	var out: Array = []
	for id in cards:
		for i in int(cards[id].start): out.append(id)
	return out


static func doc(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


static func new_run(seed_value: int, known: Array = [], case_path := "res://data/case/yuansheng.json"):
	var cards := table("res://data/cards/cards.json")
	return load("res://core/case_run.gd").new(seed_value, tuning(), cards, table("res://data/foes/foes.json"), doc(case_path), start_deck(cards), known)
