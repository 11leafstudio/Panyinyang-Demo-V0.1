shader_type canvas_item;
// 晕染：铺在场景上面、界面底下的一层水。画面里的墨顺着湿处往外洇，朱砂和寒银也跟着化开，
// 积水的边上留一道水痕，几团淡墨慢慢走，四边渗成一片。水和纸不跟着镜头动，镜头推近时画在纸底下走。
global uniform sampler2D bleed : repeat_enable, filter_linear;      // 红是墨几时渗到，绿是哪里湿，蓝是纸筋
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform bool lin = true;                                    // 取来的画面是不是线性光；网页版不是
uniform vec3 ink = vec3(0.043, 0.051, 0.071);               // 玄墨，照眼睛看到的数写，不随混色方式变
uniform float wet : hint_range(0.0, 1.0) = 1.0;             // 洇得多开
uniform float haze : hint_range(0.0, 1.0) = 1.0;            // 淡墨和水汽有多重

vec3 see(vec2 at, float lod) {
	vec3 c = textureLod(screen, at, lod).rgb;
	return lin ? pow(max(c, 0.0), vec3(0.4545)) : c;
}

void fragment() {
	vec2 p = UV * vec2(1.7778, 1.0);
	vec3 a = texture(bleed, p * 0.62 + vec2(0.11, 0.37)).rgb;
	vec3 b = texture(bleed, p * 1.7 + vec2(0.53, 0.19)).rgb;
	// 哪里湿：一片一片的，界线是渗出来的毛边；近处的纸更湿
	float damp = wet * smoothstep(0.34, 0.66, a.g * 0.75 + b.r * 0.25 + (UV.y - 0.5) * 0.16);

	// 墨顺着纸筋走：往六面各探一步，步子长短看纸，遇到深的就把墨带过来，所以线条外头长出毛刺
	float fray = texture(bleed, p * 4.3 + 0.21).r * 0.75 + texture(bleed, p * 2.9).b * 0.25;
	float step_ = (0.004 + 0.030 * b.r * fray) * damp;
	vec2 px = vec2(0.5625, 1.0);
	vec3 c = see(SCREEN_UV, 0.0);
	vec3 sum = vec3(0.0);
	float dark = 1.0;
	vec3 deep = c;
	for (int i = 0; i < 6; i++) {
		float turn = (float(i) + a.r * 2.0) * TAU / 6.0;
		float far = step_ * (0.45 + 1.1 * fract(a.g * 2.0 + float(i) * 0.382));
		vec3 s = see(SCREEN_UV + vec2(cos(turn), sin(turn) * 1.3) * px * far, 1.5);
		float v = max(s.r, max(s.g, s.b));
		if (v < dark) { dark = v; deep = s; }
		sum += s;
	}
	sum /= 6.0;
	vec3 wide = see(SCREEN_UV + (vec2(b.g, b.r) - 0.5) * 0.03 * damp, 5.0);

	// 深的往浅处渗，渗出去就淡；湿透的地方原来的线也跟着化开
	vec3 o = mix(c, sum, damp * 0.55);
	o = mix(o, min(o, deep), damp * 0.50);
	// 朱砂和寒银各自洇出一圈
	float red = max(wide.r - max(wide.g, wide.b), 0.0);
	float ice = max(min(wide.g, wide.b) - wide.r - 0.03, 0.0);
	float lace = 0.35 + 0.9 * b.r;
	o += (vec3(0.90, 0.10, 0.14) * red * 1.1 + vec3(0.40, 0.62, 0.72) * ice * 0.8) * lace * (0.25 + 0.75 * damp);

	// 几团淡墨：前沿往外走，墨在前沿积深，里头反而淡
	float t = TIME * 0.006;
	float pool = texture(bleed, p * 0.42 + vec2(t, 0.61 - t * 0.5)).r + (b.r - 0.5) * 0.10 + (fray - 0.5) * 0.11;
	float veil = texture(bleed, p * 0.30 + vec2(-t * 0.7, 0.2)).g;
	float body = smoothstep(0.65, 0.25, pool) * smoothstep(0.30, 0.62, veil);
	float front = smoothstep(0.50, 0.60, pool) * smoothstep(0.64, 0.61, pool) * smoothstep(0.34, 0.60, veil);
	o = mix(o, ink, haze * (body * 0.42 * (0.6 + 0.4 * b.r) + front * 0.42));
	// 干处泛起的水汽，暗的页面上也看得见纸上有墨在走
	float mist = smoothstep(0.52, 0.95, texture(bleed, p * 0.36 + vec2(t * 1.3, 0.83)).r * 0.6 + veil * 0.4);
	o += haze * mist * vec3(0.050, 0.056, 0.066) * (1.0 - o);
	// 纸筋
	o *= 1.0 + (a.b + b.b - 1.0) * 0.10 * (0.4 + damp);

	// 四边渗墨
	vec2 q = min(UV, 1.0 - UV) * vec2(1.7778, 1.0);
	float rim = min(q.x, q.y * 1.25) - b.r * 0.15 - a.r * 0.05;
	o = mix(ink, o, 0.16 + 0.84 * smoothstep(-0.13, 0.07, rim));
	COLOR = vec4(lin ? pow(max(o, 0.0), vec3(2.2)) : o, 1.0);
}
