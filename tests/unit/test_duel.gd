extends "res://tests/test_case.gd"
## 天平对决的规则：每条写在建议书里的规则，这里都有一个对应的检查。
const Tables := preload("res://scripts/tables.gd")
const Duel := preload("res://core/duel.gd")
const Rng := preload("res://core/seeded_rng.gd")
const Log := preload("res://core/event_log.gd")
const Advisor := preload("res://core/advisor.gd")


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
	expect_eq(d.preview(), {"tilt": -8, "push": 2, "chips": [{"p": -1, "w": 3}, {"p": -1, "w": 3}, {"p": -1, "w": 2}], "gua": "gua_kun", "glass": "", "guas": ["gua_kun"], "later": 0, "result": "overturn"}, "三张阴牌成坤，再偏阴 2")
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


## 照影：站在玩家心劫的一侧，偏几格就多压几点；居中时不换边。开场就照着站，钥匙能让它停一回合
func test_the_mirror_stands_where_you_lean() -> void:
	for x in [[-3, -1, -4], [0, 1, 1], [2, 1, 3]]:
		var d = _duel([], {"quirk": "self", "push": [1]}, x[0])
		expect_eq([d.pol, d.push], [x[1], x[2]], "心劫 %d" % x[0])
	var d = _duel(["abacus", "abacus", "jadewall"], {"quirk": "self", "push": [1]})
	_put(d, ["abacus", "abacus", "jadewall"])
	var f: Dictionary = d.forecast()
	d.settle()
	expect_eq([d.heart, d.pol, d.push, f.push], [-2, -1, -3, -3], "倾覆把心劫带到阴 2，它跟着站过来")
	d = _duel(["ev_keys", "abacus", "abacus"], {"quirk": "self", "push": [1]})
	_put(d, ["ev_keys", "abacus", "abacus"])
	d.settle()
	expect_eq([signi(d.heart), d.pol, d.push], [-1, 1, 1], "钥匙在场，这一回合照不见")


## 借面：下回合施压等于这回合打出的最重一张牌，加重过的照加重之后算；一张没出，也压 1。预告和实际一致
func test_mimic_pushes_with_your_heaviest_card() -> void:
	var d = _duel(["stele", "jadewall", "ev_fan", "redline"], {"quirk": "mimic", "pol": -1, "limit": 30, "push": [2]})
	d.hand = ["stele", "jadewall", "ev_fan", "redline"]
	expect_eq(d.push, -2, "头一回合照常")
	_put(d, ["jadewall", "ev_fan"])
	var told: int = d.forecast().push
	var heavy: int = int(d.cards["jadewall"].weight) + 2
	d.settle()
	expect_eq([d.push, told], [-heavy, -heavy], "折扇加重过的玉屏")
	d.settle()
	expect_eq(d.push, -1, "一张没出")
	d.hand = ["ev_keys"]
	_put(d, ["ev_keys"])
	d.settle()
	expect_eq(d.push, -2, "钥匙在场，照它原来的施压")


# ---------- 当铺案的证物牌 ----------

## 木箱：没出的牌留到下回合，另外照常抽满 5 张
func test_chest_keeps_the_hand() -> void:
	var d = _duel(["ev_chest", "stele", "jadewall", "abacus", "redline", "redline", "redline", "redline", "redline", "redline"])
	d.hand = ["ev_chest", "stele", "jadewall", "abacus", "silvernet"]
	_put(d, ["ev_chest"])
	d.settle()
	expect_eq(d.hand.size(), 9)
	expect_eq(d.hand.slice(0, 4), ["stele", "jadewall", "abacus", "silvernet"])
	d.settle()
	expect_eq(d.hand.size(), 5, "只管这一次")


