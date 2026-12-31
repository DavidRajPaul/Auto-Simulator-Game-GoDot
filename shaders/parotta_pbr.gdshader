shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Color is sRGB; ORM and normal are linear data. A single atlas for all opaque props.
uniform sampler2D albedo_atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D orm_atlas : filter_linear_mipmap, repeat_disable;
uniform sampler2D normal_atlas : hint_normal, filter_linear_mipmap, repeat_disable;
uniform float tube_strength : hint_range(0.0, 1.0) = 0.0;
uniform bool liquid = false;
varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec3 c = texture(albedo_atlas, UV).rgb;
	vec3 orm = texture(orm_atlas, UV).rgb;
	vec3 n = texture(normal_atlas, UV).rgb;
	if (liquid) {
		// Subtle ripples only on the actual liquid mesh. No displacement, no fluid simulation.
		n.xy += vec2(sin(local_pos.x * 81.0 + TIME * 1.7), cos(local_pos.z * 67.0 - TIME * 1.4)) * 0.027;
	}
	ALBEDO = c;
	AO = orm.r;
	ROUGHNESS = clamp(orm.g, 0.14, 0.99);
	METALLIC = orm.b;
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = 0.7;
	// Approximate a local diffuse bounce under the tube, never a global light.
	// Local +Z is the rear wall: illuminate mainly the worktop/front interior.
	float horizontal = 1.0 - smoothstep(0.25, 2.05, abs(local_pos.x));
	float depth = 1.0 - smoothstep(0.2, 2.1, abs(local_pos.z + 0.6));
	float below = smoothstep(0.30, 0.75, local_pos.y) * (1.0 - smoothstep(2.25, 2.44, local_pos.y));
	float bounce = tube_strength * horizontal * depth * below;
	EMISSION = c * vec3(0.84, 0.94, 1.0) * bounce * (0.36 - 0.22 * orm.b);
}
