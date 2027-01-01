extends SceneTree
## 从封面一路点到结局，走的是真界面：先打序章，再玩一整局。
##   godot --headless --path . -s tests/play/play.gd -- yang        一路阳门
##   godot --path . -s tests/play/play.gd -- yin shots=/tmp/shots   顺便截图（要有画面）
## 参数：yang / yin / mix，seed=数字，step=从第几道门开始，dumb（乱打），shots=目录，
##       skip（序章开头就跳过），prologue（只打序章）
const Bot := preload("res://tests/bot.gd")
const Rng := preload("res://core/seeded_rng.gd")

var main
var door := 1
var level := 2
var shots := ""
var q := Rng.new(5)
var n := 0
var first := 0
var skip := false
var only_prologue := false
var seen: Array = []
var ended := ""
var lessons := 0
var cases := 0                       # 定过几次案，旧卷也算
var tips := 0
var drawing := 0                     # 有几张截图正等着画面


func _initialize() -> void:
	var seed_value := 11
	for a in OS.get_cmdline_user_args():
		match a:
			"yang": door = 1
			"yin": door = -1
			"mix": door = 0
			"dumb": level = 0
			"skip": skip = true
			"prologue": only_prologue = true
		if a.begins_with("seed="): seed_value = int(a.substr(5))
		if a.begins_with("step="): first = int(a.substr(5))
		if a.begins_with("shots="): shots = a.substr(6)
	if shots != "":
		DirAccess.make_dir_recursive_absolute(shots)
		RenderingServer.render_loop_enabled = false     # 平时不画，只画要拍的那几帧
		Engine.max_fps = 60
		Engine.time_scale = 2.0
	else: Engine.time_scale = 12.0
	main = load("res://scenes/main.tscn").instantiate()
	main.auto = _on_screen
	main.fixed_seed = seed_value
	main.ready.connect(func():           # 不受本机存档影响
		main.known = []
		main.taught = false
		main.seen = [])
	root.add_child(main)
	_tap_guides()
	create_timer(900.0 if shots == "" else 500.0).timeout.connect(func(): _end("超时，停在 " + str(seen)))


func _end(why := "") -> void:
	if why == "" and not skip and lessons != 3: why = "序章只打完 %d 场" % lessons
	if why == "" and cases != int(not skip) + int(not only_prologue): why = "定案只做了 %d 次" % cases
	print("YY_PLAY_RESULT ending=%s screens=%d lessons=%d cases=%d tips=%d %s" % [ended, seen.size(), lessons, cases, tips, "ok" if why == "" else "FAIL " + why])
	quit(0 if why == "" else 1)


func _shot(tag: String, delay := 0.9) -> void:
	await create_timer(delay).timeout
	if shots == "": return
	drawing += 1
	RenderingServer.render_loop_enabled = true
	for i in 3: await RenderingServer.frame_post_draw
	drawing -= 1
	n += 1
	var img := root.get_texture().get_image()
	RenderingServer.render_loop_enabled = drawing > 0
	if img.get_format() >= Image.FORMAT_RF:      # 开了 2D HDR，取出来的是线性值
		img.linear_to_srgb()
		img.convert(Image.FORMAT_RGB8)
	img.save_jpg("%s/%03d_%s.jpg" % [shots, n, tag], 0.88)


## 引导层在讲解时，替玩家点“继续”。
func _tap_guides() -> void:
	while true:
		await create_timer(0.4).timeout
		for g in get_nodes_in_group("guide"):
			if g.acting: continue
			tips += 1
			await _shot("guide", 0.5)
			if is_instance_valid(g): g.tapped.emit()


func _untaught() -> void:
	while get_nodes_in_group("guide").any(func(g): return not g.acting): await create_timer(0.3).timeout


func _on_screen(s) -> void:
	var tag: String = s.get_script().get_global_name()
	seen.append(tag)
	if s is DuelScreen:
		s.auto = _lesson if not s.lesson.is_empty() else _duel
		if skip and not s.lesson.is_empty():
			await create_timer(0.6).timeout      # 动画放到一半就跳过
			s.done.emit("skip")
		return
	await _shot(tag, 1.6)
	await _untaught()
	if s is TitleScreen:
		if ended != "" or (only_prologue and lessons > 0): _end()
		else: s.done.emit("prologue" if only_prologue else "start")
	elif s is RulesPanel:
		for p in ["rules", "case"]:
			s.open(p)
			await _shot(p, 0.5)
		s.done.emit(null)
	elif s is IntroScreen:
		for i in first: s.run.path.append(1 if door == 0 else door)
		s.run.step = first
		s.done.emit(null)
	elif s is DoorScreen: s.choose(door if door != 0 else q.next_int(0, 1) * 2 - 1)
	elif s is DeskScreen: await _desk(s)
	elif s is PickScreen:
		if s.views.is_empty(): s.done.emit(null)
		elif s.kind == "pawnshop":
			s.pick(s.views[0])
			await _shot("pawned", 1.2)
			s.done.emit(null)
		else: s.pick(s.views[q.next_int(0, s.views.size() - 1)])
	elif s is VerdictScreen: await _verdict(s)
	elif s is EndingScreen:
		ended = s.run.over
		s.done.emit("title")


# ---------- 探案 ----------

