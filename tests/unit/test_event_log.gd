extends "res://tests/test_case.gd"
## 单元测试：事件流的记录与比对。

const EventLog := preload("res://core/event_log.gd")


func test_push_records_in_order() -> void:
	var event_log = EventLog.new()
	event_log.push("draw", {"card": "a"})
	event_log.push("play", {"card": "a"})
	expect_eq(event_log.size(), 2)
	expect_eq(event_log.events[0]["seq"], 0)
	expect_eq(event_log.events[1]["type"], "play")


func test_payload_is_copied() -> void:
	var event_log = EventLog.new()
	var payload := {"hp": 10}
	event_log.push("damage", payload)
	payload["hp"] = 0
	expect_eq(event_log.events[0]["payload"]["hp"], 10, "事件记下后不应被外部改动影响")


func test_first_difference() -> void:
	var a = EventLog.new()
	var b = EventLog.new()
	a.push("x", {"v": 1})
	b.push("x", {"v": 1})
	expect_eq(a.first_difference(b), -1)
	a.push("y", {"v": 2})
	b.push("y", {"v": 3})
	expect_eq(a.first_difference(b), 1)
	b.events.pop_back()
	expect_eq(a.first_difference(b), 1, "长度不同也算不一致")
