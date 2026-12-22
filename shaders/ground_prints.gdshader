shader_type spatial;
// Prints pressed into the ground (neskons_village.gd): dark texels on the
// world's texel grid, so they stay put and crisp. Each print is a patch of
// draped ground that knows its middle (UV), the way it points (UV2) and its
// length in world units, how deep (COLOR.r * 8, COLOR.g).
render_mode depth_draw_never, cull_disabled, diffuse_lambert, specular_disabled;
#include "res://shaders/pixel.gdshaderinc"

uniform sampler2D mask : filter_nearest, repeat_disable;
uniform vec3 pressed : source_color = vec3(0.085, 0.066, 0.045);
uniform vec3 raised : source_color = vec3(0.42, 0.36, 0.27);

varying vec3 wp;
varying flat vec2 mid;
varying flat vec2 dir;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	mid = UV;
	dir = UV2;
	NORMAL = vec3(0.0, 1.0, 0.0); // (lit as the ground is: dark at night)
}

void fragment() {
	vec2 d = px_snap(wp.xz) - mid;
	vec2 q = vec2(dot(d, vec2(-dir.y, dir.x)), -dot(d, dir)) / (COLOR.r * 8.0);
	vec2 size = vec2(textureSize(mask, 0));
	q = q * vec2(size.y / size.x, 1.0) + 0.5;
	if (q.x < 0.0 || q.y < 0.0 || q.x > 1.0 || q.y > 1.0) {
		discard;
	}
	float m = texture(mask, q).r;
	if (m < 0.1) {
		discard;
	}
	bool rim = m < 0.4; // (mud pushed up round it)
	ALBEDO = rim ? raised : pressed;
	ALPHA = rim ? 0.3 * COLOR.g : m * COLOR.g;
}
