shader_type spatial;
// A person in a loose garment whose colours are baked (PaintSwap.add_hem_sway). Looks like the
// imported material; only the hem moves. Repaintable people use paint_swap.gdshader instead.
render_mode cull_back, specular_schlick_ggx;

#include "res://shaders/hem_sway.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float roughness_value = 0.7;
uniform float metallic_value = 0.0;

void vertex() {
	VERTEX += hem_offset(VERTEX, MODEL_MATRIX);
}

void fragment() {
	ALBEDO = texture(albedo_tex, UV).rgb;
	ROUGHNESS = roughness_value;
	METALLIC = metallic_value;
}
