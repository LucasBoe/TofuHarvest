shader_type spatial;
// Stonework of hand-built levels (StonePillar, StoneWall, GothicPortal, ...):
// painted at the world texel size from the surface coordinates (UV: world
// units along the surface, v up; MeshKit). The material id is in the vertex
// color's alpha (MeshKit.MAT_*), a tint in its rgb.
//
// X-ray: between the camera and the player (focus) walls and pillars get a
// dithered hole, so he never disappears behind them. Only in the camera's
// own view: the shadow passes (lights' views) keep the whole wall.
// Cutaway (per instance, CutawayZones): the roof and near walls of a hall
// the player is inside dissolve in the camera's view; their shadows stay.
render_mode cull_back;
#include "res://shaders/pixel.gdshaderinc"
#include "res://shaders/level_mood.gdshaderinc"

uniform vec3 stone : source_color = vec3(0.47, 0.50, 0.46);
uniform vec3 stone_warm : source_color = vec3(0.53, 0.51, 0.45);
uniform vec3 mortar : source_color = vec3(0.25, 0.27, 0.26);
uniform vec3 moss : source_color = vec3(0.27, 0.32, 0.21);
uniform vec3 void_color : source_color = vec3(0.012, 0.012, 0.016);
uniform vec3 bronze : source_color = vec3(0.52, 0.37, 0.16);
uniform vec3 slate : source_color = vec3(0.2, 0.22, 0.26);
uniform vec3 wood : source_color = vec3(0.34, 0.22, 0.14);
uniform vec3 iron : source_color = vec3(0.07, 0.07, 0.08);
uniform vec3 water_dark : source_color = vec3(0.09, 0.19, 0.23);
uniform vec3 water_light : source_color = vec3(0.3, 0.46, 0.52);
uniform vec3 water_foam : source_color = vec3(0.72, 0.82, 0.86);
// Windows lit from inside (MAT_GLASS).
uniform vec3 glass_glow : source_color = vec3(1.0, 0.66, 0.28);
uniform float glass_strength = 0.9;
// Light wrapped round the shaded side, in flat bands (pixel look).
uniform float wrap = 0.45;
uniform float shade_floor = 0.42;

uniform vec3 focus = vec3(0.0, -1000.0, 0.0);
uniform vec3 view_back = vec3(0.0, 0.0, 1.0);
// Hole size around the player (world units across the view).
uniform float cut_radius = 2.0;
// Book spines (MAT_BOOKS): bindings, a gilt band now and then.
uniform vec3 book_shelf : source_color = vec3(0.16, 0.1, 0.06);
instance uniform float cutaway = 0.0;

varying vec3 world_pos;
varying vec3 world_nrm;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float h21(vec2 p) {
	return px_hash(vec3(p, 17.0));
}

// Smooth value noise (stains a few metres across).
float vn21(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

float bayer4(vec2 p) {
	ivec2 q = ivec2(mod(p, 4.0));
	int i = q.x + q.y * 4;
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[i]) + 0.5) / 16.0;
}

