shader_type canvas_item;
// 引导层：四周压暗，holes 里的几块保持原样，边上一圈呼吸的细光。坐标是本节点内的像素。
uniform vec4 holes[4];
uniform int count = 0;
uniform float dim : hint_range(0.0, 1.0) = 0.8;
uniform float line : hint_range(0.0, 1.0) = 1.0;
uniform vec4 ink : source_color = vec4(0.043, 0.051, 0.071, 1.0);
uniform vec4 rim : source_color = vec4(0.91, 0.925, 0.937, 1.0);
varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float d = 100000.0;
	for (int i = 0; i < count; i++) {
		vec2 half_size = holes[i].zw * 0.5;
		vec2 q = abs(at - holes[i].xy - half_size) - half_size + 14.0;
		d = min(d, length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 14.0);
	}
	float shade = dim * smoothstep(-2.0, 10.0, d);
	float glow = (1.0 - smoothstep(0.8, 2.6, abs(d))) * (0.55 + 0.35 * sin(TIME * 3.5)) * line;
	COLOR = vec4(mix(ink.rgb, rim.rgb, glow), max(shade, glow));
}
