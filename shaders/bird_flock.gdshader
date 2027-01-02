shader_type spatial;
// The birds of BirdFlock.gd: ONE MultiMesh, no texture. The script flies, lands and sits them
// (instance transforms); this shader only beats and folds the wings.
// INSTANCE_CUSTOM = (wingbeat amplitude, wingbeats per second, phase rad, folded 0..1).
// UV.x = how far out along a wing (0 root, 1 tip), UV.y = part (0 body, 1 wing, 2 head).
// COLOR.a < 0.75 paints the head white (brahminy kite).
render_mode cull_disabled, specular_disabled;

varying vec3 v_col;

void vertex() {
	vec3 v = VERTEX;
	float wing = step(0.5, UV.y) * (1.0 - step(1.5, UV.y));
	float fold = INSTANCE_CUSTOM.w * wing;
	v.x *= 1.0 - 0.86 * fold;
	v.z -= 0.24 * fold * UV.x;
	float beat = sin(TIME * INSTANCE_CUSTOM.y * 6.2831 + INSTANCE_CUSTOM.z);
	v.y += beat * INSTANCE_CUSTOM.x * abs(v.x) * UV.x;
	VERTEX = v;
	float white_head = step(1.5, UV.y) * (1.0 - step(0.75, COLOR.a));
	v_col = mix(COLOR.rgb, vec3(0.93), white_head);
}

void fragment() {
	ALBEDO = v_col;
	ROUGHNESS = 0.9;
}
