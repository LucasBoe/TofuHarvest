shader_type spatial;
// A fire pit's charred logs and ash bed (FireLook): near black, single
// texels glowing ember-red, more of them low down (the fire's foot: `lift`
// m under the mesh's own origin), each pulsing slowly on its own.
#include "res://shaders/pixel.gdshaderinc"

uniform vec3 char_color : source_color = vec3(0.07, 0.05, 0.04);
uniform vec3 ember : source_color = vec3(1.0, 0.36, 0.06);
uniform vec3 ember_hot : source_color = vec3(1.0, 0.66, 0.2);
// Share of texels that glow (at the foot; fewer higher up).
uniform float share = 0.12;
// The glow's strength (0: cold, burnt out).
uniform float strength = 2.0;
// The foot's height under the mesh's origin, and how far up the glow thins.
uniform float lift = 0.0;
uniform float fade_h = 0.8;

varying vec3 wp;
varying vec3 wn;
varying float base_y;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	base_y = MODEL_MATRIX[3].y - lift;
}

void fragment() {
	vec3 cell = px_cell(wp, wn);
	float r = px_hash(cell);
	float r2 = px_hash(cell + 17.0);
	float low = 1.0 - clamp((wp.y - base_y) / fade_h, 0.0, 1.0);
	float glow = step(1.0 - share * (0.25 + 0.75 * low), r);
	// Three steps of brightness, each texel on its own slow beat.
	float beat = 0.5 + 0.5 * sin(TIME * (0.8 + r2 * 1.6) + r2 * 6.283);
	float lvl = floor(beat * 3.0) / 2.0;
	vec3 e = mix(ember, ember_hot, step(0.9, lvl) * step(0.5, r2));
	ALBEDO = char_color;
	ROUGHNESS = 1.0;
	EMISSION = e * glow * (0.35 + 0.65 * lvl) * strength;
}
