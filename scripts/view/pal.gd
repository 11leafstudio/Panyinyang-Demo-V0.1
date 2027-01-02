class_name Pal
extends RefCounted
## 四色规范、三级字体和常用小件。改颜色、改字体只动这里。
## 界面只有五样东西：墨（笔触和说明牌）、纸（证物和案卷）、线（角标和刻度）、光（朱砂和寒银，只给要紧处）、印（落定、盖印）。

const INK := Color("0b0d12")
const FROST := Color("e8ecef")
const DIM := Color("9aa5b4")
const YANG := Color("e61e2a")
const YANG_TEXT := Color("ff3b47")     ## 小字号的阳系词条提亮
const YIN := Color("8ecae6")
const SEAL := Color("c8242b")          ## 印泥
const PAPER_INK := Color("23201c")     ## 宣纸上的墨字

const DISPLAY := preload("res://assets/fonts/display.tres")        ## 招牌大字：毛笔行书，2 到 6 个字
const HEAD := preload("res://assets/fonts/head.tres")              ## 小标题、名字：宋体，字距略松
const SERIF := preload("res://assets/fonts/YYSerif-Medium.ttf")    ## 案卷：口供、残卷
const UI := preload("res://assets/fonts/ui.tres")                  ## 界面与正文：仿宋，略加粗，暗底小字也看得清
const BOLD := preload("res://assets/fonts/ui_bold.tres")           ## 正文里的关键词
const NUM := preload("res://assets/fonts/num.tres")                ## 等宽数字
const TECH := preload("res://assets/fonts/tech.tres")              ## 英文小标，只作装饰

const NOISE := preload("res://assets/06_Godot_VFX_and_Slicing/ink_noise.webp")
const KIT := "res://assets/07_Ink_Kit/%s.webp"


static func tex(name: String) -> Texture2D:
	return load("res://assets/atlas/%s.tres" % name)


static func kit(name: String) -> Texture2D:
	return load(KIT % name)


static func side(p: int) -> Color:
	return YANG_TEXT if p > 0 else (YIN if p < 0 else FROST)


static func side_name(p: int) -> String:
	return "阳" if p > 0 else ("阴" if p < 0 else "无")


# ---------- 字 ----------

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


## 竖排短签：一笔竖着的墨，压 2 到 4 个字。只给招牌用，正文一律横排。
static func plaque(parent: Node, text: String, mid: Vector2, size: int, color := FROST) -> Label:
	var tall := size * (text.length() * 0.92 + 1.1)
	var back := ink(parent, "stroke_s", Rect2(mid - Vector2(tall, size * 1.9) / 2.0, Vector2(tall * 1.12, size * 1.9)), INK)
	back.pivot_offset = Vector2(tall, size * 1.9) / 2.0
	back.rotation = PI / 2
	var l := label(parent, "\n".join(text.split("")), mid - Vector2(size, 0), size, DISPLAY, color, size * 2.0, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_constant_override("line_spacing", -size * 9 / 20)
	l.position.y = mid.y - l.get_minimum_size().y / 2.0
	return l


## 大字旁边的英文小标。
static func sub(parent: Node, text: String, pos: Vector2, color := DIM, width := 0.0, align := HORIZONTAL_ALIGNMENT_LEFT, px := 16) -> Label:
	var l := label(parent, text, pos, px, TECH, Color(color, 0.75), width, align)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	return l


## 压在立绘或场景上的字：底下晕开一圈淡墨。
static func rim(l: Control, px := 10) -> Control:
	l.add_theme_color_override("font_outline_color", Color(INK, 0.5))
	l.add_theme_constant_override("outline_size", px)
	return l


# ---------- 墨、纸、线 ----------

static func pic(parent: Node, texture: Texture2D, rect: Rect2, mode := TextureRect.STRETCH_KEEP_ASPECT_CENTERED) -> TextureRect:
	var t := TextureRect.new()
	t.texture = texture
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = mode
	t.position = rect.position
	t.size = rect.size
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t


## 染了色的墨件：笔触、圆相、墨点、方印
static func ink(parent: Node, name: String, rect: Rect2, color: Color) -> TextureRect:
	var t := pic(parent, kit(name), rect, TextureRect.STRETCH_SCALE)
	t.modulate = color
	return t


## 墨色说明牌。rect 是压字的范围，起笔和飞白会再往外伸一点。
static func slab(parent: Node, rect: Rect2, a := 0.98) -> NinePatchRect:
	var k := clampf(rect.size.y / 260.0, 0.42, 0.8)
	var n := NinePatchRect.new()
	n.texture = kit("slab")
	n.patch_margin_left = 60
	n.patch_margin_right = 200
	n.patch_margin_top = 56
	n.patch_margin_bottom = 56
	var out := rect.grow_individual(34 * k, 30 * k, 150 * k, 30 * k)
	n.position = out.position
	n.size = out.size / k
	n.scale = Vector2.ONE * k
	n.modulate = Color(INK, a)
	n.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(n)
	return n


## 宣纸：四边是撕开的毛边。
static func paper(parent: Node, rect: Rect2, rough := 8.0) -> ColorRect:
	var c := ColorRect.new()
	c.position = rect.position
	c.size = rect.size
	c.material = shader("res://shaders/paper.gdshader", {"paper": kit("paper"), "noise": NOISE, "size": rect.size, "rough": rough, "seed": fposmod(rect.position.x * 0.13 + rect.position.y * 0.29, 1.0)})
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	return c


## 横贯画面的一片淡墨，上下两头用来压字。from 到 to 由浓到淡。
static func wash(parent: Node, rect: Rect2, a: float, up := false) -> ColorRect:
	var c := ColorRect.new()
	c.position = rect.position
	c.size = rect.size
	c.material = shader("res://shaders/wash.gdshader", {"size": rect.size, "ink": Color(INK, a), "up": up})
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	return c


## 晕染：整张画面浸一层水。盖在场景上、界面下，镜头和光怎么动都由它来洇
static func soak(parent: Node) -> ColorRect:
	var c := ColorRect.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.material = shader("res://shaders/soak.gdshader", {"lin": RenderingServer.get_current_rendering_method() != "gl_compatibility"})
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	return c


static func button(parent: Node, text: String, rect: Rect2, action: Callable, px := 28) -> InkButton:
	var b := InkButton.new()
	b.text = text
	b.position = rect.position
	b.size = rect.size
	b.add_theme_font_size_override("font_size", px)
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


## 压暗一层墨。网页版的混色方式不同，同一个数会黑得多，折算到和本地版一样深
static func dark(parent: Node, a: float) -> ColorRect:
	if RenderingServer.get_current_rendering_method() == "gl_compatibility": a = 1.0 - pow(1.0 - a, 0.6)
	var c := ColorRect.new()
	c.color = Color(INK, a)
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	return c


static func uniform(v: float, m: ShaderMaterial, name: String) -> void:
	m.set_shader_parameter(name, v)
