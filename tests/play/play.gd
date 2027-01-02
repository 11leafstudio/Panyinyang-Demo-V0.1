extends SceneTree
## 从封面一路点到结局，走的是真界面：先打序章，再把一卷两案玩到底。
##   godot --headless --path . -s tests/play/play.gd -- yang        一路阳门
##   godot --path . -s tests/play/play.gd -- yin shots=/tmp/shots   顺便截图（要有画面）
## 参数：yang / yin / mix / both（两处现场都查，旁的门走阳门），seed=数字，step=从第几道门开始，dumb（乱打），shots=目录，
##       skip（序章开头就跳过），prologue（只打序章），miss（前案故意漏掉一名），wrong（前案写错名字），
##       case=tingyu（开卷时挑哪一桩旧案，不写就挑头一桩），watch=5（挑第几更），last（四桩案子都破了，直接翻开终卷），
##       reel（不打牌，去动作台把每一段演出放一遍，一段放完，一段开场就跳过；再把每一样声音点一遍；再把每位专属嫌疑人试一案，自己的存档不许动）
const Bot := preload("res://tests/bot.gd")
const Rng := preload("res://core/seeded_rng.gd")
const RunBot := preload("res://tests/runbot.gd")
const Tables := preload("res://scripts/tables.gd")

var main
var door := 1
var both := false
var level := 2
var shots := ""
var q := Rng.new(5)
var n := 0
var first := 0
var skip := false
var only_prologue := false
var front := ""                      # 前案怎么判：空着就是两名都写对
var chosen: String = Tables.FRONTS[0]
var watch := 0
var pasts := 0                       # 翻过几次前卷
var late := false                    # 见过补全的判录
var seen: Array = []
var ended := ""
var former := ""                     # 前案怎么结的
var lessons := 0
var cases := 0                       # 定过几次案，旧卷也算
var tips := 0
var visits := 0                      # 夜访过几次
var last := false                    # 玩的是终卷
var filed := false                   # 翻过案卷
var reel := false
var reels := 0                       # 放过几段演出
var heard := false                   # 听过声音了
var tried := 0                       # 试过几位专属嫌疑人
var own := ""                        # 试案之前的存档
var drawing := 0                     # 有几张截图正等着画面


func _initialize() -> void:
	var seed_value := 11
	for a in OS.get_cmdline_user_args():
		match a:
			"yang": door = 1
			"yin": door = -1
			"mix": door = 0
			"both": both = true
			"dumb": level = 0
			"skip": skip = true
			"prologue": only_prologue = true
			"miss", "wrong": front = a
			"reel": reel = true
			"last":
				last = true
				chosen = Tables.LAST
		if a.begins_with("seed="): seed_value = int(a.substr(5))
		if a.begins_with("step="): first = int(a.substr(5))
		if a.begins_with("case="): chosen = a.substr(5)
		if a.begins_with("watch="): watch = int(a.substr(6))
		if a.begins_with("shots="): shots = a.substr(6)
	if shots != "":
		DirAccess.make_dir_recursive_absolute(shots)
		RenderingServer.render_loop_enabled = false     # 平时不画，只画要拍的那几帧
		Engine.max_fps = 60
		Engine.time_scale = 2.0
	else: Engine.time_scale = 12.0
	main = load("res://scenes/main.tscn").instantiate()
	var fresh := {}
	for k in main.SAVED: fresh[k] = main.get(k)
	main.auto = _on_screen
	main.fixed_seed = seed_value
	main.ready.connect(func():           # 不受本机存档影响
		for k in main.SAVED: main.set(k, fresh[k])
		main.watch = watch
		if last:
			main.solved = Tables.cases().keys()
			main.falls = [{"case": "changsheng", "foe": "cauldron", "turn": 6.0, "pol": 1.0}])
	root.add_child(main)
	_tap_guides()
	if skip: _cut()
	create_timer(900.0 if shots == "" else 500.0).timeout.connect(func(): _end("超时，停在 " + str(seen)))


func _end(why := "") -> void:
	if reel:
		print("YY_PLAY_RESULT reel=%d %s" % [reels, "ok" if why == "" else "FAIL " + why])
		quit(0 if why == "" else 1)
		return
	if why == "" and not skip and lessons != 4: why = "序章只打完 %d 场" % lessons
	if why == "" and ended != "end_lost" and cases != int(not skip) + (1 if last else 2) * int(not only_prologue): why = "定案只做了 %d 次" % cases
	if why == "" and cases > 2 and pasts == 0: why = "办后案时没有翻过前卷"
	if why == "" and front == "miss" and ended in ["end_both", "end_alone"] and not late: why = "漏掉的人在后案归案，前案的判录却没有补全"
	print("YY_PLAY_RESULT ending=%s front=%s screens=%d lessons=%d cases=%d tips=%d visits=%d late=%s %s" % [ended, former, seen.size(), lessons, cases, tips, visits, late, "ok" if why == "" else "FAIL " + why])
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


