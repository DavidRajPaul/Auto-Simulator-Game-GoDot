// The air under a street lamp lit up by falling rain (scripts/world/StreetLights.gd): a
// camera-facing cone per lamp, added on top. The mobile renderer has no volumetric fog.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float on = 0.0;
uniform float gain = 1.0;
uniform float strength = 0.36;

varying vec3 tint;
varying vec2 at; // across -1..1, down 0..1
varying float near_fade;

void vertex() {
	vec3 head = MODEL_MATRIX[3].xyz;
	float h = length(MODEL_MATRIX[1].xyz);
	vec3 to_cam = INV_VIEW_MATRIX[3].xyz - head;
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), vec3(to_cam.x, 0.0, to_cam.z)));
	at = vec2(VERTEX.x, (1.0 - VERTEX.y) * 0.5);
	vec3 p = head - vec3(0.0, at.y * h, 0.0) + right * at.x * mix(0.15, 0.55, at.y) * h;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
	tint = INSTANCE_CUSTOM.rgb * INSTANCE_CUSTOM.a;
	near_fade = smoothstep(4.0, 12.0, length(to_cam.xz)) * (1.0 - smoothstep(60.0, 90.0, length(to_cam.xz)));
}

void fragment() {
	float edge = max(0.0, 1.0 - at.x * at.x);
	float fall = 1.0 - smoothstep(0.55, 1.0, at.y) * 0.85;
	// Rain streaks falling through the beam.
	float col = floor((at.x + 1.0) * 26.0);
	float drop = fract(at.y * 5.0 - TIME * 2.6 + fract(sin(col * 91.7) * 437.5));
	float streak = smoothstep(0.75, 1.0, drop);
	ALBEDO = tint * edge * edge * fall * (0.75 + 0.9 * streak) * strength * on * gain * near_fade;
}
