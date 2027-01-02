class_name Turning
extends Limelight
## 失控化形，一秒半：镜头推到脸上，面甲裂开，平静的那张脸化成墨，火或者冰从眼睛里漫出来；
## 名字竖在右边，后果写在底下，再退回他站的地方。

var form := 1
var calm: TextureRect
var wild: TextureRect
var art := ""
var text: Control


static func of(duel: DuelScreen, p_form: int) -> Turning:
	var e := Turning.new()
	e.page = duel
	e.form = p_form
	e.art = duel.FORM_ART[p_form]
	e.long = 1.5
	e.cue = "turn_yang" if p_form > 0 else "turn_yin"
	return e


func _ready() -> void:
	super()
	wild = figure(art)
	calm = figure("hero_calm")
	stage.add_child(paint)
	paint.draw.connect(_paint)
	title(page.FORM_NAME[form], "BERSERK" if form > 0 else "PUPPET", Pal.side(form), 1640.0)
	text = caption(page.FORM_TEXT[form], Pal.BOLD, 40, Vector2(800, 950))


func pose(t: float) -> void:
	page.stage.modulate.a = 1.0 - ramp(t, 0.0, 0.1) + ramp(t, 1.3, 1.48)
	bars(t, 1.25, 1.45)
	write(t, 0.3, 1.36, 0.05)
	text.modulate.a = window(t, 0.46, 1.36, 0.1)
	var dark: float = key(t, [[0.0, 1.0], [0.16, 0.3], [1.2, 0.34], [1.5, 1.0]])
	lit(page.art, dark, dark, dark)
	zoom(key(t, [[0.0, 1.0], [0.24, 1.3], [1.2, 1.34], [1.5, 1.0]]), Vector2(760, 480))
	var at := Vector2(800, 470)
	for x in [[calm, EYE.hero_calm], [wild, EYE[art]]]:
		camera(x[0], page.hero, t, [[0.0, page.hero.tall, x[1], _home(x[0], x[1])], [0.24, 1900.0, x[1], at], [1.2, 1980.0, x[1], at]], 1.5)
		x[0].position += jolt(t, 0.16)
	calm.visible = t < 0.95
	lit(calm, key(t, [[0.0, 1.0], [0.3, 0.9], [0.5, 0.55]]), 1.0, 1.0)
	set_on(calm, {"ink": ramp(t, 0.34, 0.92)})
	wild.visible = t > 0.3
	near(wild, window(t, 0.3, 1.4, 0.05))
	var blaze: float = key(t, [[0.3, 0.6], [0.6, 1.7], [1.0, 1.0]])
	lit(wild, key(t, [[0.32, 0.0], [0.9, 1.0]]), blaze, blaze)
	set_on(wild, {"from": HEART[art], "reach": key(t, [[0.3, 0.02], [0.8, 0.9], [1.0, 1.6]])})
	paint.queue_redraw()


## 他此刻站在哪里：眼睛那一点落在画面的什么位置
func _home(n: TextureRect, eye: Vector2) -> Vector2:
	return page.hero.home + (eye - Vector2(0.5, 1.0)) * Vector2(page.hero.tall * n.texture.get_width() / n.texture.get_height(), page.hero.tall)


func _paint() -> void:
	var t := now
	var tone := Pal.YANG if form > 0 else Pal.YIN
	cracks(Vector2(800, 470), ramp(t, 0.2, 0.44), (1.0 - ramp(t, 0.75, 1.1)) * (1.0 + 1.6 * (1.0 - ramp(t, 0.24, 0.6))), tone, 1000.0, 11)
	var a := window(t, 0.45, 1.45, 0.2)
	if a > 0.0: sparks(t * 2.2 + 3.0, 60, Rect2(200, 300 if form < 0 else 620, 1250, 560), 520.0 if form > 0 else -420.0, Color(Color(2.6, 0.75, 0.35) if form > 0 else Color(1.3, 1.9, 2.3), 0.9 * a), 4.0)
