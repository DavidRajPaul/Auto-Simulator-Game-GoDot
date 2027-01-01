// Loose hems (saree, veshti, lungi, pavadai) stirring in the city wind. The mesh is already skinned
// here. The offset depends only on position and height, so seams stay joined. Feet, waist and
// everything above stay exactly where the animation puts them.
global uniform vec2 wind_dir;
global uniform float wind_strength;
global uniform float wind_gust;

vec3 hem_offset(vec3 v, mat4 model) {
	float band = smoothstep(0.1, 0.35, v.y) * (1.0 - smoothstep(0.55, 0.85, v.y));
	vec3 wind = (vec4(wind_dir.x, 0.0, wind_dir.y, 0.0) * model).xyz; // into model space
	float phase = TIME * 3.4 + v.y * 5.0 + dot(model[3].xz, vec2(1.7, 2.3));
	float wave = 0.6 + 0.4 * sin(phase) + 0.25 * sin(phase * 1.9 + v.x * 14.0 + v.z * 14.0);
	float amp = 0.022 * clamp(0.35 + 0.65 * wind_strength + 0.5 * wind_gust, 0.0, 1.3);
	return wind * wave * amp * band;
}
