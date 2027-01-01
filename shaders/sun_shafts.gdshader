// Light shafts around a low sun (SunShafts.gd): from each pixel step toward the sun's place on
// screen and collect the bright sky seen on the way. Leaves and buildings are dark against that
// sky, so they cut the shafts out by themselves and nothing glows through a wall. The quad covers
// only the area around the sun. Needs one copy of the screen, only while it is visible.
shader_type spatial;
render_mode unshaded, blend_add, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform vec3 sun_direction = vec3(1.0, 0.2, 0.0);
uniform vec3 shaft_colour : source_color = vec3(1.0, 0.7, 0.4);
uniform float strength = 0.0;
// Half size of the quad, in screen heights.
uniform float radius = 0.7;

const int STEPS = 10;

varying vec2 sun_uv;
varying vec2 offset;

void vertex() {
	vec4 clip = PROJECTION_MATRIX * VIEW_MATRIX * vec4(CAMERA_POSITION_WORLD + sun_direction * 100.0, 1.0);
	vec2 ndc = clip.xy / max(clip.w, 0.001);
	sun_uv = ndc * 0.5 + 0.5;
	offset = VERTEX.xy * 2.0;
	float aspect = VIEWPORT_SIZE.x / VIEWPORT_SIZE.y;
	POSITION = vec4(ndc + offset * radius * 2.0 * vec2(1.0 / aspect, 1.0), 0.5, 1.0);
}

void fragment() {
	vec2 step_uv = (sun_uv - SCREEN_UV) / float(STEPS);
	// A per-pixel offset hides the banding of so few steps.
	vec2 uv = SCREEN_UV + step_uv * fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.0058))));
	float light = 0.0;
	float weight = 1.0;
	float total = 0.0;
	for (int i = 0; i < STEPS; i++) {
		float inside = step(0.0, uv.x) * step(uv.x, 1.0) * step(0.0, uv.y) * step(uv.y, 1.0);
		vec3 c = textureLod(screen_tex, uv, 0.0).rgb;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		c *= c; // its screen copy is display-encoded: back to roughly linear, or walls glow too
#endif
		light += smoothstep(0.2, 0.75, dot(c, vec3(0.299, 0.587, 0.114))) * weight * inside;
		total += weight;
		weight *= 0.88;
		uv += step_uv;
	}
	float fade = 1.0 - smoothstep(0.35, 1.0, length(offset));
	ALBEDO = shaft_colour * (light / total) * fade * fade * strength;
}
