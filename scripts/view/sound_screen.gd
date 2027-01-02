class_name SoundScreen
extends Screen
## 听声：把每一样声音单独放一遍，写明它什么时候响。给制作人验收用。环境声点一下放出来，再点一下收掉。

const LOOPS := ["rain", "roof", "river", "wind"]
const ROW := 8                     ## 一行放几颗钮

var note: Label
var loops := {}                    ## 环境声的钮


func build() -> void:
	backdrop(load("res://assets/04_Detective_and_Tabletop/scroll_map.webp"), 0.95)
	air = []
	Pal.label(stage, "听声", Vector2(84, 4), 104, Pal.DISPLAY)
	note = Pal.label(stage, "点选一样，单独放一遍。觉得哪一样不对，记下名字告诉我，那一样重做。", Vector2(312, 54), 30, Pal.HEAD)
	var y := 190.0
	var group := ""
	var i := 0
	for s in Sound.all().values():
		if s.group != group:
			if group != "": y += 104
			group = s.group
			i = 0
			Pal.label(stage, group, Vector2(84, y), 46, Pal.DISPLAY)
		elif i % ROW == 0: y += 78
		var b := Pal.button(stage, s.name, Rect2(300 + (i % ROW) * 196, y, 180, 60), hear.bind(s.id), 24)
		b.cue = ""
		if s.id in LOOPS: loops[s.id] = b
		i += 1
	VolumeBar.make(stage, main, Vector2(84, 996))
	Pal.button(stage, "返回动作台", Rect2(790, 986, 340, 64), func(): done.emit(null))


func hear(id: String) -> void:
	var s: Dictionary = Sound.all()[id]
	note.text = "%s：%s。" % [s.name, s.when]
	if loops.has(id):
		air = [] if air == [id] else [id]
		for k in loops: loops[k].mark(air == [k])
		Sound.air(air)
		return
	match id:
		"clapper": Sound.beat(3)
		"gua": Sound.gua("101")
		"shatter": Sound.shatter(3)
		_: Sound.play(id)
