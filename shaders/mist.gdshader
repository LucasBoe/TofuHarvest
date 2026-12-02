shader_type spatial;
// Soft drifting mist wisp on a camera-facing quad.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

instance uniform float seed = 0.0;
uniform float opacity = 0.5;
// Overall light level from the day/night cycle (mist is unshaded).
uniform float light = 1.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), u.x),
		mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	// Billboard: keep position and scale, face the camera.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz),
		INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz),
		INV_VIEW_MATRIX[2],
		MODEL_MATRIX[3]);
}

void fragment() {
	vec2 uv = UV * vec2(3.0, 1.5) + vec2(TIME * 0.03 + seed, seed * 0.37);
	float n = vnoise(uv) * 0.55 + vnoise(uv * 2.3) * 0.3 + vnoise(uv * 5.1) * 0.15;
	vec2 c = (UV - 0.5) * 2.0;
	float shape = 1.0 - smoothstep(0.2, 1.0, length(c * vec2(1.0, 1.4)));
	ALBEDO = vec3(0.72, 0.75, 0.77) * light;
	// Thin by day, thicker in the dim hours (morning / evening / night).
	ALPHA = clamp((n - 0.35) * 1.6, 0.0, 1.0) * shape * opacity * mix(1.0, 0.35, smoothstep(0.6, 0.95, light));
}
