shader_type spatial;
// An ember drifting up off a fire (FireLook.drift), swaying more as it
// rises: a square texel, its colour and flicker the particles' colour ramp.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float sway = 0.7;
uniform float speed = 2.0;

void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	float age = INSTANCE_CUSTOM.y;
	float pick = INSTANCE_CUSTOM.z;
	vec3 side = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 at = MODEL_MATRIX[3].xyz + side * sway * age * sin(TIME * speed * (0.7 + pick) + pick * 40.0);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0] * s,
		INV_VIEW_MATRIX[1] * s,
		INV_VIEW_MATRIX[2],
		vec4(at, 1.0));
}

void fragment() {
	if (COLOR.a <= 0.01) {
		discard;
	}
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a;
}
