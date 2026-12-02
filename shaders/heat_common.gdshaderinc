// Shared by heat_shade (multiply) and heat_glow (add).
#include "res://shaders/pixel.gdshaderinc"

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D heat_field : filter_linear, repeat_disable;
uniform vec2 field_origin = vec2(0.0);
uniform float field_size = 1.0;
// Carried torches (player, workers): soft lit circles on top of the heat.
// Each: (x, z, radius, strength).
const int MAX_TORCHES = 12;
uniform vec4 torches[12];
uniform int torch_count = 0;

void heat_vertex(vec3 v, out vec4 pos) {
	pos = vec4(v.xy * 2.0, 1.0, 1.0);
}

// 1 inside the heat, 0 outside, soft in between.
// `depth` must be sampled in fragment() itself (Compatibility renderer).
float heat_lit(float depth, vec2 screen_uv, mat4 inv_proj, mat4 inv_view) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(screen_uv, depth) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(screen_uv * 2.0 - 1.0, depth);
#endif
	vec4 view = inv_proj * vec4(ndc, 1.0);
	view.xyz /= view.w;
	vec3 world = (inv_view * vec4(view.xyz, 1.0)).xyz;
	float h = texture(heat_field, (world.xz - field_origin) / field_size).r;
	float r = px_hash(vec3(floor(world.xz / PIXEL), 3.0).xzy);
	// Soft falloff across the cell border, lightly dithered per world texel.
	float fire = smoothstep(0.05, 0.95, h + (r - 0.5) * 0.12);
	float torch = 0.0;
	for (int i = 0; i < MAX_TORCHES; i++) {
		if (i >= torch_count) {
			break;
		}
		vec4 tc = torches[i];
		float t = 1.0 - distance(world.xz, tc.xy) / tc.z;
		torch = max(torch, smoothstep(0.0, 0.75, t + (r - 0.5) * 0.12) * tc.w);
	}
	return max(fire, torch);
}
