// Roads, footpaths, paved plots and the open ground: one material, one draw call per chunk.
// The mesh carries a colour per vertex and the surface kind in UV.x; the look comes from
// assets/textures/ground_detail.png (tools/art/make_ground_detail.py): four grey detail maps in
// one texture (R asphalt, G pavers, B concrete, A wear), sampled in world space so nothing
// stretches and chunks join without a seam.
//   kind 0 asphalt (road, junction)   1 footpath pavers   2 road paint
//        3 cement forecourt           4 paver frontage    5 bare ground
// Two lookups per pixel (one with `rich` off, the Low graphics preset).
//
// Roads (docs/CHENNAI_ROADS.md). UV.y is the road's condition (the streamer's world noise, eased
// on arterials): below ~0.3 freshly resurfaced, then worn and dusty, above ~0.72 broken with
// potholes. UV2 = (metres along the road, lanes left/right of the centre line) and COLOR.a =
// half the lane count / 8 (0 = unknown: junctions, odd shapes), so tyre tracks, seams, kerb
// dust and cable trenches follow the road. Cracks and potholes are procedural (no lookup).
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
uniform float wet = 0.0;
// 1 while it is actually raining (rings stop as soon as the rain does; the road stays wet).
uniform float rain_rings = 0.0;
uniform bool rich = true;
// The ground plane has no per-vertex data: it sets its kind and colour here.
uniform float fixed_kind = -1.0;
uniform vec3 fixed_colour : source_color = vec3(0.5, 0.46, 0.4);
// Asphalt showing through worn paint.
uniform vec3 asphalt_colour : source_color = vec3(0.31, 0.31, 0.32);
// The horizon's colour, for the sheen on wet asphalt (sky reflections are off in the Environment).
uniform vec3 sheen_colour : source_color = vec3(0.6, 0.66, 0.72);

varying vec2 wpos;
varying float kind;
varying vec3 tint;
varying float cond;
varying vec2 lane;
varying float half_lanes;

// Mirrored-camera road reflections (High preset, opt-in): RoadReflection.gd compiles a second
// copy of this shader with ROAD_REFLECTIONS defined. Without it none of this is compiled.
#ifdef ROAD_REFLECTIONS
uniform sampler2D reflection_texture : source_color, filter_linear, repeat_disable;
uniform mat4 reflection_matrix;
uniform float reflection_height = 0.06;
uniform float reflection_amount = 0.0;
varying vec3 wpos3;
#endif

float hash21(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x), mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Distance to the nearest border between random cells: a connected, irregular crack net.
float crack_net(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float a = 8.0;
	float b = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			float h = hash21(i + g);
			vec2 q = g + vec2(h, hash21(i + g + 17.0)) - f;
			float d = dot(q, q);
			if (d < a) {
				b = a;
				a = d;
			} else if (d < b) {
				b = d;
			}
		}
	}
	return sqrt(b) - sqrt(a);
}

// A thin line where x is near 0, widened to the pixel size so it fades instead of shimmering.
float line_mask(float x, float width, float aa) {
	return (1.0 - smoothstep(width, width + aa, abs(x))) * min(1.0, width * 2.0 / max(aa, 0.0001));
}

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	kind = fixed_kind >= 0.0 ? fixed_kind : UV.x;
	tint = fixed_kind >= 0.0 ? fixed_colour : srgb_to_linear(COLOR.rgb);
	cond = fixed_kind >= 0.0 ? 0.0 : UV.y;
	lane = UV2;
#ifdef ROAD_REFLECTIONS
	wpos3 = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
#endif
	half_lanes = fixed_kind >= 0.0 ? 0.0 : COLOR.a * 8.0;
}

