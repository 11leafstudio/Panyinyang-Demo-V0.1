shader_type canvas_item;
// 牌面：画铺满整张牌，四边是撕开的毛边，下半截洇进墨里压字。size 是像素尺寸。
global uniform sampler2D bleed : repeat_enable, filter_linear;
uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec2 size = vec2(270.0, 382.0);
uniform vec4 ink : source_color = vec4(0.043, 0.051, 0.071, 1.0);
uniform float ink_from : hint_range(0.0, 1.2) = 0.5;     // 从多高开始洇墨，大于 1 就不洇
uniform float seed = 0.0;
varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float nx = texture(noise, vec2(seed + step(size.x * 0.5, at.x) * 0.37, at.y / 380.0 + seed)).r;
	float ny = texture(noise, vec2(at.x / 380.0 + seed, seed * 1.7 + step(size.y * 0.5, at.y) * 0.53)).r;
	vec2 q = min(at, size - at);
	float d = min(q.x - 7.0 * nx, q.y - 7.0 * ny) - 1.0;
	// 洇墨的界线：淡墨先渗上去，浓墨跟在底下，界线是湿纸上的毛边
	float climb = (texture(bleed, at / 330.0 + seed).r - 0.5) * 0.7 + (texture(bleed, at / 120.0 + seed).r - 0.5) * 0.3;
	float rise = at.y / size.y + climb * 0.34;
	float soak = 0.40 * smoothstep(ink_from - 0.16, ink_from - 0.02, rise) + 0.60 * smoothstep(ink_from - 0.02, ink_from + 0.20, rise);
	vec3 c = mix(COLOR.rgb, ink.rgb, soak * 0.94);
	// 四边的墨往画里渗，伸得有长有短
	c = mix(ink.rgb, c, smoothstep(-4.0, 30.0, d - (climb + 0.5) * 34.0) * 0.62 + 0.38);
	COLOR = vec4(c, COLOR.a * smoothstep(0.0, 1.4, d));
}
