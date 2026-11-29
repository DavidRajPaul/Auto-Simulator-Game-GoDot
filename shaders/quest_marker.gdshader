shader_type spatial;
// Side quest marker: flat ring + small gem. The gem (UV.x = 1) spins and bobs about its own axis.
// Nov 29: driving through a marker put the chase camera inside the gem, and for two or three frames
// it filled the screen as a giant white wedge (found by tests/probe_lamp_pops.tscn PIXELS=1). Like
// GTA's markers, the gem now dissolves as the camera comes close (dithered, so it stays opaque and
// needs no sorting): gone within GEM_GONE_M, whole beyond GEM_FULL_M.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_opaque;

const float GEM_GONE_M = 2.5;
const float GEM_FULL_M = 7.0;

varying float gem;
varying float cam_d;

void vertex() {
	gem = UV.x;
	if (UV.x > 0.5) {
		float a = TIME * 1.6;
		float c = cos(a);
		float s = sin(a);
		VERTEX.xz = mat2(vec2(c, s), vec2(-s, c)) * VERTEX.xz;
		VERTEX.y += sin(TIME * 2.0) * 0.12;
	}
	cam_d = distance((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD);
}

void fragment() {
	if (gem > 0.5) {
		float keep = smoothstep(GEM_GONE_M, GEM_FULL_M, cam_d);
		float threshold = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
		if (keep < threshold) {
			discard;
		}
	}
	ALBEDO = COLOR.rgb;
}
