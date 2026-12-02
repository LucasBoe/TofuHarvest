shader_type spatial;
// Cell grid outlines as GL line primitives: exactly 1 low-res pixel wide (the
// low-res view has no MSAA and a texel-snapped camera), and depth-tested, so
// anything standing on the ground (rider, villagers, buildings, trees) covers
// the lines instead of being crossed by them.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;

uniform vec4 line_color : source_color = vec4(1.0, 0.94, 0.80, 1.0);
// Rest lines fade out away from the cursor; highlight lines are solid.
uniform bool rest_mode = true;
uniform vec3 cursor = vec3(0.0, 0.0, 1e6);
uniform float reveal_radius = 14.0;
uniform float rest_opacity = 0.45;
uniform float show_all = 0.0;
uniform int hovered_id = -1;
uniform int selected_id = -1;
// Pulled toward the camera (world units), so terrain bumps between draped
// samples never swallow the line, but real objects still cover it.
uniform float depth_pull = 0.35;

varying vec3 world_pos;
varying flat int cell_id;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	cell_id = int(UV.x + 0.5);
	VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.z += depth_pull;
}

void fragment() {
	if (rest_mode) {
		if (cell_id == hovered_id || cell_id == selected_id) {
			discard;
		}
		float d = distance(world_pos.xz, cursor.xz);
		float reveal = max(show_all * 0.8, 1.0 - smoothstep(reveal_radius * 0.15, reveal_radius * 1.1, d));
		float a = rest_opacity * reveal;
		if (a < 0.01) {
			discard;
		}
		ALBEDO = line_color.rgb;
		ALPHA = a;
	} else {
		ALBEDO = line_color.rgb;
		ALPHA = line_color.a;
	}
}
