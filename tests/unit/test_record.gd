extends "res://tests/test_case.gd"
## 判录：原来六人，每桩案子 36 种真相（长桥案另有 54 种四人同谋）；每名专属嫌疑人到场，再多 11 种（长桥案 50 种）。
## 判中两名、一名、一名不中，写出来的都要成篇，而且不许泄底。
const Tables := preload("res://scripts/tables.gd")
const Record := preload("res://scripts/record.gd")
const Truth := preload("res://core/truth.gd")
const CaseFile := preload("res://core/case_file.gd")


## 前案的样子：只换了一席，没有人入狱，也没有人漏网
class Past:
	var seats := {}
	func jailed() -> Array: return []
	func escaped() -> Array: return []


## 这桩案子里坐得到的专属嫌疑人：自己的那一名；后案还有前案留下来的
func _guests(path: String) -> Array:
	return ([path] + (Tables.CASES.slice(0, 3) if path == Tables.CASE else [])).map(func(x): return Tables.doc(x).get("guest_id", "")).filter(func(x): return x != "")


## 每种真相各开一卷，真证齐全。换了人的，只收新人涉案的那几种
func _files(path: String) -> Array:
	var r = Tables.new_run(1, [], path)
	var raw := Tables.doc(path)
	var out: Array = []
	for who in [""] + _guests(path):
		var own: bool = who != "" and who == raw.get("guest_id", "")
		var past := Past.new()
		if who != "" and not own: past.seats = {r.people[who].seat_id: who}
		var got := {}
		var s := 0
		while got.size() < ((50 if path == Tables.CROWD else 11) if who != "" else (90 if path == Tables.CROWD else 36)):
			s += 1
			var f := CaseFile.new(r.tables, raw, s + (Truth.GUEST if own else 0), 1, [], past, r.t)
			if who != "" and not f.lies(who): continue
			f.known = f.truth_list(false).map(func(a): return a.id)
			var key: String = str(f.culprits(1)) + f.truth.yin_id
			if not got.has(key): got[key] = f
		out.append_array(got.values())
	return out


func test_every_record_reads_whole() -> void:
	for path in Tables.CASES:
		var specials := 0
		for f in _files(path):
			f.accuse(f.culprits(1), f.culprits(-1))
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
				if f.culprits(1) == f.culprits(-1): continue
				f.accuse("" if miss == 1 else f.culprits(1), "" if miss == -1 else f.culprits(-1))
				var parts: Array = Record.compose(f)
				expect_eq(parts.filter(func(p): return p.hidden).size(), 1, "漏一名，盖一段")
				for id in f.culprits(miss):
					var who: String = f.people[id].short
					if who == "判官" and path == Tables.CASE: continue        # 死者就是他，案由里少不了这两个字
					if f.culprits(-miss).has(id): continue                    # 他也在判中的那一栏里
					for p in parts:
						if not p.hidden: expect_true(not _bare(p.text).contains(who), "%s 里漏出了%s" % [p.head, who])


## 长桥案的余墨写着后案的名字，那不是说谁
func _bare(text: String) -> String:
	return text.replace("《判官失魂》", "")


## 四个人只写出几个：查实的几刀写出来，余下的不说是谁；后来抓到一个，四刀补全
func test_half_a_crowd_writes_half_the_cuts() -> void:
	for f in _files(Tables.CROWD).filter(func(x): return x.crowd()):
		var four: Array = f.truth.crowd_ids
		for n in [1, 2, 3]:
			f.accuse(four.slice(0, n), "")
			var parts: Array = Record.compose(f)
			expect_eq(parts.map(func(p): return [p.head, p.hidden]), [["案由", false], ["缘起", true], ["始末", false], ["破绽", false], ["判词", false], ["余墨", false]])
			for id in four.slice(n):
				var who: String = f.people[id].short
				for p in parts: if not p.hidden: expect_true(not _bare(p.text).contains(who), "%s 里漏出了%s" % [p.head, who])
			f.later = [four[3]]
			parts = Record.compose(f)
			expect_true(parts[2].late and parts[2].text.contains("第四刀") and parts[4].text.contains("供出了同谋"), str(parts[2]))
			f.later = []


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


