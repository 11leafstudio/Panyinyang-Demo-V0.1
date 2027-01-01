extends "res://tests/test_case.gd"
## 同种子 + 同操作 → 整局事件流逐条一致。
const RunBot := preload("res://tests/runbot.gd")


func test_same_seed_same_run() -> void:
	for s in [7, 77]:
		var a = RunBot.play(s, 2)
		var b = RunBot.play(s, 2)
		expect_true(a.log.size() > 40, "一局太短，没测到东西")
		expect_eq(a.log.first_difference(b.log), -1, a.log.describe_difference(b.log))


func test_other_seed_differs() -> void:
	expect_ne(RunBot.play(7, 2).log.first_difference(RunBot.play(8, 2).log), -1)


func test_random_play_loses_most_runs() -> void:
	var lost := 0
	for s in 8: lost += int(RunBot.play(s, 0).over == "end_lost")
	expect_true(lost >= 6, "乱打 8 局只输了 %d 局，博弈没有门槛" % lost)
