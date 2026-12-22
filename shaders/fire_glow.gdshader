shader_type spatial;
// A fire's glow in the air round its flames at night (FireLook.halo): flat
// bands of warm light, their edges dithered (fixed to the world: PX_ANCHOR),
// added over what is round it. A billboard, drawn `pull` m nearer to the
// camera than it stands: the ground, the flames and people by the fire lie
// behind it, a building or a cliff well in front of the fire hides it.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://shaders/pixel.gdshaderinc"

uniform vec3 color : source_color = vec3(1.0, 0.5, 0.18);
uniform float strength = 0.0;
uniform float bands = 3.0;
uniform float falloff = 1.6;
uniform float pull = 3.0;

void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0] * s,
		INV_VIEW_MATRIX[1] * s,
		INV_VIEW_MATRIX[2],
		MODEL_MATRIX[3] + vec4(INV_VIEW_MATRIX[2].xyz * pull, 0.0));
}

float bayer4(vec2 p) {
	ivec2 q = ivec2(mod(p, 4.0));
	int i = q.x + q.y * 4;
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[i]) + 0.5) / 16.0;
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	if (strength <= 0.001 || r >= 1.0) {
		discard;
	}
	// (Less over the flames themselves: they keep their detail.)
	float v = pow(1.0 - r, falloff) * mix(0.45, 1.0, smoothstep(0.1, 0.35, r));
	float q = floor(v * bands + bayer4(PX_ANCHOR)) / bands;
	if (q <= 0.0) {
		discard;
	}
	ALBEDO = color * q * strength;
}