## 案卷：每人两格，加 3 篇特别真相。每种真相判中之后读到的，正是抽案子时算的那几格，合起来一格不缺
func test_the_archive_fills_up() -> void:
	var seen := {}
	for path in Tables.CASES:
		var all: Array = Record.shelf(Tables.doc(path))
		expect_eq(all.size(), 15 + 2 * _guests(path).size(), path)
		for c in all:
			expect_true(not seen.has(c), "两格重了名：" + c)
			seen[c] = true
			var p: Dictionary = Record.page(Tables.doc(path), c)
			expect_true(p.text.length() > 30 and p.head.length() <= 4 and (p.yin_id != "" or not p.yang_ids.is_empty()), c)
		var got: Array = []
		for f in _files(path):
			f.accuse(f.culprits(1), f.culprits(-1))
			var parts: Array = Record.compose(f)
			var now: Array = Record.fresh(parts, [])
			expect_eq(now, Record.cells(f.doc, f.truth), str(f.truth))
			expect_eq(Record.worth(f.doc, f.truth, []), 3 if not Record.special(f).is_empty() else now.size())
			expect_eq([Record.worth(f.doc, f.truth, now), Record.fresh(parts, now)], [0, []], "读过的不再算新的")
			for c in now:
				var p: Dictionary = Record.page(f.doc, c)
				var x: Dictionary = parts.filter(func(y): return y.cell == c)[0]
				expect_eq([x.text, x.head], [p.text, "始末"] if p.head == Record.title(f) else ([p.text, p.head] if f.culprits(1) != f.culprits(-1) or p.head == "缘起" else [f.doc.case.alone + f.part(f.truth.yang_id).hand, p.head]), "重读时文字变了")
				if not got.has(c): got.append(c)
			# 漏掉的那一名，盖着墨，不收进案卷；倒在半路的，一段也没有
			if f.culprits(1) != f.culprits(-1):
				f.accuse("", f.culprits(-1))
				expect_eq(Record.fresh(Record.compose(f), []), [f.part(f.truth.yin_id).id + "/plot"])
			f.accuse("", "")
			expect_eq(Record.fresh(Record.compose(f), []), [])
		expect_eq(got.size(), all.size(), "%s 有读不到的格子" % path)


## 终卷的判录只有一种写法：六段，不盖墨，不进案卷；没有写完，就只有案由和判词
func test_the_last_page_is_signed() -> void:
	for falls in [[], [{"case": "changsheng", "foe": "cauldron", "turn": 6, "pol": 1}, {"case": "tingyu", "foe": "censer", "turn": 12, "pol": -1}]]:
		var f = Tables.new_run(1, [], Tables.LAST_CASE, 0, {}, 0, falls).file
		f.known = f.truth_list(false).map(func(a): return a.id)
		f.accuse("self_shop", "self_reader")
		var parts: Array = Record.compose(f)
		expect_eq(parts.map(func(p): return p.head), ["案由", "缘起", "始末", "破绽", "判词", "余墨"])
		expect_true(parts.all(func(p): return p.text.length() > 8 and not p.hidden and not p.late and p.cell == ""))
		expect_true(parts[3].text.contains("当铺案第六回合，听雨亭案第十二回合" if not falls.is_empty() else "没有一处写着你失控"), parts[3].text)
		expect_eq([Record.title(f), f.doc.case.sign, Record.fresh(parts, [])], ["今日", "织墨行者", []])
		f.accuse("self_shop", "")
		expect_eq(Record.compose(f).map(func(p): return p.head), ["案由", "判词"])
		expect_eq(Record.title(f), f.endings.end_open.name)
