class_name Sound
extends Node
## 声音。哪里要响一声，就写 Sound.play("编号")；环境声跟着地方走，由 main 换页时告诉 Sound.air。
## 有哪些声音、各放多响、什么时候响，都写在 data/sound/sounds.json；声音本身由 tools/sound/make.py 合成。
## 它挂在 main 底下。没有 main 的时候（测试里单开一页）什么也不响。

const Tables := preload("res://scripts/tables.gd")
const FILE := "res://assets/08_Sound/%s.ogg"
const VOICES := 16                 ## 最多同时响几声，再多就顶掉最早的那一声
const TOP := 10                    ## 音量最大是几
const MOVE := 1.2                  ## 换一处地方，环境声用几秒换过去
const LOW := 0.3                   ## 放演出时，环境声让到几成
const FAR := Vector2(18.0, 45.0)   ## 远处的钟和更梆，隔多少秒响一回
const BEAT := [[0.0, 0.9], [0.0, 0.9], [0.0, 0.5], [0.0, 0.9, 1.2], [0.0, 0.9, 1.2, 1.5], [0.0, 0.9, 1.2, 1.5, 1.8]]      ## 第几更怎么打，每一下在第几秒；0 是入夜
const NOTE := [[0.667, 1.0], [0.794, 1.189], [1.0, 1.335]]      ## 成卦：初、中、上三爻，阴和阳各敲多高

static var _all := {}
static var _me: Sound

var layers: Array = []             ## 眼下该有的几层环境声
var _air := {}                     ## 编号 -> {"p": 播放器, "k": 放到几成}
var _voices: Array = []
var _fades := {}                   ## 播放器 -> 正在收它的补间
var _room := 1.0                   ## 环境声眼下让到几成
var _goal := 1.0
var _far := 6.0                    ## 再过几秒，远处响一回
var _awake := not OS.has_feature("web")      ## 浏览器要等玩家点过一下才许出声，在那之前的都不作数


static func all() -> Dictionary:
	if _all.is_empty(): _all = Tables.table("res://data/sound/sounds.json")
	return _all


static func file(id: String) -> AudioStream:
	return load(FILE % id)


## 响一声。tune 是音高的倍数，db 再加减几分贝，late 过几秒才响，from 从第几秒放起
static func play(id: String, tune := 1.0, db := 0.0, late := 0.0, from := 0.0) -> void:
	if _me and id != "": _me._play(id, tune, db, late, from)


## 正响着的这一样，用 time 秒收掉；late 是过几秒才收
static func fade(id: String, time := 0.15, late := 0.0) -> void:
	if _me and id != "": _me._fade(id, time, late)


## 这一页外头是什么声音。几层一起放，不在里头的慢慢收走
static func air(ids: Array) -> void:
	if _me: _me.layers = ids


## 环境声让到几成：演出时让一让，放短片时全收掉，不写就是放回来
static func room(k := 1.0) -> void:
	if _me: _me._goal = k


## 打更：第 i 更该怎么敲
static func beat(i: int, late := 0.0) -> void:
	for at in BEAT[i]: play("clapper", 1.0, 0.0, late + at)


## 成卦：三张牌自左至右各敲一声，lines 里 1 是阳，0 是阴
static func gua(lines: String) -> void:
	for i in lines.length(): play("gua", NOTE[i][int(lines[i])], 0.0, i * 0.11)


## 破印：一枚一声，最多四声
static func shatter(count: int) -> void:
	for i in mini(count, 4): play("shatter", 1.0 - 0.07 * i, -1.5 * i, 0.08 * i)


## 心跳：离失控越近，跳得越响
static func heart(now: int, late := 0.0) -> void:
	play("heart", 1.0, absi(now) - 6.0, late)


## 笔在纸上走几秒
static func brush(time: float) -> void:
	play("sign", 1.0, 0.0, 0.0, 0.42)
	fade("sign", 0.1, time)


## 音量，零到十。改的是总音量，短片也照着它放
static func volume(n: int) -> void:
	AudioServer.set_bus_volume_linear(0, pow(n / float(TOP), 1.7))


func _enter_tree() -> void:
	_me = self


func _exit_tree() -> void:
	_me = null


## 切到别的窗口就先收声，回来再放
func _ready() -> void:
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_voices.append(p)
	get_window().focus_exited.connect(AudioServer.set_bus_mute.bind(0, true))
	get_window().focus_entered.connect(AudioServer.set_bus_mute.bind(0, false))


func _input(e: InputEvent) -> void:
	if not _awake and e.is_pressed(): _awake = true


func _play(id: String, tune: float, db: float, late: float, from: float) -> void:
	if not _awake: return
	if late > 0.0:
		var tw := create_tween()
		tw.tween_interval(late)
		tw.tween_callback(_play.bind(id, tune, db, 0.0, from))
		return
	var s: Dictionary = all()[id]
	var idle := _voices.filter(func(v): return not v.playing)
	var p: AudioStreamPlayer = _voices[0] if idle.is_empty() else idle[0]
	_voices.erase(p)                  # 刚用过的排到最后，排在最前的就是最早响的
	_voices.append(p)
	if _fades.has(p): _fades[p].kill()
	p.stream = file(id)
	p.volume_db = s.db + db
	p.pitch_scale = tune * (1.0 + randf_range(-s.vary, s.vary))
	p.play(from)


func _fade(id: String, time: float, late: float) -> void:
	var mine := file(id)
	for p in _voices:
		if not p.playing or p.stream != mine: continue
		if _fades.has(p): _fades[p].kill()
		_fades[p] = create_tween()
		_fades[p].tween_property(p, "volume_linear", 0.0, time).set_delay(late)
		_fades[p].tween_callback(p.stop)


func _process(dt: float) -> void:
	if not _awake: return
	_room = move_toward(_room, _goal, dt / 0.5)
	for id in layers: if not _air.has(id): _air[id] = {"p": _layer(id), "k": 0.0}
	for id in _air.keys():
		var a: Dictionary = _air[id]
		a.k = move_toward(a.k, 1.0 if layers.has(id) else 0.0, dt / MOVE)
		if a.k > 0.0:
			var db: float = all()[id].db + linear_to_db(maxf(sin(a.k * PI / 2) * _room, 0.0001))
			if not is_equal_approx(a.p.volume_db, db): a.p.volume_db = db
		else:
			a.p.queue_free()
			_air.erase(id)
	if layers.is_empty() or _goal < 1.0: return
	_far -= dt
	if _far > 0.0: return
	_far = randf_range(FAR.x, FAR.y)
	var run = get_parent().run
	if run == null or randf() < 0.4: play("bell")
	else: for i in 2: beat(run.t.watch, i * 2.9)


## 一层环境声。从随便哪一处放起，免得每回换页听见的都是同一段
func _layer(id: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = file(id)
	p.volume_db = -80.0
	add_child(p)
	p.play(randf() * p.stream.get_length())
	return p
