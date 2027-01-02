shader_type canvas_item;
// 一片由浓到淡的墨。浓处是实的，往外先渗成毛边，再拖出一层更淡的水
global uniform sampler2D bleed : repeat_enable, filter_linear;
uniform vec4 ink : source_color = vec4(0.043, 0.051, 0.071, 0.9);
uniform vec2 size = vec2(3120.0, 210.0);
uniform bool up = false;

void fragment() {
	float t = up ? 1.0 - UV.y : UV.y;
	vec2 p = UV * size;
	float n = texture(bleed, p / 620.0 + vec2(0.0, up ? 0.45 : 0.05)).r;
	float f = texture(bleed, p / 210.0).r;
	float s = t + (n * 0.75 + f * 0.25 - 0.5) * 0.85 * smoothstep(0.05, 0.45, t);
	float a = 0.72 * (1.0 - smoothstep(0.10, 0.72, s)) + 0.28 * (1.0 - smoothstep(0.55, 0.98, s));
	a = max(a, 1.0 - smoothstep(0.05, 0.35, t));
	a *= 1.0 - smoothstep(0.86, 1.0, t);
	COLOR = vec4(ink.rgb, a * ink.a);
}
