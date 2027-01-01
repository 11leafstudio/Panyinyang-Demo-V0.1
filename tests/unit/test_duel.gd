extends "res://tests/test_case.gd"
## 天平对决的规则：每条写在建议书里的规则，这里都有一个对应的检查。
const Tables := preload("res://scripts/tables.gd")
const Duel := preload("res://core/duel.gd")
const Rng := preload("res://core/seeded_rng.gd")
const Log := preload("res://core/event_log.gd")


func _duel(hand: Array, foe := {}, heart := 0, spirit := 3):
	var f := {"id": "t", "pol": 1, "seals": 9, "limit": 5, "push": [2], "quirk": ""}
	f.merge(foe, true)
	var deck := hand.duplicate()
	while deck.size() < 5: deck.append("redline")
	var d = Duel.new(Log.new(), Rng.new(1), Tables.tuning(), Tables.table("res://data/cards/cards.json"), f, deck, heart, spirit)
	return d


func _put(d, ids: Array) -> void:
	for i in ids.size():
		expect_true(d.place(d.hand.find(ids[i]), i), "放不上 " + ids[i])


func test_overturn_breaks_and_moves_heart() -> void:
	var d = _duel(["abacus", "abacus", "jadewall"])
	_put(d, ["abacus", "abacus", "jadewall"])
	expect_eq(d.preview(), {"tilt": -6, "push": 2, "chips": [{"p": -1, "w": 3}, {"p": -1, "w": 3}, {"p": -1, "w": 2}], "result": "overturn"})
	d.settle()
	expect_eq(d.seals, 6)
	expect_eq(d.heart, -2)
	expect_eq(d.carry, 0)


func test_taiji_needs_both_sides() -> void:
	var d = _duel(["jadewall"])
	_put(d, ["jadewall"])
	expect_eq(d.preview().result, "carry", "只出阴筹，归零也不算太极")
	d = _duel(["abacus", "redline"], {}, 3)
	_put(d, ["abacus", "redline"])
	d.settle()
	expect_eq(d.seals, 8)
	expect_eq(d.heart, 2)


func test_struck_by_own_side() -> void:
	var d = _duel(["burnseal"])
	_put(d, ["burnseal"])
	d.settle()
	expect_eq(d.heart, 3)
	expect_eq(d.seals, 9)


func test_form_locks_opposite_and_any_side_counts() -> void:
	var d = _duel(["burnseal", "jadewall"], {}, 5)
	_put(d, ["burnseal"])
	d.settle()
	expect_eq(d.form, 1, "心劫到 6 应当入魔")
	expect_eq(d.spirit, 2, "失控丢 1 神识")
	expect_true(not d.can_place("jadewall"), "入魔时出不了阴筹")
	d.place(d.hand.find("burnseal"), 0)
	expect_eq(d.preview().chips[0].w, 6, "入魔时阳筹翻倍")
	expect_eq(d.preview().result, "overturn", "顺着敌人的力压翻也算")
	d.settle()
	expect_eq(d.form, 0)
	expect_eq(d.heart, 0)
	expect_eq(d.seals, 4, "3 印 + 压过头 1 印 + 入魔 1 印")


## 拍板的两条：连用太极，敌方压得更重；失控时一次倾覆制胜，神识拿回来
func test_repeated_taiji_presses_harder() -> void:
	var d = _duel(["abacus", "redline"], {"push": [2, 2, 2, 2]})
	for i in 3:
		d.hand = ["abacus", "redline"]
		d.slots = [null, null, null]
		d.carry = 0
		d.push = 2
		_put(d, ["abacus", "redline"])
		expect_eq(d.forecast().strain, int(i > 0), "第 %d 次太极" % (i + 1))
		d.settle()
		expect_eq([d.push, d.strain], [2, 0] if i == 0 else [3, 1], "第 %d 次太极之后" % (i + 1))
	d.settle()
	expect_eq([d.push, d.strain], [2, 0], "中间隔了一回合，就不再加压")


