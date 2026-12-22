shader_type spatial;
// Ground dug up by Badgehorns (badgehorn.gd, add_colony): the hole of a sett
// in its thrown-up earth, small scrapes, and the tracks they trod between
// them. Painted on the world's texel grid, so it stays put and crisp.
// UV: metres from the middle (a track: along it, and across -1 .. 1).
// UV2: what (0 hole, 1 scrape, 2 track), and a seed (a track: how it fades).
render_mode cull_disabled, diffuse_lambert, specular_disabled;
#include "res://shaders/pixel.gdshaderinc"

uniform vec3 dark : source_color = vec3(0.028, 0.022, 0.02);
uniform vec3 wet : source_color = vec3(0.25, 0.185, 0.125);
uniform vec3 earth : source_color = vec3(0.36, 0.275, 0.185);
uniform vec3 lump : source_color = vec3(0.48, 0.385, 0.26);

varying vec3 wp;
varying vec3 up;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = NORMAL.y < 0.0 ? -NORMAL : NORMAL; // (whichever way round it is laid)
}

float h(vec2 p) {
	return px_hash(vec3(p, 23.0));
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}

vec3 crumbs(vec2 T) {
	float a = vn(T * 0.3 + 11.0);
	float b = h(T);
	vec3 c = a < 0.36 ? wet : (a > 0.63 ? lump : earth);
	return c * (0.88 + 0.22 * step(0.65, b));
}

void fragment() {
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
	vec2 T = floor(wp.xz / PIXEL);
	float n = vn(T * 0.14) - 0.5;
	float fine = vn(T * 0.4 + 5.0) - 0.5;
	if (UV2.x < 1.5) {
		bool hole = UV2.x < 0.5;
		float r = length(UV * (hole ? vec2(0.8, 1.0) : vec2(1.0)));
		float q = r + n * 0.5 + fine * 0.2;
		float mouth = hole ? 0.52 : 0.17;
		float rim = hole ? 1.55 : 0.62;
		if (r + fine * 0.16 < mouth) {
			ALBEDO = r < mouth * 0.82 ? dark : mix(dark, wet, 0.5);
		} else if (q < rim) {
			ALBEDO = crumbs(T);
		} else if (q < rim * 1.5 && vn(T * 0.33 + 60.0) > 0.35 + 0.5 * (q - rim) / (rim * 0.5)) {
			ALBEDO = mix(crumbs(T), wet, 0.45);
		} else {
			discard;
		}
	} else {
		// A track: bare in the middle, broken up at the sides and the ends.
		float a = abs(UV.y) + n * 0.6 + fine * 0.3;
		if (a > 0.72 || vn(T * 0.12 + 31.0) > 0.35 + UV2.y) {
			discard;
		}
		ALBEDO = mix(earth, lump, 0.5 * step(0.45, vn(T * 0.25 + 90.0))) * (0.92 + 0.12 * step(0.7, h(T)));
	}
}
