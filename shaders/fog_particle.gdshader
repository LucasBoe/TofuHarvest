shader_type spatial;
// Fog wisp for the fog particles (FogEmitter): a camera-facing quad showing
// one wisp from the mist atlas. Evaluated per texel of the wisp (grid fixed
// to the quad, so it never crawls), clean opacity bands without dithering, three
// flat tones. A slow noise erodes the wisp so it keeps changing shape.
// Use a square QuadMesh; particle scale sets its size.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://shaders/mist_common.gdshaderinc"

// 0 = no fog (midday) .. 1 = full (night, dawn, dusk). Set by the day/night cycle.
uniform float amount = 1.0;
// Overall light level from the day/night cycle (the fog is unshaded).
uniform float light = 1.0;
// Fog color (tinted toward dusk / night by the day/night cycle).
uniform vec3 tint : source_color = vec3(0.78, 0.8, 0.82);
// Color nudge on top of the day/night fog color.
uniform vec3 layer_tint : source_color = vec3(1.0);
// Opacity of a single wisp (thickness builds up where wisps overlap).
uniform float opacity = 0.5;
// Broad flat density levels: structure without a speckled dither pattern.
uniform float density_steps : hint_range(2.0, 12.0, 1.0) = 6.0;
// How much the drifting noise eats into the wisp (0 = plain texture).
uniform float erosion : hint_range(0.0, 1.0) = 0.6;
// Speed of the erosion drift.
uniform float erosion_speed = 0.05;
// Distance over which the wisp thins where it meets the ground / trees.
uniform float soft_distance = 1.5;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;

varying vec2 wisp_size;
varying float v_alpha;
varying float v_pick;
varying float v_age;

void vertex() {
	// Billboard: keep particle position and scale, face the camera.
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0] * s,
		INV_VIEW_MATRIX[1] * s,
		INV_VIEW_MATRIX[2],
		MODEL_MATRIX[3]);
	wisp_size = vec2(s); // Square frames and QuadMesh 1 x 1
	v_alpha = COLOR.a; // lifetime fade from the color ramp
	v_age = INSTANCE_CUSTOM.y; // normalized particle lifetime
	v_pick = INSTANCE_CUSTOM.z; // per-particle random (anim offset)
	if (amount * v_alpha <= 0.0) {
		VERTEX = vec3(0.0); // (nothing to see: no pixels to shade)
	}
}

void fragment() {
	// One value per texel of the wisp.
	vec2 texels = max(wisp_size / PIXEL, vec2(1.0));
	vec2 cell = floor(UV * texels);
	vec2 uv = (cell + 0.5) / texels;
	// Play once through the strip as each particle ages; blend adjacent frames.
	float frame = clamp(v_age, 0.0, 1.0) * 8.0;
	bool flip = fract(v_pick * 7.31) > 0.5;
	vec4 m = mix(mist_sample(uv, floor(frame), flip),
		mist_sample(uv, min(floor(frame) + 1.0, 8.0), flip), fract(frame));

	// Thin out where the wisp meets the ground (no hard cut lines).
	float depth = texture(depth_tex, SCREEN_UV).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth * 2.0 - 1.0, 1.0);
	float soft = clamp((-vp.z / vp.w + VERTEX.z) / soft_distance, 0.0, 1.0);
	// Too thin for the lowest band even uneroded (the empty rim, much of each
	// quad, and where it meets the ground): spared the noise.
	if (m.a * soft * density_steps < 0.49) {
		discard;
	}

	// Slow erosion drifting through the wisp.
	vec2 q = uv * vec2(6.0, 3.0) + v_pick * 37.0;
	float e = mist_vnoise(q - vec2(TIME * erosion_speed, 0.0)) * 0.6
		+ mist_vnoise(q * 2.3 + 4.1 - vec2(TIME * erosion_speed * 1.8, 0.0)) * 0.4;
	float dens = m.a * mix(1.0, smoothstep(0.15, 0.6, e + 0.15), erosion);

	float density = floor(clamp(dens * soft, 0.0, 1.0) * density_steps + 0.5) / density_steps;
	// Keep time-of-day and lifetime fades continuous so bands do not pop.
	density *= amount * v_alpha;
	if (density <= 0.0) {
		discard;
	}
	ALBEDO = tint * layer_tint * light * mist_tone(m.r);
	ALPHA = density * opacity;
}
