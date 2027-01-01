shader_type canvas_item;
// 换页的墨：从左往右洇满，边上带碎像素
uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec4 ink : source_color = vec4(0.043, 0.051, 0.071, 1.0);
uniform float fill : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float n = texture(noise, UV * vec2(1.6, 0.9)).r * 0.55 + texture(noise, vec2(UV.x * 0.3, UV.y * 2.4)).r * 0.25 + UV.x * 0.2;
	COLOR = vec4(ink.rgb, smoothstep(0.0, 0.06, fill * 1.12 - n) * step(0.001, fill));
}