## 三把钥匙：本回合敌方特性失效，到下回合开场为止
func test_keys_switch_the_quirk_off() -> void:
	var d = _duel(["ev_keys", "abacus", "abacus"], {"quirk": "guard"})
	_put(d, ["ev_keys", "abacus", "abacus"])
	d.settle()
	expect_eq(d.seals, 9 - 3, "伞撑不起来，倾覆照破 3 印")
	d = _duel(["ev_keys", "abacus", "abacus"], {"quirk": "swap"})
	_put(d, ["ev_keys", "abacus", "abacus"])
	d.settle()
	expect_eq(d.pol, 1, "无常被定住，施压方向不反转")
	d = _duel(["ev_keys"], {"quirk": "jam"})
	_force(d, ["ev_keys"])
	d.settle()
	expect_eq(d.jammed, -1)
	d.settle()
	expect_true(d.jammed >= 0, "再下一回合，特性恢复")
	d = _duel(["ev_keys", "abacus", "abacus"], {"quirk": "weight"})
	_put(d, ["ev_keys", "abacus", "abacus"])
	d.settle()
	expect_eq(d.push, 2, "千斤的反击也失效")


## 被乱码封住一格时，挑空着的格子放
func _force(d, ids: Array) -> void:
	for id in ids: expect_true(d.place(d.hand.find(id), range(3).filter(func(i): return d.slots[i] == null and i != d.jammed)[0]))


func test_ticket_is_paid_back() -> void:
	var d = _duel(["ev_ticket"], {"push": [1]})
	_put(d, ["ev_ticket"])
	expect_eq(d.preview().tilt, 5)
	d.settle()
	expect_eq(d.push, 3, "下回合多压 2")
	d = _duel(["ev_ticket"], {"pol": -1, "push": [1]}, 5)
	_put(d, ["ev_ticket"])
	d.settle()
	expect_eq(d.push, -3)


func test_ledger_weighs_the_push() -> void:
	for n in [1, 3]:
		var d = _duel(["ev_ledger", "ev_wire"], {"push": [n]})
		_put(d, ["ev_ledger"])
		expect_eq(d.preview().tilt, 0, "敌方压 %d，它就重 %d" % [n, n])


# ---------- 听雨亭案的证物牌 ----------

## 石敢当：余势之中一直立在槽里，每回合照旧算一爻、照旧压着；倾覆或归零才离开
func test_stone_stands_until_the_scale_gives() -> void:
	var d = _duel(["ev_stone", "redline", "redline", "redline", "abacus"], {"pol": -1, "push": [1, 2, 1]})
	_put(d, ["ev_stone"])
	expect_eq(d.forecast().start, -(-1 + 2 - 2 + 2), "落定之前就看得到：下回合开场，它还压着")
	d.settle()
	expect_eq([d.slots[0], d.preview().tilt], [{"id": "ev_stone", "turn": 0, "kept": 1}, 1], "没动手，它已经在压")
	expect_true(not d.take_back(0), "留下的牌收不回")
	expect_true(not d.discard.has("ev_stone") and not d.hand.has("ev_stone"))
	expect_true(d.swap(0, 2), "可以对调")
	d.hand = ["silvernet", "silvernet"]
	for i in 2: expect_true(d.place(0, i))
	expect_eq(d.preview().gua, "gua_gen", "照旧算一爻")
	for i in 2: d.take_back(i)
	d.hand = ["burnseal", "redline"]
	for i in 2: expect_true(d.place(0, i))
	expect_eq(d.preview().result, "overturn")
	d.settle()
	expect_eq(d.slots, [null, null, null], "倾覆之后离开")
	expect_true(d.discard.has("ev_stone") or d.hand.has("ev_stone"))


## 钟绳：心劫归零，每回落 2 格换 1 枚定印。这一回合倾覆添的也算在内，所以临界时不会失控
func test_rope_trades_the_whole_heart() -> void:
	for x in [[0, 0], [1, 0], [3, 1], [-5, 2]]:
		var d = _duel(["ev_rope"], {"push": [0]}, x[0])
		_put(d, ["ev_rope"])
		var f: Dictionary = d.forecast()
		expect_eq([f.heart, f.broken], [0, x[1]], "从 %d 开始" % x[0])
	var d = _duel(["ev_rope", "burnseal", "burnseal"], {"pol": -1, "push": [0]}, 4)
	_put(d, ["burnseal", "burnseal", "ev_rope"])
	expect_eq(d.preview().gua, "gua_dui")
	d.settle()
	expect_eq([d.heart, d.form, d.seals], [0, 0, 9 - 3 - 1 - 2], "倾覆破 3，兑换走 2 格，剩下 4 格换 2 枚")
	d = _duel(["ev_rope"], {"quirk": "smoke", "push": [2]}, 3)
	_put(d, ["ev_rope"])
	expect_eq([d.forecast().heart, d.forecast().broken], [0, 2], "熏心添的那一格也换掉")
	d = _duel(["ev_rope", "pn_judge"], {"push": [0]}, 4)
	_put(d, ["ev_rope", "pn_judge"])
	expect_eq([d.forecast().heart, d.forecast().broken], [4, 0], "惊堂木压着，心劫不动，也就没得换")


