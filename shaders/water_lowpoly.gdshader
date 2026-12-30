shader_type spatial;
// Canals, the Cooum, ponds and temple tanks (one mesh, one draw call: tools/osm/build_water.py).
// The mesh is a ~4 m triangle lattice: vertices bob a few centimetres and every triangle is shaded
// FLAT (normal from screen-space derivatives), the low-poly facet look. UV.x = distance to the bank
// (shallow -> deep, a thin silt line; the shore stays still so water never pokes through walls),
// UV.y = kind of water: 0 canal, 1 river, 2 pond, 3 temple tank (picks the colours per body).
#include "res://shaders/water_common.gdshaderinc"
// shadows_disabled: water mirrors the sky, so cast shadows hardly read on it, and the shadow-map reads
// they need cost more per pixel than the ripple lookup.
render_mode cull_disabled, specular_disabled, shadows_disabled;

uniform vec3 canal_shallow : source_color = vec3(0.28, 0.35, 0.29);
uniform vec3 canal_deep : source_color = vec3(0.17, 0.29, 0.29);
uniform vec3 river_shallow : source_color = vec3(0.36, 0.41, 0.34);
uniform vec3 river_deep : source_color = vec3(0.15, 0.28, 0.32);
uniform vec3 pond_shallow : source_color = vec3(0.35, 0.40, 0.25);
uniform vec3 pond_deep : source_color = vec3(0.18, 0.28, 0.20);
uniform vec3 tank_shallow : source_color = vec3(0.30, 0.37, 0.27);
uniform vec3 tank_deep : source_color = vec3(0.13, 0.25, 0.21);
uniform vec3 silt_colour : source_color = vec3(0.47, 0.46, 0.37);
uniform vec3 runoff_colour : source_color = vec3(0.36, 0.31, 0.21);
uniform float deep_at_m = 7.0;
uniform float silt_m = 0.5;
uniform float wave_height = 0.045;
uniform float wave_speed = 0.7;
// 0 dry -> 1 monsoon: choppier, browner (run-off), set by WorldChunkStreamer with road wetness.
uniform float monsoon = 0.0;

varying float shore;
varying vec2 noise_uv;
varying vec3 body; // colour by depth: per vertex, the 4 m lattice is finer than the gradient

void vertex() {
	shore = UV.x;
	vec2 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	noise_uv = NOISE_TURN * wp / ripple_tile_m;
	if (!still) {
		noise_uv.y += TIME * ripple_speed / ripple_tile_m.y;
		float t = TIME * wave_speed;
		float w = sin(dot(wp, vec2(0.41, 0.23)) + t * 1.1) + 0.6 * sin(dot(wp, vec2(-0.29, 0.53)) + t * 0.8);
		// Banks stay put; the waves grow over the first ~3 m of water.
		VERTEX.y += w * wave_height * (1.0 + monsoon) * smoothstep(0.3, 3.0, shore);
	}
	vec3 shallow = UV.y < 0.5 ? canal_shallow : (UV.y < 1.5 ? river_shallow : (UV.y < 2.5 ? pond_shallow : tank_shallow));
	vec3 deep = UV.y < 0.5 ? canal_deep : (UV.y < 1.5 ? river_deep : (UV.y < 2.5 ? pond_deep : tank_deep));
	body = mix(mix(shallow, deep, smoothstep(0.0, deep_at_m, shore)), runoff_colour, monsoon * 0.5);
}

void fragment() {
	// Flat per-triangle normal: the low-poly facets, no normal map needed.
	// (dFdy runs down the screen in Godot's view space, hence y then x for an outward normal.)
	vec3 n = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	NORMAL = n.y < -0.2 ? -n : n;
	v_rip = still ? 0.0 : ripples(noise_uv);
	ALBEDO = mix(silt_colour, body * (1.0 + v_rip * ripple_strength * 1.5), clamp(shore / silt_m, 0.4, 1.0));
	v_sky = mirror(dot(NORMAL, VIEW), v_rip);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	vec3 lit = sky_light(LIGHT_COLOR);
	DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * lit;
	if (LIGHT_IS_DIRECTIONAL) {
		float s = dot(NORMAL, normalize(LIGHT + VIEW)) + v_rip * 0.012;
		SPECULAR_LIGHT += lit * (sky_tint * v_sky + clamp((s - 0.992) * 125.0, 0.0, 1.0) * glint * SPECULAR_AMOUNT);
	}
}