## 先故意连错一条，再重连。旧卷里连错要被拦下，没连完不许盖印。
func _desk(s: DeskScreen) -> void:
	var old: bool = s.coach != null
	s.submit()
	if s.sealed: return _end("一条线都没连也能盖印")
	if not old:
		s.advise()
		await _shot("desk_hint", 0.4)
	for a in s.p.answers:
		if old and not await _wait(func(): return s.coach.step.get("goal", "") == ("yang" if int(a.pol) > 0 else "yin")): return _end("旧卷没走到连线那一步")
		var other: String = s.p.suspect_ids.filter(func(x): return x != a.to_id)[0]
		if s.brush != int(a.pol): s._brush(int(a.pol))
		if old or a == s.p.answers[1]:
			s.link(a.from_id, other)
			await _shot("desk_wrong", 0.4)
			if old:
				s.submit()
				if s.sealed: return _end("旧卷还没连对就能盖印")
			if s.brush != int(a.pol): s._brush(int(a.pol))
		if old or a == s.p.answers[0]: s.link(a.from_id, a.to_id)
	await _shot("desk_linked", 0.5)
	var was: int = s.run.heart
	if old:                          # 两条都连对之后又改错一条，也不许盖
		s._brush(-1)
		s.link("o_seal", "old_songstress")
		s.submit()
		if s.sealed: return _end("旧卷改错了线还能盖印")
		s.link("o_seal", "old_monk")
	s.submit()
	if old:
		await _wait(func(): return s.coach.step.is_empty() or not s.coach.step.has("goal"))
		return
	await _wait(func(): return s.shown)
	await _shot("desk_done", 0.5)
	if s.run.truths.size() != 1 or s.run.heart == was: return _end("连对一条、连错一条，结果不对：%s 心劫 %d" % [s.run.truths, s.run.heart])
	s._retry()
	var a: Dictionary = s.p.answers[1]
	if s.brush != int(a.pol): return _end("重连时应当只剩没解开的那一问")
	s.link(a.from_id, a.to_id)
	await _shot("desk_retry", 0.5)
	s.submit()
	await _wait(func(): return s.shown)
	await _shot("desk_done", 0.5)
	if s.run.truths.size() != 2: return _end("重连没有得出真证")
	s.done.emit(null)


func _verdict(s: VerdictScreen) -> void:
	if s.coach:
		s.choose("old_monk")
		await _shot("verdict_short", 0.4)
		s.seal()
		s.choose("old_songstress")
		await _wait(func(): return s.coach.step.get("goal", "") == "accused")
		s.choose("old_monk")
		s.seal()
		if s._gone: return _end("真证不足，旧卷也放行了")
		s.choose("old_songstress")
	else:
		s.choose("monk")
		await _shot("verdict_short", 0.4)
		s.choose("judge" if s.run.has_truth("t_chip") else "pawnbroker")
		if not s.run.against(s.chosen).enough: return _end("该有的真证没有")
	await _shot("verdict_enough", 0.4)
	s.seal()
	cases += 1
	await _shot("stamp", 0.7)


func _wait(ready: Callable) -> bool:
	for i in 200:
		if ready.call(): return true
		await create_timer(0.1).timeout
	return false


# ---------- 序章 ----------

## 照每一步排定的牌打。没达成目标时，落定必须被拦住。
func _lesson(s: DuelScreen) -> void:
	var step: Dictionary = s.coach.step
	await _shot("act_start", 0.5)
	if step.is_empty(): return _end("%s 第 %d 回合没有操作步骤" % [s.lesson.name, s.d.turn])
	var turn: int = s.d.turn
	s.settle()
	if s.d.turn != turn or s.coach.ready: return _end("目标没达成也能落定：" + step.title)
	await _shot("act_nudge", 0.5)
	for id in step.play_ids:
		if not _put(s, id, s._free_slot()): return _end("教学里放不上牌 " + id)
		await _shot("act_card", 0.5)
	if not s.coach.ready: return _end("照做了也没达成目标：%s·%s" % [s.lesson.name, step.title])
	if s.d.forecast().over == "win": lessons += 1
	s.settle()
	if shots != "":
		for i in 4: await _shot("act_settle", 0.35)


func _put(s: DuelScreen, id: String, slot: int) -> bool:
	for c in s.cards:
		if c.id == id: return s._place(c, slot)
	return false


# ---------- 对决 ----------

var turns := 0

func _duel(s: DuelScreen) -> void:
	if turns == 0:
		for t in ["tip_tools", "tip_quirk", "tip_boss", "tip_heart", "tip_form"]:      # 名字写错了，这里当场报错
			for x in Words.find("tips", t).steps: s.spots(x.focus)
	var was: Dictionary = s.d.preview()
	var best: Array = _plan(s.d)
	await create_timer(0.35).timeout
	if turns % 4 == 0:
		s.advise()
		await _shot("turn_%s" % s.foe_id, 0.3)
	for x in best:
		if not _put(s, x[0], x[1]): return _end("界面放不上牌 " + str(x))
		if x[2]: s._slot_click(x[1])
	if s.d.preview().result != was.result and turns % 4 == 0: await _shot("plan_%s" % s.d.preview().result, 0.7)
	turns += 1
	s.settle()
	if turns % 4 == 1:
		for i in 3: await _shot("act%d" % turns, 0.28)


func _plan(d) -> Array:
	var best: Array = []
	var top := -INF
	for p in Bot.plans(d):
		if Bot.apply(d, p):
			var v: float = Bot.score(d, level) if level > 0 else float(q.next_int(0, 999))
			if v > top:
				top = v
				best = p
		Bot.undo(d)
	return best
