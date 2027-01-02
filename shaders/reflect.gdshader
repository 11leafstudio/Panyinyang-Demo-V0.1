shader_type canvas_item;
// 映在弧面甲片上的人影：中间鼓、四边缩，出了甲片就没有
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p * vec2(1.0, 0.96));
	vec2 q = p * (0.72 + 0.34 * r * r);
	vec4 c = texture(TEXTURE, vec2(0.5 + q.x * 0.66, 0.44 + q.y * 0.52));
	float g = dot(c.rgb, vec3(0.3, 0.55, 0.15));
	COLOR = vec4(mix(vec3(g), vec3(g) * vec3(0.72, 0.95, 1.1), 0.7), c.a * 0.9 * (1.0 - smoothstep(0.80, 0.98, r)) * COLOR.a);
}
