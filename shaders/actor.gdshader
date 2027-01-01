shader_type canvas_item;
// 建议书给的水墨溶解着色器，原样保留；另加受击闪白和衣摆微动两项。

uniform sampler2D dissolve_noise : repeat_enable;
uniform float dissolve_amount : hint_range(0.0, 1.0) = 0.0;
uniform float edge_width : hint_range(0.01, 0.2) = 0.06;
// 阳态默认朱砂红 HDR 发光，阴态可在脚本中切换为 vec4(0.56, 0.79, 0.90, 1.0)
uniform vec4 edge_color : source_color = vec4(0.90, 0.12, 0.16, 1.0);
uniform float hdr_intensity : hint_range(1.0, 3.0) = 1.6;
uniform float glitch_strength : hint_range(0.0, 0.05) = 0.0;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform float wind : hint_range(0.0, 0.02) = 0.003;
uniform float glow_gain : hint_range(1.0, 2.0) = 1.45;

void fragment() {
	vec2 uv = UV;
	uv.x += sin(TIME * 1.7 + uv.y * 6.0) * wind * smoothstep(0.35, 0.8, uv.y) * smoothstep(1.0, 0.85, uv.y);
	// 走火入魔或受击时的轻微横向赛博故障撕裂
	if (glitch_strength > 0.001) {
		float band = step(0.82, fract(sin(floor(uv.y * 40.0) + TIME * 12.0) * 43758.5453));
		uv.x += (band * 2.0 - 1.0) * glitch_strength;
	}

	vec4 tex = texture(TEXTURE, uv);
	float noise_val = texture(dissolve_noise, uv).r;

	if (noise_val < dissolve_amount) {
		discard;
	}

	// 只把朱砂和寒银推过 1.0，交给泛光；灰黑白不动
	float hi = max(tex.r, max(tex.g, tex.b));
	float sat = hi - min(tex.r, min(tex.g, tex.b));
	tex.rgb *= mix(1.0, glow_gain, smoothstep(0.35, 0.75, sat) * smoothstep(0.5, 0.9, hi));

	float edge = 1.0 - smoothstep(dissolve_amount, dissolve_amount + edge_width, noise_val);
	vec3 final_rgb = mix(tex.rgb, edge_color.rgb * hdr_intensity, edge * step(0.001, dissolve_amount));
	final_rgb = mix(final_rgb, edge_color.rgb * hdr_intensity, flash);
	COLOR = vec4(final_rgb, tex.a) * COLOR;
}
