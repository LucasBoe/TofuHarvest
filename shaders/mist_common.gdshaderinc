// Shared animated fog strip sampling and pixel shading.
#include "res://shaders/pixel.gdshaderinc"

// Nine square frames in a horizontal strip. Brightness times alpha = density.
uniform sampler2D mist_atlas : source_color, filter_linear, repeat_disable;

// Wisp `frame` (0..8) at `uv` (0..1 across the wisp); `flip` mirrors it.
vec4 mist_sample(vec2 uv, float frame, bool flip) {
	if (flip) {
		uv.x = 1.0 - uv.x;
	}
	if (uv.x <= 0.0 || uv.x >= 1.0 || uv.y <= 0.0 || uv.y >= 1.0) {
		return vec4(0.0);
	}
	vec2 frame_size = vec2(1.0 / 9.0, 1.0);
	vec2 half_texel = 0.5 / vec2(textureSize(mist_atlas, 0));
	vec2 atlas_uv = vec2(frame, 0.0) * frame_size
		+ clamp(uv * frame_size, half_texel, frame_size - half_texel);
	vec4 sample_color = texture(mist_atlas, atlas_uv);
	float density = dot(sample_color.rgb, vec3(0.2126, 0.7152, 0.0722)) * sample_color.a;
	return vec4(vec3(1.0), density);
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
