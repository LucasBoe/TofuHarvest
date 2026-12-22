shader_type spatial;
// A burning building's rafter (RoofFrame): one solid ember red, so it reads
// as a beam in front of flames and smoke; a few texels charred black, a few
// hot, crawling slowly. `heat` 1: burning through; toward 0 it chars over
// (fallen, going out).
render_mode unshaded, fog_disabled;
#include "res://shaders/pixel.gdshaderinc"

uniform vec3 char_color : source_color = vec3(0.045, 0.032, 0.028);
uniform vec3 ember : source_color = vec3(0.86, 0.2, 0.035);
uniform vec3 ember_dark : source_color = vec3(0.55, 0.09, 0.02);
uniform vec3 hot : source_color = vec3(1.0, 0.62, 0.18);
uniform float heat = 1.0;

varying vec3 lp;
varying vec3 ln;

void vertex() {
	// (In the beam's own space: its texels fall with it.)
	lp = VERTEX;
	ln = NORMAL;
}

void fragment() {
	vec3 cell = px_cell(lp, ln);
	float r = px_hash(cell);
	float r2 = px_hash(cell + 17.0);
	float beat = floor((0.5 + 0.5 * sin(TIME * (0.7 + r2 * 1.3) + r2 * 6.283)) * 3.0) / 2.0;
	vec3 col = r2 + beat * 0.25 > 0.6 ? ember : ember_dark;
	col = r > 0.93 && beat > 0.4 ? hot : col;
	ALBEDO = r < mix(1.0, 0.14, heat) ? char_color : col;
}