## 有一段演出正在放，就等它放完
func _played() -> void:
	while not get_nodes_in_group("cutscene").is_empty(): await create_timer(0.1).timeout


## 带 skip 的那几局，演出一开场就点掉
func _cut() -> void:
	while true:
		for c in get_nodes_in_group("cutscene"): c.skip()
		await create_timer(0.1).timeout


## 演出台上的一段：逢双开场就跳过，逢单看完；两种走法，收场都要停在该停的样子
func _watch(s: Screen) -> void:
	var mine := func() -> Array: return get_nodes_in_group("cutscene").filter(func(c): return s.is_ancestor_of(c))
	while mine.call().is_empty(): await process_frame
	var c: Cutscene = mine.call()[0]
	var end := {}
	c.tree_exiting.connect(func():
		end.table = s.stage.modulate.a
		end.pol = s.hero.pol if s is DuelScreen else 0)
	var kind: String = s.reel if s is DuelScreen else "place"
	if reels % 2 == 0:
		await create_timer(0.3).timeout
		c.skip()
		for i in 4: await process_frame              # 刚搬上台的头两帧还没开演，跳过要等它一等
		if end.is_empty(): return _end("第 %d 段跳不过去" % reels)
	while end.is_empty(): await process_frame
	if absf(end.table - (0.0 if kind == "fall" else 1.0)) > 0.02: _end("%s 收场时，桌面的样子不对" % kind)      # 首领倒下以后，桌上的东西不再回来
	if kind in ["yang", "yin"] and end.pol != (1 if kind == "yang" else -1): _end("化形以后，台上还是原来那个人")


func _on_screen(s) -> void:
	var tag: String = s.get_script().get_global_name()
	seen.append(tag)
	if reel:
		if s is TitleScreen:
			if reels == 0: s.done.emit("lab")
			else: _end()
		elif s is LabScreen: s.done.emit("reel" if reels == 0 else ("sound" if not heard else ("guests" if tried == 0 else "title")))
		elif s is SoundScreen:
			for id in Sound.all(): s.hear(id)
			heard = true
			main.mute()
			if main.loud != 0 or not AudioServer.get_bus_volume_db(0) < -60.0: return _end("静音以后还有声音")
			main.mute()
			if main.loud != 8: return _end("放开静音，音量没有回到原处")
			s.done.emit(null)
		elif s is GuestScreen:
			var now := JSON.stringify(main.SAVED.map(func(k): return main.get(k))) + FileAccess.get_file_as_string(main.SAVE)
			if tried > 0 and now != own: return _end("试过一案，自己的存档变了")
			own = now
			main.fixed_seed = 0                      # 真的去抽，抽到哪一种都要有他
			var docs: Array = Tables.cases().values().filter(func(d): return d.has("guest_id"))
			s.done.emit(docs[tried].case.id if tried < docs.size() else "")
			tried += 1
		elif s is IntroScreen:
			if s.run.file.guest() == "": return _end("试案的时候，专属嫌疑人没有来")
			main.learn_mark(s.run.file.marks.keys()[0])
			s.run.over = "end_lost"                  # 不往下打，当作败在半路，直接收场
			s.run.file.over = "end_lost"
			s.done.emit(null)
		elif s is EndingScreen: s.done.emit("title")
		elif s is ReelScreen and s.place + s.sign == "":
			var all: Array = []
			for row in ReelScreen.list(): all.append_array(row[1].map(func(x): return x[0]))
			reels += 1
			if reels > all.size():
				reels -= 1
				s.done.emit("")
			else: s.done.emit(all[reels - 1])
		else: await _watch(s)
		return
	if s is DuelScreen:
		s.auto = _lesson if not s.lesson.is_empty() else _duel
		if skip and not s.lesson.is_empty():
			await create_timer(0.6).timeout      # 动画放到一半就跳过
			s.done.emit("skip")
		return
	await _shot(tag, 1.6)
	await _played()
	await _untaught()
	if s is TitleScreen:
		if not main.read.is_empty() and not filed: s.done.emit("archive")
		elif ended != "" or (only_prologue and lessons > 0): _end()
		else: s.done.emit("prologue" if only_prologue else "start")
	elif s is ArchiveScreen:
		filed = true
		for id in Tables.cases():
			s.open(id)
			for cell in main.read: if cell in main.Record.shelf(Tables.cases()[id]): s.show_page(cell)
			await _shot("archive", 0.5)
		s.done.emit(null)
	elif s is ChooseScreen:
		if watch > 0:
			s.pick_night(watch + 1)
			if s.level > watch: return _end("还没开的更也能挑")
			s.pick_night(watch)
		s.choose(chosen)
	elif s is RulesPanel:
		for p in ["rules", "gua", "case", "pair", "night", "marks"]:
			s.open(p)
			await _shot(p, 0.5)
		s.done.emit(null)
	elif s is IntroScreen:
		for i in first: s.run.path.append(1 if door == 0 else door)
		s.run.step = first
		first = 0
		s.done.emit(null)
	elif s is DoorScreen: s.choose(_way(s.run))
	elif s is DeskScreen: await _desk(s)
	elif s is VisitScreen: await _visit(s)
	elif s is PickScreen:
		if s.kind == "verdict": await _sentence(s)
		elif s.views.is_empty(): s.done.emit(null)
		elif s.kind == "pawnshop":
			s.pick(s.views[0])
			await _shot("pawned", 1.2)
			s.done.emit(null)
		else: s.pick(s.views[q.next_int(0, s.views.size() - 1)])
	elif s is VerdictScreen: await _verdict(s)
	elif s is EndingScreen:
		late = late or s.file == s.run.past
		if s.run.over == "" or s.file == s.run.past:      # 前案的判录，或者补全的那一页
			s.done.emit("")
			return
		ended = s.run.over
		if s.run.past: former = s.run.past.over
		if s.run.file.closed() != main.open.is_empty(): return _end("结案与否，和存下来的对不上")
		if s.run.t.watch != watch: return _end("挑的是第 %d 更，打的是第 %d 更" % [watch, s.run.t.watch])
		if main.watch != mini(5, watch + int(ended in ["end_both", "end_alone"] and not last)): return _end("%s 之后，开到了第 %d 更" % [ended, main.watch])
		if last and s.run.file.closed(): await _sign(s)
		else: s.done.emit("title")


