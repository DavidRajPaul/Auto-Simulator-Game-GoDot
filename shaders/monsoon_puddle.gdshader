shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx, shadows_disabled;
global uniform float rain_intensity;
global uniform vec2 wind_dir;
global uniform float wind_strength;
uniform int quality_tier : hint_enum("Low", "Medium", "High") = 1;
uniform vec4 muddy_water : source_color = vec4(0.31, 0.29, 0.24, 0.8);
uniform float ripple_scale = 1.8;
uniform float ripple_speed = 1.2;
uniform float ripple_strength = 0.14;
varying vec2 world_xz;
void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}
float hash21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
void fragment() {
	float ring = 0.0;
	if (quality_tier > 0 && rain_intensity > 0.01) {
		vec2 p = world_xz * ripple_scale;
		vec2 c = floor(p);
		float seed = hash21(c);
		float life = fract(TIME * ripple_speed * (0.85 + seed * 0.3) + seed);
		vec2 center = vec2(0.5) + (vec2(seed, hash21(c + 13.7)) - 0.5) * 0.28;
		float r = length(fract(p) - center);
		ring = (1.0 - smoothstep(0.012, 0.04, abs(r - life * 0.33))) * (1.0 - life) * rain_intensity;
		ring += sin(dot(world_xz, wind_dir) * 5.0 - TIME * wind_strength) * 0.12 * rain_intensity;
	}
	float f = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = mix(muddy_water.rgb * (0.97 + ring * ripple_strength), vec3(0.48, 0.50, 0.52), f * f * 0.3);
	ROUGHNESS = 0.22 + ring * 0.08;
	METALLIC = 0.0;
	SPECULAR = 0.4;
	ALPHA = muddy_water.a;
}
