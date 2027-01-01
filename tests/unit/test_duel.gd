extends "res://tests/test_case.gd"
## 天平对决的规则：每条写在建议书里的规则，这里都有一个对应的检查。
const Tables := preload("res://scripts/tables.gd")
const Duel := preload("res://core/duel.gd")
const Rng := preload("res://core/seeded_rng.gd")
const Log := preload("res://core/event_log.gd")


func _duel(hand: Array, foe := {}, heart := 0, spirit := 3, signs := []):
	var f := {"id": "t", "pol": 1, "seals": 9, "limit": 5, "push": [2], "quirk": ""}
	f.merge(foe, true)
	var deck := hand.duplicate()
	while deck.size() < 5: deck.append("redline")
	var d = Duel.new(Log.new(), Rng.new(1), Tables.tuning(), Tables.table("res://data/cards/cards.json"), f, deck, heart, spirit, 0, [], Tables.table("res://data/cards/trigrams.json"), signs)
	return d


func _put(d, ids: Array) -> void:
	for i in ids.size():
		expect_true(d.place(d.hand.find(ids[i]), i), "放不上 " + ids[i])


func test_overturn_breaks_and_moves_heart() -> void:
	var d = _duel(["abacus", "abacus", "jadewall"])
	_put(d, ["abacus", "abacus", "jadewall"])
	expect_eq(d.preview(), {"tilt": -8, "push": 2, "chips": [{"p": -1, "w": 3}, {"p": -1, "w": 3}, {"p": -1, "w": 2}], "gua": "gua_kun", "result": "overturn"}, "三张阴牌成坤，再偏阴 2")
	d.settle()
	expect_eq(d.seals, 5, "3 印，超出 3 点再破 1 印")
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


## 八卦：同样的牌换个次序，落定的结果就不一样
func _gua(ids: Array, foe := {}, heart := 0, signs := [], carry := 0):
	var d = _duel(ids, foe, heart, 3, signs)
	d.carry = carry
	_put(d, ids)
	return d


func test_order_makes_the_trigram() -> void:
	var names := {}
	for x in [["redline", "redline", "redline"], ["redline", "redline", "silvernet"], ["redline", "silvernet", "redline"], ["redline", "silvernet", "silvernet"],
			["silvernet", "redline", "redline"], ["silvernet", "redline", "silvernet"], ["silvernet", "silvernet", "redline"], ["silvernet", "silvernet", "silvernet"]]:
		names[_gua(x).preview().gua] = true
	expect_eq(names.keys(), ["gua_qian", "gua_dui", "gua_li", "gua_zhen", "gua_xun", "gua_kan", "gua_gen", "gua_kun"])
	expect_eq(_gua(["redline", "silvernet"]).preview().gua, "", "没放满，不成卦")
	expect_eq(_gua(["redline", "ev_seal", "silvernet"]).preview().gua, "", "太极印不分阴阳，不成卦")
	var d = _gua(["ev_mask", "silvernet", "silvernet"])
	expect_eq(d.preview().gua, "gua_kun")
	d.flip(0)
	expect_eq(d.preview().gua, "gua_zhen", "面具翻面，卦也跟着变")
	d = _duel(["redline", "silvernet", "silvernet"])
	d.trigrams = {}
	_put(d, ["redline", "silvernet", "silvernet"])
	expect_eq(d.preview().gua, "", "还没教到成卦的课，不成卦")


## 差一张成卦时，先告诉玩家补阳、补阴各成什么；成卦以后，两张对调就换一卦。
func test_swapping_slots_changes_the_trigram() -> void:
	var d = _duel(["redline", "jadewall", "abacus"])
	_put(d, ["redline", "jadewall"])
	expect_eq(d.ahead(), {1: "gua_li", -1: "gua_zhen"}, "阳阴在先，补阳成离，补阴成震")
	expect_true(not d.swap(2, 0), "空槽里没有牌可挪")
	expect_true(d.place(d.hand.find("abacus"), 2))
	expect_eq(d.ahead(), {}, "已经成卦，不再提示")
	expect_eq(d.preview().gua, "gua_zhen")
	expect_true(d.swap(0, 2))
	expect_eq(d.preview().gua, "gua_gen", "阳牌换到最上，成艮")
	expect_eq(d.preview().tilt, _gua(["abacus", "jadewall", "redline"]).preview().tilt, "对调只改卦，不改重量")
	d.take_back(2)
	expect_true(d.swap(0, 2), "可以挪进空槽")
	expect_eq(d.slots[0], null)
	d.take_back(1)
	d.jammed = 1
	expect_true(not d.swap(2, 1), "封住的槽挪不进去")
	expect_true(d.place(d.hand.find("redline"), 0))
	expect_eq(d.ahead(), {}, "封住一槽便成不了卦")


