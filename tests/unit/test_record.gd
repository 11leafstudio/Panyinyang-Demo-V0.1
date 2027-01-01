extends "res://tests/test_case.gd"
## 判录：36 种真相，判中两名、一名、一名不中，写出来的都要成篇，而且不许泄底。
const Tables := preload("res://scripts/tables.gd")
const Record := preload("res://scripts/record.gd")
const ALL := ["alley_yang", "alley_yin", "shrine_yang", "shrine_yin"]


## 每种真相各找一个种子
func _seeds() -> Array:
	var got := {}
	var s := 0
	while got.size() < 36:
		s += 1
		var t: Dictionary = Tables.new_run(1, [], Tables.CASE, s).truth
		if not got.has(t.yang_id + t.yin_id): got[t.yang_id + t.yin_id] = s
	return got.values()


func test_every_record_reads_whole() -> void:
	var specials := 0
	for s in _seeds():
		var r = Tables.new_run(1, ALL, Tables.CASE, s)
		r.accuse(r.truth.yang_id, r.truth.yin_id)
		var parts: Array = Record.compose(r)
		var heads: Array = parts.map(func(p): return p.head)
		var one_piece: bool = not Record.special(r).is_empty()
		specials += int(one_piece)
		expect_eq(heads, ["案由", "始末", "破绽", "判词", "余墨"] if one_piece else ["案由", "缘起", "始末", "破绽", "判词", "余墨"], str(r.truth))
		var size := 0
		for p in parts:
			expect_true(p.text.length() > 8 and not p.hidden, p.head + " 是空的")
			size += p.text.length()
		expect_true(size < 480, "一篇 %d 字，一页写不下" % size)
		expect_true(Record.title(r).length() <= 4, Record.title(r))
	expect_eq(specials, 3)


## 漏掉的那一名，没盖墨的文字里不许出现他的名字
func test_a_missed_name_stays_hidden() -> void:
	for s in _seeds():
		for miss in [1, -1]:
			var r = Tables.new_run(1, ALL, Tables.CASE, s)
			if r.truth.yang_id == r.truth.yin_id: continue
			r.accuse("" if miss == 1 else r.truth.yang_id, "" if miss == -1 else r.truth.yin_id)
			var parts: Array = Record.compose(r)
			expect_eq(parts.filter(func(p): return p.hidden).size(), 1, "漏一名，盖一段")
			var who: String = r.people[r.culprit(miss)].short
			if who == "判官": continue        # 死者就是他，案由里少不了这两个字
			for p in parts:
				if not p.hidden: expect_true(not p.text.contains(who), "%s 里漏出了%s" % [p.head, who])


func test_open_cases_tell_nothing() -> void:
	for over in ["end_open", "end_lost"]:
		var r = Tables.new_run(1, ALL)
		r.over = over
		expect_eq(Record.compose(r).map(func(p): return p.head), ["案由", "判词"], over)
