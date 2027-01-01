shader_type spatial;
// A villager hidden behind something (tree crowns, roofs) shows through as a
// flat gray silhouette: a copy of their sprite (Villagers keeps it in
// step), drawn after everything opaque and only where something nearer the
// camera covers it (inverted depth test) - and only once the villager is
// really hidden: of the figure's texels over the body (above the legs,
// tool tips aside), at least `min_share` must lie behind something (depth
// texture), so an arm or a strip behind a trunk shows nothing. The legs never show:
// grass around the feet is no cover; nor are other villagers (their
// villager_mask.gdshader marks them in the stencil, drawn before this by
// render priority).
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_inverted, skip_vertex_transform,
	shadows_disabled, fog_disabled;
stencil_mode read, compare_not_equal, 1;

#include "res://shaders/upright.gdshaderinc"

// The sprite's current sheet (Sprite3D does not hand its texture to an
// override material).
uniform sampler2D sheet : filter_nearest;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 color : source_color = vec3(0.33, 0.36, 0.42);
// The sheet's 1 px outline (Villagers.outlined, Color(0.07, 0.05, 0.04))
// stays a darker gray, so the figure keeps its edge.
uniform vec3 outline_color : source_color = vec3(0.13, 0.15, 0.2);
const vec3 SHEET_OUTLINE = vec3(0.07, 0.05, 0.04);
uniform float opacity : hint_range(0.0, 1.0) = 0.5;
// Pulled toward the camera (world units), so the villager's own sprite and
// the ground at their feet never count as cover.
uniform float bias = 0.15;
// Height above the feet (world units; 4 texels) below which nothing shows.
uniform float legs = 0.36;
// Share of the body that must be hidden for the silhouette to show (mostly).
uniform float min_share : hint_range(0.0, 1.0) = 0.7;
// World units per sheet pixel (CameraController.SPRITE_PIXEL).
uniform float pixel_size = 0.09;
// The body: 10 x 10 texels (sprite-local), centered, from the legs up.

// Sprite-local position of the fragment (x across, y above the feet).
varying vec2 local;

// Billboard, as Sprite3D's own material (BILLBOARD_ENABLED) does it.
mat4 billboard(mat4 view, mat4 inv_view, mat4 model) {
	mat4 mv = view * mat4(inv_view[0], inv_view[1], inv_view[2], model[3]);
	return mv * mat4(vec4(length(model[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(model[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(model[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
}

void vertex() {
	local = VERTEX.xy;
	VERTEX = (billboard(VIEW_MATRIX, INV_VIEW_MATRIX, MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	VERTEX.z += bias + upright(local.y * length(MODEL_MATRIX[1].xyz), INV_VIEW_MATRIX);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	// Sheet uv per local unit (x mirrored when the sprite is flipped).
	float flip = sign(dFdx(UV.x) * dFdx(local.x));
	vec2 uv_per_unit = vec2(flip, -1.0) / (vec2(textureSize(sheet, 0)) * pixel_size);
	vec4 t = texture(sheet, UV);
	if (t.a < 0.5 || local.y < legs) {
		discard;
	}
	// How much of the body is behind something: at each of its texels on the
	// figure, the scene's depth against the point's own (a surface nearer
	// the camera by more than `bias` covers it).
	mat4 mv = billboard(VIEW_MATRIX, INV_VIEW_MATRIX, MODEL_MATRIX);
	int on = 0;
	int covered = 0;
	for (int i = 0; i < 10; i++) {
		for (int j = 0; j < 10; j++) {
			vec2 p = vec2((float(i) - 4.5) * pixel_size, legs + (float(j) + 0.5) * pixel_size);
			if (texture(sheet, UV + (p - local) * uv_per_unit).a < 0.5) {
				continue;
			}
			on++;
			vec4 v = mv * vec4(p, 0.0, 1.0);
			vec4 c = PROJECTION_MATRIX * v;
			vec2 suv = c.xy / c.w * 0.5 + 0.5;
			float d = texture(depth_tex, suv).r;
			vec3 ndc = CURRENT_RENDERER == RENDERER_COMPATIBILITY ? vec3(suv, d) * 2.0 - 1.0 : vec3(suv * 2.0 - 1.0, d);
			vec4 s = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
			if (s.z / s.w > v.z + bias + upright(p.y * length(MODEL_MATRIX[1].xyz), INV_VIEW_MATRIX)) {
				covered++;
			}
		}
	}
	if (on == 0 || float(covered) < min_share * float(on)) {
		discard;
	}
	ALBEDO = distance(t.rgb, SHEET_OUTLINE) < 0.03 ? outline_color : color;
	// Half see-through (writing ALPHA also puts it in the transparent pass,
	// after the opaque cover).
	ALPHA = opacity;
}