## 半截香：重量等于心劫的格数，阴阳两边都算
func test_incense_weighs_the_heart() -> void:
	for h in [0, 2, -5]:
		var d = _duel(["ev_incense"], {"push": [0], "pol": -1, "limit": 9}, h)
		_put(d, ["ev_incense"])
		expect_eq([d.weight("ev_incense"), d.preview().tilt], [absi(h), absi(h)], "心劫 %d" % h)
	var d = _duel(["ev_incense", "ev_chip"], {"push": [0], "limit": 9}, 4)
	_put(d, ["ev_incense", "ev_chip"])
	expect_eq(d.preview().chips.map(func(x): return 0 if x == null else x.w), [4, 4, 0], "芯片照抄它的重量")
	d = _duel(["ev_incense"], {"limit": 20}, 6)
	_put(d, ["ev_incense"])
	expect_eq(d.preview().chips[0].w, 12, "入魔时心劫满格，再翻倍")


## 漏壶：占住一格两回合，倾覆了也不走；滴尽之后，敌方空一回合
func test_clock_runs_two_turns() -> void:
	var d = _duel(["ev_clock", "abacus", "jadewall"], {"push": [1, 2, 3, 2]})
	_put(d, ["ev_clock", "abacus", "jadewall"])
	expect_eq(d.preview().result, "overturn")
	d.settle()
	expect_eq([d.slots[0].id, d.slots[1], d.push], ["ev_clock", null, 2], "第二回合还在滴，敌方照常施压")
	expect_eq(d.preview().tilt, 2 - 1, "在槽里照旧算一张阴 1")
	d.settle()
	expect_eq([d.slots[0], d.push], [null, 0], "第三回合：滴尽，敌方不施压")
	d.settle()
	expect_eq(d.push, 2, "只空这一回合")


## 给建议时不去动留在槽里的牌；乱码也只封空着的槽
## 半张戏单：上回合成的卦，这回合再生效一次；上回合没有成卦，就只是一张重 1 的阴牌
func test_bill_plays_the_last_gua_again() -> void:
	# 上回合 → 这回合打什么，多得什么
	var d = _duel(["redline", "silvernet", "silvernet", "ev_bill", "burnseal"], {"pol": -1, "push": [0], "limit": 4}, 0, 3, [])
	_put(d, ["redline", "silvernet", "silvernet"])
	d.settle()
	expect_eq(d.last_guas, ["gua_zhen"])
	d.hand = ["ev_bill", "burnseal", "fanslash"]
	d.carry = 2
	_put(d, ["burnseal", "ev_bill"])
	expect_eq([d.encore(), d.preview().gua, d.preview().result], [["gua_zhen"], "", "overturn"])
	expect_eq(d.forecast().broken, 5, "倾覆 3，震再加 2")
	d.take_back(1)
	expect_eq([d.encore(), d.forecast().broken], [[], 3], "收回戏单，震也跟着没了")
	_put_at(d, "ev_bill", 2)
	d.settle()
	expect_eq(d.last_guas, [], "这回合没有成卦")
	d.hand = ["ev_bill"]
	_put(d, ["ev_bill"])
	expect_eq([d.encore(), d.preview().tilt - d.carry - d.push], [[], -1])
	# 乾卦再来一次，仍往阳侧压；有卦签照样加倍，与这回合自己的卦一并生效
	d = _duel(["redline", "redline", "redline"], {"push": [0], "limit": 30}, 0, 3, ["gua_qian"])
	_put(d, ["redline", "redline", "redline"])
	d.settle()
	d.hand = ["silvernet", "silvernet", "ev_bill"]
	d.carry = 0
	_put(d, ["silvernet", "silvernet", "ev_bill"])
	expect_eq([d.preview().gua, d.preview().tilt], ["gua_kun", -3 - 2 + 4])


