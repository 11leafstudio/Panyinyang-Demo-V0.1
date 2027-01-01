class_name SignView
extends CardView
## 一支卦签：宣纸裁的长条，上半截浸过朱砂，写着卦象和卦名。和牌摆在一起挑，用法也一样。


static func cut(g: Dictionary) -> SignView:
	var v := SignView.new()
	v.id = g.id
	v.draggable = false
	v.small = true                  # 不画牌上的角标和名字底线
	v.size = BOX
	v.pivot_offset = BOX / 2
	var slip := Pal.paper(v, Rect2(64, 0, 142, BOX.y), 5.0)
	slip.show_behind_parent = true
	slip.material.set_shader_parameter("dyed", 128.0)
	Hairline.trigram(v, Rect2(92, 34, 86, 66), GuaTable.bits(g.lines), Color("f3ead8"))
	Pal.label(v, g.name, Vector2(35, 120), 124, Pal.DISPLAY, Pal.PAPER_INK, 200, HORIZONTAL_ALIGNMENT_CENTER)
	Pal.label(v, g.name + "为" + g.image, Vector2(35, 262), 24, Pal.SERIF, Pal.PAPER_INK, 200, HORIZONTAL_ALIGNMENT_CENTER)
	Pal.ink(v, "seal_sign", Rect2(114, 308, 42, 42), Pal.SEAL)
	v.mouse_entered.connect(v._lift.bind(true))
	v.mouse_exited.connect(v._lift.bind(false))
	return v


func _lift(on: bool) -> void:
	if locked: return
	if _tw: _tw.kill()
	_tw = create_tween().set_parallel()
	_tw.tween_property(self, "position", home + Vector2(0, -8 if on else 0), 0.14)
	_tw.tween_property(self, "scale", Vector2.ONE * rest_scale * (1.05 if on else 1.0), 0.14)
