class_name Actor
extends Node2D
## 一张静态立绘，靠补间和着色器动起来。脚底是原点。
## 动作：待机呼吸、入场、蓄力出招、运功、受击、施压示威、变身、退场。

const SHADER := preload("res://shaders/actor.gdshader")

var face := 1                       ## 1 朝右，-1 朝左
var pol := 1
var home := Vector2.ZERO
var tall := 560.0
var lift := 0.0
var mat := ShaderMaterial.new()

@onready var body: Node2D = $Body
@onready var sprite: Sprite2D = $Body/Sprite
@onready var shadow: Sprite2D = $Shadow
@onready var motes: GPUParticles2D = $Motes

var _breath: Tween


func setup(texture: Texture2D, height: float, facing: int, p_pol: int, float_up := 0.0) -> void:
	face = facing
	pol = p_pol
	tall = height
	lift = float_up
	home = position
	mat.shader = SHADER
	mat.set_shader_parameter("dissolve_noise", Pal.NOISE)
	for k in ["dissolve_amount", "glitch_strength", "flash"]: mat.set_shader_parameter(k, 0.0)
	sprite.material = mat
	_wear(texture)
	_tint()
	breathe()


func _wear(texture: Texture2D) -> void:
	sprite.texture = texture
	var k := tall / texture.get_height()
	sprite.scale = Vector2(k, k)
	sprite.position = Vector2(0, -tall / 2 - lift)
	mat.set_shader_parameter("box", texture.get_size() * k)
	shadow.scale = Vector2(texture.get_width() * k / 400.0 * 0.95, 0.16)
	motes.position.y = -tall * 0.35 - lift


func _tint() -> void:
	mat.set_shader_parameter("edge_color", Pal.YANG if pol > 0 else Pal.YIN)
	motes.modulate = (Pal.YANG if pol > 0 else Pal.YIN) * 1.5


func breathe() -> void:
	if _breath: _breath.kill()
	_breath = create_tween().set_loops()
	_breath.tween_property(body, "scale:y", 1.02, 1.5).set_trans(Tween.TRANS_SINE)
	if lift > 0.0: _breath.parallel().tween_property(body, "position:y", -14.0, 1.5).set_trans(Tween.TRANS_SINE)
	_breath.tween_property(body, "scale:y", 1.0, 1.5).set_trans(Tween.TRANS_SINE)
	if lift > 0.0: _breath.parallel().tween_property(body, "position:y", 0.0, 1.5).set_trans(Tween.TRANS_SINE)


func _rest() -> void:
	_breath.kill()
	body.scale = Vector2.ONE


func enter() -> void:
	position = home - Vector2(face * 260, 0)
	modulate.a = 0.0
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "position", home, 0.55).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate:a", 1.0, 0.25)
	await tw.finished


## 后坐、前冲、留残影。冲到位时发出 struck，画面在那一刻出刀光。
signal struck

