extends RefCounted
## 规则核心唯一允许使用的随机源。
##
## 同一个种子 → 同一串随机结果。规则核心里禁止使用 Godot 的全局随机
## （randi / randf / Array.shuffle / pick_random 等），一律改用本脚本，
## 这样“同种子 + 同操作 → 同事件流”才能成立。

var seed_value: int
var _rng := RandomNumberGenerator.new()


func _init(p_seed: int = 0) -> void:
	seed_value = p_seed
	_rng.seed = p_seed


## 返回 [min_value, max_value] 闭区间内的整数。
func next_int(min_value: int, max_value: int) -> int:
	return _rng.randi_range(min_value, max_value)


## 返回打乱后的新数组，不改动传入的数组。
func shuffled(items: Array) -> Array:
	var result := items.duplicate()
	for i in range(result.size() - 1, 0, -1):
		var j := next_int(0, i)
		var tmp = result[i]
		result[i] = result[j]
		result[j] = tmp
	return result


## 存档 / 读档用：取出与恢复随机状态。
func get_state() -> int:
	return _rng.state


func set_state(state: int) -> void:
	_rng.state = state
