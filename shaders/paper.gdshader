shader_type canvas_item;
// 宣纸：纸纹平铺，四边撕成毛边，靠边略深。size 是像素尺寸。
uniform sampler2D paper : source_color, repeat_enable, filter_linear;
uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec2 size = vec2(400.0, 300.0);
uniform float rough = 8.0;
uniform float seed = 0.0;
varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float nx = texture(noise, vec2(seed + step(size.x * 0.5, at.x) * 0.37, at.y / 420.0 + seed)).r;
	float ny = texture(noise, vec2(at.x / 420.0 + seed, seed * 1.7 + step(size.y * 0.5, at.y) * 0.53)).r;
	float fine = texture(noise, at / 90.0 + seed).r - 0.5;
	vec2 q = min(at, size - at);
	float d = min(q.x - rough * nx, q.y - rough * ny) - fine * 2.5 - 1.0;
	vec3 c = texture(paper, at / 512.0 + seed).rgb;
	c *= mix(0.62, 1.0, smoothstep(0.0, 26.0, d)) * 0.25 + 0.75;
	COLOR = vec4(c, smoothstep(0.0, 1.4, d)) * COLOR;
}
