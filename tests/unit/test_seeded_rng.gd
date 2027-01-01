extends "res://tests/test_case.gd"
## 单元测试：随机源本身必须可复现。

const SeededRng := preload("res://core/seeded_rng.gd")


func test_same_seed_same_sequence() -> void:
	var a = SeededRng.new(20261210)
	var b = SeededRng.new(20261210)
	for i in 50:
		expect_eq(a.next_int(1, 100), b.next_int(1, 100), "第 %d 次" % i)


func test_range_is_inclusive_and_bounded() -> void:
	var rng = SeededRng.new(7)
	for i in 200:
		var v: int = rng.next_int(3, 5)
		expect_true(v >= 3 and v <= 5, "取到 %d" % v)


func test_shuffled_keeps_items_and_does_not_mutate() -> void:
	var rng = SeededRng.new(42)
	var deck := [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]
	var out: Array = rng.shuffled(deck)
	expect_eq(deck, [1, 2, 3, 4, 5, 6, 7, 8, 9, 10], "原数组不应被改动")
	var sorted_out := out.duplicate()
	sorted_out.sort()
	expect_eq(sorted_out, deck, "打乱后牌不能多也不能少")


func test_state_restore_replays() -> void:
	var rng = SeededRng.new(99)
	rng.next_int(0, 10)
	var saved: int = rng.get_state()
	var first := [rng.next_int(0, 1000), rng.next_int(0, 1000)]
	rng.set_state(saved)
	var again := [rng.next_int(0, 1000), rng.next_int(0, 1000)]
	expect_eq(again, first, "读档后应重现同样的随机结果")
