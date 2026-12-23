shader_type spatial;
// Aremol's lights at night (TownLife): lit window panes, soft halos round
// lanterns and windows (billboards), warm pools on the decks - all in one
// mesh, added onto what is behind. Per vertex: COLOR.rgb the light's colour
// and strength, COLOR.a its bedtime (lit while above `late`; lanterns 1),
// UV2.x the kind (0 pane, 1 halo, 2 pool), UV2.y a halo's radius, UV -1..1
// across a halo or pool (0..1 on a pane).
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float night = 0.0;  // 0 day .. 1 lit
uniform float late = 0.0;   // windows with an earlier bedtime are dark
uniform float pane = 2.0;   // how bright the panes
uniform float halo = 0.6;   // the halos
uniform float pool = 0.4;   // the pools on the decks
// Only those turned to the camera (NORMAL: the wall's way out): the glow
// of windows seen through the eaves (TownLife's second mesh, drawn over).
uniform bool facing = false;

varying float kind;
varying float lit;

void vertex() {
	kind = UV2.x;
	lit = night * step(late, COLOR.a);
	if (kind > 0.5 && kind < 1.5) {
		// Turned to the camera, round its middle (all four corners there).
		VERTEX += (INV_VIEW_MATRIX[0].xyz * UV.x + INV_VIEW_MATRIX[1].xyz * UV.y) * UV2.y;
	}
	if (facing && dot(NORMAL, INV_VIEW_MATRIX[2].xyz) < 0.2) {
		lit = 0.0;
	}
	if (lit < 0.001) {
		VERTEX = vec3(0.0); // (dark: nothing drawn)
	}
}

void fragment() {
	if (kind < 0.5) {
		ALBEDO = COLOR.rgb * lit * pane;
	} else {
		// Falling off in flat steps (pixel art), the outer ones faint.
		float r = length(UV);
		float a = step(r, 1.0) * 0.18 + step(r, 0.72) * 0.22 + step(r, 0.45) * 0.3 + step(r, 0.22) * 0.3;
		ALBEDO = COLOR.rgb * lit * a * (kind < 1.5 ? halo : pool);
	}
}
