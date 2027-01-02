shader_type spatial;
render_mode world_vertex_coords, cull_disabled, specular_disabled, shadows_disabled, depth_draw_never;
// Explicit opt-in High only. Screen-reading materials use the transparent render pass.
#define WATER_SCREEN
#include "res://shaders/water_common.gdshaderinc"
