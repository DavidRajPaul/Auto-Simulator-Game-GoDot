shader_type spatial;
// Chennai facades from one 8×8 atlas (assets/textures/facade_atlas.png). One draw call per chunk.
//   UV  = repeating bay/floor coordinates (u: window bays along the wall, v: floors from the ground)
//   UV2 = atlas cell (column, row) for this quad
//   COLOR = the building's paint; atlas alpha says where paint applies (plaster) vs. fixed colours.
// At night the glow atlas lights windows, shop interiors and signboards.

uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D glow : source_color, filter_linear_mipmap, repeat_disable;
uniform float night : hint_range(0.0, 1.0) = 0.0;
// Procedural plaster normals (tools/art/make_pbr_detail.py, RG), sampled in world metres.
uniform sampler2D pbr : filter_linear_mipmap, repeat_enable;
uniform bool rich = false;
// Invented shop names (tools/art/make_shop_names.py, white = lettering). Which name a board gets
// rides in COLOR.a, set per shop bay by WorldChunkStreamer.
uniform sampler2D names : filter_linear_mipmap, repeat_disable;
uniform float name_count = 120.0;
varying flat float name_seed;
const vec3 BOARD[6] = vec3[](vec3(0.55, 0.012, 0.01), vec3(0.008, 0.07, 0.36), vec3(0.89, 0.52, 0.007),
	vec3(0.012, 0.22, 0.05), vec3(0.18, 0.01, 0.15), vec3(0.95, 0.92, 0.84));
varying vec3 wpos;
varying vec3 wnormal;
uniform vec2 cells = vec2(8.0, 8.0);
// Atlas width in pixels: the mip level is capped so far walls never blend neighbouring cells.
uniform float atlas_px = 2048.0;
const float MAX_TEXELS_PER_PIXEL = 4.0;
// Shift clock 0–24 (WorldChunkStreamer). Push-cart shops carry open-only / closed-only parts:
// UV2.y = atlas row + 100 * gate (gate 1 = open part, 2 = closed part), UV = 0.3 + open hour,
// 0.5 + close hour (close may pass 24; open == close = shut all day). The wrong part collapses to
// a point. The gate must NOT be read from UV: roof UVs are world metres / 6 and run into the
// hundreds, so a UV test caught real roofs and stretched them across the sky.
uniform float clock_hour = 12.0;

// Moving cloth (shop awnings, stall tarps and umbrellas, balcony washing, festival flags): UV2.x = 100 + sway weight (0 fixed at the wall, 1 the flap's free hem) and
// UV.x = 0.3 + outward heading in degrees (+360 = hung cloth, swings outward only).
// Position-only motion, so shared edges stay joined.
global uniform float wind_strength;
global uniform float wind_gust;
const float FLAP_M = 0.1;   // hem travel in a strong wind
const float WAVE_K = 2.6;   // ripple along the shop front (rad/m, about 2.4 m long)

varying vec2 cell;
varying vec3 paint;
varying float ground_dirt;

vec3 srgb_to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void vertex() {
	cell = UV2;
	name_seed = floor(COLOR.a * 255.0 + 0.5);
	if (UV2.y > 50.0) {
		float gate = floor(UV2.y / 100.0);
		cell.y = UV2.y - gate * 100.0;
		float open_h = floor(UV.x);
		float close_h = floor(UV.y);
		bool is_open = (clock_hour >= open_h && clock_hour < close_h) || (clock_hour + 24.0 >= open_h && clock_hour + 24.0 < close_h);
		if (is_open != (gate < 1.5)) {
			VERTEX = vec3(0.0);
		}
	}
	if (UV2.x > 50.0) {
		float w = UV2.x - 100.0;
		cell = vec2(7.0, 0.0);
		float hung = step(360.0, floor(UV.x));
		float heading = radians(floor(UV.x));
		vec3 out_dir = vec3(cos(heading), 0.0, sin(heading));
		vec3 along = vec3(-out_dir.z, 0.0, out_dir.x);
		vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float s = dot(world, along);
		// Neighbouring shops are out of step (the wall line gives each street its own phase).
		float phase = s * WAVE_K + dot(world, out_dir) * 1.3;
		float amp = FLAP_M * clamp(0.35 + 0.65 * wind_strength + 0.5 * wind_gust, 0.0, 1.3);
		float a1 = phase - TIME * 3.1;
		float a2 = phase * 1.7 - TIME * 4.7 + 1.9;
		float wave = 0.7 * sin(a1) + 0.3 * sin(a2);
		wave = mix(wave, 0.5 + 0.5 * wave, hung);
		float slope = (0.7 * WAVE_K * cos(a1) + 0.3 * WAVE_K * 1.7 * cos(a2)) * amp * w;
		VERTEX += (out_dir * 0.8 + vec3(0.0, 0.45, 0.0)) * wave * amp * w;
		// Tilt the normal with the ripple so the light shows the folds.
		float face_sign = (dot(NORMAL, out_dir) + NORMAL.y) >= 0.0 ? 1.0 : -1.0;
		NORMAL = normalize(NORMAL - along * slope * face_sign);
	}
	// Soften the palette a touch: sun-bleached Chennai paint, not fresh poster colours.
	paint = mix(srgb_to_linear(COLOR.rgb), vec3(0.75), 0.18);
	// Road dust and rain splash: painted plaster darkens over its first metre above the ground.
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	ground_dirt = 1.0 - smoothstep(0.0, 1.3, wpos.y);
}

