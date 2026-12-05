shader_type spatial;
// Screen pass: fog of war (FogOfWar). Ground never seen goes dark; seen
// before but out of sight now it is dimmed (the map as remembered); in sight
// it is left as it is. Reads the world position of each pixel from depth.
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
#include "res://shaders/pixel.gdshaderinc"

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
// r: explored, g: in sight. The previous upload blends into the latest.
uniform sampler2D vision_prev : filter_linear, repeat_disable;
uniform sampler2D vision_now : filter_linear, repeat_disable;
uniform float blend = 1.0;
uniform vec2 field_origin = vec2(0.0);
uniform vec2 field_size = vec2(1.0);
uniform vec3 dark : source_color = vec3(0.03, 0.035, 0.055);
// Cover over unexplored ground, and over explored ground out of sight.
uniform float unexplored = 1.0;
uniform float remembered = 0.5;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

void fragment() {
	float depth = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, depth) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth);
#endif
	vec4 view = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	view.xyz /= view.w;
	vec3 world = (INV_VIEW_MATRIX * vec4(view.xyz, 1.0)).xyz;
	vec2 uv = (world.xz - field_origin) / field_size;
	vec2 v = mix(texture(vision_prev, uv).rg, texture(vision_now, uv).rg, blend);
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
		v = vec2(0.0);
	}
	// Soft edges, lightly dithered per world texel (like the heat's).
	float r = px_hash(vec3(floor(world.xz / PIXEL), 7.0).xzy) - 0.5;
	float known = smoothstep(0.25, 0.75, v.r + r * 0.2);
	float seen = smoothstep(0.25, 0.75, v.g + r * 0.2);
	ALBEDO = dark;
	ALPHA = mix(unexplored, remembered * (1.0 - seen), known);
}