void fragment() {
	// X-ray hole (the camera's view only: lights look along other axes).
	if (dot(INV_VIEW_MATRIX[2].xyz, view_back) > 0.999) {
		if (cutaway > 0.0 && bayer4(FRAGCOORD.xy) < cutaway) {
			discard;
		}
		vec3 fv = (VIEW_MATRIX * vec4(focus, 1.0)).xyz;
		if (VERTEX.z > fv.z + 0.8 && world_pos.y > focus.y - 0.45) {
			float d = length(VERTEX.xy - fv.xy) / cut_radius;
			if (d < 1.0 && (d < 0.55 || bayer4(FRAGCOORD.xy) > (d - 0.55) / 0.45)) {
				discard;
			}
		}
	}

	int mat = int(COLOR.a * 16.0); // MeshKit.MAT_SLOTS
	vec2 T = floor(UV / PIXEL);           // texel ids on the surface
	vec2 U = (T + 0.5) * PIXEL;           // texel centers (world units)
	vec3 base = mix(stone, stone_warm, h21(floor(U / 1.7)) * 0.5);
	// Damp and dusty patches a few metres across, in flat steps (texel
	// snapped, so a texel is one or the other).
	vec3 sp = floor(world_pos / PIXEL) * PIXEL;
	float stain = vn21(vec2(sp.x + sp.z * 0.7, sp.y + sp.z * 0.5) * 0.42);
	base *= stain < 0.3 ? 0.86 : (stain > 0.74 ? 1.06 : 1.0);
	vec3 col = base;
	float grime = 0.0;

	if (mat == 0) {
		// Ashlar: courses 5 texels high, blocks of varying length per course.
		float ch = PIXEL * 5.0;
		float row = floor(U.y / ch);
		float bl = 0.8 + h21(vec2(row, 3.0)) * 0.6;
		float off = h21(vec2(row, 9.0)) * bl;
		float bx = floor((U.x + off) / bl);
		float lx = mod(U.x + off, bl);
		float ly = mod(U.y, ch);
		float r = h21(vec2(bx, row));
		col = base * (0.9 + r * 0.14);
		if (ly < PIXEL) {
			col = mortar;
		} else if (lx < PIXEL) {
			col = mix(col, mortar, 0.7);
		} else if (ly > ch - PIXEL) {
			col *= 1.05; // lit top lip of each block
		}
		if (h21(T + 5.0) > 0.975) col *= 0.85; // pits
	} else if (mat == 1) {
		// Column drums with fluting: tall joints, a dark groove every few texels.
		float dh = 0.9;
		float drum = floor(U.y / dh);
		float ly = mod(U.y, dh);
		col = base * (0.9 + h21(vec2(drum, 4.0)) * 0.14);
		float fl = mod(T.x, 4.0);
		if (fl < 1.0) col *= 0.84;
		else if (fl < 2.0) col *= 1.05;
		if (ly < PIXEL) col = mix(col, mortar, 0.8);
		if (h21(T + 2.0) > 0.97) col *= 0.88;
	} else if (mat == 2) {
		// Moulding: bands two texels high, light on top, dark beneath.
		float band = mod(T.y, 3.0);
		col = base * (band > 1.5 ? 1.14 : (band > 0.5 ? 1.0 : 0.78));
	} else if (mat == 3) {
		col = void_color;
	} else if (mat == 4) {
		// Big slabs.
		vec2 s = floor(U / vec2(1.1, 0.8));
		vec2 l = mod(U, vec2(1.1, 0.8));
		col = base * (0.92 + h21(s) * 0.12);
		if (l.x < PIXEL || l.y < PIXEL) col = mix(col, mortar, 0.7);
	} else if (mat == 7) {
		// Bronze: dark body, a bright rim along the top, worn spots.
		col = bronze * (mod(T.y, 3.0) < 1.0 ? 0.7 : 1.0);
		if (world_nrm.y > 0.5) col = bronze * 1.35;
		if (h21(T + 9.0) > 0.9) col *= 1.25;
	} else if (mat == 8 || mat == 10) {
		col = vec3(0.0);
	} else if (mat == 11) {
		// Slate: rows 4 texels deep, shingles 3-5 wide staggered, a dark
		// shadow line under each row, lichen here and there.
		float row = floor(T.y / 4.0);
		float sw = 3.0 + floor(h21(vec2(row, 5.0)) * 3.0);
		float sx = floor((T.x + row * 2.0) / sw);
		col = slate * (0.86 + h21(vec2(sx, row)) * 0.22);
		if (mod(T.y, 4.0) < 1.0) col *= 0.62;
		else if (mod(T.x + row * 2.0, sw) < 1.0) col *= 0.8;
		if (h21(floor(U / 0.36) + 7.0) > 0.93) col = mix(col, vec3(0.42, 0.42, 0.3), 0.5);
	} else if (mat == 12) {
		// Wood: planks along u, a darker grain line now and then.
		float pl = floor(T.y / 3.0);
		col = wood * (0.85 + h21(vec2(pl, 2.0)) * 0.25);
		if (mod(T.y, 3.0) < 1.0) col *= 0.7;
		if (h21(vec2(floor(T.x / 3.0), T.y)) > 0.86) col *= 0.82;
	} else if (mat == 13) {
		// Wrought iron: near black, a dull lit edge on top, rust specks.
		col = iron * (world_nrm.y > 0.5 ? 2.2 : 1.0) * COLOR.rgb;
		if (h21(T + 13.0) > 0.94) col = vec3(0.2, 0.1, 0.06);
	} else if (mat == 14) {
		// Water: on tops rings running out from the middle; down the sides
		// streaks falling, a whole texel at a time.
		if (world_nrm.y > 0.5) {
			float r = length(U);
			float ring = fract(r * 1.1 - TIME * 0.45);
			col = mix(water_dark, water_light, clamp(r * 0.25, 0.0, 0.6));
			if (ring < 0.09) col = water_light;
			if (h21(T + floor(TIME * 3.0)) > 0.985) col = water_foam;
		} else {
			float lane = h21(vec2(T.x, 3.0));
			if (lane < 0.45) discard; // thin streams, not a curtain
			float fall = fract(U.y * 0.9 + TIME * (1.6 + lane) + lane * 7.0);
			col = mix(water_light, water_foam, step(0.7, fall));
			if (lane > 0.7) col *= 0.8;
		}
	} else if (mat == 15) {
		// Books on shelves 7 texels high (a board at the foot of each): tomes
		// two texels wide, some thinner, of varying height and binding,
		// gilt bands, a gap or a dark back here and there.
		float row = floor(T.y / 7.0);
		float ly = mod(T.y, 7.0);
		float bx = T.x + row * 5.0;
		float thin = step(0.8, h21(vec2(floor(bx / 2.0), row + 31.0)));
		float b = thin > 0.5 ? bx : floor(bx / 2.0) * 2.0;
		float r = h21(vec2(b, row));
		float tall = 6.0 - floor(h21(vec2(b, row + 11.0)) * 2.6);
		vec3 bind = r < 0.22 ? vec3(0.42, 0.08, 0.07) : (r < 0.4 ? vec3(0.36, 0.2, 0.1)
			: (r < 0.53 ? vec3(0.13, 0.22, 0.14) : (r < 0.64 ? vec3(0.13, 0.14, 0.26)
			: (r < 0.78 ? vec3(0.5, 0.35, 0.14) : (r < 0.86 ? vec3(0.6, 0.53, 0.38)
			: (r < 0.92 ? vec3(0.27, 0.07, 0.16) : vec3(0.1, 0.08, 0.07)))))));
		col = bind * (0.85 + h21(vec2(b, row + 5.0)) * 0.3);
		// Bays of shelving a little lighter or darker (older, sunned).
		col *= 0.8 + 0.3 * h21(vec2(floor(T.x / 13.0), row * 0.37 + 41.0));
		// A run of matching volumes now and then (a set).
		float set_r = h21(vec2(floor(bx / 9.0), row + 51.0));
		if (set_r > 0.82) col = mix(col, vec3(0.38, 0.1, 0.08) * (0.9 + 0.2 * h21(vec2(b, 2.0))), 0.8);
		if (thin < 0.5 && mod(bx, 2.0) >= 1.0) col *= 0.8;
		if (abs(ly - (2.0 + floor(r * 3.0))) < 0.5 && h21(vec2(b, row + 3.0)) > 0.45) col = vec3(0.62, 0.48, 0.2);
		if (ly < 1.0) col = book_shelf * 1.3;
		else if (ly > tall || h21(vec2(b, row + 17.0)) > 0.93) col = book_shelf * 0.4;
	} else if (mat == 9) {
		// Cloth: a fine weave, darker along the edges (tint gives the color).
		col = vec3(mod(T.x + T.y, 2.0) < 1.0 ? 0.92 : 1.0);
		if (h21(T + 21.0) > 0.92) col *= 0.88;
		if (world_nrm.y < 0.5) col *= 0.62; // risers in shade
	} else {
		// Rough broken stone.
		col = base * (0.78 + h21(floor(U / 0.27)) * 0.22);
		if (h21(T) > 0.9) col *= 0.85;
	}

	if (mat != 3 && mat != 7 && mat != 8 && mat != 10 && mat != 13 && mat != 14) {
		col *= COLOR.rgb;
		// Grime toward the ground, streaks down from ledges, moss on tops.
		float low = clamp(1.0 - world_pos.y / 1.4, 0.0, 1.0);
		float n = h21(floor(vec2(U.x / 0.36, U.y / 1.2)));
		if (low * 0.8 + n * 0.3 > 0.78) col *= 0.8;
		float streak = h21(vec2(floor(U.x / (PIXEL * 2.0)), 7.0));
		if (streak > 0.93 && fract(U.y * 0.37 + streak * 5.0) < 0.4) col *= 0.9;
		// Moss on ledges and tops up high (not on steps and plinths).
		if (mat != 9 && mat != 11 && mat != 12 && world_nrm.y > 0.6 && world_pos.y > 1.2 && h21(floor(U / 0.27) + 3.0) > 0.78) {
			col = mix(col, moss, 0.5);
		}
	}
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	// Candle and fire light (mood_glow), the murk of the depths.
	vec3 glow = glow_count > 0 ? mood_glow(world_pos, world_nrm, FRAGCOORD.xy) : vec3(0.0);
	float murk = mood_murk(world_pos, FRAGCOORD.xy);
	if (mat == 3) {
		ALBEDO = vec3(0.0);
		EMISSION = void_color;
	} else if (mat == 8) {
		// Leaded diamonds and a mullion down the middle (UV x = 0), dark
		// lead; the panes glow, brighter low down (the lit room behind).
		// The tint: r = lit (0: a dark room, the panes catch the sky),
		// b < 0.5 = plain glass (a lantern: no lead, a flicker).
		float lit = COLOR.r;
		if (COLOR.b < 0.5) {
			float fl = 1.0 + 0.1 * floor(sin(TIME * 7.0 + world_pos.x * 3.0 + world_pos.z) * 2.0) / 2.0;
			ALBEDO = vec3(0.05);
			EMISSION = glass_glow * 2.4 * fl * lit;
		} else {
			bool lead = mod(T.x + T.y, 6.0) < 1.0 || mod(T.x - T.y, 6.0) < 1.0 || abs(U.x) < PIXEL;
			vec2 pane = floor(vec2(T.x + T.y, T.x - T.y) / 6.0);
			float warm = 0.75 + 0.3 * h21(pane) + clamp(1.0 - U.y * 0.15, 0.0, 0.3);
			ALBEDO = lead ? vec3(0.02) : mix(vec3(0.1, 0.12, 0.15) * (0.8 + 0.4 * h21(pane + 3.0)), vec3(0.02), lit);
			EMISSION = (lead ? glass_glow * 0.12 : glass_glow * glass_strength * warm) * lit;
		}
	} else if (mat == 14) {
		EMISSION = col * 0.22;
	} else if (mat == 10) {
		// The lit hall beyond: warm, brightest at the floor, in dithered
		// bands up into the dark of the vault.
		float up = clamp(U.y / 4.5, 0.0, 1.0);
		float lit = 1.0 - up * 0.9;
		lit = floor(lit * 5.0 + bayer4(FRAGCOORD.xy) * 0.999) / 5.0;
		vec3 e = COLOR.rgb * lit;
		// Pillars down the hall in silhouette, a carpet running in.
		float ax = abs(U.x);
		if (ax > 0.95 && ax < 1.25 && U.y > 0.5) e *= 0.3;
		if (U.y < 1.3 && ax < 0.7 - U.y * 0.4) e = vec3(0.34, 0.05, 0.04) * (0.6 + lit * 0.5);
		ALBEDO = vec3(0.0);
		EMISSION = e;
	}
	EMISSION += ALBEDO * glow * (1.0 - murk * 0.5);
	ALBEDO *= 1.0 - murk;
	EMISSION = EMISSION * (1.0 - murk * 0.6) + murk_color * murk;
}

void light() {
	float ndl = dot(NORMAL, LIGHT) * (1.0 - wrap) + wrap;
	ndl = clamp(ndl, 0.0, 1.0);
	// Flat bands: the stone reads in a few tones, like painted pixel art.
	float b = ndl > 0.72 ? 1.0 : (ndl > 0.45 ? 0.72 : shade_floor);
	DIFFUSE_LIGHT += b * mood_pool(ATTENUATION, LIGHT_IS_DIRECTIONAL, FRAGCOORD.xy) * LIGHT_COLOR / PI;
}
