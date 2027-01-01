shader_type spatial;
// Unit sprites (the player, villagers, spearmen, hamlet folk) lit the same
// from every side. A billboard's own normal points at the camera, so with the
// low sun circling the map a sprite went dark whenever the camera looked
// toward the sun. Lit here as if it faced up (like the grass), with the
// light wrapped half way round (half-Lambert): sun, moon, torches and the
// fire still light it and shadows still fall on it, whatever the view.
// The sprite's texture comes in as `sheet` (Villagers.lit keeps it in
// step); frames and flips are in the sprite's UVs, modulate in COLOR.
render_mode cull_disabled, skip_vertex_transform;

#include "res://shaders/upright.gdshaderinc"

uniform sampler2D sheet : source_color, filter_nearest;
// Lit up as he is hit (0..1: toward white; FightMotion).
uniform float flash = 0.0;
// Then his outline and darkest lines stay dark (0 or 1), so his shape shows.
uniform float flash_lines = 0.0;
// Amid a fight by night (`firelit` 0..1; NightFight): firelight of the color
// `firelight` in place of the torches' lights, of which a figure takes only 8,
// whichever came first: falling off from the flame he carries (`flame`: its
// pixel on the sheet, how strong), and `fire_near` of it from the fires about.
uniform float firelit = 0.0;
uniform vec3 firelight = vec3(0.0);
uniform vec3 flame = vec3(0.0);
uniform float fire_near = 0.0;
// Fading away, a pixel at a time (0..1; FightFx's fallen).
uniform float fade = 0.0;
// A dead body's decay (0 fresh .. 1 gone; FightFx.decay): the colors drain,
// it rots in patches and sinks, bones show, then they go one by one.
uniform float decay = 0.0;
// For it: the frame shown (corner and size on the sheet, pixels), the row it
// lies on (from the frame's top), and a number of its own (no two alike).
uniform vec4 body = vec4(0.0, 0.0, 1.0, 1.0);
uniform float body_foot = 0.0;
uniform float body_seed = 0.0;
// Drawn so far before its place (world units): what someone carries.
uniform float ahead = 0.0;

void vertex() {
	// Billboard (as SpriteBase3D's own material), keeping the node's scale.
	mat4 mv = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	mv = mv * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
	float up = VERTEX.y * length(MODEL_MATRIX[1].xyz);
	VERTEX = (mv * vec4(VERTEX, 1.0)).xyz;
	// Layered as if upright (only the depth: lit and shaded where it is).
	float nearer = IN_SHADOW_PASS ? 0.0 : upright(up, INV_VIEW_MATRIX) + ahead;
	POSITION = PROJECTION_MATRIX * vec4(VERTEX + vec3(0.0, 0.0, nearer), 1.0);
}

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

float speck(vec2 p, float n) {
	return fract(sin(p.x * 12.9898 + p.y * 78.233 + (body_seed + n) * 37.719) * 43758.5453);
}

// The body's pixel at `p` of its frame, sunk by whole rows (`sink`: 1 as it
// fell); clear outside the frame.
vec4 body_at(vec2 p, float sink) {
	p.y = body_foot - floor((body_foot - p.y) * sink + 0.001);
	if (p.x < 0.0 || p.y < 0.0 || p.x >= body.z || p.y >= body.w) {
		return vec4(0.0);
	}
	return texelFetch(sheet, ivec2(body.xy + p), 0);
}

// The decaying body at pixel `p` of its frame (alpha 0: nothing there).
vec4 rotten(vec2 p) {
	float sink = p.y > body_foot ? 1.0 : 1.0 + 0.75 * smoothstep(0.38, 0.82, decay);
	vec4 c = body_at(p, sink);
	if (c.a < 0.5) {
		return vec4(0.0);
	}
	float n = speck(p, 0.0);
	bool side = body_at(p - vec2(1.0, 0.0), sink).a < 0.5 || body_at(p + vec2(1.0, 0.0), sink).a < 0.5;
	bool edge = side || body_at(p - vec2(0.0, 1.0), sink).a < 0.5;
	float lum = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	float tone = pow(lum, 1.0 / 2.2);
	// The colors drain.
	float drained = smoothstep(0.03, 0.5, decay);
	vec3 col = mix(c.rgb, lum * vec3(0.95, 1.0, 0.78), 0.8 * drained) * (1.0 + 0.15 * drained);
	// It rots, patch by patch (painted light: the tonemapper crushes darks).
	if (decay > 0.2 + 0.4 * n) {
		col = to_linear(tone < 0.22 ? vec3(0.271, 0.235, 0.212) : tone < 0.43 ? vec3(0.384, 0.337, 0.267)
			: tone < 0.65 ? vec3(0.482, 0.443, 0.322) : vec3(0.576, 0.541, 0.404));
	}
	// Ribs and bones, up from the ground row; they go last.
	float gone = 0.55 + 0.37 * (0.55 * n + (edge ? 0.0 : 0.45));
	bool bone = (tone > 0.33 || !edge) && mod(p.x + floor(p.y * 0.5), 3.0) >= 1.0 && p.y < body_foot;
	if (bone && decay > 0.48 + 0.25 * speck(p, 5.0)) {
		col = to_linear(tone < 0.31 ? vec3(0.478, 0.427, 0.341) : tone < 0.62 ? vec3(0.635, 0.58, 0.463)
			: vec3(0.745, 0.698, 0.576));
		gone = 0.86 + 0.14 * n;
	}
	return vec4(col, decay < gone ? 1.0 : 0.0);
}

// The light of his own flame at sheet pixel `p`, in a few steps.
float flame_glow(vec2 p) {
	float d = distance(p, flame.xy) / 5.0;
	return flame.z * floor(6.0 / (1.0 + d * d) + 0.5) / 6.0;
}

void fragment() {
	vec2 px = floor(UV * vec2(textureSize(sheet, 0)));
	vec4 c = decay > 0.0 ? rotten(px - body.xy) : texture(sheet, UV);
	if (c.a * COLOR.a < 0.5) {
		discard;
	}
	if (fract(sin(dot(px, vec2(12.9898, 78.233))) * 43758.5453) < fade) {
		discard;
	}
	// (Villagers.outlined's ink is 0.07 at most, as it comes in here.)
	float lit = max(c.r, max(c.g, c.b)) < 0.1 ? flash * (1.0 - flash_lines) : flash;
	ALBEDO = mix(c.rgb * to_linear(COLOR.rgb), vec3(1.0, 0.96, 0.88), lit);
	EMISSION = vec3(1.0, 0.94, 0.82) * lit * 0.5 + ALBEDO * firelight * firelit * (fire_near + flame_glow(px));
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	float share = LIGHT_IS_DIRECTIONAL ? 1.0 : 1.0 - firelit;
	DIFFUSE_LIGHT += ndl * ATTENUATION * LIGHT_COLOR / PI * share;
}
