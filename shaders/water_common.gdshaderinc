// Namma Auto water family. UV.x = baked bank distance in metres, UV.y = body kind
// (0 canal, 1 river, 2 pond, 3 tank, 4 ocean, 5 puddle). Fixed shore = zero displacement.
// WATER_SCREEN is defined only by water_advanced.gdshader: never trigger a screen/depth
// copy on the cheap opaque shader merely because an unused uniform exists.
global uniform vec2 wind_dir;
global uniform float wind_strength;
global uniform float rain_intensity;
global uniform float water_night_factor;
global uniform vec3 water_sky_colour;
uniform int quality_tier : hint_enum("Low", "Medium", "High") = 1;
uniform bool still = false;
uniform int body_kind : hint_enum("Canal", "River", "Pond", "Tank", "Ocean", "Puddle") = 0;
uniform bool use_mesh_kind = true;
uniform bool displacement_enabled = true;
uniform bool gerstner_enabled = true;
uniform bool foam_enabled = true;
uniform bool ripple_enabled = true;
uniform bool rain_enabled = true;
uniform bool reflection_enabled = true;
uniform bool depth_fade_enabled = true;
uniform bool refraction_enabled = true;
uniform bool caustics_enabled = true;
uniform float night_bioluminescence : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D ripple_noise : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform vec3 canal_shallow : source_color = vec3(0.28, 0.35, 0.29);
uniform vec3 canal_deep : source_color = vec3(0.17, 0.29, 0.29);
uniform vec3 river_shallow : source_color = vec3(0.36, 0.41, 0.34);
uniform vec3 river_deep : source_color = vec3(0.15, 0.28, 0.32);
uniform vec3 pond_shallow : source_color = vec3(0.35, 0.40, 0.25);
uniform vec3 pond_deep : source_color = vec3(0.18, 0.28, 0.20);
uniform vec3 tank_shallow : source_color = vec3(0.26, 0.43, 0.32);
uniform vec3 tank_deep : source_color = vec3(0.10, 0.24, 0.18);
uniform vec3 ocean_shallow : source_color = vec3(0.10, 0.46, 0.48);
uniform vec3 ocean_deep : source_color = vec3(0.035, 0.19, 0.31);
uniform vec3 puddle_shallow : source_color = vec3(0.38, 0.33, 0.25);
uniform vec3 puddle_deep : source_color = vec3(0.20, 0.19, 0.15);
uniform vec3 runoff_colour : source_color = vec3(0.36, 0.31, 0.21);
uniform vec3 foam_colour : source_color = vec3(0.76, 0.85, 0.79);
uniform vec3 sky_tint : source_color = vec3(0.70, 0.77, 0.83);
uniform float sky_reflection : hint_range(0.0, 1.0) = 0.40;
uniform float ripple_strength : hint_range(0.0, 2.0) = 0.7;
uniform float glint : hint_range(0.0, 1.0) = 0.20;
uniform vec2 ripple_tile_m = vec2(9.0, 23.0);
uniform float ripple_speed = 0.35;
uniform float deep_at_m = 7.0;
uniform float depth_fade_m = 1.1;
uniform float wave_height = 0.045;
uniform float wave_length = 16.0;
uniform float wave_speed = 0.7;
uniform float steepness : hint_range(0.0, 0.8) = 0.22;
uniform float fade_start = 65.0;
uniform float fade_end = 180.0;
uniform float foam_width = 0.65;
uniform float foam_strength : hint_range(0.0, 1.0) = 0.38;
uniform float rain_response : hint_range(0.0, 2.0) = 0.7;
uniform float refraction_strength : hint_range(0.0, 0.05) = 0.009;
uniform float caustics_strength : hint_range(0.0, 1.0) = 0.30;
// Historical local value kept for WorldChunkStreamer and editor; global rain drives rings.
uniform float monsoon = 0.0;
#ifdef WATER_SCREEN
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D scene_colour : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D planar_texture : repeat_disable, filter_linear, hint_default_black;
uniform bool planar_enabled = false;
uniform mat4 planar_view_projection;
uniform float planar_height = -0.02;
uniform float planar_strength : hint_range(0.0, 1.0) = 0.65;
#endif

varying vec3 water_world;
varying vec2 ripple_uv;
varying vec3 body_shallow;
varying vec3 body_deep;
varying float shore_m;
varying float near_weight;
varying float kind;
varying float wave_crest;
varying float v_sky;
varying float v_rip;

// A single ring per cell, phase/centre hashed, no texture or neighbour loop.
float water_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float water_ring(vec2 p, float t) {
	vec2 cell = floor(p);
	float seed = water_hash(cell);
	vec2 centre = vec2(0.5) + (vec2(seed, water_hash(cell + 13.7)) - 0.5) * 0.28;
	float life = fract(t * (0.85 + seed * 0.3) + seed);
	float edge = abs(length(fract(p) - centre) - life * 0.33);
	return (1.0 - smoothstep(0.012, 0.04, edge)) * (1.0 - life);
}
vec3 water_wave(vec2 p, vec2 dir, float wavelength, float amplitude, float time, float q) {
	float k = TAU / max(wavelength, 0.1);
	float phase = k * dot(dir, p) - time * sqrt(9.81 * k);
	return vec3(dir.x * q * amplitude * cos(phase), amplitude * sin(phase), dir.y * q * amplitude * cos(phase));
}

