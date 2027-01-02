shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// The golden kolam wall along the map edge (MapEdgeWall). Nothing collides with it.
uniform float wall_h = 7.0;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	float u = wpos.x + wpos.z;
	float v = clamp(wpos.y / wall_h, 0.0, 1.0);
	float fade = pow(1.0 - v, 1.6);
	// Sikku kolam: dots on a diamond grid with loops weaving round them.
	vec2 c = vec2(u, wpos.y) / 1.1;
	vec2 f = fract(c) - 0.5;
	vec2 id = floor(c);
	float dot_ = smoothstep(0.13, 0.04, length(f));
	float loop_ = smoothstep(0.07, 0.01, abs(abs(f.x) + abs(f.y) - 0.5)) + smoothstep(0.05, 0.01, abs(length(f) - 0.32));
	float glow = (dot_ + loop_ * 0.7) * (0.75 + 0.25 * sin(TIME * 2.0 + id.x * 0.9 + id.y * 1.7));
	// Rising sparks.
	vec2 s = vec2(u * 2.0, wpos.y * 2.0 - TIME * 1.6);
	float spark = step(0.965, hash(floor(s))) * smoothstep(0.35, 0.05, length(fract(s) - 0.5));
	float base = smoothstep(0.09, 0.0, v);
	ALBEDO = mix(vec3(1.0, 0.66, 0.18), vec3(1.0, 0.95, 0.8), spark) * (1.0 + glow * 1.2 + spark * 2.0 + base);
	float near = 1.0 - smoothstep(110.0, 230.0, distance(wpos.xz, CAMERA_POSITION_WORLD.xz));
	ALPHA = clamp((0.16 + glow * 0.55) * fade + spark * (1.0 - v) + base * 0.7, 0.0, 0.85) * near;
}
