extends RefCounted
## 事件流：规则核心对外的唯一出口。
##
## 规则核心每发生一件事（抽牌、出牌、造成伤害……），就按顺序记一条事件。
## 白盒界面、将来的 3D 演出都只读这里的事件来播放表现，不反过来改规则状态。
## 种子回放测试也是逐条比对这里的事件。

var events: Array[Dictionary] = []


## 记一条事件。type 是事件类型名，payload 是这件事的细节。
func push(type: String, payload: Dictionary = {}) -> void:
	events.append({
		"seq": events.size(),
		"type": type,
		"payload": payload.duplicate(true),
	})


func size() -> int:
	return events.size()


## 与另一条事件流比对：完全一致返回 -1，否则返回第一条不一致的位置。
func first_difference(other) -> int:
	var n := mini(events.size(), other.events.size())
	for i in n:
		if events[i] != other.events[i]:
			return i
	if events.size() != other.events.size():
		return n
	return -1


## 用一句话描述两条事件流哪里不一样，供测试失败时打印。
func describe_difference(other) -> String:
	var i := first_difference(other)
	if i == -1:
		return "两条事件流完全一致"
	var mine = events[i] if i < events.size() else "（没有这条）"
	var theirs = other.events[i] if i < other.events.size() else "（没有这条）"
	return "第 %d 条事件不一致：%s ≠ %s" % [i, str(mine), str(theirs)]
