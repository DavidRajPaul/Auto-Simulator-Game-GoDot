shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float heat : hint_range(0.0, 1.0) = 1.0;
float field(vec2 p) {
	return 0.5 + 0.25 * sin(p.x * 7.0 + sin(p.y * 4.0)) + 0.25 * sin(p.y * 5.0 + cos(p.x * 8.0));
}
void fragment() {
	float h = 1.0 - UV.y;
	float wobble = 0.10 * sin(h * 6.0 - TIME * 1.2);
	float core = 1.0 - smoothstep(0.03, 0.42, abs(UV.x - 0.5 - wobble));
	float wisps = smoothstep(0.25, 0.85, field(vec2(UV.x * 2.0, h * 3.0 - TIME * 0.55)));
	float fade = smoothstep(0.0, 0.14, h) * (1.0 - smoothstep(0.42, 1.0, h));
	ALBEDO = vec3(0.76, 0.79, 0.80);
	ALPHA = heat * core * wisps * fade * 0.12;
}
