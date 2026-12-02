shader_type spatial;
// Screen pass: darkens everything outside the fire's heat (multiply).
render_mode unshaded, blend_mul, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
#include "res://shaders/heat_common.gdshaderinc"

// Brightness outside the heat (1 = no effect).
uniform float cold = 0.6;

void vertex() {
	heat_vertex(VERTEX, POSITION);
}

void fragment() {
	float lit = heat_lit(texture(depth_tex, SCREEN_UV).r, SCREEN_UV, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX);
	ALBEDO = vec3(mix(cold, 1.0, lit));
}