func test_winning_in_form_returns_spirit() -> void:
	var d = _duel(["burnseal"], {"seals": 3}, 5)
	_put(d, ["burnseal"])
	d.settle()
	expect_eq([d.form, d.spirit], [1, 2])
	d.hand = ["burnseal"]
	_put(d, ["burnseal"])
	expect_eq(d.forecast().spirit, 3, "落定之前就看得到")
	d.settle()
	expect_eq([d.over, d.spirit], ["win", 3], "失控时一击制胜，返还 1 点")
	d = _duel(["burnseal"], {"seals": 9}, 5)
	_put(d, ["burnseal"])
	d.settle()
	d.hand = ["burnseal"]
	_put(d, ["burnseal"])
	d.settle()
	expect_eq([d.over, d.spirit], ["", 2], "没有制胜，不返还")
	d = _duel(["abacus", "abacus", "jadewall"], {"seals": 3}, 0, 2)
	_put(d, ["abacus", "abacus", "jadewall"])
	d.settle()
	expect_eq([d.over, d.spirit], ["win", 2], "平常制胜，不多给")


func test_lose_when_spirit_empty() -> void:
	var d = _duel(["burnseal"], {}, 5, 0)
	_put(d, ["burnseal"])
	d.settle()
	expect_eq(d.over, "lose")


func test_last_form_must_overturn() -> void:
	var d = _duel([], {"push": [0], "limit": 90}, 6, 1)
	expect_eq(d.form, 1)
	d.settle()
	expect_eq(d.over, "")
	d.settle()
	expect_eq(d.over, "lose")


func test_yin_form_freezes_foe() -> void:
	var d = _duel(["abacus"], {"pol": -1}, -6)
	expect_eq(d.form, -1)
	expect_eq(d.push, 0)
	_put(d, ["abacus"])
	expect_eq(d.preview().chips[0].w, 4)


func test_evidence_effects() -> void:
	var d = _duel(["jadewall", "ev_fan"])
	_put(d, ["jadewall", "ev_fan"])
	expect_eq(d.preview().chips[0].w, 4, "折扇：左邻 +2")
	d = _duel(["abacus", "ev_chip"])
	_put(d, ["abacus", "ev_chip"])
	expect_eq(d.preview().chips[1].w, 3, "芯片：照抄左邻")
	d = _duel(["ev_wire"])
	_put(d, ["ev_wire"])
	expect_eq(d.preview().push, 0, "断弦：敌方少压 2")
	d = _duel(["ev_compass"])
	_put(d, ["ev_compass"])
	expect_eq(d.preview().push, -2, "罗盘：敌方压反")
	d = _duel(["ev_mask"])
	_put(d, ["ev_mask"])
	expect_true(d.flip(0))
	expect_eq(d.preview().tilt, 4, "面具翻面")
	d = _duel(["ev_seal", "jadewall"])
	_put(d, ["ev_seal", "jadewall"])
	expect_eq(d.preview().result, "taiji", "太极印两边都算")
	d = _duel(["ev_scroll", "jadewall", "jadewall", "redline", "redline", "redline", "redline", "redline"], {"push": [0]})
	if d.hand.has("ev_scroll"):
		_put(d, ["ev_scroll"])
		d.settle()
		expect_eq(d.hand.size(), 7, "残卷：多摸 2 张")


func test_quirks() -> void:
	var d = _duel(["abacus", "abacus", "jadewall"], {"quirk": "guard"})
	_put(d, ["abacus", "abacus", "jadewall"])
	d.settle()
	expect_eq(d.seals, 8, "墨伞：首次倾覆只破 1")
	d = _duel(["abacus", "redline"], {"quirk": "swap"})
	_put(d, ["abacus", "redline"])
	d.settle()
	expect_eq(d.pol, -1, "无常：破印换面")
	d = _duel(["jadewall"], {"quirk": "jam"})
	expect_true(not d.place(0, d.jammed), "乱码：封住的槽放不上")
	d = _duel([], {"quirk": "smoke"})
	d.settle()
	expect_eq(d.heart, 1, "熏心")
	d = _duel(["jadewall"], {"quirk": "slide"})
	_put(d, ["jadewall"])
	d.settle()
	expect_eq(d.carry, -1, "滑音")
