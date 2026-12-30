shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
uniform sampler2D surface_field : filter_linear_mipmap, repeat_enable;
uniform bool booth = false;
uniform bool plastic_booth = false;
varying vec3 local_pos;
void vertex() { local_pos = VERTEX; }
void fragment() {
	vec3 paint = COLOR.rgb;
	float kind = booth ? (plastic_booth ? 0.5 : 1.0) : COLOR.a;
	float metal = 1.0 - step(0.12, abs(kind-0.75));
	float plastic = 1.0 - step(0.12, abs(kind-0.5));
	float biscuit = 1.0 - step(0.12, abs(kind-0.25));
	float lamp = 1.0 - step(0.12, kind);
	// Object-space sampling stays attached to each prop as it moves.
	vec2 uv = vec2(local_pos.x+local_pos.z*0.71,local_pos.y);
	vec3 field = texture(surface_field, uv*vec2(1.5,4.3)).rgb;
	float grain = mix(field.r,field.b,0.17);
	float brushed = mix(field.g,field.b,0.12);
	float texture_value = mix(grain,brushed,metal);
	texture_value = mix(texture_value,field.b,biscuit);
	float amount = mix(0.23,0.10,plastic);
	ALBEDO = paint * (1.0 + amount*(texture_value-0.5)*2.0);
	METALLIC = metal*0.94;
	ROUGHNESS = clamp(mix(0.71,0.25,metal)+plastic*(-0.29)+biscuit*0.12+(texture_value-0.5)*0.23,0.12,0.92);
	SPECULAR = mix(0.42,0.52,plastic+metal);
	EMISSION = paint*(vec3(0.085,0.065,0.045)+lamp*1.45);
}
