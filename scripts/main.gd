extends Control
## 流程：封面 → 序章（头一次）→ 案发 → 五道双扉 → 无常 → 定案 → 判录。页面只管画，规则只在 core/。

const Tables := preload("res://scripts/tables.gd")
const SAVE := "user://case.json"
const SAVED := ["open", "last", "closed", "marks", "done", "seen"]
const OLD_CASE := "old_ferry"
## 早先的存档只记“序章打过没有、旧卷做过没有”，换算成学过哪几课
const WAS := {"taught": ["lesson_overturn", "lesson_taiji", "lesson_form"], "briefed": [OLD_CASE]}

var run
var screen: Screen
var open := {}                      ## 还没结的案子：{"seed" 定真凶是谁, "known" 已经到手的真证}。结了案才换一桩
var last: Array = []                ## 上一桩的两名真凶，下一桩不重样
var closed := 0                     ## 结过几桩
var marks: Array = []               ## 痕迹谱里已经认出的痕迹
var done: Array = []                ## 序章里打过或跳过的课。以后添了新课，旧存档开卷时只补新的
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
			for k in SAVED: set(k, doc.get(k, get(k)))
			for k in WAS: if doc.get(k, false): done.append_array(WAS[k])
			if not open.is_empty(): open.seed = int(open.seed)
			closed = int(closed)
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
		match await show_screen(TitleScreen.new()):
			"start":
				if not _todo().is_empty(): await prologue("接下此案", _todo())
				while await play_run() == "again": pass
			"prologue": await prologue("返回封面", _lessons())
			"lab": await show_screen(LabScreen.new())
			"quit":
				get_tree().quit()
				return


## 序章的全部课程：几场教学对决，再加一桩旧卷
func _lessons() -> Array:
	return Words.list("prologue").map(func(l): return l.id) + [OLD_CASE]


func _todo() -> Array:
	return _lessons().filter(func(id): return not done.has(id))


## 依次上课，最后翻一页要诀。输了重打这一场；随时可以跳过，跳过也算学过了。
func prologue(next: String, todo: Array) -> void:
	done = _lessons()
	_save()
	while not todo.is_empty():
		var l := Words.find("prologue", todo[0])
		if l.is_empty():
			if not await old_case(): return
		else:
			set_heart(int(l.heart))
			var end = await show_screen(DuelScreen.new(), {"run": Tables.new_run(7), "lesson": l})
			set_heart(0)
			if end is String: return
			if not end: continue
			if l.show.has("gua") and not seen.has("tip_gua"): learn("tip_gua")
		todo.pop_front()
	await show_screen(RulesPanel.new(), {"page": "maxims", "close_word": next})


## 旧卷：把勘案和定案从头到尾做一遍。做完返回 true，跳过返回 false。
func old_case() -> bool:
	var old = Tables.new_run(7, [], "res://data/guide/casebook.json")
	if await show_screen(DeskScreen.new(), {"run": old, "scene_id": "ferry", "steps": old.doc.desk}) is String: return false
	if await show_screen(VerdictScreen.new(), {"run": old, "steps": old.doc.verdict}) == "skip": return false
	for id in ["tip_trace", "tip_say"]:
		if not seen.has(id): learn(id)          # 学过了，正式办案时不再从头讲
	return true


func play_run() -> String:
	if open.is_empty(): open = {"seed": _fresh_case(), "known": []}
	run = Tables.new_run(fixed_seed if fixed_seed != 0 else randi() % 1000000 + 1, open.known, Tables.CASE, open.seed)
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
			"desk": await show_screen(DeskScreen.new(), {"run": run, "scene_id": to.scene})
			_: await show_screen(PickScreen.new(), {"run": run, "kind": to.kind, "side": side})
	if run.over == "" and await show_screen(DuelScreen.new(), {"run": run, "foe_id": run.BOSS}):
		await show_screen(VerdictScreen.new(), {"run": run})
	if run.closed():
		last = [run.truth.yang_id, run.truth.yin_id]
		closed += 1
		open = {}
	else: open.known = run.truth_list(true).map(func(a): return a.id)
	_save()
	set_heart(0)
	return await show_screen(EndingScreen.new(), {"run": run})


## 抽一桩新案子，真凶不和上一桩重样
func _fresh_case() -> int:
	if fixed_seed != 0: return fixed_seed
	while true:
		var n := randi() % 1000000 + 1
		var t: Dictionary = Tables.new_run(1, [], Tables.CASE, n).truth
		if [t.yang_id, t.yin_id] != last: return n
	return 1


func learn(tip: String) -> void:
	seen.append(tip)
	_save()


## 认出一道痕迹，录进痕迹谱
func learn_mark(id: String) -> void:
	if marks.has(id): return
	marks.append(id)
	_save()


func _save() -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	var doc := {}
	for k in SAVED: doc[k] = get(k)
	if f: f.store_string(JSON.stringify(doc))
