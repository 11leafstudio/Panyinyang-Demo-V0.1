shader_type canvas_item;
// 换页的墨：几滴墨落在湿纸上，各自洇开，连成一片。前头先走一圈淡水，浓墨跟在后面
global uniform sampler2D bleed : repeat_enable, filter_linear;
uniform vec4 ink : source_color = vec4(0.043, 0.051, 0.071, 1.0);
uniform float fill : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 p = UV * vec2(1.7778, 1.0);
	float n = texture(bleed, p * 0.55 + 0.1).r * 0.78 + texture(bleed, p * 1.9).r * 0.12 + UV.x * 0.10;
	float k = fill * 1.30 - n;
	float water = 0.45 * smoothstep(0.0, 0.16, k) + 0.12 * smoothstep(0.0, 0.03, k) * smoothstep(0.09, 0.03, k);
	COLOR = vec4(ink.rgb, max(water, smoothstep(0.10, 0.28, k)) * step(0.001, fill));
}
