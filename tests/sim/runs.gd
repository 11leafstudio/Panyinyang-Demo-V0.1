extends SceneTree
## 整局胜率：godot --headless --path . -s tests/sim/runs.gd -- [局数]
## 门：1 一路阳门，-1 一路阴门，0 随机，2 两处现场都查
const RunBot := preload("res://tests/runbot.gd")

func _initialize() -> void:
	var n := 20
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: n = int(args[0])
	for level in [0, 1, 2]:
		for door in [1, -1, 0, 2]:
			var ends := {}
			var turns := 0
			for s in n:
				var r = RunBot.play(s + 1, level, door)
				ends[r.over] = ends.get(r.over, 0) + 1
				turns += r.log.events.filter(func(e): return e.type == "turn").size()
			print("L%d 门%2d 平均%d回合 %s" % [level, door, turns / n, ends])
	quit()