func attack(reach := 330.0) -> void:
	_rest()
	var tw := create_tween()
	tw.tween_property(self, "position", home - Vector2(face * 54, 0), 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(body, "skew", face * 0.13, 0.18)
	tw.parallel().tween_property(body, "scale", Vector2(0.95, 1.05), 0.18)
	tw.tween_callback(_ghosts.bind(reach))
	tw.tween_property(self, "position", home + Vector2(face * reach, 0), 0.1).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(body, "skew", -face * 0.2, 0.1)
	tw.parallel().tween_property(body, "scale", Vector2(1.12, 0.93), 0.1)
	tw.tween_callback(struck.emit)
	tw.tween_interval(0.13)
	tw.tween_property(self, "position", home, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(body, "skew", 0.0, 0.25)
	tw.parallel().tween_property(body, "scale", Vector2.ONE, 0.25)
	await tw.finished
	breathe()


func _ghosts(reach: float) -> void:
	for i in 4:
		var g := Sprite2D.new()
		g.texture = sprite.texture
		g.scale = sprite.scale * 1.02
		g.modulate = Color((Pal.YANG if pol > 0 else Pal.YIN) * 1.2, 0.34 - i * 0.05)
		g.position = position + sprite.position + Vector2(face * reach * i / 4.0, 0)
		g.z_index = -1
		get_parent().add_child(g)
		var tw := g.create_tween()
		tw.tween_property(g, "modulate:a", 0.0, 0.3).set_delay(i * 0.04)
		tw.tween_callback(g.queue_free)


## 原地运功：下沉，再提气。太极用。
func cast() -> void:
	_rest()
	var tw := create_tween()
	tw.tween_property(body, "scale", Vector2(1.06, 0.93), 0.2).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_method(Pal.uniform.bind(mat, "flash"), mat.get_shader_parameter("flash"), 0.25, 0.2)
	tw.tween_property(body, "scale", Vector2(0.97, 1.06), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(body, "position:y", -22.0, 0.14)
	tw.tween_callback(struck.emit)
	tw.tween_property(body, "scale", Vector2.ONE, 0.25)
	tw.parallel().tween_property(body, "position:y", 0.0, 0.25).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_method(Pal.uniform.bind(mat, "flash"), 0.25, 0.0, 0.25)
	await tw.finished
	breathe()


func hit(power := 1.0) -> void:
	_rest()
	mat.set_shader_parameter("flash", 0.85)
	mat.set_shader_parameter("glitch_strength", 0.035 * power)
	var tw := create_tween()
	tw.tween_property(self, "position", home - Vector2(face * 70 * power, 0), 0.07).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(body, "skew", face * 0.14 * power, 0.07)
	tw.parallel().tween_method(Pal.uniform.bind(mat, "flash"), mat.get_shader_parameter("flash"), 0.0, 0.16)
	tw.tween_property(self, "position", home, 0.38).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(body, "skew", 0.0, 0.3)
	tw.parallel().tween_method(Pal.uniform.bind(mat, "glitch_strength"), mat.get_shader_parameter("glitch_strength"), 0.0, 0.34)
	await tw.finished
	breathe()


## 敌方施压时的示威。
func press() -> void:
	_rest()
	var tw := create_tween()
	tw.tween_property(body, "position:y", -30.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(body, "scale", Vector2(0.97, 1.04), 0.12)
	tw.tween_property(body, "position:y", 0.0, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(body, "scale", Vector2(1.05, 0.95), 0.05)
	tw.tween_property(body, "scale", Vector2.ONE, 0.16)
	await tw.finished
	breathe()


## 换一张立绘：旧的烧掉，新的从噪声里长出来。
func transform_to(texture: Texture2D, p_pol: int, calm := false) -> void:
	_rest()
	pol = p_pol
	_tint()
	var tw := create_tween()
	tw.tween_method(Pal.uniform.bind(mat, "glitch_strength"), mat.get_shader_parameter("glitch_strength"), 0.03, 0.15)
	tw.tween_method(Pal.uniform.bind(mat, "dissolve_amount"), mat.get_shader_parameter("dissolve_amount"), 1.0, 0.45)
	tw.tween_callback(_wear.bind(texture))
	tw.tween_method(Pal.uniform.bind(mat, "dissolve_amount"), 1.0, 0.0, 0.5)
	tw.parallel().tween_method(Pal.uniform.bind(mat, "glitch_strength"), 0.03, 0.0 if calm else 0.004, 0.5)
	tw.parallel().tween_property(body, "scale", Vector2(1.07, 1.07), 0.25)
	tw.tween_property(body, "scale", Vector2.ONE, 0.2)
	await tw.finished
	breathe()


## 当场换一张立绘，不带过场：过场另有人演
func become(texture: Texture2D, p_pol: int) -> void:
	pol = p_pol
	_tint()
	_wear(texture)
	mat.set_shader_parameter("glitch_strength", 0.004)


## 换面不换人（无常）：只变颜色，闪一下。
func swap_side(p_pol: int) -> void:
	pol = p_pol
	_tint()
	mat.set_shader_parameter("flash", 0.7)
	create_tween().tween_method(Pal.uniform.bind(mat, "flash"), mat.get_shader_parameter("flash"), 0.0, 0.4)


func die() -> void:
	_rest()
	motes.amount_ratio = 1.0
	mat.set_shader_parameter("edge_width", 0.12)
	var tw := create_tween()
	tw.tween_method(Pal.uniform.bind(mat, "glitch_strength"), mat.get_shader_parameter("glitch_strength"), 0.05, 0.25)
	tw.tween_method(Pal.uniform.bind(mat, "dissolve_amount"), mat.get_shader_parameter("dissolve_amount"), 1.0, 1.0)
	tw.parallel().tween_property(body, "position:y", -36.0, 1.0)
	tw.parallel().tween_property(shadow, "modulate:a", 0.0, 0.8)
	await tw.finished
	motes.emitting = false


func revive() -> void:
	mat.set_shader_parameter("dissolve_amount", 0.0)
	mat.set_shader_parameter("glitch_strength", 0.0)
	mat.set_shader_parameter("edge_width", 0.06)
	body.position = Vector2.ZERO
	shadow.modulate.a = 1.0
	motes.emitting = true
	breathe()
