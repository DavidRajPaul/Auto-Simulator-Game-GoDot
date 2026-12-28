shader_type spatial;
// The player auto's solid and moving parts: one surface, one draw call. UV2.x = colour role,
// UV2.y = motion group (both baked by tools/assets/export_player_auto.py). Mesh space: cm,
// front +Z, +X = the auto's left.
render_mode cull_back;

uniform vec3 body_colour : source_color = vec3(0.98, 0.76, 0.02);
uniform vec3 rim_colour : source_color = vec3(0.72, 0.74, 0.76);
// Lamp levels, 0 = off.
uniform float head_on = 0.0;
uniform float tail_on = 0.0;
uniform float brake_on = 0.0;
uniform float ind_left = 0.0;
uniform float ind_right = 0.0;
uniform float lamp_broken = 0.0;
// Controls (radians).
uniform float steer = 0.0;
uniform float front_spin = 0.0;
uniform float rear_spin = 0.0;
uniform float twist = 0.0;
uniform float pedal = 0.0;
uniform float needle = -2.2;
uniform float wiper = 0.0;

varying float role;

const vec3 HUB = vec3(0.0, 21.6, 109.7);
const vec3 STEER_AXIS = vec3(0.032, 0.883, -0.468);
const vec3 WIPER_PIVOT = vec3(-2.6, 113.4, 92.4);
const vec3 WIPER_AXIS = vec3(0.0, 0.475, 0.880);

vec3 turn(vec3 v, vec3 k, float a) {
	return v * cos(a) + cross(k, v) * sin(a) + k * dot(k, v) * (1.0 - cos(a));
}

void vertex() {
	role = floor(UV2.x + 0.5);
	int motion = int(floor(UV2.y + 0.5));
	vec3 pivot = vec3(0.0);
	vec3 axis = vec3(1.0, 0.0, 0.0);
	float angle = 0.0;
	if (motion == 2) { pivot = HUB; angle = front_spin; }
	else if (motion == 3) { pivot = vec3(0.0, 103.8, 64.5); angle = twist; }
	else if (motion == 4) { pivot = vec3(3.0, 108.5, 67.2); axis = vec3(0.0, 0.0, 1.0); angle = needle; }
	else if (motion == 5) { pivot = vec3(0.0, 22.4, -85.6); angle = rear_spin; }
	else if (motion == 6) { pivot = vec3(0.0, 35.6, 68.0); angle = -pedal; }
	else if (motion == 7) { pivot = WIPER_PIVOT; axis = WIPER_AXIS; angle = wiper; }
	if (angle != 0.0) {
		VERTEX = pivot + turn(VERTEX - pivot, axis, angle);
		NORMAL = turn(NORMAL, axis, angle);
	}
	// Front wheel, handlebar, grips and needle all turn about the steering column.
	if (motion >= 1 && motion <= 4) {
		VERTEX = HUB + turn(VERTEX - HUB, STEER_AXIS, steer);
		NORMAL = turn(NORMAL, STEER_AXIS, steer);
	}
}

void fragment() {
	int r = int(role + 0.5); // interpolation can leave 12 as 11.999
	if (r == 40) {
		discard; // the model's painted fare digits: the live meter is drawn over them
	}
	vec3 col = COLOR.rgb;
	float rough = 0.55;
	float metal = 0.0;
	vec3 glow = vec3(0.0);
	if (r == 10) {
		col = body_colour;
		rough = 0.4;
	} else if (r == 11) {
		col = rim_colour;
		rough = 0.3;
		metal = 0.6;
	} else if (r == 12) {
		col = vec3(0.018);
		rough = 0.92;
	} else if (r == 30) {
		float on = head_on * (1.0 - lamp_broken);
		col = mix(vec3(0.62, 0.64, 0.66), vec3(0.05), lamp_broken);
		rough = 0.08;
		// Hot centre, softer towards the chrome edge (fresnel-like falloff).
		float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		glow = vec3(1.0, 0.94, 0.8) * on * (1.2 + 3.0 * pow(face, 3.0));
	} else if (r == 31) {
		col = vec3(0.35, 0.02, 0.02);
		rough = 0.15;
		glow = vec3(1.0, 0.04, 0.02) * max(tail_on * 0.5, brake_on * 2.6);
	} else if (r == 32 || r == 33) {
		col = vec3(0.45, 0.2, 0.01);
		rough = 0.15;
		glow = vec3(1.0, 0.5, 0.02) * (r == 32 ? ind_left : ind_right) * 2.8;
	}
	if (r == 41) {
		glow = col * 0.9; // the dial's needle and marks are backlit, readable at dawn and night
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
	EMISSION = glow;
}
