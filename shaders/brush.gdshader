shader_type canvas_item;
// 一个字照笔顺写出来。strokes 里亮度是这一点写到第几成，透明度是字形。
// 刚写下的地方墨还湿着，最黑；干了淡一点，一个字越写到后面墨越少，也越淡。
uniform sampler2D strokes : filter_linear;
uniform vec4 cell = vec4(0.0, 0.0, 1.0, 1.0);        // 在图上的哪一格
uniform vec4 ink : source_color = vec4(0.14, 0.13, 0.11, 1.0);
uniform float now = 1.0;
uniform float wet = 0.0;

void fragment() {
	vec4 g = texture(strokes, cell.xy + UV * cell.zw);
	float a = g.a * smoothstep(g.r, g.r + 0.02, now * 1.02);
	float fresh = clamp(1.0 - (now - g.r) / max(wet, 0.0001), 0.0, 1.0) * step(0.0001, wet);
	COLOR = vec4(mix(ink.rgb, ink.rgb * 0.25, fresh), a * (1.0 - (1.0 - fresh) * (0.02 + 0.09 * g.r)) * COLOR.a);
}
