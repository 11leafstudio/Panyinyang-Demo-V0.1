extends "res://tests/test_case.gd"
## 声音表：每样声音都有文件，每处地方的环境声都放得出来，页面里叫的编号没有写错的，也没有一样声音是白做的。
const Tables := preload("res://scripts/tables.gd")
const DIR := "res://assets/08_Sound"
const VIEW := "res://scripts/view"


func test_every_sound_has_its_file() -> void:
	var files: Array = Array(DirAccess.get_files_at(DIR)).filter(func(f): return f.ends_with(".ogg")).map(func(f): return f.get_basename())
	var ids: Array = Sound.all().keys()
	files.sort()
	ids.sort()
	expect_eq(ids, files)
	for s in Sound.all().values():
		var a: AudioStreamOggVorbis = Sound.file(s.id)
		expect_true(a.get_length() > 0.1 and a.get_length() < 10.0, "%s 有 %.2f 秒" % [s.name, a.get_length()])
		expect_eq(a.loop, SoundScreen.LOOPS.has(s.id), s.name + " 该不该循环")
		expect_true(s.db <= 0.0 and s.db > -30.0 and s.when != "", s.name)


func test_every_place_has_its_air() -> void:
	for p in Place.all(): expect_true(not p.air.is_empty() and p.air.all(func(x): return SoundScreen.LOOPS.has(x)), p.name + " 的环境声：" + str(p.air))


## 每一段演出都和它的声音一样长，鼓点才对得上画面
func test_cutscenes_last_as_long_as_their_sound() -> void:
	for id in Sound.all():
		var long: float = Sound.file(id).get_length()
		if id.begins_with("enter_") or id == "sign": expect_true(absf(long - 4.0) < 0.05, id)
		elif id.begins_with("turn_"): expect_true(absf(long - 1.5) < 0.05, id)
		elif id == "downfall": expect_true(absf(long - 3.0) < 0.05, id)


func test_pages_call_sounds_that_exist() -> void:
	var used := {"bell": true}                   # 远处的钟，由 Sound 自己隔一阵敲一下
	for p in Place.all(): for id in p.air: used[id] = true
	for d in Tables.cases().values() + [Tables.doc(Tables.LAST_CASE)]: used["enter_" + d.boss.foe_id] = true
	for id in LabScreen.CUE.values(): used[id] = true
	# 照着源码找：Sound.play("这里"…)、cue = "这里"、cues 里的 [第几秒, "这里"]
	var calls := [RegEx.create_from_string("(?:Sound\\.play\\(|Sound\\.play\\.bind\\(|\\bplay\\()([^,\\n]*)"), RegEx.create_from_string("\\bcue :?= ([^\\n#]*)"), RegEx.create_from_string("\\[[0-9.]+, (\"[a-z_]+\")\\]")]
	var word := RegEx.create_from_string("\"([a-z_]*[a-z])\"")
	for f in DirAccess.get_files_at(VIEW):
		if not f.ends_with(".gd"): continue
		var text := FileAccess.get_file_as_string(VIEW + "/" + f)
		for c in calls: for m in c.search_all(text): for w in word.search_all(m.get_string(1)): used[w.get_string(1)] = true
	for id in used: expect_true(Sound.all().has(id), "页面里叫了一声「%s」，表里没有" % id)
	for id in Sound.all(): expect_true(used.has(id), "「%s」没有哪一页用得上" % Sound.all()[id].name)


## 没有 main 的时候什么也不响，也不报错
func test_silent_without_main() -> void:
	for f in [Sound.play.bind("tap"), Sound.gua.bind("101"), Sound.air.bind(["rain"]), Sound.room, Sound.fade.bind("sign")]: f.call()
	expect_eq(Sound._me, null)
