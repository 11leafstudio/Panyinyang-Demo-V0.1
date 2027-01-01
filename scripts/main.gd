extends Control
## 流程：封面 → 案发 → 五道双扉 → 无常 → 定案 → 结局。页面只管画，规则只在 core/。

const Tables := preload("res://scripts/tables.gd")
const SAVE := "user://case.json"

var run
var screen: Screen
var known: Array = []
var auto: Callable                  ## 自动测试：每换一页叫一次
var fixed_seed := 0

@onready var holder: Control = $Holder
@onready var edge: ColorRect = $Front/Edge
@onready var veil: ColorRect = $Front/Veil


func _ready() -> void:
	edge.material = Pal.shader("res://shaders/heart_edge.gdshader", {"noise": Pal.NOISE, "lean": 0.0})
	if FileAccess.file_exists(SAVE):
		var doc = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
		if doc is Dictionary: known = doc.get("known", [])
	_flow.call_deferred()


func set_heart(v: int) -> void:
	create_tween().tween_method(Pal.uniform.bind(edge.material, "lean"), edge.material.get_shader_parameter("lean"), clampf(v / 6.0, -1.0, 1.0), 0.4)


func show_screen(s: Screen, props := {}):
	veil.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := create_tween()
	tw.tween_property(veil, "color:a", 1.0, 0.18)
	await tw.finished
	if screen: screen.queue_free()
	screen = s
	s.main = self
	for k in props: s.set(k, props[k])
	holder.add_child(s)
	create_tween().tween_property(veil, "color:a", 0.0, 0.25)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if auto.is_valid(): auto.call_deferred(s)
	return await s.done


func _flow() -> void:
	while true:
		set_heart(0)
		match await show_screen(TitleScreen.new(), {"known": known}):
			"start":
				while await play_run() == "again": pass
			"lab": await show_screen(LabScreen.new())
			"quit":
				get_tree().quit()
				return


func play_run() -> String:
	run = Tables.new_run(fixed_seed if fixed_seed != 0 else randi() % 1000000 + 1, known)
	await show_screen(IntroScreen.new(), {"run": run})
	while run.over == "" and not run.doors().is_empty():
		set_heart(run.heart)
		var side: int = await show_screen(DoorScreen.new(), {"run": run})
		var to: Dictionary = run.enter(side)
		set_heart(run.heart)
		match to.kind:
			"duel":
				if await show_screen(DuelScreen.new(), {"run": run, "foe_id": to.foe}):
					await show_screen(PickScreen.new(), {"run": run, "kind": "reward", "side": side})
			"desk": await show_screen(DeskScreen.new(), {"run": run, "puzzle_id": to.puzzle})
			_: await show_screen(PickScreen.new(), {"run": run, "kind": to.kind, "side": side})
	if run.over == "" and await show_screen(DuelScreen.new(), {"run": run, "foe_id": "wuchang"}):
		await show_screen(VerdictScreen.new(), {"run": run})
	_remember()
	set_heart(0)
	return await show_screen(EndingScreen.new(), {"run": run})


func _remember() -> void:
	for id in run.truths:
		if not known.has(id): known.append(id)
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify({"known": known}))
