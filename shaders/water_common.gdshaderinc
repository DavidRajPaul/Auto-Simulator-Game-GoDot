// Shared by water_lowpoly (canals, river, ponds, temple tanks) and marina_sea (the ocean backdrop).
// Opaque, one pass, at most one texture lookup, no screen / depth reads and no real reflection:
// the "sky" in the water is the sun or moon light's own colour times a Fresnel term, so it is pale
// blue at noon, orange at sunset and dim blue at night without any script feeding it.
// Look presets: assets/materials/water_inland.tres and water_ocean.tres.

// ground_detail.png, the streets' own noise (already in memory). Read through a high mip, so it is
// a soft 30 cm+ noise here, never asphalt grain.
uniform sampler2D ripple_noise : filter_linear_mipmap, repeat_enable, hint_default_white;
// Low graphics preset: no lookup, no waves, nothing moves.
uniform bool still = false;
uniform vec3 sky_tint : source_color = vec3(0.70, 0.77, 0.83);
// Share of the sky the water mirrors at the flattest angle (0 none).
uniform float sky_reflection : hint_range(0.0, 1.0) = 0.4;
// How much the ripples break up the colour and the mirrored sky.
uniform float ripple_strength : hint_range(0.0, 2.0) = 0.7;
// Broken sun / moon sparkle.
uniform float glint : hint_range(0.0, 1.0) = 0.2;
// Metres one noise tile covers (across the wind, along the wind).
uniform vec2 ripple_tile_m = vec2(9.0, 23.0);
uniform float ripple_speed = 0.35; // m/s

varying float v_sky;
varying float v_rip;

const float NOISE_BIAS = 3.0;
// The noise is turned off the map axes so its repeat never lines up with a bank, road or the shore.
const mat2 NOISE_TURN = mat2(vec2(0.848, 0.530), vec2(-0.530, 0.848));

// -0.5..0.5, two channels of one lookup.
float ripples(vec2 uv) {
	vec4 n = texture(ripple_noise, uv, NOISE_BIAS);
	return (n.r + n.b) * 0.5 - 0.5;
}

// Schlick's Fresnel with the surface tilted by the ripple.
float mirror(float facing, float rip) {
	float f = 1.0 - clamp(facing + rip * ripple_strength * 0.35, 0.0, 1.0);
	float f2 = f * f;
	return f2 * f2 * f * sky_reflection;
}

// Water shows the whole sky, not only the sun: a low orange sun under a pink sky must not turn green
// water brown. Keeps the light's brightness and part of its hue.
vec3 sky_light(vec3 light_colour) {
	float level = dot(light_colour, vec3(0.3333)) / PI;
	vec3 lit = mix(vec3(level), light_colour / PI, 0.35);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// The OpenGL fallback adds a shadowed sun (Medium / High) as a second pass in display space,
	// which bleached the water by day. The moon and the Low preset's sun come in the first pass.
	if (!still) lit /= 1.0 + level * 1.6;
#endif
	return lit;
}
