shader_type spatial;
// A pool of blood on a floor (BloodPool): a ragged blob grown to `radius`
// (world units) round `center`, painted per world texel, so its edge moves
// a texel at a time as it spreads. Wet and dark: a darker middle, a lighter
// rim, a glint here and there. Lit like the level's stone (flat bands, the
// mood's glows and murk: a level's mood feeds it like its floors).
render_mode cull_back;
#include "res://shaders/pixel.gdshaderinc"
#include "res://shaders/level_mood.gdshaderinc"

uniform float radius = 0.0;
uniform vec2 center = vec2(0.0);
// Where its lobes run (an angle).
uniform float seed = 0.0;
uniform vec3 blood_dark : source_color = vec3(0.15, 0.005, 0.01);
uniform vec3 blood : source_color = vec3(0.3, 0.01, 0.02);
uniform vec3 blood_rim : source_color = vec3(0.45, 0.03, 0.03);
uniform vec3 glint : source_color = vec3(0.78, 0.36, 0.32);
uniform float wrap = 0.45;
uniform float shade_floor = 0.42;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// How far the edge reaches toward angle a (of the radius): lobes where it
// ran further.
float reach(float a) {
	return 1.0 + 0.16 * sin(3.0 * a + seed) + 0.1 * sin(5.0 * a + seed * 2.3) + 0.06 * sin(9.0 * a + seed * 0.7);
}

void fragment() {
	vec2 q = px_snap(world_pos.xz);
	vec2 d = q - center;
	float r = length(d);
	// A texel's own raggedness on the edge.
	float n = px_hash(vec3(floor(q / PIXEL), seed));
	float e = radius * reach(atan(d.y, d.x)) + (n - 0.5) * PIXEL * 1.6;
	if (radius <= 0.0 || r > e) {
		discard;
	}
	vec3 col = e - r < PIXEL * 1.4 ? blood_rim : (r < e * 0.5 ? blood_dark : blood);
	if (n > 0.975 && e - r > PIXEL * 2.0) {
		col = glint;
	}
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	vec3 glow = glow_count > 0 ? mood_glow(world_pos, vec3(0.0, 1.0, 0.0), PX_ANCHOR) : vec3(0.0);
	glow += mood_lift(world_pos);
	float murk = mood_murk(world_pos, PX_ANCHOR);
	EMISSION = ALBEDO * glow * (1.0 - murk * 0.5);
	ALBEDO *= 1.0 - murk;
	EMISSION = EMISSION * (1.0 - murk * 0.6) + murk_color * murk;
}

void light() {
	float ndl = clamp(dot(NORMAL, LIGHT) * (1.0 - wrap) + wrap, 0.0, 1.0);
	float b = ndl > 0.72 ? 1.0 : (ndl > 0.45 ? 0.72 : shade_floor);
	DIFFUSE_LIGHT += b * mood_pool(ATTENUATION, LIGHT_IS_DIRECTIONAL, PX_ANCHOR) * LIGHT_COLOR / PI;
}
