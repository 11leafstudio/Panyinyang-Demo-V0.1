shader_type canvas_item;
// 一片由浓到淡的墨，边缘被笔毛和噪点打散
uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec4 ink : source_color = vec4(0.043, 0.051, 0.071, 0.9);
uniform bool up = false;

void fragment() {
	float t = up ? 1.0 - UV.y : UV.y;
	float n = texture(noise, vec2(UV.x * 1.3, UV.y * 0.16)).r * 0.6 + texture(noise, vec2(UV.x * 3.1, UV.y * 0.5) + 0.3).r * 0.4;
	float a = 1.0 - smoothstep(0.15, 1.0, t + (n - 0.5) * 0.42 * smoothstep(0.1, 0.5, t));
	COLOR = vec4(ink.rgb, a * ink.a);
}
