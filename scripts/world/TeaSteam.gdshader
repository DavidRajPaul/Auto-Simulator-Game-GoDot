shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float seed_offset;
void vertex() {
	float h = 1.0 - UV.y;
	VERTEX.x += h * (0.046 * sin(TIME * 2.3 - h * 5.0 + seed_offset) + 0.032 * h);
}
void fragment() {
	float h = 1.0 - UV.y;
	float phase = TIME * 3.3 - h * 10.0 + seed_offset + COLOR.r * 3.8;
	float dx = UV.x - 0.5 + h * 0.17 * sin(phase);
	float w = 0.048 + h * (0.27 + 0.07 * cos(phase));
	float veil = (1.0 - smoothstep(0.0, w, abs(dx))) * smoothstep(0.08, 0.5, abs(dot(normalize(NORMAL), normalize(VIEW))));
	ALBEDO = vec3(0.97,0.94,0.87);
	ALPHA = veil * smoothstep(0.0,0.07,h) * (1.0 - h) * (0.16 + 0.065 * sin(phase + dx * 13.0));
}