void fragment() {
	float k = floor(kind + 0.5);
	bool is_road = k == 0.0 || k == 2.0;
	// Detail scale by material: blocks are 20 cm, aggregate is fine, cement is broad.
	float tile = (k == 1.0 || k == 4.0) ? 1.6 : (is_road ? 3.2 : 4.0);
	vec4 d = texture(detail, wpos / tile);
	vec4 m = vec4(0.5, 0.5, 0.5, 0.4);
	if (rich) {
		// Rotated, so repair patches never line up with a road or repeat along it. Its other
		// channels, stretched this far, are the broad tone changes that hide the fine tiling.
		m = texture(detail, mat2(vec2(0.848, 0.53), vec2(-0.53, 0.848)) * wpos / 53.0);
	}
	float wear = m.a;
	vec3 col = tint;
	float rough = 0.95;
	float hole = 0.0;
	float puddle = 0.0;
	float smooth_spot = 0.0; // where a wet film lies flattest (0..1)
	float height = 0.0; // metres, for the fine bump
	float near = 1.0 - smoothstep(12.0, 34.0, length(VERTEX));
	if (is_road) {
		vec3 base = (k == 0.0) ? tint : asphalt_colour;
		float fresh = 1.0 - smoothstep(0.24, 0.36, cond);
		float damaged = smoothstep(0.68, 0.78, cond);
		float worn = clamp(1.0 - fresh - damaged, 0.0, 1.0);
		float stone = d.r - 0.5;
		// Fresh charcoal, sun-bleached grey, and a blotchy darker grey where it has broken up.
		float level = 2.2 * fresh + 2.75 * worn + 2.15 * damaged;
		vec3 road = base * level * (1.0 + stone * (0.7 * fresh + 0.9 * worn + 1.4 * damaged));
		road *= mix(vec3(1.0), vec3(1.05, 1.0, 0.94), worn);
		road *= 1.0 + (m.b - 0.5) * (0.35 + 0.35 * (1.0 - fresh)) + (m.r - 0.5) * 0.18;
		rough = 0.86 + 0.1 * worn + 0.06 * damaged - stone * 0.15;
		height = stone * (0.004 + 0.006 * damaged);

		// Repair patches and short trench scars from the wear map: none on a new surface.
		float patch = step(0.87, wear) * step(0.34, cond);
		float scar = step(0.74, wear) * (1.0 - step(0.87, wear)) * step(0.5, cond);
		road = mix(road, base * 1.0 * (1.0 + stone * 0.6), patch);
		road = mix(road, base * 1.35 * (1.0 + stone * 0.9), scar);

		float track = 0.0;
		float kerb = 0.0;
		float aa = fwidth(wpos.x) + fwidth(wpos.y);
		if (half_lanes > 0.2) {
			float n2 = half_lanes * 2.0;
			float u = lane.y + half_lanes; // lanes from one kerb
			float f = fract(clamp(u, 0.001, n2 - 0.001));
			float inner = half_lanes - abs(lane.y); // lanes in from the nearer kerb
			// Two wheel paths per lane, polished and a shade darker.
			track = (1.0 - smoothstep(0.06, 0.17, abs(abs(f - 0.5) - 0.22))) * step(0.0, inner);
			track *= 0.65 + 0.7 * (m.r - 0.5);
			road *= 1.0 - track * (0.07 * fresh + 0.17 * worn + 0.1 * damaged);
			rough -= track * 0.12;
			kerb = 1.0 - smoothstep(0.02, 0.13 + 0.2 * m.b, inner);
			// Paving joints on new asphalt: along the lane edge and across, every 38 m.
			float joint = line_mask(lane.y - floor(lane.y + 0.5), 0.004, aa * 0.3) * step(0.5, inner);
			joint = max(joint, line_mask((fract(lane.x / 38.0) - 0.5) * 38.0, 0.035, aa));
			road *= 1.0 - joint * fresh * 0.16;
			// A filled cable trench beside the kerb, on some 31 m stretches of older roads.
			float cut = step(0.62, hash21(vec2(floor(lane.x / 31.0), step(0.0, lane.y))));
			float ragged = (d.b - 0.5) * 0.05;
			float trench = cut * (1.0 - fresh) * smoothstep(0.17, 0.19, inner + ragged) * (1.0 - smoothstep(0.38, 0.4, inner + ragged));
			road = mix(road, base * 1.25 * (1.0 + stone * 1.2), trench);
			rough = mix(rough, 0.9, trench);
		}
		// Dust and grit: drifted in from the kerbs, and in blotches on dusty stretches.
		float dusty = smoothstep(0.45, 0.6, cond);
		float drift = dusty * smoothstep(0.46, 0.68, d.b * 0.45 + wear * 0.65) * 0.35;
		drift = max(drift, kerb * (1.0 - 0.75 * fresh) * (0.3 + d.b * 0.5));
		road = mix(road, vec3(0.34, 0.28, 0.2) * (0.75 + 0.5 * d.r), drift * (1.0 - wet * 0.5));
		rough = mix(rough, 0.98, drift);

		// Wandering cracks on older surfaces.
		float crack = 0.0;
		if (rich && near > 0.0 && fresh < 0.1) {
			vec2 warp = vec2(vnoise(wpos * 2.1), vnoise(wpos * 2.1 + 31.0)) * 0.55;
			float line = vnoise(wpos * 0.6 + warp) - 0.5;
			crack = line_mask(line, 0.0028 + 0.005 * damaged, aa * 0.6) * smoothstep(0.46, 0.6, m.b) * near * (1.0 - patch);
		}
		// Broken stretches: crazed areas (alligator cracking), stripped patches showing the stone,
		// and squarish cold-mix repairs.
		if (damaged > 0.01) {
			if (rich && near > 0.0) {
				float crazed = smoothstep(0.5, 0.62, vnoise(wpos * 0.33 + 11.0)) * damaged;
				if (crazed > 0.01) {
					float net = crack_net(wpos * 3.2 + vec2(vnoise(wpos * 5.0), vnoise(wpos * 5.0 + 9.0)) * 0.6);
					crack = max(crack, line_mask(net, 0.015 + 0.045 * vnoise(wpos * 2.0), aa * 3.2) * crazed * near);
				}
			}
			float stripped = smoothstep(0.57, 0.66, vnoise(wpos * 0.55 + 23.0) + stone * 0.25) * damaged * (1.0 - patch);
			road = mix(road, vec3(0.115, 0.095, 0.072) * (0.4 + 1.25 * d.r), stripped * 0.85);
			rough = mix(rough, 0.98, stripped);
			height -= stripped * 0.008;
			vec2 q = wpos + vec2(vnoise(wpos * 1.7), vnoise(wpos * 1.7 + 5.0)) * 0.35;
			vec2 cell = floor(q / vec2(2.3, 1.7));
			vec2 in_cell = abs(fract(q / vec2(2.3, 1.7)) - 0.5);
			float mend = step(0.82, hash21(cell + 41.0)) * step(max(in_cell.x, in_cell.y), 0.36) * damaged;
			road = mix(road, base * 0.95 * (1.0 + stone * 1.3), mend);
			crack *= 1.0 - mend;
		}
		// Broken roads: potholes with a fractured rim and cracked surroundings. The same noise and
		// limit as RoadWear.gd, which is what the wheels feel: change both together.
		float broken = smoothstep(0.72, 0.8, cond);
		if (broken > 0.01) {
			float n = vnoise(wpos * 0.9) * 0.7 + vnoise(wpos * 2.3 + 7.0) * 0.3 + stone * 0.1;
			float limit = 0.14 + 0.07 * broken;
			hole = 1.0 - smoothstep(limit - 0.025, limit, n);
			float rim = (1.0 - smoothstep(limit, limit + 0.045, n)) * (1.0 - hole);
			float around = (1.0 - smoothstep(limit + 0.04, limit + 0.17, n)) * (1.0 - hole);
			if (rich && near > 0.0 && around > 0.01) {
				float net = crack_net(wpos * 4.5 + vec2(vnoise(wpos * 7.0), 0.0) * 0.5);
				crack = max(crack, line_mask(net, 0.035, aa * 4.5) * around * near);
			}
			road = mix(road, road * 1.35 + vec3(0.035, 0.028, 0.02), rim * 0.65);
			// Exposed stones and loose grit in the floor of the hole.
			road = mix(road, vec3(0.1, 0.078, 0.055) * (0.35 + 1.5 * d.r), hole);
			road += vec3(0.07) * step(0.68, d.r) * around * near * broken;
			rough = mix(rough, 0.98, hole);
			height += rim * 0.006 - hole * 0.03;
		}
		road *= 1.0 - crack * 0.36;
		height -= crack * 0.006;
		col = road;
		smooth_spot = clamp(track * 0.8 + (0.46 - m.b) * 2.5, 0.0, 1.0);
		// Shallow muddy water standing in holes and in the low parts of broken stretches.
		puddle = max(hole, damaged * smoothstep(0.58, 0.68, 1.0 - m.b) * (1.0 - patch)) * smoothstep(0.5, 1.0, wet);
		if (k == 2.0) {
			// Thermoplastic paint: crisp when new, then faded, chipped, polished off in the wheel
			// paths, and gone over repairs and holes.
			float chip = d.r * 0.55 + wear * 0.35 + track * 0.25;
			float keep = smoothstep(0.1, 0.34, 1.0 - chip);
			keep = mix(keep * (0.9 - 0.3 * damaged), 0.98, fresh);
			keep *= (1.0 - patch) * (1.0 - hole) * (1.0 - 0.5 * drift) * (1.0 - crack * 0.8);
			vec3 paint = tint * mix(0.62 + 0.3 * d.g, 0.94, fresh);
			col = mix(road, paint, keep);
			rough = mix(rough, 0.62, keep);
			height += keep * 0.002;
		}
	} else if (k == 1.0 || k == 4.0) {
		col = tint * (0.55 + 0.9 * d.g);
		// Footpath stretches relaid in red blocks.
		if (k == 1.0) {
			col = mix(col, col * vec3(1.25, 0.82, 0.72), smoothstep(0.53, 0.57, wear) * (1.0 - step(0.74, wear)) * 0.5);
		}
		rough = 0.9;
	} else if (k == 3.0) {
		col = tint * (0.7 + 0.6 * d.b);
		vec2 j = abs(fract(wpos / 3.0) - 0.5);           // expansion joints every 3 m
		col *= 1.0 - 0.28 * step(0.493, max(j.x, j.y));
		col *= mix(1.0, 0.8, smoothstep(0.42, 0.62, wear));  // damp, shaded corners
		rough = 0.88;
	} else {
		col = tint * (0.6 + 0.8 * (d.b * 0.5 + d.r * 0.5));
		col = mix(col, col * vec3(0.78, 0.76, 0.72), smoothstep(0.3, 0.6, wear));
	}
	// Raindrops ringing on the wet road (Nov 14): one ring per 0.6 m cell, each at its own
	// time, brightest in the puddles; only near the camera (procedural, no texture lookup).
	if (wet > 0.05 && rain_rings > 0.0 && distance(CAMERA_POSITION_WORLD.xz, wpos) < 28.0) {
		vec2 cell = floor(wpos / 0.6);
		float ph = hash21(cell);
		float tt = fract(TIME * 1.7 + ph);
		vec2 c = (cell + 0.2 + 0.6 * vec2(ph, hash21(cell + 3.1))) * 0.6;
		float rr = length(wpos - c);
		float ring = (1.0 - smoothstep(0.0, 0.028, abs(rr - tt * 0.26))) * (1.0 - tt);
		col += vec3(0.3) * ring * wet * rain_rings * (0.45 + 0.55 * max(hole, puddle));
	}
	if (is_road) {
		// Water fills the texture before it makes a mirror: darker first, then a broken gloss.
		float wet_rough = clamp(0.4 - smooth_spot * 0.2 + (d.r - 0.5) * 0.25 + (m.b - 0.5) * 0.4, 0.16, 0.6);
		ALBEDO = mix(col * mix(1.0, 0.62, wet), vec3(0.12, 0.082, 0.048), puddle * 0.9);
		ROUGHNESS = mix(mix(rough, wet_rough, wet), 0.05, puddle);
		SPECULAR = mix(0.5, 0.36, wet); // water reflects less head-on than asphalt, not more
		height *= (1.0 - smoothstep(0.0, 0.25, puddle)) * near;
		if (rich && near > 0.0) {
			// Fine bump from the height's screen derivatives (no normal map, no extra lookup).
			vec3 px = dFdx(VERTEX);
			vec3 py = dFdy(VERTEX);
			vec3 r1 = cross(py, NORMAL);
			vec3 r2 = cross(NORMAL, px);
			float det = dot(px, r1);
			vec3 grad = sign(det) * (dFdx(height) * r1 + dFdy(height) * r2);
			NORMAL = normalize(abs(det) * NORMAL - grad * (1.0 - wet * 0.6));
		}
		if (rich && wet > 0.0) {
			// Grazing-angle sheen of the sky on the water film (Schlick, water F0 = 0.02).
			float f = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
			float fresnel = 0.02 + 0.98 * f * f * f * f * f;
			EMISSION = sheen_colour * fresnel * wet * mix(0.16 + 0.16 * smooth_spot, 0.5, puddle);
#ifdef ROAD_REFLECTIONS
			// Buildings, traffic, trees and lamps. Puddles mirror sharply; asphalt breaks them up
			// and stretches them. Outside the captured picture the sky sheen above remains.
			vec4 clip = reflection_matrix * vec4(wpos3.x, reflection_height, wpos3.z, 1.0);
			if (reflection_amount > 0.0 && clip.w > 0.0) {
				vec2 ruv = clip.xy / clip.w * vec2(0.5, -0.5) + 0.5;
				ruv += vec2(m.r - 0.5, (d.r - 0.5) * 4.0) * 0.03 * (1.0 - puddle);
				vec2 edge = smoothstep(vec2(0.0), vec2(0.07), ruv) * smoothstep(vec2(0.0), vec2(0.07), 1.0 - ruv);
				float amount = reflection_amount * wet * edge.x * edge.y * (1.0 - smoothstep(30.0, 55.0, length(VERTEX)));
				float strength = mix((0.04 + 0.35 * fresnel) * (0.12 + 0.88 * smooth_spot), 0.35 + 0.5 * fresnel, puddle);
				EMISSION = mix(EMISSION, textureLod(reflection_texture, ruv, 0.0).rgb * strength, amount);
				ALBEDO *= 1.0 - 0.3 * amount * strength;
			}
#endif
		}
	} else {
		ALBEDO = col * mix(1.0, 0.78, wet);
		ROUGHNESS = mix(rough, 0.3, wet);
		SPECULAR = mix(0.5, 0.9, wet);
	}
}
