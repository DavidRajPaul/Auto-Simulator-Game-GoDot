// Procedural concrete, paint and stone for the Kodambakkam bridge and its frontages.
// UV = metres along and up the surface; UV2.x = which finish. Vertex colour is the base paint.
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

void fragment() {
	int kind = int(UV2.x + 0.5);
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	float rough = 0.9;
	float grain = noise(UV * 9.0);
	float stain = noise(vec2(UV.x * 1.7, UV.y * 0.35));
	vec3 albedo = base * (0.9 + 0.2 * grain) * (0.82 + 0.28 * stain);
	if (kind == 1) { // black chevrons on the crash wall
		float v = fract((UV.x + abs(UV.y - 0.42) * 1.1) / 0.9);
		if (v < 0.5 && UV.y < 0.74 && UV.y > 0.08) {
			albedo = vec3(0.016) * (0.8 + 0.8 * grain);
			rough = 0.65;
		}
	} else if (kind == 2) { // speckled granite panels with joints
		float fleck = hash(floor(UV * 45.0));
		albedo = base * (0.65 + 0.7 * fleck);
		if (fract(UV.x / 1.25) < 0.025) {
			albedo *= 0.45;
		}
		rough = 0.55;
	} else if (kind == 3) { // footpath pavers
		vec2 cell = fract(vec2(UV.x / 0.4 + step(0.5, fract(UV.y / 0.8)) * 0.5, UV.y / 0.4));
		if (cell.x < 0.05 || cell.y < 0.05) {
			albedo *= 0.6;
		}
	} else if (kind == 4) { // reflective band: catches headlights after dark
		EMISSION = base * night * 1.4;
		rough = 0.3;
	}
	ALBEDO = albedo;
	ROUGHNESS = rough;
}
