shader_type spatial;
// Screen pass: warm firelight glow added inside the heat (mostly at night,
// when darkening alone would be invisible).
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
#include "res://shaders/heat_common.gdshaderinc"

uniform vec3 glow : source_color = vec3(0.0);

void vertex() {
	heat_vertex(VERTEX, POSITION);
}

void fragment() {
	float lit = heat_lit(texture(depth_tex, SCREEN_UV).r, SCREEN_UV, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX);
	ALBEDO = glow * lit;
}
