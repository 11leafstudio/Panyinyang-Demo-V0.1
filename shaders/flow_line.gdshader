shader_type canvas_item;
render_mode blend_add;
// 勘案桌连线：沿线滚动的电流
uniform vec4 tint : source_color = vec4(1.0, 0.23, 0.28, 1.0);
uniform float gain = 1.4;

void fragment() {
	float core = smoothstep(0.5, 0.0, abs(UV.y - 0.5));
	float pulse = smoothstep(0.75, 1.0, fract(UV.x * 0.9 - TIME * 0.9));
	COLOR = vec4(tint.rgb * gain * (pow(core, 2.0) * 0.75 + pulse * core * 0.9), 1.0);
}
