shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
void fragment() {
	vec3 paint = COLOR.rgb;
	float lamp = 1.0 - COLOR.a;
	float shine = smoothstep(0.29, 0.68, paint.b);
	ALBEDO = paint;
	ROUGHNESS = mix(0.66, 0.23, shine);
	METALLIC = 0.64 * shine;
	// Warm ambient bounce under the canopy without an omni light per shop.
	EMISSION = paint * (vec3(0.17,0.125,0.08) + lamp * 1.55);
}
