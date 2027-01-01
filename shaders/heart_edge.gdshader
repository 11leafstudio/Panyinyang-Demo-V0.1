shader_type canvas_item;
// 心劫越偏，屏幕边缘越重：阳是红噪点，阴是银冰霜
uniform sampler2D noise : repeat_enable, filter_linear;
uniform float lean : hint_range(-1.0, 1.0) = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float k = abs(lean);
	float edge = smoothstep(1.35 - k * 0.5, 1.75 - k * 0.35, length(p * vec2(0.95, 1.05)) + 0.0);
	float grain = texture(noise, UV * vec2(3.2, 1.8) + (lean > 0.0 ? vec2(floor(TIME * 9.0) * 0.37, floor(TIME * 7.0) * 0.21) : vec2(0.0))).r;
	float frost = smoothstep(0.25, 0.8, texture(noise, UV * vec2(1.6, 0.9)).r);
	vec3 c = lean > 0.0 ? vec3(0.9, 0.1, 0.13) : vec3(0.56, 0.79, 0.9);
	float a = edge * k * (lean > 0.0 ? 0.35 + 0.55 * grain : 0.25 + 0.6 * frost);
	COLOR = vec4(c, a * 0.9);
}
