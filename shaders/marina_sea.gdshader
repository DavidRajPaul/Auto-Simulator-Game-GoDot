shader_type spatial;
// The Bay of Bengal: background scenery only (MarinaSeaGuard keeps the auto on land), so this is the
// cheapest water in the game. A flat polygon, one noise lookup, no vertex waves, no shadows, no
// specular model. The noise is stretched along the shore into broad swells and bent by a slow
// sine, so its repeat never shows as a grid across a kilometre of sea.
#include "res://shaders/water_common.gdshaderinc"
render_mode cull_disabled, specular_disabled, shadows_disabled;

uniform vec3 trough_colour : source_color = vec3(0.05, 0.22, 0.29);
uniform vec3 crest_colour : source_color = vec3(0.14, 0.37, 0.41);

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	v_rip = 0.0;
	if (!still) {
		vec2 p = NOISE_TURN * wpos;
		p += sin(p.yx * vec2(0.021, 0.013)) * 11.0;
		p.x -= TIME * ripple_speed;
		v_rip = ripples(p / ripple_tile_m);
	}
	// The sea polygon is wound face-down, so cull_disabled would flip its normal under water.
	NORMAL = VIEW_MATRIX[1].xyz;
	ALBEDO = mix(trough_colour, crest_colour, clamp(0.4 + v_rip * ripple_strength * 4.0, 0.0, 1.0));
	v_sky = mirror(dot(NORMAL, VIEW), v_rip);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	vec3 lit = sky_light(LIGHT_COLOR);
	DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * lit;
	if (LIGHT_IS_DIRECTIONAL) {
		float s = dot(NORMAL, normalize(LIGHT + VIEW)) + v_rip * 0.02;
		SPECULAR_LIGHT += lit * (sky_tint * v_sky + clamp((s - 0.985) * 66.0, 0.0, 1.0) * glint * SPECULAR_AMOUNT);
	}
}