## 走哪一扇门。查过的现场，门后已经换成别的去处，所以门后还是勘案的，就是没查过的
func _way(run) -> int:
	if both: return -1 if run.doors()[-1].kind == "desk" and run.doors()[1].kind != "desk" else 1
	return door if door != 0 else q.next_int(0, 1) * 2 - 1


# ---------- 探案 ----------

## 前案的判决：收下判中的人留下的牌，再挑一份人情
func _sentence(s: PickScreen) -> void:
	if s.views.any(func(v): return v.locked):
		s.agreed.emit()
		await _wait(func(): return main.screen != s or not (is_instance_valid(s.views[0]) and s.views[0].locked))
		await _shot("favor", 1.2)
		await _untaught()
	while main.screen == s and s.owed > 0:       # 四个人具结放还时，可以收两份
		s.pick(s.views[q.next_int(0, s.views.size() - 1)])
		await create_timer(0.5).timeout


## 夜访：狱中的人敲不开门，开口问过就不能换人，两句问完，心劫加剧两次
func _visit(s: VisitScreen) -> void:
	visits += 1
	s.put("self")
	for who in s.file.caught: s.knock(who)
	if s.who != "" or not s.file.asked.is_empty(): return _end("还没敲开谁的门，就问出话来了")
	var open: Array = s.file.doc.cast_ids.filter(func(x): return not s.file.caught.has(x))
	for who in [open[1], open[0]]: s.knock(who)
	var was: int = s.run.heart
	for what in ["self", "self", "yin"]: s.put(what)
	s.knock(open[1])
	await _shot("visited", 0.8)
	if s.file.asked != {open[0]: ["self", "yin"]}: return _end("夜访记下的不对：" + str(s.file.asked))
	if s.words.size() != 2 or absi(s.run.heart - was) != mini(2, 5 - absi(was)): return _end("问了两句，心劫从 %d 到 %d" % [was, s.run.heart])
	s.done.emit(null)


