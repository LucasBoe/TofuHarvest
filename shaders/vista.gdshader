shader_type spatial;
// A painted view far below and beyond (Vista): a pixel-art picture shown as
// it is, unlit and unfogged (it carries its own light and haze). A mask
// beside it brings it to life: r = fire (1 flame, 0.5 its glow), g = smoke
// density, b = a phase per fire. Flames flicker in steps, smoke rolls up
// out of the fires in dithered texels.
render_mode unshaded, fog_disabled, cull_disabled;
#include "res://shaders/pixel.gdshaderinc"

uniform sampler2D art : source_color, filter_nearest;
uniform sampler2D mask : filter_nearest;
uniform vec2 size_px = vec2(889.0, 378.0);
uniform vec3 smoke_dark : source_color = vec3(0.2, 0.12, 0.15);
uniform vec3 smoke_lit : source_color = vec3(0.5, 0.25, 0.2);
uniform float gain = 1.0;
uniform float smoke_opacity = 0.6;
uniform float fire_saturation = 1.4;

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = px_hash(vec3(i, 3.0));
	float b = px_hash(vec3(i + vec2(1.0, 0.0), 3.0));
	float c = px_hash(vec3(i + vec2(0.0, 1.0), 3.0));
	float d = px_hash(vec3(i + vec2(1.0, 1.0), 3.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float bayer4(vec2 p) {
	ivec2 q = ivec2(mod(p, 4.0));
	int i = q.x + q.y * 4;
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[i]) + 0.5) / 16.0;
}

void fragment() {
	vec2 px = min(floor(UV * size_px), size_px - 1.0);
	vec2 uv = (px + 0.5) / size_px;
	vec3 c = texture(art, uv).rgb;
	vec4 m = texture(mask, uv);
	float t = TIME;
	if (m.r > 0.02) {
		// Flames flicker in steps, kept under white and pushed redder: the
		// level's tonemapping bleaches anything bright.
		float n = vnoise(vec2(m.b * 53.0, t * 5.0));
		float k = m.r > 0.75 ? 0.62 + 0.42 * n : 0.74 + 0.2 * n;
		float l = dot(c, vec3(0.3, 0.5, 0.2));
		c = max(mix(vec3(l), c, fire_saturation), 0.0) * (floor(k * 6.0) / 6.0 + 0.04);
		// Warmer than painted: flames orange to the core, the glow round
		// them firelight on smoke and walls, not a lamp.
		c *= m.r > 0.75 ? vec3(1.0, 0.74, 0.48) : vec3(1.0, 0.66, 0.42);
	}
	if (m.g > 0.02) {
		vec2 q = vec2(px.x / 6.0 - t * 0.25, px.y / 5.0 + t * 0.7);
		float n = vnoise(q) * 0.6 + vnoise(q * 2.3 + 7.0) * 0.4;
		float d = m.g * (0.3 + n);
		if (d > 0.58 + (bayer4(px) - 0.5) * 0.3) {
			float near_fire = clamp(m.g * 1.4 - 0.5, 0.0, 1.0);
			c = mix(c, mix(smoke_dark, smoke_lit, near_fire * n), smoke_opacity);
		}
	}
	ALBEDO = c * gain;
}