func test_trigram_effects() -> void:
	expect_eq(_gua(["redline", "redline", "redline"], {"push": [0]}).preview().tilt, 5, "乾：再偏阳 2")
	expect_eq(_gua(["silvernet", "silvernet", "silvernet"], {"push": [0]}).preview().tilt, -5, "坤：再偏阴 2")
	expect_eq(_gua(["redline", "abacus", "abacus"], {"push": [0]}).forecast().broken, 5, "震：倾覆多破 2 印")
	expect_eq(_gua(["redline", "abacus", "fanslash"], {"push": [0]}).forecast().broken, 2, "离：太极多破 1 印")
	expect_eq(_gua(["silvernet", "silvernet", "redline"], {"push": [0]}).forecast().carry, -4, "艮：余势 1 加重到 4")
	expect_eq(_gua(["silvernet", "redline", "silvernet"], {"push": [3]}).forecast().push, 1, "坎：敌方少压 2")
	expect_eq(_gua(["silvernet", "redline", "redline", "redline", "redline", "redline", "redline", "redline"].slice(0, 3)).forecast().draw, 0, "牌不够，多抽不出来")
	var d = _gua(["silvernet", "redline", "redline"])
	d.discard = ["redline", "redline", "redline", "redline"]
	expect_eq(d.forecast().draw, 2, "巽：多抽 2 张")


## 兑：心劫每回落 2 格，换 1 枚定印
func test_dui_trades_heart_for_seals() -> void:
	var f = _gua(["redline", "redline", "silvernet"], {"push": [0]}, 3).forecast()
	expect_eq([f.heart, f.broken], [1, 1])
	f = _gua(["redline", "redline", "silvernet"], {"push": [0]}, -1).forecast()
	expect_eq([f.heart, f.broken], [0, 0], "只剩 1 格，回落了也换不到")
	f = _gua(["burnseal", "burnseal", "silvernet"], {"pol": -1, "push": [0]}).forecast()
	expect_eq([f.result, f.heart, f.broken], ["overturn", 0, 4], "倾覆添的心劫，当场换掉")
	f = _gua(["burnseal", "burnseal", "silvernet"], {"pol": -1, "push": [0], "quirk": "swap"}).forecast()
	expect_eq([f.broken, f.start], [4, 0])
	var d = _gua(["burnseal", "burnseal", "silvernet"], {"pol": -1, "push": [1], "quirk": "swap"}, 2)
	d.settle()
	expect_eq(d.pol, 1, "一回合里破了两次印，施压方向也只反转一次")


func test_signs_double_the_trigram() -> void:
	expect_eq(_gua(["redline", "abacus", "abacus"], {"push": [0]}, 0, ["gua_zhen"]).forecast().broken, 7)
	expect_eq(_gua(["redline", "abacus", "abacus"], {"push": [0]}, 0, ["gua_kan"]).forecast().broken, 5, "别的卦签不相干")
	var f = _gua(["redline", "redline", "silvernet"], {"push": [0]}, 5, ["gua_dui"]).forecast()
	expect_eq([f.heart, f.broken], [1, 2])


func test_jammed_slot_blocks_trigrams() -> void:
	var d = _duel(["silvernet", "silvernet", "silvernet"], {"quirk": "jam"})
	for i in 3:
		if i != d.jammed: d.place(d.hand.find("silvernet"), i)
	expect_eq(d.preview().gua, "")


## 久战伤神：从第 6 回合起，心劫每回合往敌方那侧偏一格
func test_long_duels_wear_the_heart() -> void:
	var d = _duel([], {"push": [0], "limit": 90})
	for i in 4: d.settle()
	expect_eq([d.turn, d.heart], [5, 0])
	d.settle()
	expect_eq([d.turn, d.heart, d.push], [6, 1, 0])
	expect_eq(d.forecast().heart, 2, "落定之前就看得到")
	for i in 5: d.settle()
	expect_eq([d.form, d.spirit], [1, 2], "拖到尽头就失控")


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
