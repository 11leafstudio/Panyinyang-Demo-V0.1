class_name GuaMark
extends Control
## 卦槽左边的卦象。放一张牌，添一爻：最左的槽是最下面那一爻。
## 三爻齐了，写出卦名和效果；只差一爻时，写出补阳牌、补阴牌各成什么卦。

const BOX := Vector2(214, 176)
const LINE := Vector2(92, 17)

var bits := [0, 0, 0]              ## 每一爻：1 阳，-1 阴，0 还空着
var word: Label
var text: RichTextLabel
var seal: TextureRect              ## 有卦签的卦，旁边盖一方“签”
var _ink := Pal.kit("line")
var _tw: Tween


func _ready() -> void:
	size = BOX
	pivot_offset = BOX / 2
	var wash := Pal.ink(self, "blot", Rect2(-106, -78, 420, 320), Color(Pal.INK, 0.72))
	wash.show_behind_parent = true
	word = Pal.label(self, "", Vector2(104, -18), 84, Pal.DISPLAY, Pal.FROST, 110, HORIZONTAL_ALIGNMENT_CENTER)
	text = Pal.rich(self, "", Vector2(-8, 82), 21, BOX.x + 16)
	seal = Pal.ink(self, "seal_sign", Rect2(176, 62, 30, 30), Pal.SEAL)
	for l in [word, text]: Pal.rim(l, 12)


## d 是这场对决。卦没成时 ahead 给出还差一张能成的两种
func show_duel(d) -> void:
	var v: Dictionary = d.preview()
	for i in 3: bits[i] = 0 if v.chips[i] == null else int(v.chips[i].p)
	var g: Dictionary = d.trigrams.get(v.gua, {})
	word.text = g.get("name", "")
	seal.visible = d.signs.has(v.gua)
	var lines: Array = []
	if v.gua != "":
		lines.append("[k]%s[/k]" % Words.gua(g, d.power(v.gua)).replace("，", "\n"))
		if v.glass != "": lines.append("镜中成[k]%s[/k]　%s" % [d.trigrams[v.glass].name, Words.gua(d.trigrams[v.glass], d.power(v.glass), "brief")])
	else:
		var to: Dictionary = d.ahead()
		for p in to:
			var more: String = d.glass(to[p])
			lines.append("%s成[k]%s[/k]　%s" % [Words.tone(p, "补" + Pal.side_name(p)), d.trigrams[to[p]].name, Words.gua(d.trigrams[to[p]], d.power(to[p]), "brief") if more == "" else "镜中成[k]%s[/k]" % d.trigrams[more].name])
		if lines.is_empty() and v.chips.count(null) == 3: lines = ["三张成卦，次序有别", "悬停此处，查阅八卦"]
	text.text = Words.fill("[center]%s[/center]" % "\n".join(lines))
	queue_redraw()


## 落定时成了卦，跳一下
func pop() -> void:
	if _tw: _tw.kill()
	_tw = create_tween()
	_tw.tween_property(self, "scale", Vector2.ONE, 0.5).from(Vector2.ONE * 1.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tw.parallel().tween_property(self, "modulate", Color.WHITE, 0.5).from(Color(2.2, 2.2, 2.2))


func _draw() -> void:
	for i in 3:
		var y := 66.0 - i * 30.0
		if bits[i] == 0:
			for k in 7: draw_line(Vector2(6 + k * 13, y), Vector2(12 + k * 13, y), Color(Pal.DIM, 0.45), 2.0)
			continue
		var c := Pal.side(bits[i])
		if bits[i] > 0: draw_texture_rect(_ink, Rect2(Vector2(0, y - LINE.y / 2), LINE), false, c)
		else:
			for x in [0.0, 0.57]: draw_texture_rect(_ink, Rect2(Vector2(LINE.x * x, y - LINE.y / 2), Vector2(LINE.x * 0.43, LINE.y)), false, c)