## 一叠画像：手里剩几张牌就有多重，再打出一张，它便轻一点
func test_faces_weigh_the_cards_left() -> void:
	var d = _duel(["ev_faces", "redline", "redline", "silvernet", "silvernet"], {"push": [0]})
	expect_eq([d.hand.size(), d.weight("ev_faces", true)], [5, 4], "还在手里时，写的是打出去会有多重")
	_put(d, ["ev_faces"])
	expect_eq([d.weight("ev_faces"), d.preview().tilt], [4, -4])
	_put_at(d, "silvernet", 1)
	expect_eq([d.weight("ev_faces"), d.preview().tilt], [3, -4])
	_put_at(d, "redline", 2)
	expect_eq([d.weight("ev_faces"), d.forecast().tilt], [2, -2])
	d.take_back(2)
	d.take_back(1)
	expect_eq(d.weight("ev_faces"), 4, "收回来就恢复")
	d.hand = []
	expect_eq(d.preview().tilt, 0, "手里空了，它便毫无分量")


func _put_at(d, id: String, slot: int) -> void:
	expect_true(d.place(d.hand.find(id), slot), "放不上 " + id)


func test_kept_cards_hold_their_slot() -> void:
	for s in range(1, 13):
		var d = Duel.new(Log.new(), Rng.new(s), Tables.tuning(), Tables.table("res://data/cards/cards.json"), {"id": "t", "pol": -1, "seals": 9, "limit": 9, "push": [1], "quirk": "jam"}, ["ev_stone", "redline", "silvernet", "redline", "silvernet"], 0, 3)
		var at: int = range(3).filter(func(i): return i != d.jammed)[0]
		expect_true(d.place(d.hand.find("ev_stone"), at))
		d.settle()
		expect_true(d.jammed != at, "封住了立着石敢当的槽")
		for p in Advisor.plans(d): expect_true(p.all(func(x): return x[1] != at), "建议把牌放进了占着的槽")
		var was: Dictionary = d.slots[at].duplicate()
		Advisor.best(d)
		expect_eq(d.slots[at], was)


# ---------- 判决牌 ----------

## 活当：最重的牌翻倍，押 1 神识；赢了这一场才赎回
func test_pledge_doubles_the_heaviest() -> void:
	var d = _duel(["abacus", "pn_pawnbroker", "redline"], {"push": [1]})
	_put(d, ["abacus", "pn_pawnbroker"])
	expect_eq(d.preview().tilt, 1 - 6)
	var f: Dictionary = d.forecast()
	expect_eq([f.spirit, f.pledged], [2, 1])
	d.settle()
	expect_eq([d.spirit, d.seals], [2, 6], "还没赢，神识押着")
	d = _duel(["abacus", "pn_pawnbroker"], {"push": [1], "seals": 3})
	_put(d, ["abacus", "pn_pawnbroker"])
	d.settle()
	expect_eq([d.over, d.spirit], ["win", 3], "获胜即赎回")
	d = _duel(["abacus", "pn_pawnbroker"], {}, 0, 0)
	expect_true(not d.can_place("pn_pawnbroker"), "神识空了，没有可押的")


func test_needle_lowers_the_line() -> void:
	var d = _duel(["pn_coroner", "burnseal"], {"pol": -1, "push": [0]})
	_put(d, ["pn_coroner", "burnseal"])
	expect_eq([d.limit(), d.preview().tilt, d.preview().result], [3, 2, "carry"])
	d.take_back(0)
	expect_eq(d.limit(), 5, "收回就恢复")
	d = _duel(["abacus", "pn_coroner"], {"push": [1]})
	_put(d, ["abacus", "pn_coroner"])
	expect_eq(d.preview().result, "overturn", "线降到 3，阴 3 便越线")
	d.settle()
	expect_eq([d.seals, d.limit()], [6, 5], "只管这一回合")


## 铜钱卦：此后三回合里挑一回合，敌方不施压。点击切换挑哪一回合
func test_coins_cancel_one_push() -> void:
	for k in 3:
		var d = _duel(["pn_diviner"], {"push": [2, 1, 2, 1], "pol": -1})
		_put(d, ["pn_diviner"])
		for i in k: expect_true(d.flip(0))
		if k == 2: expect_true(not d.flip(0), "只有三回合可挑")
		d.settle()
		var got: Array = [d.push]
		for i in 2:
			d.settle()
			got.append(d.push)
		var want: Array = [-1, -2, -1]
		want[k] = 0
		expect_eq(got, want, "挑后面第 %d 回合" % (k + 1))


