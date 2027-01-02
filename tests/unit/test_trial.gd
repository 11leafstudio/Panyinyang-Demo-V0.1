extends "res://tests/test_case.gd"
## 试牌：要试的那张牌每回合必在手里或卦槽里，而且只有一张。

const Tables := preload("res://scripts/tables.gd")
const Trial := preload("res://scripts/trial.gd")


func test_the_card_is_always_at_hand() -> void:
	var cards := Tables.table("res://data/cards/cards.json")
	for id in cards.keys().filter(func(x): return int(cards[x].start) == 0):
		var d = Trial.new(Tables.new_run(5), id)
		for i in 8:
			if d.over != "": break
			var held: int = d.hand.count(id) + d.slots.filter(func(x): return x != null and x.id == id).size()
			expect_eq(held, 1, "%s 第 %d 回合在手里有几张" % [id, d.turn])
			if i % 2 == 0 and d.hand.has(id) and d.can_place(id): d.place(d.hand.find(id), d.slots.find(null))
			d.settle()


func test_the_foe_stands_on_the_other_side() -> void:
	for x in [["ev_stone", -1], ["ev_rope", 1], ["ev_seal", 1]]:
		expect_eq(Trial.new(Tables.new_run(5), x[0]).pol, x[1], x[0])


func test_the_heart_can_be_set_but_never_breaks() -> void:
	var d = Trial.new(Tables.new_run(5), "ev_incense")
	for i in 9: d.lean(1)
	expect_eq(d.heart, 5)
	expect_eq(d.weight("ev_incense"), 5)
	expect_eq(d.form, 0)
	for i in 20: d.lean(-1)
	expect_eq(d.heart, -5)
