extends SceneTree
## 从封面一路点到结局，走的是真界面。
##   godot --headless --path . -s tests/play/play.gd -- yang        一路阳门
##   godot --path . -s tests/play/play.gd -- yin shots=/tmp/shots   顺便截图（要有画面）
## 参数：yang / yin / mix，seed=数字，step=从第几道门开始，dumb（乱打），shots=目录
const Bot := preload("res://tests/bot.gd")
const Rng := preload("res://core/seeded_rng.gd")

var main
var door := 1
var level := 2
var shots := ""
var q := Rng.new(5)
var n := 0
var first := 0
var seen: Array = []
var ended := ""


func _initialize() -> void:
	var seed_value := 11
	for a in OS.get_cmdline_user_args():
		match a:
			"yang": door = 1
			"yin": door = -1
			"mix": door = 0
			"dumb": level = 0
		if a.begins_with("seed="): seed_value = int(a.substr(5))
		if a.begins_with("step="): first = int(a.substr(5))
		if a.begins_with("shots="): shots = a.substr(6)
	if shots != "": DirAccess.make_dir_recursive_absolute(shots)
	else: Engine.time_scale = 12.0
	main = load("res://scenes/main.tscn").instantiate()
	main.auto = _on_screen
	main.fixed_seed = seed_value
	root.add_child(main)
	main.known = []
	create_timer(900.0 if shots == "" else 400.0).timeout.connect(func(): _end("超时，停在 " + str(seen)))


func _end(why := "") -> void:
	print("YY_PLAY_RESULT ending=%s screens=%d %s" % [ended, seen.size(), "ok" if why == "" else "FAIL " + why])
	quit(0 if why == "" else 1)


func _shot(tag: String, delay := 0.9) -> void:
	await create_timer(delay).timeout
	if shots == "": return
	await RenderingServer.frame_post_draw
	n += 1
	var img := root.get_texture().get_image()
	if img.get_format() >= Image.FORMAT_RF:      # 开了 2D HDR，取出来的是线性值
		img.linear_to_srgb()
		img.convert(Image.FORMAT_RGB8)
	img.save_jpg("%s/%02d_%s.jpg" % [shots, n, tag], 0.88)


func _on_screen(s) -> void:
	var tag: String = s.get_script().get_global_name()
	seen.append(tag)
	if s is DuelScreen:
		s.auto = _duel
		return
	await _shot(tag, 1.6)
	if s is TitleScreen:
		if ended != "": _end()
		else: s.done.emit("start")
	elif s is IntroScreen:
		for i in first: s.run.path.append(1 if door == 0 else door)
		s.run.step = first
		s.done.emit(null)
	elif s is DoorScreen: s.choose(door if door != 0 else q.next_int(0, 1) * 2 - 1)
	elif s is DeskScreen:
		for a in s.p.answers:
			s._brush(int(a.pol))
			s.link(a.from_id, a.to_id)
		await _shot("desk_linked", 0.5)
		s.submit()
		await _shot("desk_done", 2.6)
		s.done.emit(null)
	elif s is PickScreen:
		if s.views.is_empty(): s.done.emit(null)
		elif s.kind == "pawnshop":
			s.pick(s.views[0])
			await _shot("pawned", 1.2)
			s.done.emit(null)
		else: s.pick(s.views[q.next_int(0, s.views.size() - 1)])
	elif s is VerdictScreen:
		s.choose("judge" if s.run.has_truth("t_chip") else "pawnbroker")
		s.seal()
		await _shot("stamp", 0.7)
	elif s is EndingScreen:
		ended = s.run.over
		s.done.emit("title")


var turns := 0

func _duel(s: DuelScreen) -> void:
	var was: Dictionary = s.d.preview()
	var best: Array = _plan(s.d)
	await create_timer(0.35).timeout
	if turns % 4 == 0: await _shot("turn_%s" % s.foe_id, 0.3)
	for x in best:
		var v = null
		for c in s.cards:
			if c.id == x[0]: v = c
		if v == null or not s._place(v, x[1]): return _end("界面放不上牌 " + str(x))
		if x[2]: s._slot_click(x[1])
	if s.d.preview().result != was.result and turns % 4 == 0: await _shot("plan_%s" % s.d.preview().result, 0.7)
	turns += 1
	s.settle()
	if shots != "":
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
