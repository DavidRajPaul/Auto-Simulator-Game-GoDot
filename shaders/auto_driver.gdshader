shader_type spatial;
// The seated driver follows the controls: his forearms and hands turn with the handlebar and
// his right foot presses the brake. Weights come from where a vertex sits in the auto.
render_mode cull_back;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform float roughness = 0.8;
uniform mat4 to_auto;
uniform mat4 from_auto;
uniform float steer = 0.0;
uniform float pedal = 0.0;

const vec3 HUB = vec3(0.0, -0.529, -1.097);
const vec3 STEER_AXIS = vec3(-0.032, 0.883, 0.468);

vec3 turn(vec3 v, vec3 k, float a) {
	return v * cos(a) + cross(k, v) * sin(a) + k * dot(k, v) * (1.0 - cos(a));
}

void vertex() {
	vec3 p = (to_auto * vec4(VERTEX, 1.0)).xyz;
	float hands = (1.0 - smoothstep(-0.58, -0.28, p.z)) * smoothstep(-0.02, 0.15, p.y);
	p = mix(p, HUB + turn(p - HUB, STEER_AXIS, steer), hands);
	float foot = step(0.04, p.x) * (1.0 - smoothstep(-0.34, -0.26, p.y)) * (1.0 - smoothstep(-0.55, -0.45, p.z));
	p.y -= foot * pedal * 0.1;
	VERTEX = (from_auto * vec4(p, 1.0)).xyz;
}

void fragment() {
	ALBEDO = texture(albedo_tex, UV).rgb;
	ROUGHNESS = roughness;
}
