shader_type canvas_item;
render_mode blend_add;
// 夜雨：两层细雨丝
float h(vec2 p) { return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5); }

float layer(vec2 uv, float n, float speed) {
	uv.x += uv.y * 0.12;
	vec2 g = vec2(uv.x * n, uv.y * 2.2 + TIME * speed);
	float c = h(vec2(floor(g.x), 3.0));
	g.y += c * 9.0;
	float on = step(0.82, h(floor(g)));
	vec2 f = fract(g);
	return on * smoothstep(0.5, 0.0, abs(f.x - 0.5) * 3.0) * smoothstep(0.0, 0.5, f.y) * smoothstep(1.0, 0.7, f.y);
}

void fragment() {
	float r = layer(UV, 150.0, 3.4) * 0.10 + layer(UV + 0.37, 90.0, 4.6) * 0.07;
	COLOR = vec4(vec3(0.75, 0.85, 0.95) * r, 1.0);
}
