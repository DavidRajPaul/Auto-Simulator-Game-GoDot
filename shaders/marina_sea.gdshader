shader_type spatial;
render_mode world_vertex_coords, cull_disabled, specular_disabled, shadows_disabled;
// Opaque mobile default. No screen or depth buffer dependency.
#include "res://shaders/water_common.gdshaderinc"
