extends Control
## 流程：封面 → 序章（头一次）→ 开卷，挑一桩旧案 → 一卷两案 → 封面。每桩案子：案发 → 几道双扉 → 首领 → 定案 → 判录；前案之后多一页判决。
## 页面只管画，规则只在 core/。

const Tables := preload("res://scripts/tables.gd")
const Truth := preload("res://core/truth.gd")
const Record := preload("res://scripts/record.gd")
const SAVE := "user://case.json"
const SAVED := ["open", "last", "closed", "fronts", "marks", "done", "seen", "watch", "night", "read", "solved", "falls", "loud"]
const CASE := "res://data/case/%s.json"
const OLD_CASE := "old_ferry"
const DRAWS := 8                    ## 抽案子时比几种真相，挑没读过的段落最多的
## 早先的存档只记“序章打过没有、旧卷做过没有”，换算成学过哪几课
const WAS := {"taught": ["lesson_overturn", "lesson_taiji", "lesson_form"], "briefed": [OLD_CASE]}

var run
var screen: Screen
var open := {}                      ## 还没办完的一卷：{"case" 办到哪一桩, "seed" 定真凶是谁, "known" 到手的真证, "book" 前案的结果, "watch" 第几更}
var last: Array = []                ## 上一卷前案的两名真凶，下一卷不重样
var closed := 0                     ## 结过几桩
var fronts := {}                    ## 每桩旧案各结过几次
var marks: Array = []               ## 痕迹谱里已经认出的痕迹
var done: Array = []                ## 序章里打过或跳过的课。以后添了新课，旧存档开卷时只补新的
var seen: Array = []                ## 讲过的首次提示、看过的短片、见过的专属嫌疑人
var watch := 0                      ## 开到第几更。后案两名俱判中，便开下一更
var night := 0                      ## 上一回挑的是第几更
var news: Array = []                ## 刚刚新开启的东西，判录底下说一声
var read: Array = []                ## 案卷：判录里读过的段落
var solved: Array = []              ## 两名真凶俱已归案的案子。四桩都在，终卷便开
var falls: Array = []               ## 玩家最近失控过的回合，见 CaseRun.falls。终卷的证物就是它们
var loud := 8                       ## 音量，零到十
var peek := false                   ## 动作台里点了「全部开启」：更次和终卷都可以选。给制作人验收用，只在这一次打开时有效，不写进存档
var aside := false                  ## 正在试案：存档一个字也不写，试完放回原样
var auto: Callable                  ## 自动测试：每换一页叫一次
var fixed_seed := 0
var _was := 8                       ## 静音之前的音量
var _bar: Control                   ## 按 M 时亮一下的音量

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
			if not open.is_empty(): open = {"case": "yuansheng", "book": {}}.merged(open, true)      # 早先一局只有这一桩
			for k in ["closed", "watch", "night", "loud"]: set(k, int(get(k)))
			if closed > 0 and not doc.has("fronts"): fronts = {Tables.FRONTS[0]: 1}      # 早先开卷只有这一桩旧案
	add_child(Sound.new())
	Sound.volume(loud)
	_flow.call_deferred()


func set_heart(v: int) -> void:
	create_tween().tween_method(Pal.uniform.bind(edge, "lean"), edge.get_shader_parameter("lean"), clampf(v / 6.0, -1.0, 1.0), 0.4)


func show_screen(s: Screen, props := {}):
	veil.mouse_filter = Control.MOUSE_FILTER_STOP
	if screen: Sound.play(screen.leave)
	await _veil(1.0, 0.28).finished
	if screen: screen.queue_free()
	screen = s
	s.main = self
	for k in props: s.set(k, props[k])
	holder.add_child(s)
	Sound.air(s.air)
	_veil(0.0, 0.34)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if auto.is_valid(): auto.call_deferred(s)
	return await s.done


## 这时候有短片就放。头一回从头放，再遇到只放末几秒
func film(when: String) -> void:
	var f := Film.at(when, run.file.doc.case.id)
	if f.is_empty(): return
	var whole := not seen.has(f.id)
	if whole: learn(f.id)
	await show_film(f, whole)


## 放一支短片，放完停在一片墨里，等下一页揭开；stay 是回到原来那一页
func show_film(f: Dictionary, whole := true, stay := false) -> void:
	var e := Film.make(f, whole)
	$Front.add_child(e)
	Sound.room(0.0)
	await e.play()
	Sound.room()
	veil.material.set_shader_parameter("fill", 1.0)
	e.queue_free()
	if stay: _veil(0.0, 0.34)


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
			"archive": await show_screen(ArchiveScreen.new())
			"lab": await _lab()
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
	if await show_screen(DeskScreen.new(), {"run": old, "scene_id": "ferry", "steps": old.file.doc.desk}) is String: return false
	if await show_screen(VerdictScreen.new(), {"run": old, "steps": old.file.doc.verdict}) == "skip": return false
	for id in ["tip_trace", "tip_say"]:
		if not seen.has(id): learn(id)          # 学过了，正式办案时不再从头讲
	return true


