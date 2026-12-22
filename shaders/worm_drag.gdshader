shader_type spatial;
// The path of a huge worm over firm ground (neskons_village.gd): a trough
// pressed smooth and wet, smeared along its way, with a fold across it now and
// then where it heaved itself on, the mud
// pushed up in lumps along both sides. Painted on the world's texel grid, so it
// stays put and crisp. UV: metres along it, and across (-1 .. 1: the trough);
// UV2: how wide it is (m), and how it fades at its ends (0 .. 1).
render_mode depth_draw_never, cull_disabled, diffuse_lambert, specular_disabled;
#include "res://shaders/pixel.gdshaderinc"

uniform vec3 wet : source_color = vec3(0.125, 0.1, 0.073);
uniform vec3 floor_color : source_color = vec3(0.17, 0.137, 0.098);
uniform vec3 rib : source_color = vec3(0.215, 0.176, 0.125);
uniform vec3 lump : source_color = vec3(0.37, 0.305, 0.215);
uniform float rib_every = 1.5;

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	NORMAL = vec3(0.0, 1.0, 0.0); // (lit as the ground is: dark at night)
}

float h(vec2 p) {
	return px_hash(vec3(p, 17.0));
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 T = floor(wp.xz / PIXEL);
	float n = vn(T * 0.11);
	float fine = h(T);
	float across = abs(UV.y) + (n - 0.5) * 0.5 + (vn(T * 0.35) - 0.5) * 0.18;
	// It peters out in patches at its ends.
	if (UV2.y < 0.15 + 0.85 * vn(T * 0.09 + 40.0) * step(UV2.y, 0.99)) {
		discard;
	}
	if (across < 0.9) {
		// Smeared along its way; a fold pushed up across it here and there.
		float smear = vn(vec2(UV.y * 7.0 + 30.0, UV.x * 0.55));
		float s = fract((UV.x + UV.y * UV.y * 0.5) / rib_every + (n - 0.5) * 1.1);
		bool fold = s < 0.2 && vn(T * 0.16 + 55.0) > 0.42;
		vec3 c = smear < 0.36 ? wet : (smear > 0.62 ? rib : floor_color);
		if (fold) {
			c = mix(rib, lump, 0.35);
		}
		ALBEDO = c * (0.9 + 0.2 * step(0.6, fine));
		// The ground shows through at the sides, where it lay less heavy.
		ALPHA = across > 0.66 ? 0.6 : 0.86;
	} else if (across < 1.3) {
		if (vn(T * 0.3 + 9.0) < 0.44) {
			discard;
		}
		ALBEDO = mix(lump * 0.6, lump, step(0.42, vn(T * 0.28 + 70.0)));
		ALPHA = 0.9;
	} else {
		// Spatters farther out.
		if (across > 1.45 || vn(T * 0.4 + 23.0) < 0.72) {
			discard;
		}
		ALBEDO = lump * 0.7;
		ALPHA = 0.9;
	}
}
