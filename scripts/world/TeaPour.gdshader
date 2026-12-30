shader_type spatial;
// Hot milk tea in the air: warm, wet, with bright ripples sliding down the stream.
render_mode cull_back, shadows_disabled;
void fragment() {
	float ripple = smoothstep(0.35, 1.0, sin(UV.y * 34.0 - TIME * 17.0 + sin(UV.x * 6.283) * 1.3));
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.0);
	vec3 tea = mix(vec3(0.40, 0.17, 0.05), vec3(0.60, 0.32, 0.12), max(ripple * 0.7, rim));
	ALBEDO = tea;
	ROUGHNESS = 0.14;
	SPECULAR = 0.6;
	EMISSION = tea * 0.07;
}