## 动作台：看动作；挑一张牌单独试手感，试完一张换下一张；挑一名专属嫌疑人另开一卷；挑一段演出单独放映；或者把声音一样样听过去
func _lab() -> void:
	while true:
		match await show_screen(LabScreen.new()):
			"cards":
				while true:
					var id: String = await show_screen(TrialScreen.new())
					if id == "": break
					await show_screen(DuelScreen.new(), {"run": Tables.new_run(randi() % 1000000 + 1), "trial": id})
			"reel":
				while true:
					var pick: String = await show_screen(ReelScreen.new())
					if pick == "": break
					await _reel(pick.get_slice(":", 0), pick.get_slice(":", 1))
			"guests":
				while true:
					var of: String = await show_screen(GuestScreen.new())
					if of == "": break
					await _try_case(of)
			"sound": await show_screen(SoundScreen.new())
			_: return


## 试案：从这桩案子起另开一卷。旁人的段落都算读过，抽到的真相便多半牵着这位专属嫌疑人
func _try_case(id: String) -> void:
	var own := {}
	for k in SAVED: own[k] = get(k).duplicate(true) if get(k) is Array or get(k) is Dictionary else get(k)
	aside = true
	var doc := Tables.doc(CASE % id)
	seen.erase(doc.guest_id)
	read = []
	for d in Tables.cases().values(): read += Record.shelf(d).filter(func(x): return not x.contains(doc.guest_id))
	open = {"case": id, "seed": _deal(doc, []), "known": [], "book": {}, "watch": 0}
	while await play_run() == "again" and not open.is_empty(): pass
	own.loud = loud
	for k in own: set(k, own[k])
	aside = false
	_save()


func _reel(kind: String, of: String) -> void:
	if kind == "film":
		await show_film(Film.all().filter(func(f): return f.id == of)[0])
		return
	if kind in ["place", "sign"]:
		await show_screen(ReelScreen.new(), {kind: of})
		return
	var r = Tables.new_run(1, [], CASE % of)
	await show_screen(DuelScreen.new(), {"run": r, "foe_id": r.boss(), "reel": kind})


func play_run() -> String:
	if open.is_empty():
		var id: String = await show_screen(ChooseScreen.new())
		if id == "": return "title"
		open = {"case": id, "seed": _deal(Tables.doc(CASE % id), last), "known": [], "book": {}, "watch": 0 if id == Tables.LAST else night}
	run = Tables.new_run(fixed_seed if fixed_seed != 0 else randi() % 1000000 + 1, open.known, CASE % open.case, int(open.seed), open.book, int(open.get("watch", 0)), falls)
	Words.tune(run.t)
	news = []
	while await _case() and run.has_next():
		# 前案定了：读判录，收判决，随即翻开后案
		await show_screen(EndingScreen.new(), {"run": run})
		await show_screen(PickScreen.new(), {"run": run, "kind": "verdict"})
		last = [run.file.truth.yang_id, run.file.truth.yin_id]
		if run.file.closed():
			closed += 1
			fronts[open.case] = int(fronts.get(open.case, 0)) + 1
		run.next(_deal(run.tables.cases[run.file.doc.then_id], [], run.file))
		_keep()
	if run.file.closed():
		closed += 1
		open = {}
		if not aside: _solve()
		_save()
	else: _keep()
	set_heart(0)
	Words.tune(Tables.tuning())
	# 前案漏掉的人在后案落网：先把前案的判录补全
	if run.past and not run.past.later.is_empty(): await show_screen(EndingScreen.new(), {"run": run, "file": run.past})
	return await show_screen(EndingScreen.new(), {"run": run})


## 后案结了：记下哪几桩已经破了，看看有没有新开的东西
func _solve() -> void:
	var was := last_open()
	for f in [run.past, run.file]: if f and f.solved(1) and f.solved(-1) and not solved.has(f.doc.case.id): solved.append(f.doc.case.id)
	if last_open() and not was: news.append("「终卷·自审」已开启：四桩案子的真凶俱已归案，开卷时可以翻开。")
	if run.past and run.file.solved(1) and run.file.solved(-1) and run.t.watch == watch and watch < Tables.watches().size():
		var w: Dictionary = Tables.watches()[watch]
		watch += 1
		night = watch
		news.append("「%s·%s」已开启：%s开卷时可以选定。" % [w.name, w.word, w.text])


## 开卷时最高能选到第几更
func top_watch() -> int:
	return Tables.watches().size() if peek else watch


