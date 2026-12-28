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
varying vec3 rest_pos; // before any movement: the finishes stay put on the part

const vec3 HUB = vec3(0.0, 21.6, 109.7);
const vec3 STEER_AXIS = vec3(0.030, 0.898, -0.439);
const vec3 WIPER_PIVOT = vec3(-2.6, 113.4, 92.4);
const vec3 WIPER_AXIS = vec3(0.0, 0.475, 0.880);

vec3 turn(vec3 v, vec3 k, float a) {
	return v * cos(a) + cross(k, v) * sin(a) + k * dot(k, v) * (1.0 - cos(a));
}

// Smooth value noise for procedural surface detail (no textures, no extra memory).
float hash3(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	role = floor(UV2.x + 0.5);
	rest_pos = VERTEX;
	int motion = int(floor(UV2.y + 0.5));
	vec3 pivot = vec3(0.0);
	vec3 axis = vec3(1.0, 0.0, 0.0);
	float angle = 0.0;
	if (motion == 2) { pivot = HUB; angle = front_spin; }
	else if (motion == 3) { pivot = vec3(0.0, 110.8, 64.5); angle = twist; }
	else if (motion == 4) { pivot = vec3(3.0, 115.5, 67.2); axis = vec3(0.0, 0.0, 1.0); angle = needle; }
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
		// Road-dusty rubber, clearly lighter than wet tar, with tread ribs round the crown.
		col = vec3(0.045) * (0.85 + 0.3 * vnoise(rest_pos * 0.9));
		col *= 1.0 - 0.45 * step(0.7, fract(rest_pos.x * 0.55));
		rough = 0.85;
	} else if (r == 13) {
		col = vec3(0.16);
		rough = 0.7;
	} else if (r == 42) {
		col = vec3(0.02);
		rough = 0.2;
		glow = vec3(0.24, 0.17, 0.07); // a soft backlight behind the dial marks
	} else if (r == 50) {
		// Brushed chrome: fine streaks along the bar, a little hand polish and grime.
		float brush = vnoise(vec3(rest_pos.x * 0.6, rest_pos.y * 22.0, rest_pos.z * 22.0));
		float grime = vnoise(rest_pos * 0.35);
		col = vec3(0.62, 0.64, 0.66) * (0.82 + 0.3 * brush) * (0.85 + 0.25 * grime);
		rough = 0.18 + 0.28 * brush;
		metal = 0.75;
		glow = col * 0.4;
	} else if (r == 51) {
		// Moulded rubber grip: raised rings every 7 mm, shinier where the palm rubs.
		float ring = 0.5 + 0.5 * cos(rest_pos.x * 8.9);
		col = vec3(0.028) * (0.6 + 0.8 * ring) * (0.85 + 0.3 * vnoise(rest_pos * 3.0));
		rough = mix(0.95, 0.55, ring);
		glow = vec3(0.075) * (0.4 + ring);
	} else if (r == 52) {
		// Black powder coat with an orange-peel grain.
		float grain = vnoise(rest_pos * 4.0);
		col = vec3(0.022) * (0.8 + 0.5 * grain);
		rough = 0.3 + 0.2 * grain;
		metal = 0.2;
		glow = vec3(0.055);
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