## 续票：本回合敌方不施压，欠下的并入下一回合；下一回合若不施压，就一笔勾销
func test_renewed_ticket_moves_the_push() -> void:
	var d = _duel(["pn_scribe"], {"push": [3, 2]})
	_put(d, ["pn_scribe"])
	expect_eq([d.preview().push, d.preview().tilt], [0, -1], "这一回合只剩牌自己的重量")
	d.settle()
	expect_eq(d.push, 2 + 3, "欠下的 3 点并进来")
	d.settle()
	expect_eq(d.push, 3, "只欠一回合")
	d = _duel(["ev_wire", "pn_scribe"], {"push": [3, 2]})
	_put(d, ["ev_wire", "pn_scribe"])
	d.settle()
	expect_eq(d.push, 2 + 1, "断弦先减掉 2 点，欠下的只有 1 点")
	d = _duel(["pn_diviner", "pn_scribe"], {"push": [3, 2, 1]})
	_put(d, ["pn_diviner", "pn_scribe"])
	d.settle()
	expect_eq(d.push, 0, "续到铜钱卦算准的回合")
	d.settle()
	expect_eq(d.push, 1, "欠下的已经勾销")


## 误时：倾覆时，超出倾覆线的点数留作余势；没有倾覆，就只是一张牌
func test_surplus_carries_over_an_overturn() -> void:
	var d = _duel(["abacus", "abacus", "pn_timekeeper"], {"push": [1, 2]})
	_put(d, ["abacus", "abacus", "pn_timekeeper"])
	expect_eq([d.preview().tilt, d.preview().result, d.forecast().carry], [-9, "overturn", -4])
	d.settle()
	expect_eq([d.seals, d.carry, d.push], [5, -4, 2], "超出 3 点照旧多破 1 枚，4 点留到下一回合")
	d = _duel(["abacus", "abacus", "pn_timekeeper"], {"push": [5]})
	_put(d, ["abacus", "abacus", "pn_timekeeper"])
	d.settle()
	expect_eq([d.seals, d.carry], [6, 0], "恰好越线，没有多出来的")
	d = _duel(["abacus", "pn_timekeeper"])
	_put(d, ["abacus", "pn_timekeeper"])
	d.settle()
	expect_eq([d.seals, d.carry], [9, -3], "没有倾覆，照寻常的余势算")
	d = _duel(["abacus", "pn_timekeeper", "redline"], {"push": [1], "limit": 2})
	_put(d, ["abacus", "pn_timekeeper", "redline"])
	d.settle()
	expect_eq(d.carry, -1 - 3, "成艮卦，留下的余势一样加重 3")
	d = _duel(["abacus", "abacus", "jadewall"])
	_put(d, ["abacus", "abacus", "jadewall"])
	d.settle()
	expect_eq(d.carry, 0, "不打这张牌，倾覆之后天平照旧归零")


