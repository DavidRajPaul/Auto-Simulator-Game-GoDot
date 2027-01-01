// Procedural painted-temple materials with their own relief. UV in metres (v runs down the
// wall), UV2.x = finish, UV2.y = how far a cloth flag swings. Vertex colour is the paint.
shader_type spatial;
render_mode cull_disabled;

uniform float night = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Surface height in metres for each finish.
float relief(vec2 uv, int kind) {
	if (kind == 2) { // carved door: framed panels, each with a brass boss
		vec2 c = fract(uv / vec2(0.62, 0.7));
		float frame = smoothstep(0.08, 0.14, min(min(c.x, 1.0 - c.x), min(c.y, 1.0 - c.y)));
		float boss = 1.0 - smoothstep(0.08, 0.17, length((c - 0.5) * vec2(0.62, 0.7)));
		return frame * -0.03 + boss * 0.05;
	}
	if (kind == 4) { // lattice screen
		vec2 c = abs(fract(vec2(uv.x + uv.y, uv.x - uv.y) / 0.22) - 0.5);
		return step(0.34, max(c.x, c.y)) * 0.025;
	}
	if (kind == 5) { // corrugated sheet
		return sin(uv.x * 42.0) * 0.012;
	}
	if (kind == 0) { // painted stucco: mouldings as shallow courses
		return smoothstep(0.42, 0.5, abs(fract(uv.y / 0.46) - 0.5)) * 0.02 + noise(uv * 14.0) * 0.004;
	}
	return noise(uv * 11.0) * 0.006;
}

void vertex() {
	if (UV2.y > 0.0) {
		VERTEX += NORMAL.xyz * sin(TIME * 4.0 + VERTEX.x * 3.0 + VERTEX.z * 3.0) * 0.07 * UV2.y;
		VERTEX.x += sin(TIME * 2.3 + VERTEX.x) * 0.04 * UV2.y;
	}
}

void fragment() {
	int kind = int(UV2.x + 0.5);
	vec3 albedo = pow(COLOR.rgb, vec3(2.2));
	float rough = 0.82;
	float grain = noise(UV * 8.0);
	albedo *= 0.9 + 0.2 * grain;
	float drip = noise(vec2(UV.x * 5.0, UV.y * 0.28));
	if (kind == 1) { // weathered whitewash: long dark rain streaks
		albedo *= 1.0 - 0.22 * smoothstep(0.6, 0.9, drip);
		albedo *= 0.92 + 0.14 * noise(UV * 1.3);
	} else if (kind == 0) {
		albedo *= 1.0 - 0.2 * smoothstep(0.6, 0.9, drip);
	} else if (kind == 2) {
		albedo *= 0.75 + 0.5 * noise(vec2(UV.x * 30.0, UV.y * 2.0));
		rough = 0.55;
		if (length((fract(UV / vec2(0.62, 0.7)) - 0.5) * vec2(0.62, 0.7)) < 0.11) {
			albedo = vec3(0.55, 0.36, 0.08);
			METALLIC = 0.7;
			rough = 0.35;
		}
	} else if (kind == 3) { // gilt and painted brass
		METALLIC = 0.75;
		rough = 0.32;
		EMISSION = albedo * night * 0.22;
	} else if (kind == 5) {
		rough = 0.5;
		METALLIC = 0.4;
	}
	float e = 0.012;
	float h = relief(UV, kind);
	vec2 slope = vec2(relief(UV + vec2(e, 0.0), kind) - h, relief(UV + vec2(0.0, e), kind) - h) / e;
	NORMAL_MAP = normalize(vec3(-slope.x, slope.y, 1.0)) * 0.5 + 0.5;
	ALBEDO = albedo;
	ROUGHNESS = rough;
	// The tower is floodlit from below after dark.
	if (kind != 3) {
		EMISSION = albedo * night * 0.16;
	}
}
