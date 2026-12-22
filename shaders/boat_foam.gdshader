shader_type spatial;
// The water's answer to the boats (BoatWakes): bow waves, wakes, oar rings.
// One mesh for every boat. Vertex COLOR.a = how strong the foam is there,
// COLOR.r = churn (1: boiling at the bow, the noise runs; 0: laid down and
// still), UV.x = across the strip (0..1). Opaque and cut per world texel like
// the water (pixel.gdshaderinc): crisp foam in two tones, thinning into
// clumps as it fades - never a soft gradient.
// Lit as the water is (it reflects the same sky - most of the water's
// light is that sheen): foam = the water's look, only whiter. No shadows
// on it: in the low sun the hull's long shadow would swallow the wake.
render_mode cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx, shadows_disabled;
#include "res://shaders/pixel.gdshaderinc"

uniform vec3 crest : source_color = vec3(0.6, 0.64, 0.62);
uniform vec3 froth : source_color = vec3(0.34, 0.39, 0.39);
// COLOR.g = 1: not foam but the hollow beside a moving hull, darker than the
// water (a look trial: BoatWakes.trough).
uniform vec3 hollow : source_color = vec3(0.07, 0.085, 0.088);

varying vec3 world_pos;

float h2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	NORMAL = vec3(0.0, 1.0, 0.0); // (the mesh has none: flat on the water)
}

void fragment() {
	if (COLOR.b > 0.5) {
		// A drop of spray (BoatWakes): a plus of three texels, its middle
		// and top bright - or, all UV in the middle, a single bright texel.
		vec2 g = floor(clamp(UV, 0.0, 0.999) * 3.0);
		if (g.x != 1.0 && g.y != 1.0) {
			discard;
		}
		ALBEDO = (g.y < 1.5 && g.x == 1.0) ? crest : froth;
		NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
		ROUGHNESS = 0.45;
		SPECULAR = 0.25;
	} else {
	vec2 q = (floor(world_pos.xz / PIXEL) + 0.5) * PIXEL;
	float churn = COLOR.r;
	// Clumps a few texels across; at the bow they tumble.
	float n = vn(q * 2.1 + vec2(TIME * 1.7 * churn, TIME * 0.9 * churn)) * 0.7
		+ vn(q * 5.3 - vec2(0.0, TIME * 2.3 * churn)) * 0.3;
	// Fullest along the middle of a strip, frayed at its edges.
	float mid = 1.0 - abs(UV.x * 2.0 - 1.0);
	float v = COLOR.a * (0.45 + 0.55 * mid) - n * 0.55;
	if (v < 0.12) {
		discard;
	}
	ALBEDO = COLOR.g > 0.5 ? hollow : (v > 0.38 ? crest : froth);
	// Facing up whichever way a strip's triangles wind (a back face's
	// normal would be flipped down, into the dark).
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 0.45;
	SPECULAR = 0.25;
	}
}
