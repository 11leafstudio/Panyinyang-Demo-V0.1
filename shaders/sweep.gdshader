shader_type canvas_item;
// 一笔从左往右扫出来。fill 从 0 到 1，笔锋是毛的。
uniform sampler2D noise : repeat_enable, filter_linear;
uniform float fill : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float n = texture(noise, vec2(UV.x * 0.15, UV.y * 0.9)).r;
	COLOR.a *= smoothstep(0.0, 0.05, fill * 1.35 - UV.x - n * 0.3);
}
