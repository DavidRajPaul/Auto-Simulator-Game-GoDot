shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Color is sRGB; ORM and normal are linear data. A single atlas for all opaque props.
uniform sampler2D albedo_atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D orm_atlas : filter_linear_mipmap, repeat_disable;
uniform sampler2D normal_atlas : hint_normal, filter_linear_mipmap, repeat_disable;
uniform float tube_strength : hint_range(0.0, 1.0) = 0.0;
uniform bool liquid = false;
uniform sampler2D sign_atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform int variant = 0;
uniform vec2 footprint = vec2(3.74, 2.80);
uniform float tube_y = 2.22;
varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec3 c = texture(albedo_atlas, UV).rgb;
	vec3 orm = texture(orm_atlas, UV).rgb;
	ivec2 tile = ivec2(floor(UV * 4.0));
	if (tile == ivec2(2, 3)) {
		vec2 sign_uv = clamp((UV * 1024.0 - vec2(520.0, 776.0)) / 240.0, vec2(0.003), vec2(0.997));
		c = texture(sign_atlas, vec2(sign_uv.x, (sign_uv.y + float(variant)) / 3.0)).rgb;
	}
	if (tile == ivec2(2, 0)) {
		if (variant == 1) { c = dot(c, vec3(0.299, 0.587, 0.114)) * vec3(1.9, 0.64, 0.44); }
		if (variant == 2) { c = dot(c, vec3(0.299, 0.587, 0.114)) * vec3(0.75, 1.40, 0.62); }
	}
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
	// Baked-style diffuse tube fill confined to the stall. No extra light/draw call.
	// In particular, illuminate the worktop and back wall; the exterior roof stays dark.
	float side = 1.0 - smoothstep(footprint.x * 0.38, footprint.x * 0.68, abs(local_pos.x));
	float depth = 1.0 - smoothstep(footprint.y * 0.42, footprint.y * 0.85, abs(local_pos.z + footprint.y * 0.13));
	float below = smoothstep(-0.15, 0.35, local_pos.y) * (1.0 - smoothstep(tube_y + 0.01, tube_y + 0.20, local_pos.y));
	float bounce = tube_strength * side * depth * below;
	float energy = mix(0.32, 0.11, orm.b);
	EMISSION = c * vec3(1.0, 0.94, 0.83) * bounce * energy;
}

