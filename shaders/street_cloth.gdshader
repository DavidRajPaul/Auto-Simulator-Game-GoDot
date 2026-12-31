shader_type spatial;
render_mode cull_disabled;
// Awnings, tarps, umbrellas and hanging goods (StreetFront.gd). A cheap cloth look for phones:
// no solver, each vertex moves by how far it is from its fixing (UV2.x: 0 pinned, 1 free),
// driven by the city wind (Wind.gd) and by the air the auto drags past.

global uniform vec2 wind_dir;
global uniform float wind_strength;
global uniform float wind_gust;
uniform sampler2D weave : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D bump : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 mover_pos = vec3(1.0e6, 0.0, 1.0e6);
uniform float mover_speed = 0.0;
uniform float day = 1.0;

void vertex() {
	float w = UV2.x * UV2.x;
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float phase = UV2.y * 6.28318 + p.x * 1.7 + p.z * 1.3;
	float blow = wind_strength + wind_gust;
	float wave = sin(TIME * (3.0 + 3.0 * blow) + phase) + 0.4 * sin(TIME * 7.3 + phase * 2.1);
	float near = 1.0 - smoothstep(2.0, 8.0, distance(p.xz, mover_pos.xz));
	float wake = near * clamp(mover_speed / 9.0, 0.0, 1.0);
	float lift = w * (wave * (0.012 + 0.045 * blow) + wake * 0.11 * sin(TIME * 13.0 + phase) + wake * 0.05);
	vec3 push = vec3(wind_dir.x, 0.0, wind_dir.y) * w * (0.04 * wind_strength + 0.1 * wind_gust) * (0.7 + 0.3 * wave);
	VERTEX += vec3(0.0, lift, 0.0) + push;
	NORMAL = normalize(NORMAL + vec3(wind_dir.x, 0.0, wind_dir.y) * w * cos(TIME * 4.0 + phase) * (0.15 + 0.4 * blow + wake));
}

void fragment() {
	vec3 base = COLOR.rgb;
	ALBEDO = texture(weave, UV).rgb * pow(base, vec3(2.2));
	NORMAL_MAP = texture(bump, UV).rgb;
	NORMAL_MAP_DEPTH = 0.7;
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
	// Sunlight through thin cloth keeps the underside from going black.
	BACKLIGHT = pow(base, vec3(2.2)) * 0.35;
	EMISSION = ALBEDO * 0.3 * day; // the Compatibility renderer has no backlight: keep the underside readable
}
