// Shared mist look: wisps from the mist atlas (sprites/fx/mist_atlas.png,
// built by tools/build_mist_texture.gd), sampled once per texel and drawn as
// flat, dithered pixel bands like the rest of the world.
#include "res://shaders/pixel.gdshaderinc"

// 2 x 2 frames. RGB = shading (lit tops), A = density.
uniform sampler2D mist_atlas : source_color, filter_linear, repeat_disable;

const float MIST_STEPS = 4.0;

// Ordered 4x4 dither threshold (0..1): a quiet, regular pattern.
float mist_bayer(vec2 cell) {
	int i = int(mod(cell.x, 4.0)) + int(mod(cell.y, 4.0)) * 4;
	const float M[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0,
		3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (M[i] + 0.5) / 16.0;
}

// Wisp `frame` (0..3) at `uv` (0..1 across the wisp); `flip` mirrors it.
vec4 mist_sample(vec2 uv, float frame, bool flip) {
	if (flip) {
		uv.x = 1.0 - uv.x;
	}
	if (uv.x <= 0.0 || uv.x >= 1.0 || uv.y <= 0.0 || uv.y >= 1.0) {
		return vec4(0.0);
	}
	vec2 offset = vec2(mod(frame, 2.0), floor(frame / 2.0)) * 0.5;
	// Inset half a texel so frames never bleed into each other.
	return texture(mist_atlas, offset + clamp(uv, 0.004, 0.996) * 0.5);
}

// Density -> flat opacity band, dithered at `cell` (integer texel coords).
float mist_band(float density, vec2 cell) {
	return floor(clamp(density, 0.0, 1.0) * MIST_STEPS + mist_bayer(cell)) / MIST_STEPS;
}

// Shading -> three flat tones.
float mist_tone(float shade) {
	return mix(0.8, 1.06, floor(clamp(shade, 0.0, 0.999) * 3.0) / 2.0);
}

float mist_vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(px_hash(vec3(i, 7.0)), px_hash(vec3(i + vec2(1.0, 0.0), 7.0)), u.x),
		mix(px_hash(vec3(i + vec2(0.0, 1.0), 7.0)), px_hash(vec3(i + vec2(1.0, 1.0), 7.0)), u.x), u.y);
}