## 先故意连错一个人，再重连。旧卷里连错要被拦下，没连完不许盖印。
func _desk(s: DeskScreen) -> void:
	s.submit()
	if s.sealed: return _end("一条线都没连也能盖印")
	if s.coach or last:
		if s.coach: await _old_desk(s)
		else: await _last_desk(s)
		return
	s.advise()
	await _shot("desk_hint", 0.4)
	s.open_rules("marks")
	await _shot("desk_rules", 0.4)
	for c in s.get_children(): if c is RulesPanel: c.done.emit(null)
	await _shot("desk_back", 0.3)
	if s.get_children().any(func(c): return c is RulesPanel): return _end("翻完规则，回不到此案")
	if s.run.past and not await _past(s): return
	for who in s.file.asked:             # 夜访的答话，在往后的桌上还翻得出来
		s.recall(who)
		await _shot("memo", 0.4)
		if s._memo == null: return _end("翻不出夜访的答话")
		s.recall(who)
	for e in s.p.evidence: if e.gone and s.boxes.has(e.id): return _end("证物已被赎走，还能拿起来")
	var a: Array = s.p.answers                  # 有一件被赎走时，只剩一问
	var x: Dictionary = a[-1]
	s.link(a[0].from_id, a[0].to_ids[0])
	s.submit()
	if s.sealed: return _end("只连了一头也能盖印")
	if a.size() > 1:
		s.link(a[0].from_id, a[0].to_ids[1])
		if s.brush != -1: return _end("红线连齐，应当换到银线")
	s.link(x.from_id, x.to_ids[0])
	s.link(x.from_id, _stranger(s, x))
	await _shot("desk_linked", 0.5)
	var file = s.run.file
	var was: int = file.truths.size()
	var heart: int = s.run.heart
	s.submit()
	await _wait(func(): return s.shown)
	await _shot("desk_done", 0.5)
	if file.truths.size() != was + a.size() - 1 or (s.run.heart == heart and absi(heart) < 5): return _end("最后一条连错，结果不对：%s 心劫 %d" % [file.truths, s.run.heart])
	await _untaught()
	s._retry()
	if s.brush != x.pol: return _end("重连时应当只剩没解开的那一问")
	for who in x.to_ids: s.link(x.from_id, who)
	await _shot("desk_retry", 0.5)
	s.submit()
	await _wait(func(): return s.shown)
	await _shot("desk_done", 0.5)
	if file.truths.size() != was + a.size(): return _end("重连没有得出真证")
	if not file.heard().all(func(id): return s._talk.has(id)): return _end("真证牵出的人没有全部开口")
	for b in a: if not main.marks.has(b.mark_id): return _end("认出的痕迹没有录进痕迹谱")
	await _untaught()
	s.done.emit(null)


## 办后案时翻一翻前卷：只能看，不能改
func _past(s: BoardScreen) -> bool:
	s.open_past()
	await _shot("past", 0.5)
	var v: VerdictScreen = s.get_children().filter(func(c): return c is VerdictScreen)[0]
	var was: Dictionary = v.pick.duplicate()
	for who in v.file.doc.cast_ids: v.choose(who)
	if v.pick != was: _end("前卷里的名字还能改")
	v.done.emit(null)
	await _shot("past_back", 0.3)
	if s.get_children().any(func(c): return c is VerdictScreen): _end("翻完前卷，回不到此案")
	pasts += 1
	return v == null or not is_instance_valid(v)


## 右列里留不下这道痕迹的人
func _stranger(s: DeskScreen, a: Dictionary) -> String:
	return s.file.doc.cast_ids.filter(func(x): return s.wing(x) == "right" and not a.to_ids.has(x))[0]


func _old_desk(s: DeskScreen) -> void:
	for a in s.p.answers:
		if not await _wait(func(): return s.coach.step.get("goal", "") == ("yang" if a.pol > 0 else "yin")): return _end("旧卷没走到连线那一步")
		if s.brush != a.pol: return _end("旧卷里的笔没有跟着换")
		s.link(a.from_id, a.to_ids[0])
		s.link(a.from_id, _stranger(s, a))
		await _shot("desk_wrong", 0.4)
		s.submit()
		if s.sealed: return _end("旧卷还没连对就能盖印")
		s.link(a.from_id, a.to_ids[1])
	await _shot("desk_linked", 0.5)
	s._brush(-1)                     # 两条都连对之后又改错一条，也不许盖
	s.link("o_seal", "songstress")
	s.submit()
	if s.sealed: return _end("旧卷改错了线还能盖印")
	s.link("o_seal", "monk")
	s.submit()
	await _wait(func(): return s.coach.step.is_empty() or not s.coach.step.has("goal"))


# ---------- 终卷 ----------

