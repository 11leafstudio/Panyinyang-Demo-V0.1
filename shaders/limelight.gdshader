shader_type canvas_item;
// 追光：演出里的立绘和场景。红的、青的、别的，三样各亮各的；亮几分都按眼睛看到的算，1 就是平常的样子。
// 先只亮火光和电光，再让一道冷光扫过去，最后整个人亮起来；落败时倒过来，一处处灭掉，化成墨。
uniform sampler2D noise : repeat_enable, filter_linear;
uniform bool lin = true;              // 按线性光混色；网页版不是
uniform float body = 1.0;             // 身子和景亮几分，0 是一片剪影
uniform float hot = 1.0;              // 朱砂色的地方
uniform float cold = 1.0;             // 寒银色的地方
uniform float gain = 1.45;            // 火光电光另推多少，交给泛光；和对决里的立绘一样
uniform vec2 from = vec2(0.5);        // 火光电光从哪里亮起来，亮到多远
uniform float reach = 9.0;
uniform float ratio = 1.0;            // 画的宽比高
uniform float part = 1.0;             // 近景大图只留了上面几分之几；光和雾照整张画的位置算
uniform float beam = -9.0;            // 一道冷光扫到哪里：0 是左边，1 是右边
uniform float fog = 9.0;              // 从多高往下隐进雾里
uniform float ink : hint_range(0.0, 1.0) = 0.0;       // 化成墨，化了几分

float k(float v) {
	return lin ? pow(max(v, 0.0), 2.2) : v;
}

void fragment() {
	// 近景要放大两三倍，用三次插值取样，线条才不糊
	vec2 p = UV / TEXTURE_PIXEL_SIZE - 0.5;
	vec2 i = floor(p);
	vec2 f = p - i;
	vec2 w0 = f * (-0.5 + f * (1.0 - 0.5 * f));
	vec2 w3 = f * f * (-0.5 + 0.5 * f);
	vec2 w2 = f * (0.5 + f * (2.0 - 1.5 * f));
	vec2 wm = 1.0 - w0 - w3;
	vec2 a = (i - 0.5) * TEXTURE_PIXEL_SIZE;
	vec2 b = (i + 0.5 + w2 / wm) * TEXTURE_PIXEL_SIZE;
	vec2 d = (i + 2.5) * TEXTURE_PIXEL_SIZE;
	vec4 c = texture(TEXTURE, b) * wm.x * wm.y + texture(TEXTURE, vec2(a.x, b.y)) * w0.x * wm.y + texture(TEXTURE, vec2(d.x, b.y)) * w3.x * wm.y
		+ texture(TEXTURE, vec2(b.x, a.y)) * wm.x * w0.y + texture(TEXTURE, vec2(b.x, d.y)) * wm.x * w3.y;
	c = clamp(c / (wm.x * wm.y + (w0.x + w3.x) * wm.y + wm.x * (w0.y + w3.y)), 0.0, 1.0);

	vec3 s = lin ? pow(c.rgb, vec3(0.4545)) : c.rgb;
	float red = max(smoothstep(0.10, 0.34, s.r - max(s.g, s.b)), smoothstep(0.16, 0.34, s.r - s.b) * smoothstep(0.66, 0.9, s.r));      // 火心是黄白的，也算火
	float ice = smoothstep(0.04, 0.18, min(s.g, s.b) - s.r) * (1.0 - red);
	vec2 at = UV * vec2(1.0, part);
	float n = texture(noise, at * vec2(0.9, 0.7)).r;
	float near = 1.0 - smoothstep(reach - 0.10, reach + 0.03, length((at - from) * vec2(ratio, 1.0)) + (n - 0.5) * 0.10);
	float level = body * (1.0 - red - ice) + red * mix(body * 0.6, hot, near) + ice * mix(body * 0.6, cold, near);      // 还没亮到的地方，当作没点着的灯
	float band = exp(-pow((at.x - (at.y - 0.5) * 0.3 - beam) / 0.13, 2.0));
	float hi = max(c.r, max(c.g, c.b));
	float push = mix(1.0, gain, smoothstep(0.35, 0.75, hi - min(c.r, min(c.g, c.b))) * smoothstep(0.5, 0.9, hi));
	vec3 rgb = c.rgb * (k(level) * push + k(band * 0.95) * vec3(0.72, 0.9, 1.0));
	float alpha = c.a * (1.0 - smoothstep(fog - 0.10, fog + 0.12, at.y + (n - 0.5) * 0.24));
	// 墨从边上啃进来，化掉之前先黑成一片
	float eat = n * 0.7 + texture(noise, at * 2.3 + 0.31).r * 0.3;
	float gone = ink * 1.2 - 0.1;
	rgb *= 1.0 - smoothstep(gone + 0.22, gone + 0.02, eat) * step(0.001, ink);
	alpha *= mix(1.0, smoothstep(gone - 0.015, gone + 0.015, eat), step(0.001, ink));
	COLOR = vec4(rgb, alpha * COLOR.a);
}
