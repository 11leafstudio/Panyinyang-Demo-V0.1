class_name Film
extends Control
## 短片。本机由引擎自带的播放器放 OGV，网页版交给浏览器自己的播放器放 MP4，盖在游戏画面上，放完收走。
## 有哪些片子、什么时候放，写在 data/film/films.json。long 是几秒，0 就是片子还没到：到该放的时候，什么也不出现。
## 头一回从头放；再遇到时只放末 tail 秒，tail 是 0 就还是整段。点击、回车、空格、退出键都能跳过。
## 片子不进源码，由 tools/films.py 转好格式放进 films/，再填上 long。

signal over

const Tables := preload("res://scripts/tables.gd")
const LOCAL := "res://films/%s.ogv"
const WEB := "films/%s.mp4"
const WAIT := 8.0                  ## 网页版等多久还放不出来，就不等了

static var _all: Array = []

var film := {}
var from := 0.0                    ## 从第几秒放起
var _v: VideoStreamPlayer
var _back                          ## 网页版放完时回头叫的那一声，要一直拿着，不然会被收走
var _start := 0
var _gone := false


static func all() -> Array:
	if _all.is_empty(): _all = Tables.doc("res://data/film/films.json").films
	return _all.filter(there)


## 片子到了没有
static func there(f: Dictionary) -> bool:
	return f.long > 0 and (OS.has_feature("web") or ResourceLoader.exists(LOCAL % f.id))


## 这个时候该放哪一支。不分案子的片子不写 case_id
static func at(when: String, case_id: String) -> Dictionary:
	for f in all(): if f.at == when and f.get("case_id", case_id) == case_id: return f
	return {}


static func make(f: Dictionary, whole: bool) -> Film:
	var e := Film.new()
	e.film = f
	e.from = 0.0 if whole or f.tail <= 0 else maxf(0.0, f.long - f.tail)
	return e


func _init() -> void:
	add_to_group("film")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


## 先暗下来，再开片。放完以后墨还盖着，由叫它的人收走
func play() -> void:
	var ink := ColorRect.new()
	ink.color = Pal.INK
	ink.set_anchors_preset(Control.PRESET_FULL_RECT)
	ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ink)
	var tw := create_tween()
	tw.tween_property(ink, "modulate:a", 1.0, 0.3).from(0.0)
	await tw.finished
	_start = Time.get_ticks_msec()
	if OS.has_feature("web"): _web()
	else: _local()
	if not _gone: await over


func _local() -> void:
	_v = VideoStreamPlayer.new()
	_v.stream = load(LOCAL % film.id)
	_v.expand = true
	_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_v)
	resized.connect(_fit)
	_fit()
	_v.finished.connect(_end)
	_v.play()
	if from > 0.0: _v.stream_position = from
	var tip := Pal.label(self, "点击跳过", Vector2.ZERO, 24, Pal.UI, Pal.DIM)
	tip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 32)


func _fit() -> void:
	var k := minf(size.x / 16.0, size.y / 9.0)
	_v.size = Vector2(16, 9) * k
	_v.position = (size - _v.size) / 2


func _web() -> void:
	_back = JavaScriptBridge.create_callback(func(_x): _end())
	JavaScriptBridge.get_interface("window").yyFilmOver = _back
	JavaScriptBridge.eval(PAGE % [JSON.stringify(WEB % film.id), from, db_to_linear(AudioServer.get_bus_volume_db(0)) if not AudioServer.is_bus_mute(0) else 0.0, int(WAIT * 1000)], true)


func skip() -> void:
	if _gone: return
	if OS.has_feature("web"): JavaScriptBridge.eval("window.yyFilmEnd && window.yyFilmEnd()", true)
	else: _end()


func _end() -> void:
	if _gone: return
	_gone = true
	if _v: _v.stop()
	over.emit()


## 刚开片的一瞬不算，免得上一页点的那一下顺手跳过了。网页版点在片子上，由片子自己收
func _input(e: InputEvent) -> void:
	if not e.is_pressed() or e.is_echo() or _start == 0 or Time.get_ticks_msec() - _start < 300: return
	if (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT) or e.is_action("ui_accept") or e.is_action("ui_cancel"):
		get_viewport().set_input_as_handled()
		skip()


const PAGE := """
(function (url, from, volume, wait) {
	var box = document.createElement('div'), v = document.createElement('video'), tip = document.createElement('div');
	var born = Date.now(), over = false, slow;
	box.style.cssText = 'position:fixed;inset:0;z-index:50;background:#0b0d12;cursor:pointer';
	v.style.cssText = 'width:100%%;height:100%%;object-fit:contain;opacity:0;transition:opacity .25s';
	tip.style.cssText = 'position:absolute;right:32px;bottom:24px;color:#9aa5b4;font:18px serif';
	tip.textContent = '点击跳过';
	function end() {
		if (over) return;
		over = true;
		clearTimeout(slow);
		v.pause(); v.removeAttribute('src'); v.load(); box.remove();
		document.querySelector('canvas').focus();
		window.yyFilmOver();
	}
	window.yyFilmEnd = end;
	v.src = url; v.preload = 'auto'; v.playsInline = true; v.volume = volume; v.muted = volume === 0;
	v.onloadedmetadata = function () { if (from > 0) v.currentTime = from; };
	v.onplaying = function () { v.style.opacity = 1; clearTimeout(slow); };
	v.onended = end; v.onerror = end;
	box.onclick = function () { if (Date.now() - born > 300) end(); };
	box.appendChild(v); box.appendChild(tip);
	document.body.appendChild(box);
	slow = setTimeout(end, wait);
	var p = v.play();
	if (p) p.catch(function () { if (over) return; v.muted = true; v.play().catch(end); });
})(%s, %f, %f, %d);
"""
