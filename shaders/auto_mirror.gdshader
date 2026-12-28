shader_type spatial;
// Player-auto mirrors. In the driver's view they show the road behind (AutoMirrors, one small
// shared viewport); otherwise plain silvered glass. UV2.x: 1 = left mirror, 2 = right.
render_mode cull_disabled, unshaded;

uniform sampler2D view_tex : source_color, filter_linear;
uniform float has_view = 0.0;
uniform bool mirror_l_broken = false;
uniform bool mirror_r_broken = false;

varying float part;

void vertex() {
	part = floor(UV2.x + 0.5);
}

void fragment() {
	if ((mirror_l_broken && part < 1.5) || (mirror_r_broken && part > 1.5)) {
		discard;
	}
	vec3 col = mix(vec3(0.55, 0.62, 0.68), vec3(0.22, 0.23, 0.24), UV.y);
	if (has_view > 0.5) {
		// A mirror: the image is flipped, and each side looks down its own half.
		float u = (part < 1.5 ? 1.0 : 0.5) - UV.x * 0.5;
		col = texture(view_tex, vec2(u, UV.y)).rgb;
	}
	ALBEDO = col;
}