## 先把红线连到面具上，再重连。六个位置人人都是真凶，连到谁身上都对，也都要开口
func _last_desk(s: DeskScreen) -> void:
	s.advise()
	await _shot("desk_hint", 0.4)
	var six: Array = s.file.doc.cast_ids
	for who in [six[1], six[3]]: s.link("z_mask", who)
	if s.brush != -1: return _end("红线连齐，应当换到银线")
	for who in [six[2], six[5]]: s.link("z_write", who)
	s.submit()
	await _wait(func(): return s.shown)
	await _untaught()
	if s.file.truths != ["mirror_yin"]: return _end("终卷的真证不对：" + str(s.file.truths))
	s._retry()
	for who in [six[0], six[4]]: s.link("z_walk", who)
	s.submit()
	await _wait(func(): return s.shown)
	await _shot("desk_done", 1.2)
	if s.file.truths.size() != 2 or s._talk.size() != 6: return _end("六个位置没有全部开口")
	if not main.marks.is_empty(): return _end("终卷的痕迹录进了痕迹谱")
	s.done.emit(null)


## 空着一栏盖不了印；写哪两个位置，写上去的都是同一个名字
func _last_verdict(s: VerdictScreen) -> void:
	var six: Array = s.file.doc.cast_ids
	s.choose(six[1])
	s.seal()
	if s._gone: return _end("终卷空着一栏也能盖印")
	s.choose(six[5])
	await _shot("verdict_enough", 0.4)
	s.seal()
	cases += 1
	await _shot("stamp", 1.2)


## 署了名，才回得到封面
func _sign(s: EndingScreen) -> void:
	if not main.solved.has(Tables.LAST): return _end("终卷了结，却没有记下来")
	if not await _wait(func(): return s.pen != null): return _end("判录写完了，没有地方署名")
	s.pen.pressed.emit()
	var back := func(): return s.stage.get_children().filter(func(c): return c is InkButton and c.text == "回到封面")
	if not await _wait(func(): return not back.call().is_empty()): return _end("署了名，回不到封面")
	await _shot("signed", 0.5)
	back.call()[0].pressed.emit()


func _verdict(s: VerdictScreen) -> void:
	if last and not s.coach:
		await _last_verdict(s)
		return
	if s.coach:
		for goal in ["yang", "yin"]:
			await _wait(func(): return s.coach.step.get("goal", "") == goal)
			s.choose("songstress" if goal == "yang" else "monk")
			await _shot("verdict_wrong", 0.4)
			s.seal()
			if s._gone: return _end("旧卷写错了名字也放行了")
			s.choose("pawnbroker")
		await _wait(func(): return s.coach.step.get("goal", "") == "accused")
		s._brush(1)
		s.choose("songstress")
		s.seal()
		if s._gone: return _end("旧卷改错了名字也放行了")
		s.choose("pawnbroker")
	else:
		var who: Array = RunBot.deduce(s.file)
		if s.run.past and not await _past(s): return
		if s.run.has_next() and front == "miss": who[1] = []
		if s.run.has_next() and front == "wrong": who = _scapegoat(s.file)
		for pol in [1, -1]:
			s._brush(pol)
			for x in s.file.doc.cast_ids:
				if s.file.backed(pol, x): continue
				s.choose(x)
				if not s.pick[pol].is_empty(): return _end("没有真证经过的人，名字也写得上")
			await _shot("verdict_short", 0.4)
			for x in who[0 if pol > 0 else 1]: s.choose(x)
	await _shot("verdict_enough", 0.4)
	s.seal()
	cases += 1
	await _shot("stamp", 0.7)


## 写得上去、却不是真凶的人，只写一栏。四人同谋时，红线牵着的全是真凶，只能往阴凶那一栏里写错
func _scapegoat(file) -> Array:
	for pol in [1, -1]:
		var who: Array = file.heard().filter(func(x): return not file.culprits(pol).has(x) and file.backed(pol, x))
		if not who.is_empty(): return [[who[0]], []] if pol > 0 else [[], [who[0]]]
	return [[], []]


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
		for t in ["tip_gua", "tip_tools", "tip_quirk", "tip_boss", "tip_self", "tip_heart", "tip_form"]:      # 名字写错了，这里当场报错
			for x in Words.find("tips", t).steps: s.spots(x.focus)
	var was: Dictionary = s.d.preview()
	var best: Array = _plan(s.d)
	await create_timer(0.35).timeout
	if turns % 4 == 0:
		s.advise()
		await _shot("turn_%s" % s.foe_id, 0.3)
	for x in best:
		if not _put(s, x[0], x[1]): return _end("界面放不上牌 " + str(x))
		for i in x[2]: s._slot_click(x[1])
	if best.size() > 1:                  # 对调两张再换回来，界面和规则要对得上
		s._swap(best[0][1], best[1][1])
		if s.slot_cards[best[0][1]].id != s.d.slots[best[0][1]].id: return _end("对调以后，界面和规则对不上")
		s._swap(best[0][1], best[1][1])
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
