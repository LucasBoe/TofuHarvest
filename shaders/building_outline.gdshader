shader_type spatial;
// Dark 1-texel outline for procedural buildings (next pass of building.gdshader):
// an inverted hull - the mesh pushed outward along its smoothed normals (stored
// in TANGENT by BuildingGen) by one world texel, back faces only. It is normal
// depth-tested geometry, so anything standing in front covers the outline,
// and it also lines overlaps inside the silhouette (eaves over walls, posts).
render_mode unshaded, cull_front, depth_draw_opaque, shadows_disabled, fog_disabled;
#include "res://shaders/pixel.gdshaderinc"
#include "res://shaders/build_progress.gdshaderinc"

uniform vec4 outline_color : source_color = vec4(0.2, 0.15, 0.11, 1.0);
// World units (1 = one low-res texel).
uniform float thickness = 1.0;
// None round boards either (TownLook: deck planks side by side, ropes) and timber.
uniform bool bare_boards = false;
// None round the loose ends of roofs (TownHouses._ragged, _ridge_caps), and
// a soft brown line round roofs and walls: black specks showed between the ends.
uniform bool bare_ends = false;
// That brown is unshaded: it fades to outline_color with the daylight (0 .. 1).
uniform float daylight = 1.0;
uniform vec3 brown_line = vec3(0.36, 0.21, 0.11);

varying float scale;
varying float build_at;
varying float build_clip;

float h21(vec2 p) {
	return px_hash(vec3(p, 11.0));
}

void vertex() {
	scale = length(MODEL_MATRIX[0].xyz);
	build_at = build_coord(VERTEX, CUSTOM1.x);
	VERTEX += TANGENT * (PIXEL * thickness / max(scale, 0.001));
	float clip;
	VERTEX = build_vertex(VERTEX, CUSTOM0, scale, clip);
	build_clip = clip;
}

void fragment() {
	// Same frayed edges as the surfaces (building.gdshader): no dark hull
	// showing through the gaps of ragged thatch, turf, shingles and hide.
	if (build_cut(build_at, build_clip)) {
		discard;
	}
	int mat = int(COLOR.a * 32.0); // BuildingGen.MAT_SLOTS
	vec2 T = floor(UV * scale / PIXEL);
	vec2 U = (T + 0.5) * PIXEL;
	float rag = h21(vec2(T.x, 3.0));
	if ((mat == 3 && U.y < rag * 0.15) || (mat == 5 && U.y < rag * 0.12)
			|| (mat == 4 && U.y < rag * 0.05) || ((mat == 12 || mat == 16) && U.y < rag * 0.05)) {
		discard;
	}
	// No dark hull around water or nets.
	if (mat == 18 || mat == 19 || mat == 24 || (bare_boards && (mat == 21 || mat == 7 || mat == 14))) {
		discard;
	}
	if (bare_ends && (mat == 3 || mat == 4) && UV2.y * scale < 0.31) {
		discard;
	}
	ALBEDO = outline_color.rgb;
	if (bare_ends && (mat == 3 || mat == 4 || mat == 0)) {
		ALBEDO = mix(outline_color.rgb, brown_line, daylight);
	}
}