void fragment() {
	// Keep a 2% gutter so bilinear filtering never bleeds into the neighbouring cell,
	// and take mip derivatives from the continuous UV (fract() would cause seams).
	vec2 f = clamp(vec2(fract(UV.x), 1.0 - fract(UV.y)), 0.02, 0.98);
	vec2 auv = (cell + f) / cells;
	vec2 dx = dFdx(UV) / cells;
	vec2 dy = dFdy(UV) / cells;
	float reach = max(length(dx), length(dy)) * atlas_px;
	if (reach > MAX_TEXELS_PER_PIXEL) {
		dx *= MAX_TEXELS_PER_PIXEL / reach;
		dy *= MAX_TEXELS_PER_PIXEL / reach;
	}
	vec4 t = textureGrad(atlas, auv, dx, dy);
	ALBEDO = mix(t.rgb, t.rgb * paint * (1.0 - 0.16 * ground_dirt), t.a);
	ROUGHNESS = mix(0.35, 0.92, t.a);
	SPECULAR = 0.3;
	EMISSION = textureGrad(glow, auv, dx, dy).rgb * night * 0.85;
	// Shop boards: every one carries its own name (Tamil, then English) above the trade.
	int cx = int(cell.x + 0.5);
	int cy = int(cell.y + 0.5);
	int trade = -1;
	if (cy == 1 && cx >= 2) {
		trade = cx == 2 ? 13 : cx - 3;
	} else if (cy == 2) {
		trade = 5 + cx;
	}
	vec2 b = vec2((fract(UV.x) - 0.012) / 0.976, (fract(UV.y) - 0.758) / 0.222);
	if (trade >= 0 && b == clamp(b, 0.0, 1.0)) {
		float who = mod(name_seed, name_count);
		int colour = int(mod(name_seed * 7.0 + float(trade), 6.0));
		bool light = colour == 2 || colour == 5;
		float t = 1.0 - b.y; // from the top: name 0..0.72, trade below
		vec2 at;
		vec2 size;
		if (t < 0.72) {
			at = vec2(mod(who, 4.0) * 512.0, floor(who / 4.0) * 96.0);
			size = vec2(512.0, 96.0);
			t /= 0.72;
		} else {
			at = vec2(float(trade % 4) * 512.0, 3744.0 + float(trade / 4) * 32.0);
			size = vec2(512.0, 32.0);
			t = (t - 0.72) / 0.28;
		}
		vec2 sheet = vec2(2048.0, 4096.0);
		vec2 nuv = (at + vec2(b.x, clamp(t, 0.02, 0.98)) * size) / sheet;
		vec2 per_uv = vec2(512.0 / 0.976, -512.0) / sheet; // about one board per bay
		float ink = textureGrad(names, nuv, dFdx(UV) * per_uv, dFdy(UV) * per_uv).r;
		vec3 lettering = light ? vec3(0.02, 0.02, 0.05) : vec3(0.98, 0.94, 0.8);
		vec3 face = mix(BOARD[colour], lettering, ink);
		if (b.x < 0.018 || b.x > 0.982) {
			face = light ? vec3(0.55, 0.012, 0.01) : vec3(0.95, 0.6, 0.02);
		}
		ALBEDO = face;
		ROUGHNESS = 0.5;
		EMISSION = face * night * 0.75;
	}
	vec3 wn = normalize(wnormal);
	// Painted plaster only (atlas alpha): grain, uneven roughness and rain stains.
	if (rich && abs(wn.y) < 0.5) {
		vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), wn));
		vec2 puv = vec2(dot(wpos, side), wpos.y);
		vec2 n = (texture(pbr, puv / 2.0).rg * 2.0 - 1.0) * 0.5 * t.a;
		NORMAL = normalize((VIEW_MATRIX * vec4(wn + side * n.x + vec3(0.0, n.y, 0.0), 0.0)).xyz);
		float stain = texture(pbr, puv * vec2(0.23, 0.07)).r - 0.5;
		ALBEDO *= 1.0 + stain * 0.35 * t.a;
		ROUGHNESS = clamp(ROUGHNESS - abs(n.x) * 0.3, 0.3, 1.0);
	}
}
