shader_type spatial;
// Chennai street vehicles from tools/art/make_chennai_vehicles.py: no texture, colours are
// vertex colours (linear); body panels carry vertex alpha 0, glass 0.5, the rest 1. Each instance repaints
// exactly those panels: from INSTANCE_CUSTOM in a MultiMesh (parked rows, use_custom) or from
// the `paint` instance uniform (traffic). paint.a < 0.5 keeps the model's own silver.
// Vertex alpha ~0.78 is the ACCENT (Nov 27: two-tone bikes): stripes and graphics in a contrast
// colour picked from the paint (white on dark or saturated paint, near-black on pale paint).
// One material for every model and every colour, so a kerb of mixed colours is one draw call.
render_mode cull_back, specular_schlick_ggx;

uniform bool use_custom = false;
instance uniform vec4 paint = vec4(0.0);

varying vec4 v_paint;

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void vertex() {
	v_paint = use_custom ? INSTANCE_CUSTOM : paint;
}

void fragment() {
	float body = 1.0 - step(0.25, COLOR.a);
	float glass = step(0.25, COLOR.a) * (1.0 - step(0.7, COLOR.a));
	float accent = step(0.7, COLOR.a) * (1.0 - step(0.9, COLOR.a));
	vec3 c = COLOR.rgb;
	if (v_paint.a > 0.5) {
		vec3 p = to_linear(v_paint.rgb);
		c = mix(c, p, body);
		float luma = dot(v_paint.rgb, vec3(0.299, 0.587, 0.114));
		vec3 contrast = luma > 0.62 ? vec3(0.012) : vec3(0.83);
		c = mix(c, contrast, accent);
		body = max(body, accent);
	}
	ALBEDO = c;
	// Paint is a soft gloss, glass a dark mirror, everything else matte.
	ROUGHNESS = mix(mix(0.7, 0.36, body), 0.08, glass);
	METALLIC = 0.55 * glass; // the windows pick up the sky instead of reading as black holes
	SPECULAR = mix(mix(0.5, 0.6, body), 0.9, glass);
}
