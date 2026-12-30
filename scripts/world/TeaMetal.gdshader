shader_type spatial;
// One vertex-coloured surface for timber, enamel, plastic, metal, biscuit and lamp; COLOR.a picks.
// The city has no sky reflections, so metal fakes them from the view-space reflection, as a tint
// on ALBEDO: it follows the light and cannot glow at night.
render_mode cull_disabled, specular_schlick_ggx;
uniform sampler2D surface_field : filter_linear_mipmap, repeat_enable;
uniform bool booth = false;
uniform bool plastic_booth = false;
uniform vec3 wall_low = vec3(0.0);
uniform vec3 wall_high = vec3(0.0);
uniform float tube_strength = 0.0;
uniform float tea_level = 0.04; // mugs only: height of the tea surface
varying vec3 local_pos;
varying float wall_mask;
// The source mesh is a single painted primitive (including tree and pole). The wall
// painter multiplies these two livery hues by brightness. Match chromaticity ONLY
// inside its measured wall bounds, and require approximately vertical geometry.
float wall_match(vec3 c, vec3 tint) {
	vec3 a = c / max(max(c.r, max(c.g, c.b)), 0.01);
	vec3 b = tint / max(max(tint.r, max(tint.g, tint.b)), 0.01);
	return 1.0 - smoothstep(0.018, 0.045, length(a - b));
}
void vertex() {
	if (!booth && abs(COLOR.a - 0.25) < 0.01 && abs(VERTEX.y - 0.038) < 0.001 && length(VERTEX.xz) < 0.042) {
		// The mug tapers: the tea's edge follows the inner wall as the level changes.
		VERTEX.xz *= mix(0.033, 0.043, clamp((tea_level + 0.054) / 0.116, 0.0, 1.0)) / 0.041;
		VERTEX.y = tea_level;
	}
	local_pos = VERTEX;
	wall_mask = 0.0;
	if (booth) {
		// Matches the baked wall region, excludes roof, tree crown and roadside pole.
		float bounds = step(abs(VERTEX.x - 0.245), 1.365) * step(-0.726, VERTEX.z)
			* step(VERTEX.z, 1.452) * step(0.06, VERTEX.y) * step(VERTEX.y, 2.39);
		wall_mask = bounds * (1.0 - smoothstep(0.35, 0.55, abs(NORMAL.y)))
			* max(wall_match(COLOR.rgb, wall_low), wall_match(COLOR.rgb, wall_high));
	}
}
void fragment() {
	// Hand-built colours are sRGB; the booth's GLB colours are already linear.
	vec3 paint = booth ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
	float kind = booth ? (plastic_booth ? 0.5 : 1.0) : COLOR.a;
	float metal = 1.0 - step(0.12, abs(kind - 0.75));
	float plastic = 1.0 - step(0.12, abs(kind - 0.5));
	float biscuit = 1.0 - step(0.12, abs(kind - 0.25));
	float lamp = 1.0 - step(0.12, kind);
	float around = atan(local_pos.x, local_pos.z) * 0.16;
	vec2 uv = vec2(mix(local_pos.x + local_pos.z * 0.71, around, metal), local_pos.y);
	vec3 field = texture(surface_field, uv * vec2(1.5, 4.3)).rgb;
	float grain = mix(field.r, field.b, 0.17);
	float texture_value = mix(grain, field.g, metal);
	texture_value = mix(texture_value, field.b, biscuit);
	float amount = mix(mix(0.23, 0.10, plastic), 0.07, metal);
	if (booth) { amount *= wall_mask; }
	vec3 base = paint * (1.0 + amount * (texture_value - 0.5) * 2.0);
	vec3 r = reflect(-VIEW, NORMAL);
	float env = mix(0.5, 1.15, smoothstep(-0.5, 0.45, r.y));
	env += 1.1 * (1.0 - smoothstep(0.04, 0.22, abs(r.x + 0.5))) + 0.55 * (1.0 - smoothstep(0.03, 0.15, abs(r.x - 0.62)));
	// Old copper: duller, browner patches low on the body.
	float copper = metal * step(0.25, paint.r - paint.b);
	float patina = copper * smoothstep(0.52, 0.72, texture(surface_field, uv * vec2(0.9, 0.7)).r);
	base = mix(base, base * vec3(0.55, 0.62, 0.55), patina);
	ALBEDO = base * mix(1.0, env, metal);
	METALLIC = metal * 0.45;
	ROUGHNESS = clamp(mix(0.71, 0.27, metal) - plastic * 0.29 + biscuit * 0.12 + patina * 0.3 + (texture_value - 0.5) * 0.16, 0.12, 0.92);
	SPECULAR = mix(0.42, 0.55, max(plastic, metal));
	if (booth) {
		ROUGHNESS = mix(0.85, ROUGHNESS, wall_mask);
		SPECULAR = mix(0.5, SPECULAR, wall_mask);
	}
	// The tube sits above the ledge. Keep emission modulated by surface colour,
	// not a flat white overlay. Only painted booth walls receive the booth bounce.
	float under_tube = booth ? wall_mask * (1.0 - smoothstep(0.2, 1.35, abs(local_pos.y - 1.99))) : 1.0;
	vec3 bounce = vec3(0.82, 0.91, 1.0) * tube_strength * under_tube;
	EMISSION = base * (booth ? bounce * 0.14 : vec3(0.075, 0.055, 0.036) + bounce * 0.22 + lamp * 1.45);
}
