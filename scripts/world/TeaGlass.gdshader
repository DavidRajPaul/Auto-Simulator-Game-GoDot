shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
void fragment() {
	// Ordinary transparency, without screen/depth reads or a refraction pass.
	float edge = pow(1.0 - abs(dot(normalize(NORMAL),normalize(VIEW))),2.1);
	ALBEDO = vec3(0.80,0.91,0.88);
	ROUGHNESS = 0.16;
	METALLIC = 0.0;
	SPECULAR = 0.65;
	ALPHA = 0.12 + edge * 0.44;
}
