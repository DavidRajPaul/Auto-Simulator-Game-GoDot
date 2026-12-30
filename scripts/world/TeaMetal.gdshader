shader_type spatial;
// One vertex-coloured surface for timber, enamel, plastic, metal, biscuit and lamp; COLOR.a picks.
// The city has no sky reflections, so metal fakes them from the view-space reflection, as a tint
// on ALBEDO: it follows the light and cannot glow at night.
render_mode cull_disabled, specular_schlick_ggx;
uniform sampler2D surface_field : filter_linear_mipmap, repeat_enable;
uniform bool booth = false;
uniform bool plastic_booth = false;
uniform float tea_level = 0.04; // mugs only: height of the tea surface
varying vec3 local_pos;
void vertex() {
	if (!booth && abs(COLOR.a - 0.25) < 0.01 && abs(VERTEX.y - 0.038) < 0.001 && length(VERTEX.xz) < 0.042) {
		// The mug tapers: the tea's edge follows the inner wall as the level changes.
		VERTEX.xz *= mix(0.033, 0.043, clamp((tea_level + 0.054) / 0.116, 0.0, 1.0)) / 0.041;
		VERTEX.y = tea_level;
	}
	local_pos = VERTEX;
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
	// A little bounce from the tube light under the roof; the whole booth gets none.
	EMISSION = booth ? vec3(0.0) : base * (vec3(0.075, 0.055, 0.036) + lamp * 1.45);
}
