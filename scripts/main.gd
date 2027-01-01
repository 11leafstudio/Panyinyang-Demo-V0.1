extends Control
## 流程：封面 → 序章（头一次）→ 案发 → 五道双扉 → 无常 → 定案 → 结局。页面只管画，规则只在 core/。

const Tables := preload("res://scripts/tables.gd")
const SAVE := "user://case.json"

var run
var screen: Screen
var known: Array = []
var taught := false                 ## 序章打过或跳过了
var seen: Array = []                ## 讲过的首次提示
var auto: Callable                  ## 自动测试：每换一页叫一次
var fixed_seed := 0

@onready var holder: Control = $Holder
@onready var edge := Pal.shader("res://shaders/heart_edge.gdshader", {"noise": Pal.NOISE, "lean": 0.0})
@onready var veil: ColorRect = $Front/Veil


func _ready() -> void:
	veil.material = Pal.shader("res://shaders/wipe.gdshader", {"noise": Pal.NOISE, "fill": 1.0})
	if FileAccess.file_exists(SAVE):
		var doc = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
		if doc is Dictionary:
			known = doc.get("known", [])
			taught = doc.get("taught", false)
			seen = doc.get("seen", [])
	_flow.call_deferred()


func set_heart(v: int) -> void:
	create_tween().tween_method(Pal.uniform.bind(edge, "lean"), edge.get_shader_parameter("lean"), clampf(v / 6.0, -1.0, 1.0), 0.4)


func show_screen(s: Screen, props := {}):
	veil.mouse_filter = Control.MOUSE_FILTER_STOP
	await _veil(1.0, 0.28).finished
	if screen: screen.queue_free()
	screen = s
	s.main = self
	for k in props: s.set(k, props[k])
	holder.add_child(s)
	_veil(0.0, 0.34)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if auto.is_valid(): auto.call_deferred(s)
	return await s.done


## 换页：一片墨洇过来，再散开
func _veil(to: float, time: float) -> Tween:
	var tw := create_tween()
	tw.tween_method(Pal.uniform.bind(veil.material, "fill"), veil.material.get_shader_parameter("fill"), to, time)
	return tw


func _flow() -> void:
	while true:
		set_heart(0)
		match await show_screen(TitleScreen.new(), {"known": known, "taught": taught}):
			"start":
				if not taught: await prologue("接下此案")
				while await play_run() == "again": pass
			"prologue": await prologue("返回封面")
			"lab": await show_screen(LabScreen.new())
			"quit":
				get_tree().quit()
				return


## 序章：三场教学对决，一桩旧卷，最后翻一页要诀。输了重打这一场，随时可以跳过。
func prologue(next: String) -> void:
	var lessons := Words.list("prologue")
	var i := 0
	while i < lessons.size():
		set_heart(int(lessons[i].heart))
		var end = await show_screen(DuelScreen.new(), {"run": Tables.new_run(7), "lesson": lessons[i]})
		if end is String: break
		i += int(end)
	set_heart(0)
	if i == lessons.size() and await old_case(): await show_screen(RulesPanel.new(), {"page": "maxims", "close_word": next})
	taught = true
	_save()


## 旧卷：把勘案和定案从头到尾做一遍。做完返回 true，跳过返回 false。
func old_case() -> bool:
	var old = Tables.new_run(7, [], "res://data/guide/casebook.json")
	if await show_screen(DeskScreen.new(), {"run": old, "puzzle_id": "ferry", "steps": old.doc.desk}) is String: return false
	if await show_screen(VerdictScreen.new(), {"run": old, "steps": old.doc.verdict}) == "skip": return false
	for id in ["tip_desk", "tip_verdict"]:
		if not seen.has(id): learn(id)          # 学过了，正式办案时不再从头讲
	return true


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
	for id in run.truths:
		if not known.has(id): known.append(id)
	_save()
	set_heart(0)
	return await show_screen(EndingScreen.new(), {"run": run})


func learn(tip: String) -> void:
	seen.append(tip)
	_save()


func _save() -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify({"known": known, "taught": taught, "seen": seen}))
