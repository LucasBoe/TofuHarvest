shader_type spatial;
// What lights up on the Last Watch's great stone when the sign in the ground
// wakes (last_watch_walls.gd marks): light only, added to the stone; by day
// there is nothing of it. UV: metres over its face from the middle of its foot.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://shaders/pixel.gdshaderinc"

uniform sampler2D drawn : filter_nearest, repeat_disable;
uniform vec3 light_color : source_color = vec3(0.46, 0.90, 0.80);
// How strong the lines are, and their light on the stone beside them.
uniform float shine = 0.75;
uniform float halo = 0.16;
// 0 day or asleep .. 1 night and awake.
uniform float dark = 0.0;

vec2 mark(vec2 t) {
	vec2 s = vec2(textureSize(drawn, 0));
	vec2 p = floor(t) + vec2(s.x * 0.5, 0.0);
	if (p.x < 0.0 || p.y < 0.0 || p.x >= s.x || p.y >= s.y) return vec2(0.0);
	return texelFetch(drawn, ivec2(p), 0).rg;
}

void fragment() {
	vec2 at = UV / PIXEL;
	vec2 T = floor(at);
	float up_it = T.y / float(textureSize(drawn, 0).y);
	// Last of all: the sign reaches the middle, then it climbs the stone.
	float late = 0.5 + 0.28 * up_it;
	float up = smoothstep(late, late + 0.2, dark);
	if (up <= 0.001) discard;
	vec2 m = mark(at);
	vec2 wide = fwidth(at);
	if (max(wide.x, wide.y) > 1.05) {
		m = vec2(0.0);
		for (int y = -1; y <= 1; y++) {
			for (int x = -1; x <= 1; x++) {
				m += mark(at + wide * 0.33 * vec2(float(x), float(y)));
			}
		}
		m /= 9.0;
		m.r = min(m.r * 1.5, 1.0);
	}
	float swell = 0.82 + 0.18 * sin(TIME * 0.6 - T.y * 0.03);
	float worn = mix(0.6, 1.0, px_hash(vec3(T, 7.0)));
	ALBEDO = light_color * up * swell * (m.r * shine * worn + m.g * halo);
}
