shader_type canvas_item;
render_mode unshaded, blend_disabled;
#include "res://shaders/pixel.gdshaderinc"

uniform sampler2D cloud_noise : filter_linear, repeat_enable;
uniform float amount = 0.0;
uniform float night = 0.0;
uniform vec2 pixel_origin;
uniform vec2 ground_center;
uniform vec2 height_slope;
uniform vec2 cloud_right;
uniform vec2 cloud_down;

const float OPACITY_STEPS = 5.0;
const float LOW_HEIGHT = 18.0;
const float BANK_HEIGHT = 44.0;
const float HIGH_HEIGHT = 78.0;

// Coverage and directional light for a single cloud layer.
vec2 sample_cloud(vec2 uv, vec2 density, float dither) {
	float body = texture(cloud_noise, uv).r;
	float detail = texture(cloud_noise, uv * 3.0 + vec2(0.31, 0.57)).r - 0.5;
	float cover = smoothstep(density.x, density.y, body + detail * 0.10);
	// Dither between opacity levels at the same texel size as the terrain.
	float opacity = floor(cover * OPACITY_STEPS + dither) / OPACITY_STEPS;
	// The density slope lights one side of each bank and shades the other.
	float sunward = texture(cloud_noise, uv - vec2(0.0036, 0.0028)).r;
	float light = clamp(0.48 + (body - sunward) * 2.8 + detail * 0.20, 0.0, 1.0);
	return vec2(opacity, light);
}

void fragment() {
	vec2 world_pixel = floor(UV / TEXTURE_PIXEL_SIZE) + 0.5;
	vec3 world = texture(TEXTURE, world_pixel * TEXTURE_PIXEL_SIZE).rgb;
	float gray = dot(world, vec3(0.2126, 0.7152, 0.0722));
	vec3 overcast = mix(world, vec3(gray), 0.20);
	vec2 offset = world_pixel * TEXTURE_PIXEL_SIZE - 0.5;
	vec2 view_offset = cloud_right * offset.x + cloud_down * offset.y;
	vec2 dither_pixel = floor(world_pixel + pixel_origin);

	// The lowest cloud sheet hugs the terrain. Higher layers pan more slowly
	// to give the orthographic view depth as well as an altitude offset.
	vec2 low_pos = ground_center + view_offset + height_slope * LOW_HEIGHT;
	vec2 low_uv = (low_pos + TIME * vec2(-0.32, 0.12)) / vec2(1600.0, 1088.0) + vec2(0.26, 0.41);
	vec2 low = sample_cloud(low_uv, vec2(0.49, 0.72), px_hash(vec3(dither_pixel, 13.0)));
	vec3 low_day = mix(vec3(0.39, 0.46, 0.54), vec3(0.62, 0.69, 0.73), low.y);
	vec3 low_night = mix(vec3(0.06, 0.08, 0.11), vec3(0.10, 0.13, 0.17), low.y);
	overcast = mix(overcast, mix(low_day, low_night, night), low.x * 0.25);

	vec2 bank_pos = ground_center * 0.89 + view_offset + height_slope * BANK_HEIGHT;
	vec2 bank_uv = (bank_pos + TIME * vec2(-0.65, 0.25)) / vec2(2048.0, 1536.0);
	vec2 bank = sample_cloud(bank_uv, vec2(0.53, 0.73), px_hash(vec3(dither_pixel, 23.0)));
	vec3 bank_day = mix(vec3(0.40, 0.47, 0.56), vec3(0.85, 0.88, 0.91), bank.y);
	vec3 bank_night = mix(vec3(0.07, 0.09, 0.12), vec3(0.16, 0.19, 0.25), bank.y);
	overcast = mix(overcast, mix(bank_day, bank_night, night), bank.x * 0.72);

	vec2 high_pos = ground_center * 0.74 + view_offset + height_slope * HIGH_HEIGHT;
	vec2 high_uv = (high_pos + TIME * vec2(-1.10, 0.38)) / vec2(3200.0, 800.0) + vec2(0.54, 0.23);
	vec2 high = sample_cloud(high_uv, vec2(0.56, 0.76), px_hash(vec3(dither_pixel, 37.0)));
	vec3 high_day = mix(vec3(0.62, 0.68, 0.74), vec3(0.93, 0.94, 0.96), high.y);
	vec3 high_night = mix(vec3(0.11, 0.14, 0.19), vec3(0.21, 0.24, 0.29), high.y);
	overcast = mix(overcast, mix(high_day, high_night, night), high.x * 0.34);

	COLOR = vec4(mix(world, overcast, amount), 1.0);
}
