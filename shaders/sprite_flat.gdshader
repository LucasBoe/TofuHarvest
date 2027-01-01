shader_type spatial;
// Unlit pixel sprites standing in the world (goods, glowing eyes, a flying
// beast struck white), layered as if upright like the figures
// (sprite_lit.gdshader). Villagers.flat.
render_mode unshaded, cull_disabled, skip_vertex_transform;

#include "res://shaders/upright.gdshaderinc"

uniform sampler2D sheet : source_color, filter_nearest;

void vertex() {
	mat4 mv = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	vec3 size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	float up = VERTEX.y * size.y;
	VERTEX = (mv * vec4(VERTEX * size, 1.0)).xyz;
	if (!IN_SHADOW_PASS) {
		VERTEX.z += upright(up, INV_VIEW_MATRIX);
	}
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec4 c = texture(sheet, UV);
	if (c.a * COLOR.a < 0.5) {
		discard;
	}
	ALBEDO = c.rgb * COLOR.rgb; // (as the sprites' own unlit material)
}
