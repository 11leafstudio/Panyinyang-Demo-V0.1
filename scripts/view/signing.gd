class_name Signing
extends Cutscene
## 定案落笔，四秒：案上铺开一张纸，一支笔照笔顺把写定的名字逐笔写出；末笔停一拍，提笔，纸面震起墨点。
## 没写的一栏空着。四个人都写上时，一栏里挤得下四个名字。

const SHEET := Rect2(210, 232, 1500, 596)
const ROW := {1: 394.0, -1: 672.0}            ## 两栏的正中有多高
const LEFT := 520.0                           ## 名字从哪里写起
const BEGIN := 0.42
const END := 2.75                             ## 末笔写到头，停住
const LIFT := 3.08                            ## 提笔

var sheet := Control.new()
var paper: ColorRect
var words: Array = []                         ## 每一栏：{word, from, to}，从第几秒写到第几秒
var pen: Sprite2D
var shade: Sprite2D
var paint := Node2D.new()
var specks: Array = []


## names 是两栏写下的名字：{1: [...], -1: [...]}
static func of(names: Dictionary) -> Signing:
	var e := Signing.new()
	e.cue = "sign"
	Pal.dark(e.plate, 0.88)
	e.stage.add_child(e.sheet)
	e.sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	e.sheet.pivot_offset = SHEET.get_center()
	e.paper = Pal.paper(e.sheet, SHEET, 15.0)
	e.paper.material.set_shader_parameter("gloom", 0.72)
	Hairline.rule(e.sheet, Vector2(SHEET.position.x + 62, SHEET.get_center().y), SHEET.size.x - 124, Color(Pal.PAPER_INK, 0.30))
	var all := 0.0
	for k in [1, -1]:
		Pal.label(e.sheet, VerdictScreen.ROLE[k], Vector2(276, ROW[k] - 66), 92, Pal.DISPLAY, BoardScreen.TINT[k])
		if names[k].is_empty(): continue
		var text := " ".join(names[k])
		var units := 0.0
		for c in text: units += 0.5 if c == " " else 0.94
		var w := BrushWord.make(text, minf(214.0, 1110.0 / units), Pal.PAPER_INK)
		w.position = Vector2(LEFT, ROW[k])
		e.sheet.add_child(w)
		var long := 0.0
		for c in w.cells: long += BrushWord.table().chars[text.replace(" ", "")[w.cells.find(c)]].long
		e.words.append({"word": w, "from": all, "to": all + long})
		all += long + 1.6                                   # 换到下一栏
	all -= 1.6
	for w in e.words:
		w.from = lerpf(BEGIN, END, w.from / all)
		w.to = lerpf(BEGIN, END, w.to / all)
	e.sheet.add_child(e.paint)
	e.paint.draw.connect(e._paint)
	e.shade = e._brush(Color(0.0, 0.0, 0.0, 0.30))
	e.pen = e._brush(Color.WHITE)
	e._scatter()
	return e


func _brush(tone: Color) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = Pal.kit("brush")
	s.offset = Vector2(0, -s.texture.get_height() / 2.0)          # 绕着笔尖转
	s.modulate = tone
	stage.add_child(s)
	return s


