extends "res://tests/test_case.gd"
## 判录：每桩案子 36 种真相，判中两名、一名、一名不中，写出来的都要成篇，而且不许泄底。
const Tables := preload("res://scripts/tables.gd")
const Record := preload("res://scripts/record.gd")


## 每种真相各开一卷，真证齐全
func _files(path: String) -> Array:
	var got := {}
	var s := 0
	while got.size() < 36:
		s += 1
		var f = Tables.new_run(1, [], path, s).file
		f.known = f.truth_list(false).map(func(a): return a.id)
		if not got.has(f.truth.yang_id + f.truth.yin_id): got[f.truth.yang_id + f.truth.yin_id] = f
	return got.values()


func test_every_record_reads_whole() -> void:
	for path in Tables.CASES:
		var specials := 0
		for f in _files(path):
			f.accuse(f.truth.yang_id, f.truth.yin_id)
			var parts: Array = Record.compose(f)
			var one_piece: bool = not Record.special(f).is_empty()
			specials += int(one_piece)
			expect_eq(parts.map(func(p): return p.head), ["案由", "始末", "破绽", "判词", "余墨"] if one_piece else ["案由", "缘起", "始末", "破绽", "判词", "余墨"], str(f.truth))
			var size := 0
			for p in parts:
				expect_true(p.text.length() > 8 and not p.hidden and not p.late, p.head + " 是空的")
				size += p.text.length()
			expect_true(size < 480, "一篇 %d 字，一页写不下" % size)
			expect_true(Record.title(f).length() <= 4, Record.title(f))
		expect_eq(specials, 3, path)


## 漏掉的那一名，没盖墨的文字里不许出现他的名字
func test_a_missed_name_stays_hidden() -> void:
	for path in Tables.CASES:
		for f in _files(path):
			for miss in [1, -1]:
				if f.truth.yang_id == f.truth.yin_id: continue
				f.accuse("" if miss == 1 else f.truth.yang_id, "" if miss == -1 else f.truth.yin_id)
				var parts: Array = Record.compose(f)
				expect_eq(parts.filter(func(p): return p.hidden).size(), 1, "漏一名，盖一段")
				var who: String = f.people[f.culprit(miss)].short
				if who == "判官" and path == Tables.CASE: continue        # 死者就是他，案由里少不了这两个字
				for p in parts:
					if not p.hidden: expect_true(not p.text.contains(who), "%s 里漏出了%s" % [p.head, who])


## 前案漏掉的人后来落网：墨渍褪开，缺的那一段补出来
func test_a_later_arrest_fills_the_gap() -> void:
	for f in _files(Tables.FRONT):
		f.accuse("", "")
		expect_eq(Record.compose(f).size(), 2)
		f.later = f.escaped()
		var parts: Array = Record.compose(f)
		expect_true(parts.all(func(p): return not p.hidden))
		expect_eq(parts.filter(func(p): return p.late).size(), 1 if not Record.special(f).is_empty() else 2, "两段都是补写的")
		expect_eq(Record.title(f), "补录")
		if f.truth.yang_id == f.truth.yin_id: continue
		f.later = []
		f.accuse(f.truth.yang_id, "")
		f.later = f.escaped()
		expect_eq(Record.compose(f).filter(func(p): return p.late).map(func(p): return p.head), ["始末"] if not Record.special(f).is_empty() else ["缘起"])
		f.later = []


func test_open_cases_tell_nothing() -> void:
	for path in Tables.CASES:
		for over in ["end_open", "end_lost"]:
			var f = Tables.new_run(1, [], path).file
			f.over = over
			expect_eq(Record.compose(f).map(func(p): return p.head), ["案由", "判词"], over)
