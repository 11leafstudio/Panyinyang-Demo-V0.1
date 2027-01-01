class_name BalanceScale
extends Node2D
## 阴阳天平。只转横梁；两个托盘由 RemoteTransform2D 带着走，不跟着转，所以永远竖直。

const MAX_DEG := 18.0

@onready var beam: Node2D = $Beam
@onready var pans := {1: $PanYang, -1: $PanYin}
@onready var piles := {1: $PanYang/Pile, -1: $PanYin/Pile}

var _tw: Tween


## lean：-1 到 1，正数左盘（阳）沉。
func lean_to(lean: float, time := 0.55) -> void:
	if _tw: _tw.kill()
	_tw = create_tween()
	_tw.tween_property(beam, "rotation_degrees", -MAX_DEG * clampf(lean, -1.0, 1.0), time).set_trans(Tween.TRANS_ELASTIC if time > 0.3 else Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)


## 一边砸到底：先回弹一点，再压死。
func slam(side: int) -> void:
	if _tw: _tw.kill()
	_tw = create_tween()
	_tw.tween_property(beam, "rotation_degrees", side * 5.0, 0.14)
	_tw.tween_property(beam, "rotation_degrees", -side * MAX_DEG, 0.12).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	_tw.tween_property(beam, "rotation_degrees", -side * (MAX_DEG - 4.0), 0.07)
	_tw.tween_property(beam, "rotation_degrees", -side * MAX_DEG, 0.07)
	await _tw.finished


## 某个托盘在这个倾斜下停在哪，引导层用来打光。
func pan_rect(side: int, lean: float) -> Rect2:
	var hook: Node2D = $Beam/HookYang if side > 0 else $Beam/HookYin
	var at := hook.position.rotated(deg_to_rad(-MAX_DEG * clampf(lean, -1.0, 1.0)))
	return Rect2(position + (at + Vector2(-108, 128)) * scale, Vector2(216, 190) * scale)


## chips = [{"p", "w", "tag"}]。tag 是“敌”或“余势”，自己这回合出的留空。
func fill(chips: Array) -> void:
	for p in piles:
		var mine := chips.filter(func(c): return c.p == p and c.w > 0)
		var pile: Node2D = piles[p]
		for c in pile.get_children(): c.queue_free()
		var gap := minf(50.0, 190.0 / maxi(mine.size(), 1))
		for i in mine.size():
			var s := Sprite2D.new()
			s.texture = Pal.tex("hex_%s%d" % ["yang" if p > 0 else "yin", clampi(mine[i].w, 1, 3)])
			var k := 0.40 + 0.035 * mini(mine[i].w, 6)
			s.scale = Vector2.ONE * k
			s.position = Vector2((i - (mine.size() - 1) / 2.0) * gap, -38 - (16 if i % 2 else 0))
			s.modulate = Color(0.62, 0.62, 0.68) if mine[i].tag != "" else Color(1.12, 1.12, 1.12)
			pile.add_child(s)
			var l := Pal.label(s, str(mine[i].w), Vector2(-77, -48), 76, Pal.NUM, Color.WHITE, 154, HORIZONTAL_ALIGNMENT_CENTER)
			l.add_theme_color_override("font_outline_color", Pal.INK)
			l.add_theme_constant_override("outline_size", 30)
			if mine[i].tag != "":
				var tag := Pal.label(s, mine[i].tag, Vector2(-97, -142), 48, Pal.BOLD, Pal.FROST, 194, HORIZONTAL_ALIGNMENT_CENTER)
				tag.add_theme_color_override("font_outline_color", Pal.INK)
				tag.add_theme_constant_override("outline_size", 22)


func drop(p: int) -> void:
	var pile: Node2D = piles[p]
	pile.position.y = 180.0
	create_tween().tween_property(pile, "position:y", 249.0, 0.3).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
