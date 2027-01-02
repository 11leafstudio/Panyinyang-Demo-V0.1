class_name LabScreen
extends Screen
## 动作台：挑一个角色，把每个动作单独看一遍；也从这里去看演出、听声音、试牌、试案，或者先开启全部更次与终卷。给制作人验收用。

const WHO := [["hero_calm", "织墨行者", 590, 1, 0], ["inkmite", "墨蛉", 380, 1, 0], ["hound", "墨影机械犬", 400, 1, 0], ["censer", "焚香机灯", 470, 1, 90],
	["swarm", "墨蛉群", 520, 1, 0], ["umbrella", "墨伞卫", 560, -1, 0], ["talisman", "符纸数据灵", 560, -1, 30], ["cauldron", "赤鼎力士", 650, 1, 0], ["froststring", "霜弦", 640, -1, 0], ["wuchang", "无常机傀", 690, 1, 20]]

const CUE := {"enter": "swap", "attack": "slash", "cast": "taiji", "hit": "hurt", "press": "press", "die": "win", "yang": "turn_yang", "yin": "turn_yin"}

var who: Actor
var index := 0
var label_name: Label
var busy := false


func build() -> void:
	at_place(Place.BRIDGE, 0.15)
	label_name = Pal.label(stage, "", Vector2(0, 30), 56, Pal.DISPLAY, Pal.FROST, 1920, HORIZONTAL_ALIGNMENT_CENTER)
	var acts := {"入场": "enter", "出招": "attack", "运功": "cast", "受击": "hit", "施压": "press", "退场": "die", "入魔": "yang", "化傀": "yin"}
	var i := 0
	for a in acts:
		Pal.button(stage, a, Rect2(150 + (i % 4) * 272, 920 + (i / 4) * 74, 250, 62), play.bind(acts[a]))
		i += 1
	Pal.button(stage, "换一个", Rect2(1262, 920, 162, 62), func(): show_actor((index + 1) % WHO.size()))
	Pal.button(stage, "演出", Rect2(1444, 920, 162, 62), func(): done.emit("reel"))
	Pal.button(stage, "试牌", Rect2(1626, 920, 162, 62), func(): done.emit("cards"))
	Pal.button(stage, "试案", Rect2(1262, 994, 162, 62), func(): done.emit("guests"))
	Pal.button(stage, "听声", Rect2(1444, 994, 162, 62), func(): done.emit("sound"))
	Pal.button(stage, "回到封面", Rect2(1626, 994, 162, 62), func(): done.emit("title"))
	var all := Pal.button(stage, "全部开启", Rect2(1540, 40, 220, 62), func(): pass)
	all.mark(main.peek)
	all.pressed.connect(func(): main.peek = not main.peek; all.mark(main.peek))
	Pal.label(stage, "五更与终卷，开卷时都可以选。\n只在这次打开时有效。", Vector2(1400, 116), 22, Pal.UI, Pal.DIM, 360, HORIZONTAL_ALIGNMENT_RIGHT)
	show_actor(0)


func show_actor(i: int) -> void:
	if busy: return
	index = i
	if who: who.queue_free()
	var w: Array = WHO[i]
	who = preload("res://scenes/actor.tscn").instantiate()
	who.position = Vector2(700 if i == 0 else 1220, 872)
	stage.add_child(who)
	who.setup(load("res://assets/02_Characters_and_Enemies/%s.webp" % w[0]), w[2], 1 if i == 0 else -1, w[3], w[4])
	label_name.text = w[1]


func play(act: String) -> void:
	if busy: return
	busy = true
	if index == 0 or act not in ["yang", "yin"]: Sound.play(CUE[act])
	else: Sound.play("swap")
	var at := who.position + Vector2(who.face * 420, -who.tall * 0.5)
	match act:
		"attack":
			who.struck.connect(func(): vfx("slash" if who.pol > 0 else "crescent", at, 760); shake(12), CONNECT_ONE_SHOT)
			await who.attack()
		"cast":
			who.struck.connect(func(): vfx("array", who.position + Vector2(0, -who.tall * 0.5), 820, 0.0, Color(1.3, 1.3, 1.3), 0.8), CONNECT_ONE_SHOT)
			await who.cast()
		"hit":
			vfx("burst", who.position + Vector2(0, -who.tall * 0.5), 560)
			await who.hit()
		"die":
			await who.die()
			await wait(0.5)
			who.revive()
		"yang", "yin":
			if index == 0:
				var p := 1 if act == "yang" else -1
				vfx("burst", who.position + Vector2(0, -300), 760, 0.0, Pal.side(p) * 1.5, 0.6)
				await who.transform_to(load("res://assets/02_Characters_and_Enemies/hero_%s.webp" % act), p)
			else: who.swap_side(1 if act == "yang" else -1)
		_: await who.call(act)
	busy = false
