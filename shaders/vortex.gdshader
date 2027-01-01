shader_type canvas_item;
render_mode blend_add;
// 双扉门内的漩涡：极坐标旋转
uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec4 tint : source_color = vec4(0.9, 0.12, 0.16, 1.0);
uniform float gain = 0.8;
uniform float spin = 0.25;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x) / TAU;
	float n = texture(noise, vec2(a + r * 0.55 - TIME * spin * 0.3, r * 0.5 - TIME * spin)).r;
	float m = texture(noise, vec2(a * 2.0 + r * 0.8 - TIME * spin * 0.5, r * 0.9 + 0.37)).r;
	float mask = smoothstep(1.0, 0.86, r) * smoothstep(0.1, 0.7, r);
	COLOR = vec4(tint.rgb * smoothstep(0.35, 0.95, n * 0.7 + m * 0.5) * mask * gain, 1.0);
}
