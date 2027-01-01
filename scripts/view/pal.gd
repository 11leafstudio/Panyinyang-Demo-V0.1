class_name Pal
extends RefCounted
## 四色规范、三级字体和常用小件。改颜色、改字体只动这里。

const INK := Color("0b0d12")
const FROST := Color("e8ecef")
const DIM := Color("9aa5b4")
const YANG := Color("e61e2a")
const YANG_TEXT := Color("ff3b47")     ## 小字号的阳系词条提亮
const YIN := Color("8ecae6")
const PAPER_INK := Color("23201c")     ## 宣纸上的墨字

const DISPLAY := preload("res://assets/fonts/YYSerif-Heavy.ttf")   ## 展示大字：章节名、匾额、印章
const SERIF := preload("res://assets/fonts/YYSerif-Medium.ttf")    ## 案卷：口供、残卷
const UI := preload("res://assets/fonts/ui.tres")                  ## 界面与正文
const BOLD := preload("res://assets/fonts/ui_bold.tres")
const NUM := preload("res://assets/fonts/num.tres")                ## 等宽数字

const NOISE := preload("res://assets/06_Godot_VFX_and_Slicing/ink_noise.webp")


static func tex(name: String) -> Texture2D:
	return load("res://assets/atlas/%s.tres" % name)


static func side(p: int) -> Color:
	return YANG_TEXT if p > 0 else (YIN if p < 0 else FROST)


static func side_name(p: int) -> String:
	return "阳" if p > 0 else ("阴" if p < 0 else "无")


static func label(parent: Node, text: String, pos: Vector2, size: int, font: Font = UI, color := FROST, width := 0.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = align
	if width > 0.0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = width
		l.size = Vector2(width, 0)
	parent.add_child(l)
	l.text = text        # 最后才填字：先填的话，宽度会被整行字撑开，就不换行了
	return l


## 带颜色和粗体的规则文字。记号见 Words.fill。
static func rich(parent: Node, text: String, pos: Vector2, size: int, width: float, color := FROST) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.position = pos
	r.custom_minimum_size.x = width
	r.size = Vector2(width, 0)
	r.add_theme_font_override("normal_font", UI)
	r.add_theme_font_override("bold_font", BOLD)
	r.add_theme_font_size_override("normal_font_size", size)
	r.add_theme_font_size_override("bold_font_size", size)
	r.add_theme_color_override("default_color", color)
	r.add_theme_constant_override("line_separation", roundi(size * 0.28))
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	r.text = Words.fill(text)
	return r


## 竖排短签。只给 2 到 4 个字的招牌用，正文一律横排。
static func plaque(parent: Node, text: String, pos: Vector2, size: int, color := FROST) -> Label:
	var l := label(parent, "\n".join(text.split("")), pos, size, DISPLAY, color)
	l.add_theme_constant_override("line_spacing", -size / 5)
	return l


## 压在立绘或场景上的字：加一圈墨边。
static func rim(l: Control, px := 12) -> Control:
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", px)
	return l


static func pic(parent: Node, texture: Texture2D, rect: Rect2, mode := TextureRect.STRETCH_KEEP_ASPECT_CENTERED) -> TextureRect:
	var t := TextureRect.new()
	t.texture = texture
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = mode
	t.position = rect.position
	t.size = rect.size
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t


static func panel(parent: Node, name: String, rect: Rect2, margin := 46, k := 1.0) -> NinePatchRect:
	var n := NinePatchRect.new()
	n.texture = tex(name)
	n.patch_margin_left = margin
	n.patch_margin_right = margin
	n.patch_margin_top = margin
	n.patch_margin_bottom = margin
	n.position = rect.position
	n.size = rect.size / k
	n.scale = Vector2.ONE * k
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(n)
	return n


## 三态按钮：常态玄墨，悬停朱砂，按下寒银。
static func button(parent: Node, text: String, rect: Rect2, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.position = rect.position
	b.size = rect.size
	b.add_theme_font_override("font", BOLD)
	b.add_theme_font_size_override("font_size", 26)
	for s in {"normal": "btn_normal", "hover": "btn_yang", "pressed": "btn_yin", "disabled": "btn_normal", "focus": ""}.keys():
		var sb: StyleBox
		if s == "focus": sb = StyleBoxEmpty.new()
		else:
			sb = StyleBoxTexture.new()
			sb.texture = tex({"normal": "btn_normal", "hover": "btn_yang", "pressed": "btn_yin", "disabled": "btn_normal"}[s])
			sb.texture_margin_left = 48
			sb.texture_margin_right = 48
			sb.texture_margin_top = 20
			sb.texture_margin_bottom = 20
			if s == "disabled": sb.modulate_color = Color(1, 1, 1, 0.4)
		b.add_theme_stylebox_override(s, sb)
	b.add_theme_color_override("font_color", FROST)
	b.add_theme_color_override("font_hover_color", FROST)
	b.add_theme_color_override("font_pressed_color", INK)
	b.add_theme_color_override("font_disabled_color", Color(DIM, 0.5))
	b.pressed.connect(action)
	parent.add_child(b)
	return b


static func add_material() -> CanvasItemMaterial:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return m


static func shader(path: String, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	for k in params: m.set_shader_parameter(k, params[k])
	return m


static func dark(parent: Node, a: float) -> ColorRect:
	var c := ColorRect.new()
	c.color = Color(INK, a)
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	return c


static func uniform(v: float, m: ShaderMaterial, name: String) -> void:
	m.set_shader_parameter(name, v)
