shader_type canvas_item;
render_mode blend_premul_alpha;
// 双扉门内：一圈漩涡，当中透出门后的去处。look 从 0 到 1，越大景越清楚，漩涡越往门边退
uniform sampler2D noise : repeat_enable, filter_linear;
uniform sampler2D view : source_color, filter_linear;      // 门后的景
uniform vec4 area = vec4(0.0, 0.0, 1.0, 1.0);              // 取景里的哪一块：左、上、宽、高，按整张画的几分之几算
uniform vec4 tint : source_color = vec4(0.9, 0.12, 0.16, 1.0);
uniform float gain = 0.8;
uniform float spin = 0.25;
uniform float look : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x) / TAU;
	float n = texture(noise, vec2(a + r * 0.55 - TIME * spin * 0.3, r * 0.5 - TIME * spin)).r;
	float m = texture(noise, vec2(a * 2.0 + r * 0.8 - TIME * spin * 0.5, r * 0.9 + 0.37)).r;
	float mask = smoothstep(1.0, 0.86, r) * smoothstep(0.30 + look * 0.28, 0.82 + look * 0.14, r);
	vec3 glow = tint.rgb * smoothstep(0.35, 0.95, n * 0.7 + m * 0.5) * mask * gain;
	// 景的边不是圆的，是被墨气一口一口啃出来的
	float hole = smoothstep(0.0, 0.34, 0.90 + look * 0.08 - r + (n * 0.6 + m * 0.4 - 0.5) * 0.55);
	vec2 at = 0.5 + (UV - 0.5) * (1.0 - look * 0.08);
	vec3 scene = texture(view, area.xy + area.zw * at).rgb * (0.74 + look * 0.24);
	COLOR = vec4(scene * hole + glow, hole);
}