## 对镜：成卦时，自右至左再成一卦。震与艮、兑与巽互为正反；乾坤坎离正反如一，效果便有两份
func test_mirror_reads_the_trigram_backwards() -> void:
	var still := {"push": [0]}
	var names := {}
	for x in [["pn_painter", "abacus", "abacus"], ["silvernet", "silvernet", "pn_painter"], ["pn_painter", "redline", "silvernet"], ["silvernet", "pn_painter", "redline"],
			["pn_painter", "redline", "redline"], ["silvernet", "pn_painter", "silvernet"], ["pn_painter", "abacus", "fanslash"]]:
		var v: Dictionary = _gua(x, still).preview()
		names[v.gua] = v.glass
		expect_eq(v.guas, [v.gua, v.glass])
	expect_eq(names, {"gua_zhen": "gua_gen", "gua_gen": "gua_zhen", "gua_dui": "gua_xun", "gua_xun": "gua_dui", "gua_qian": "gua_qian", "gua_kan": "gua_kan", "gua_li": "gua_li"})
	expect_eq(_gua(["pn_painter", "abacus", "abacus"], still).forecast().broken, 5, "越了线，用得上的是震")
	expect_eq(_gua(["pn_painter", "silvernet", "silvernet"], still).forecast().carry, -4, "没有越线，用得上的是艮")
	expect_eq(_gua(["pn_painter", "redline", "redline"], still).preview().tilt, 3 + 4, "乾照镜还是乾")
	expect_eq(_gua(["silvernet", "pn_painter", "silvernet"], {"push": [5]}).forecast().push, 1, "坎照镜还是坎，少压 4")
	expect_eq(_gua(["pn_painter", "abacus", "fanslash"], still).forecast().broken, 3, "离照镜还是离")
	var d = _gua(["silvernet", "pn_painter", "redline"], still, 3)
	d.discard = ["redline", "redline", "redline", "redline"]
	var f: Dictionary = d.forecast()
	expect_eq([f.draw, f.heart, f.broken], [2, 1, 1], "巽照镜是兑")
	expect_eq(_gua(["pn_painter", "abacus", "abacus"], still, 0, ["gua_zhen"]).forecast().broken, 7, "卦签照旧加倍")
	d = _duel(["pn_painter", "abacus"], still)
	_put(d, ["pn_painter", "abacus"])
	expect_eq([d.preview().gua, d.preview().guas], ["", []], "没有放满，镜中也没有")
	expect_eq(d.glass("gua_zhen"), "gua_gen", "还差一张时，先看得到镜中会成什么")
	# 上回合两卦，半张戏单便把两卦都唤回来；镜子只照这一手，不照唤回来的
	d = _gua(["pn_painter", "silvernet", "silvernet"], {"push": [0], "limit": 30})
	d.settle()
	d.hand = ["ev_bill"]
	_put(d, ["ev_bill"])
	expect_eq(d.preview().guas, ["gua_zhen", "gua_gen"])
	d.take_back(0)
	d.hand = ["ev_bill", "pn_painter", "silvernet"]
	_put(d, ["ev_bill", "pn_painter", "silvernet"])
	expect_eq(d.preview().guas, ["gua_zhen", "gua_gen", "gua_kan", "gua_kan"])


func test_reverse_turns_the_left_card() -> void:
	var d = _duel(["abacus", "pn_songstress"])
	_put(d, ["abacus", "pn_songstress"])
	expect_eq(d.preview().chips, [{"p": 1, "w": 3}, {"p": 1, "w": 1}, null])
	expect_eq(d.preview().result, "struck")
	d = _duel(["pn_songstress", "abacus"])
	_put(d, ["pn_songstress", "abacus"])
	expect_eq(d.preview().tilt, 2 + 1 - 3, "左边没有牌就不起作用")
	expect_eq(d.preview().result, "taiji")


## 数珠：每打出一次重 1 点，最高到 5，整局保留
func test_beads_grow_all_run() -> void:
	var r = Tables.new_run(1)
	r.take("pn_monk")
	var d = r.start_duel("cauldron")
	for i in 6:
		d.hand = ["pn_monk"]
		d.heart = 0
		d.carry = 0
		_put(d, ["pn_monk"])
		expect_eq(d.preview().chips[0].w, mini(1 + i, 5))
		d.forecast()
		expect_eq(d.weight("pn_monk"), mini(1 + i, 5), "推演不会让它长大")
		d.settle()
		if d.over != "": break
	r.end_duel()
	expect_eq(r.grown.pn_monk, 4)
	expect_eq(r.start_duel("hound").weight("pn_monk"), 5, "带到下一场")


func test_still_heart_does_not_move() -> void:
	var d = _duel(["burnseal", "pn_judge", "redline"], {"pol": -1, "push": [0]}, 5)
	_put(d, ["burnseal", "pn_judge"])
	expect_eq(d.preview().result, "overturn")
	d.settle()
	expect_eq([d.heart, d.form, d.seals], [5, 0, 6], "倾覆照破，心劫不动，不失控")


func test_swarm_thins_out() -> void:
	var d = _duel(["abacus", "abacus", "abacus"], {"quirk": "swarm", "push": [4]})
	expect_eq(d.push, 4)
	_put(d, ["abacus", "abacus", "abacus"])
	d.settle()
	expect_eq([d.seals, d.push], [6, 3], "破了 3 枚，少压 1 点")