func pose(t: float) -> void:
	modulate.a = ramp(t, 0.0, 0.25) * (1.0 - ramp(t, 3.72, 4.0))
	sheet.scale = Vector2.ONE * (1.05 - 0.05 * ramp(t, 0.0, 0.5) + 0.03 * ramp(t, 3.7, 4.0))
	var knock := maxf(0.0, 1.0 - absf(t - LIFT - 0.06) / 0.10)
	sheet.position = Vector2(sin(t * 160.0) * 3.0, cos(t * 131.0) * 5.0) * knock
	var at := Vector2(words[0].word.position + words[0].word.tip(0.0))
	for i in words.size():
		var w: Dictionary = words[i]
		var k := _pace(w, t, i == words.size() - 1)
		w.word.write(k, 0.16 / (w.to - w.from) if t < LIFT + 0.5 else 0.0)
		if t >= w.from: at = w.word.position + w.word.tip(k)
		elif i > 0 and t > words[i - 1].to: at = at.lerp(w.word.position + w.word.tip(0.0), smoothstep(words[i - 1].to, w.from, t))
	# 一盏灯跟着笔走，写完停在当中
	var lamp: Vector2 = ((at - SHEET.position) / SHEET.size).lerp(Vector2(0.5, 0.5), 0.35 + 0.5 * ramp(t, LIFT, LIFT + 0.4))
	paper.material.set_shader_parameter("lamp", lamp)
	# 落笔之前悬在纸上，写完一提就走
	var up := 1.0 - ramp(t, 0.12, BEGIN) + ramp(t, LIFT, LIFT + 0.22)
	var lean := 0.52 + (at.x - 960.0) / 960.0 * 0.10 + 0.045 * sin(t * 21.0) * (1.0 - ramp(t, END - 0.1, END))
	for s in [shade, pen]:
		var mine: float = up if s == pen else up * 1.6
		s.position = at + Vector2(150.0, -230.0 if s == pen else 60.0) * mine + sheet.position
		s.rotation = lean + (0.0 if s == pen else 0.13)
		s.modulate.a = (1.0 if s == pen else 0.30 / (1.0 + up * 2.0)) * (1.0 - ramp(t, LIFT + 0.08, LIFT + 0.3))
	paint.queue_redraw()


## 末一笔写得慢些，写到头停住
func _pace(w: Dictionary, t: float, tail: bool) -> float:
	if t >= w.to: return 1.0
	if t <= w.from: return 0.0
	if not tail: return (t - w.from) / (w.to - w.from)
	var slow: float = w.to - 0.30
	var at: float = w.word.last()
	return lerpf(0.0, at, (t - w.from) / (slow - w.from)) if t < slow else lerpf(at, 1.0, smoothstep(slow, w.to, t) * 0.5 + (t - slow) / 0.30 * 0.5)


## 震起来的墨点从笔画上跳起，落回纸上，留下斑点
func _scatter() -> void:
	for i in 46:
		var w: Dictionary = words[i % words.size()]
		var c: Dictionary = w.word.cells[int(dice(i, 1.0) * w.word.cells.size())]
		var p: Array = c.path[int(dice(i, 2.0) * c.path.size())]
		specks.append({"at": w.word.position + w.word._on(c, p[0]), "way": Vector2(dice(i, 3.0) - 0.5, dice(i, 4.0) - 0.5) * 210.0, "up": 420.0 + 640.0 * dice(i, 5.0), "r": 2.0 + 5.5 * dice(i, 6.0) * dice(i, 7.0)})


func _paint() -> void:
	# 停住的那一拍，墨在笔尖底下洇开一点
	var w: Dictionary = words[-1]
	var soak := ramp(now, END - 0.05, LIFT)
	if soak > 0.0: paint.draw_circle(w.word.position + w.word.tip(1.0), 4.0 + 9.0 * soak * w.word.px / 214.0, Color(Pal.PAPER_INK * 0.4, 1.0), true, -1.0, true)
	var t := now - LIFT
	if t <= 0.0: return
	for s in specks:
		var fly: float = 2.0 * s.up / 3600.0
		var k := minf(t / fly, 1.0)
		var high: float = (s.up * k * fly - 1800.0 * k * fly * k * fly)
		var run := Vector2(s.way.x / fly, 3600.0 * k * fly - s.up)          # 飞着的时候顺着去向拉长，落到纸上溅成一点
		paint.draw_set_transform(s.at + s.way * k + Vector2(0, -high), run.angle(), Vector2(1.0 + minf(run.length() / 900.0, 0.8) * float(k < 1.0), 1.0 - 0.25 * float(k < 1.0)))
		paint.draw_circle(Vector2.ZERO, s.r * (1.0 + high * 0.006), Color(Pal.PAPER_INK * 0.5, 1.0), true, -1.0, true)
	paint.draw_set_transform(Vector2.ZERO)