void vertex() {
	vec3 wp = VERTEX;
	kind = use_mesh_kind ? UV.y : float(body_kind);
	shore_m = max(UV.x, 0.0);
	float ocean = step(3.5, kind) * (1.0 - step(4.5, kind));
	float calm = mix(1.0, 0.45, step(2.5, kind) * (1.0 - step(3.5, kind)) * float(use_mesh_kind));
	float wet = max(monsoon, rain_intensity);
	float camera_distance = distance(wp.xz, CAMERA_POSITION_WORLD.xz);
	near_weight = 1.0 - smoothstep(fade_start, max(fade_start + 1.0, fade_end), camera_distance);
	vec2 dir = normalize(wind_dir + vec2(0.0001, 0.0));
	vec2 side = vec2(-dir.y, dir.x);
	ripple_uv = vec2(dot(wp.xz, side), dot(wp.xz, dir)) / max(ripple_tile_m, vec2(0.1));
	wave_crest = 0.0;
	if (!still && quality_tier > 0) {
		ripple_uv.y += TIME * ripple_speed * (0.4 + wind_strength) / max(ripple_tile_m.y, 0.1);
		if (displacement_enabled && near_weight > 0.0) {
			float bank = smoothstep(0.1, mix(3.0, 28.0, ocean), shore_m);
			float amp = wave_height * calm * (0.45 + 0.65 * wind_strength + wet * 0.3);
			float t = TIME * wave_speed;
			vec3 w = water_wave(wp.xz, dir, wave_length, amp, t, gerstner_enabled ? steepness : 0.0);
			if (gerstner_enabled) {
				w += water_wave(wp.xz, normalize(dir + side * 0.65), wave_length * 0.61, amp * 0.32, t, steepness * 0.5);
			}
			wave_crest = clamp(w.y / max(amp * 1.32, 0.001), 0.0, 1.0);
			wp += w * bank * near_weight;
			VERTEX = wp;
		}
	}
	water_world = wp;
	body_shallow = kind < 0.5 ? canal_shallow : (kind < 1.5 ? river_shallow : (kind < 2.5 ? pond_shallow : (kind < 3.5 ? tank_shallow : (kind < 4.5 ? ocean_shallow : puddle_shallow))));
	body_deep = kind < 0.5 ? canal_deep : (kind < 1.5 ? river_deep : (kind < 2.5 ? pond_deep : (kind < 3.5 ? tank_deep : (kind < 4.5 ? ocean_deep : puddle_deep))));
	body_shallow = mix(body_shallow, runoff_colour, wet * mix(0.35, 0.08, ocean));
	body_deep = mix(body_deep, runoff_colour, wet * mix(0.35, 0.08, ocean));
}

#ifdef WATER_SCREEN
vec3 water_reconstruct(vec2 uv, float depth, mat4 inverse_projection) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(uv, depth) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(uv * 2.0 - 1.0, depth);
#endif
	vec4 p = inverse_projection * vec4(ndc, 1.0);
	return p.xyz / max(abs(p.w), 0.000001) * sign(p.w);
}
#endif

