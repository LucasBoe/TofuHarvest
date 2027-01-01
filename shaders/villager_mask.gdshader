shader_type spatial;
// Invisible copy of a villager's sprite that marks (stencil 1) the pixels
// where the villager is in front of everything: another villager's
// silhouette (villager_silhouette.gdshader) never shows there - villagers
// are no cover for each other. Drawn after everything opaque, before the
// silhouettes (render priority).
render_mode unshaded, cull_disabled, depth_draw_never, skip_vertex_transform, shadows_disabled, fog_disabled;
stencil_mode write, compare_always, 1;

#include "res://shaders/upright.gdshaderinc"

uniform sampler2D sheet : filter_nearest;
// Pulled toward the camera like the silhouette, so the villager's own sprite
// passes the depth test.
uniform float bias = 0.15;

void vertex() {
	mat4 mv = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	mv = mv * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
	float up = VERTEX.y * length(MODEL_MATRIX[1].xyz);
	VERTEX = (mv * vec4(VERTEX, 1.0)).xyz;
	VERTEX.z += bias + upright(up, INV_VIEW_MATRIX);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	if (texture(sheet, UV).a < 0.5) {
		discard;
	}
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
}
