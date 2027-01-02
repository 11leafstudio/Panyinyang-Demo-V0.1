shader_type canvas_item;
// 宣纸：纸纹平铺，四边撕成毛边，靠边略深。size 是像素尺寸。
uniform sampler2D paper : source_color, repeat_enable, filter_linear;
global uniform sampler2D bleed : repeat_enable, filter_linear;
uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec2 size = vec2(400.0, 300.0);
uniform float rough = 8.0;
uniform float seed = 0.0;
uniform vec4 dye : source_color = vec4(0.78, 0.14, 0.17, 1.0);
uniform float dyed = 0.0;          // 上头浸了多少像素的朱砂，卦签用
uniform vec2 lamp = vec2(0.5);     // 灯照在纸上哪一点，按宽高的几成算
uniform float gloom = 0.0;         // 灯照不到的地方暗几分，0 是整张一样亮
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
	// 纸角受过潮：淡墨从边上渗进来，停住的地方留一道水痕。只在靠边处，不碰中间的字
	vec2 m = at / 520.0 + seed * 3.1;
	float damp = texture(bleed, m * 0.5).g;
	float in_ = d - 78.0 * smoothstep(0.45, 0.85, damp) * (0.35 + texture(bleed, m).r);
	c *= mix(vec3(0.80, 0.81, 0.83), vec3(1.0), smoothstep(-34.0, 4.0, in_));
	c *= 1.0 - 0.13 * smoothstep(-7.0, -1.0, in_) * smoothstep(5.0, 0.0, in_) * step(6.0, d);
	float climb = texture(noise, vec2(at.x / 150.0 + seed, at.y / 900.0)).r - 0.5;
	c = mix(c, dye.rgb * (c + 0.2), step(1.0, dyed) * (1.0 - smoothstep(dyed - 12.0, dyed + 10.0, at.y + climb * 50.0)));
	c *= 1.0 - gloom * smoothstep(0.05, 0.95, length((at / size - lamp) * vec2(size.x / size.y * 0.55, 1.0)));
	COLOR = vec4(c, smoothstep(0.0, 1.4, d)) * COLOR;
}