void fragment() {
	// Geometry is faceted; correct the winding against the world up vector in view space.
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	vec3 flat_n = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	NORMAL = dot(flat_n, up) < 0.0 ? -flat_n : flat_n;
	float active_near = (!still && quality_tier > 0) ? near_weight : 0.0;
	vec2 noise_pair = vec2(0.5);
	if (ripple_enabled && !still && quality_tier > 0) {
		noise_pair = texture(ripple_noise, ripple_uv, 3.0).rb;
	}
	v_rip = (noise_pair.x + noise_pair.y - 1.0) * 0.5;
	float rain_ring = 0.0;
	if (rain_enabled && active_near > 0.0 && rain_intensity > 0.01) {
		rain_ring = water_ring(water_world.xz / 0.65, TIME * 1.3) * rain_intensity * rain_response * active_near;
	}
	float shore_depth = smoothstep(0.0, max(deep_at_m, 0.01), shore_m);
	float depth_factor = depth_fade_enabled ? shore_depth : 0.7;
	float ocean = step(3.5, kind) * (1.0 - step(4.5, kind));
	float foam_band = 1.0 - smoothstep(0.0, max(foam_width, 0.01), shore_m);
	float foam = foam_enabled ? foam_band * foam_strength * mix(0.45, 1.0, smoothstep(0.30, 0.68, noise_pair.x)) : 0.0;
	vec3 colour = mix(body_shallow, body_deep, depth_factor);
	colour *= 1.0 + v_rip * ripple_strength * 0.85 + rain_ring * 0.13;
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float f = 1.0 - clamp(facing + v_rip * 0.15, 0.0, 1.0);
	float f2 = f * f;
	v_sky = reflection_enabled ? f2 * f2 * f * sky_reflection : 0.0;
	vec3 reflected = mix(sky_tint, water_sky_colour, 0.65);
	vec3 glow = vec3(0.0);
#ifdef WATER_SCREEN
	// Only this separately compiled opt-in High shader can access the opaque scene buffers.
	// Depth is reversed-Z; reconstruct view space for both OpenGL and Vulkan.
	if (quality_tier == 2 && !still && active_near > 0.0) {
		float raw = texture(scene_depth, SCREEN_UV).r;
		vec3 under = water_reconstruct(SCREEN_UV, raw, INV_PROJECTION_MATRIX);
		vec3 under_world = (INV_VIEW_MATRIX * vec4(under, 1.0)).xyz;
		float thickness = max(water_world.y - under_world.y, 0.0);
		float valid = step(0.00001, raw) * step(0.001, -under.z + VERTEX.z);
		float shallow = valid * (1.0 - smoothstep(0.04, max(depth_fade_m, 0.05), thickness));
		// OSM has no bathymetry: prefer authored shore distance away from the bank.
		float transmission = shallow * (1.0 - shore_depth) * active_near;
		if (depth_fade_enabled) colour = mix(colour, body_shallow, transmission * 0.35);
		if (foam_enabled) foam = max(foam, valid * (1.0 - smoothstep(0.025, 0.22, thickness)) * (1.0 - shore_depth) * foam_strength * noise_pair.x);
		if (refraction_enabled && transmission > 0.005) {
			vec2 offset = (noise_pair - 0.5) * refraction_strength * transmission;
			vec2 refr_uv = clamp(SCREEN_UV + offset, vec2(0.001), vec2(0.999));
			// Reject a refracted sample that would pull foreground walls into the water.
			float shifted_raw = texture(scene_depth, refr_uv).r;
			vec3 shifted = water_reconstruct(refr_uv, shifted_raw, INV_PROJECTION_MATRIX);
			if (-shifted.z + VERTEX.z <= 0.01) refr_uv = SCREEN_UV;
			vec3 scene = texture(scene_colour, refr_uv).rgb;
			colour = mix(colour, scene * mix(vec3(1.0), body_shallow, 0.32), transmission * 0.55 * (1.0 - v_sky));
		}
		if (caustics_enabled && transmission > 0.005) {
			vec2 p = under_world.xz * 0.55;
			// Two scrolling ridged noise samples, not a 9-neighbour Voronoi loop.
			float a = texture(ripple_noise, p + wind_dir * TIME * 0.06, 1.0).r;
			float b = texture(ripple_noise, p.yx * 1.31 - wind_dir * TIME * 0.045, 1.0).b;
			float caustic = pow(clamp(1.0 - abs(a - b) * 5.0, 0.0, 1.0), 5.0);
			glow += colour * caustic * caustics_strength * transmission * (1.0 - water_night_factor);
		}
		if (planar_enabled && reflection_enabled && abs(water_world.y - planar_height) < 1.0) {
			vec4 clip = planar_view_projection * vec4(water_world, 1.0);
			vec2 uv = clip.xy / max(clip.w, 0.001) * vec2(0.5, -0.5) + 0.5;
			float inside = step(0.001, clip.w) * step(0.01, uv.x) * step(0.01, uv.y) * step(uv.x, 0.99) * step(uv.y, 0.99);
			reflected = mix(reflected, texture(planar_texture, clamp(uv + (noise_pair - 0.5) * 0.008, vec2(0.0), vec2(1.0))).rgb, inside * planar_strength);
		}
	}
#endif
	// A coastal crest response, never a glowing river or temple tank. Off by default.
	float sparkle = ocean * night_bioluminescence * water_night_factor * active_near * max(foam_band * 0.7, wave_crest) * smoothstep(0.48, 0.70, noise_pair.y);
	glow += vec3(0.015, 0.45, 0.72) * sparkle;
	ALBEDO = mix(colour, foam_colour, clamp(foam + ocean * wave_crest * active_near * 0.07, 0.0, 0.8));
	// Low-cost analytic sky colour + Fresnel; the real sky never needs a dynamic radiance cubemap.
	EMISSION = reflected * v_sky * mix(0.15, 0.035, water_night_factor) + glow;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float level = dot(LIGHT_COLOR, vec3(0.3333)) / PI;
	vec3 lit = mix(vec3(level), LIGHT_COLOR / PI, 0.35);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	if (!still) lit /= 1.0 + level * 1.6;
#endif
	DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * lit;
	if (LIGHT_IS_DIRECTIONAL) {
		float s = dot(NORMAL, normalize(LIGHT + VIEW)) + v_rip * 0.015;
		SPECULAR_LIGHT += lit * (sky_tint * v_sky + clamp((s - 0.99) * 85.0, 0.0, 1.0) * glint * SPECULAR_AMOUNT);
	}
}