## 四桩案子都破了，终卷才开
func last_open() -> bool:
	return peek or Tables.cases().keys().all(func(id): return solved.has(id))


## 对决。失控过的回合记下来，留到终卷
func _duel(foe: String) -> bool:
	var won: bool = await show_screen(DuelScreen.new(), {"run": run, "foe_id": foe})
	if not run.file.same(): falls = (falls + run.falls()).slice(-20)
	return won


## 办一桩案子：过门、会首领、定案。倒在半路，返回 false
func _case() -> bool:
	await film("open")
	await show_screen(IntroScreen.new(), {"run": run})
	if run.file.guest() != "" and not seen.has(run.file.guest()): learn(run.file.guest())
	while run.over == "" and not run.doors().is_empty():
		set_heart(run.heart)
		var side: int = await show_screen(DoorScreen.new(), {"run": run})
		var to: Dictionary = run.enter(side)
		set_heart(run.heart)
		match to.kind:
			"duel":
				if await _duel(to.foe):
					await show_screen(PickScreen.new(), {"run": run, "kind": "reward", "side": side})
			"desk":
				await show_screen(DeskScreen.new(), {"run": run, "scene_id": to.scene})
				_keep()
			"visit": await show_screen(VisitScreen.new(), {"run": run})
			_: await show_screen(PickScreen.new(), {"run": run, "kind": to.kind, "side": side})
	if run.over != "" or not await _duel(run.boss()): return false
	await show_screen(VerdictScreen.new(), {"run": run})
	if run.file.solved(1) and run.file.solved(-1) and not run.file.same(): await film("closed")
	return true


## 抽一桩案子的真相，返回它的种子。比过几种，挑没读过的段落最多的那一种；bar 是上一卷的两名真凶，不重样；past 是前案的卷宗。
## 专属嫌疑人有一半的机会到场；还没见过的，这一回一定来
func _deal(doc: Dictionary, bar: Array, past = null) -> int:
	if fixed_seed != 0 or doc.has("truth"): return 0
	var tables := {"people": Tables.people(), "marks": Tables.rows(Tables.doc("res://data/case/people.json").marks)}
	var caught: Array = past.jailed() if past else []
	var loose: Array = past.escaped() if past else []
	var best := 0
	var most := -1
	for i in DRAWS:
		var n := randi() % Truth.GUEST + 1
		if doc.has("guest_id") and (not seen.has(doc.guest_id) or randi() % 2 == 0): n += Truth.GUEST
		var t: Dictionary = Truth.open(n, doc, tables, caught, loose, past.seats if past else {}).truth
		if [t.yang_id, t.yin_id] == bar or Record.worth(doc, t, read) <= most: continue
		best = n
		most = Record.worth(doc, t, read)
	return best


## 记下办到了哪里。中途落败或关掉游戏，真凶和到手的真证都还在
func _keep() -> void:
	open = {"case": run.file.doc.case.id, "seed": run.file.case_seed, "known": run.file.truth_list(true).map(func(a): return a.id), "book": run.book() if run.past else {}, "watch": run.t.watch}
	_save()


func set_loud(n: int) -> void:
	loud = n
	Sound.volume(n)
	_save()


## 静音；已经静音的，放回原来那么响
func mute() -> void:
	if loud > 0: _was = loud
	set_loud(0 if loud > 0 else _was)


func _unhandled_key_input(e: InputEvent) -> void:
	if not e.is_pressed() or e.is_echo() or e.physical_keycode != KEY_M: return
	mute()
	if is_instance_valid(_bar): _bar.queue_free()
	_bar = Control.new()
	_bar.position = Vector2(size.x / 2 - 130, 22)
	$Front.add_child(_bar)
	for i in 2: Pal.slab(_bar, Rect2(0, 0, 264, 56))  # 垫两层，盖住底下的字
	VolumeBar.make(_bar, self, Vector2(8, 6))
	var tw := _bar.create_tween()
	tw.tween_interval(1.2)
	tw.tween_property(_bar, "modulate:a", 0.0, 0.3)
	tw.tween_callback(_bar.queue_free)


func learn(tip: String) -> void:
	seen.append(tip)
	_save()


## 认出一道痕迹，录进痕迹谱
func learn_mark(id: String) -> void:
	if marks.has(id): return
	marks.append(id)
	_save()


## 判录里写明的段落收进案卷，返回新收了几段
func file_away(parts: Array) -> int:
	var fresh: Array = Record.fresh(parts, read)
	read.append_array(fresh)
	if not fresh.is_empty(): _save()
	return fresh.size()


func _save() -> void:
	if aside: return
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	var doc := {}
	for k in SAVED: doc[k] = get(k)
	if f: f.store_string(JSON.stringify(doc))
