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
#ifdef LEVEL_FADE_CUTAWAY
instance uniform float cutaway = 0.0;
#else
const float cutaway = 0.0;
#endif
// Edges: inside this area (world x, z min; x, z max) above edge_from (world
// y) form reads from the dark: boxes' faces get a shaded foot and corners
// and a faint lit arris (MeshKit's face corners in UV2), what the sun
// doesn't reach goes deeper (shadows, the sides turned from it), and the
// plane between - floors, decks - is calmed: less stain and slab tone.
uniform vec4 edge_area = vec4(0.0);
uniform float edge_from = 0.0;
uniform float edge_amount = 0.0;
#define SHADE_DEEP 0.3

varying vec3 world_pos;
varying vec3 world_nrm;
// How much deeper the shade is here (fragment to light, which gives the
// sunlit parts back what the albedo loses).
varying float deep_v;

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

// Masonry (MAT_BLOCKS walls, MAT_SLAB slabs), in texels (T): joints, wear
// and painted light land on whole texels. Stones read as stones only when
// big - small courses break up into noise at the camera's distance.

// A detail's factor f at `soft` contrast (1: full .. 0: none).
float soft_k(float f, float soft) {
	return mix(1.0, f, soft);
}

// A block's own stone: its tone, now and then an odd one (darker, warmer,
// greenish, a new pale one), mottling, pits and flecks.
vec3 block_tone(vec3 base, vec2 id, vec2 T, float soft) {
	vec3 c = base * (1.0 + (h21(id) - 0.5) * 0.14 * mix(0.5, 1.0, soft)) * 0.97;
	float r = h21(id + 101.0);
	if (r < 0.07) {
		c *= soft_k(0.8, soft);
	} else if (r < 0.12) {
		c = mix(c, stone_warm * 1.06, 0.75 * soft);
	} else if (r < 0.15) {
		c = mix(c, vec3(0.4, 0.45, 0.39), 0.55 * soft);
	} else if (r > 0.97) {
		c *= soft_k(1.13, soft);
	}
	float m = vn21((T + id * 7.31) * 0.3);
	c *= soft_k(m < 0.33 ? 0.93 : (m > 0.7 ? 1.05 : 1.0), soft);
	if (h21(T + 5.0) > 0.965) {
		c *= soft_k(0.85, soft);
	} else if (h21(T + 31.0) > 0.985) {
		c *= soft_k(1.1, soft);
	}
	return c;
}

// Worn off: corners rounded, now and then chipped deeper (corner: how
// often), nicks along the top and bottom edges (nick: how many). p: the
// texel in the block's face, fs: the face's size.
bool block_worn(vec2 id, vec2 p, vec2 fs, vec2 T, float nick, float corner) {
	float right = fs.x - 1.0 - p.x;
	float top = fs.y - 1.0 - p.y;
	float d = min(p.x, right) + min(p.y, top);
	float k = h21(id + vec2(step(right, p.x), step(top, p.y)) * 3.7 + 21.0);
	if (d < 1.0 && k < 0.65 * corner) {
		return true;
	}
	if (d < 2.0 && k < 0.15 * corner) {
		return true;
	}
	if (top < 1.0 && h21(T + 77.0) > 1.0 - 0.04 * nick) {
		return true;
	}
	return p.y < 1.0 && h21(T + 78.0) > 1.0 - 0.02 * nick;
}

// A crack in one block in seven, down from its top edge, wandering
// sideways: 1 on it, 2 the texel right of it (its lit lip), else 0.
float block_crack(vec2 id, vec2 p, vec2 fs) {
	if (h21(id + 55.0) > 0.14 || fs.y < 4.0 || fs.x < 6.0) {
		return 0.0;
	}
	float top = fs.y - 1.0 - p.y;
	if (top >= floor(fs.y * (0.4 + 0.6 * h21(id + 58.0)))) {
		return 0.0;
	}
	float x0 = floor(fs.x * (0.25 + 0.5 * h21(id + 56.0)));
	float sl = (h21(id + 57.0) - 0.5) * 1.4;
	float cx = x0 + floor(top * sl + 0.5) + step(0.75, h21(vec2(id.x * 3.0 + top, id.y)));
	if (p.x == cx) {
		return 1.0;
	}
	return p.x == cx + 1.0 ? 2.0 : 0.0;
}

// Walls: drafted margins. Courses 14 texels high; in each, cells of 56
// texels (each course shifted) split in two at random, now and then kept
// whole. A bed joint of a texel between the courses; the stones of a course
// meet edge to edge, parted by their shaded right and lit left edges. Each
// stone a smooth band (2 texels) round a rock-faced boss standing out of
// it - the boss's top edge lit, its shadow on the band below.
vec3 drafted_wall(vec3 base, vec2 T) {
	float row = floor(T.y / 14.0);
	float x = T.x + floor(h21(vec2(row, 9.0)) * 56.0);
	float cell = floor(x / 56.0);
	float cx = x - cell * 56.0;
	float sp = floor(56.0 * (0.3 + 0.4 * h21(vec2(cell, row + 40.0))));
	vec2 id = vec2(cell * 2.0, row);
	vec2 l = vec2(cx, T.y - row * 14.0);
	vec2 s = vec2(56.0, 14.0);
	if (h21(vec2(cell, row + 60.0)) >= 0.25) {
		if (cx < sp) {
			s.x = sp;
		} else {
			id.x += 1.0;
			l.x -= sp;
			s.x = 56.0 - sp;
		}
	}
	vec3 joint = mix(mortar * (0.92 + 0.12 * h21(T + 3.0)), base * 0.8, 0.3);
	if (l.y < 1.0) {
		return joint * 0.9;
	}
	vec2 p = l - vec2(0.0, 1.0);
	vec2 fs = s - vec2(0.0, 1.0);
	if (block_worn(id, p, fs, T, 0.3, 0.3)) {
		return joint;
	}
	vec3 c = block_tone(base, id, T, 1.0);
	float top = fs.y - 1.0 - p.y;
	float right = fs.x - 1.0 - p.x;
	if (min(min(p.x, right), min(p.y, top)) < 2.0) {
		// The margin.
		if (top < 1.0) {
			c *= 1.16;
		} else if (p.y < 1.0) {
			c *= 0.78;
		} else if (p.y < 2.0 && p.x >= 2.0 && right >= 2.0) {
			c *= 0.8; // the boss's shadow
		} else {
			c *= 1.03;
		}
	} else {
		// The boss, rock-faced.
		float n = vn21((T + id * 5.1) * 0.45) * 0.6 + h21(T + 44.0) * 0.4;
		c *= n < 0.35 ? 0.86 : (n > 0.68 ? 1.08 : 0.96);
		if (top < 3.0) {
			c *= 1.18;
		} else if (p.x < 3.0) {
			c *= 1.08;
		} else if (p.y < 3.0) {
			c *= 0.86;
		} else if (right < 3.0) {
			c *= 0.92;
		}
	}
	if (right < 1.0) {
		c *= 0.8;
	} else if (p.x < 1.0 && top >= 1.0) {
		c *= 1.06;
	}
	float k = block_crack(id, p, fs);
	if (k == 1.0) {
		c = joint * 0.85;
	} else if (k == 2.0) {
		c *= 1.08;
	}
	return c;
}

// Slabs (plinths, treads, terrace and hall floors): 20 x 15 texels in a
// grid, now and then two as one; plain faces, their details soft (0.3) - a
// lit top edge, a shaded foot, joints a little darker than the stone.
vec3 soft_slab(vec3 base, vec2 T) {
	float soft = 0.3;
	vec2 sz = vec2(20.0, 15.0);
	vec2 id = floor(T / sz);
	vec2 l = T - id * sz;
	vec2 s = sz;
	float pair = floor(id.x / 2.0);
	if (h21(vec2(pair, id.y) + 33.0) < 0.2) {
		l.x = T.x - pair * sz.x * 2.0;
		s.x = sz.x * 2.0;
		id.x = pair * 2.0;
	}
	vec3 joint = mix(base * 0.9, mortar * (0.92 + 0.12 * h21(T + 3.0)), mix(0.55, 1.0, soft));
	if (l.y < 1.0) {
		return joint * soft_k(0.9, soft);
	}
	if (l.x < 1.0) {
		return joint;
	}
	vec2 p = l - 1.0;
	vec2 fs = s - 1.0;
	if (block_worn(id, p, fs, T, soft, 1.0)) {
		return joint;
	}
	vec3 c = block_tone(base, id, T, soft);
	float top = fs.y - 1.0 - p.y;
	float right = fs.x - 1.0 - p.x;
	// A swell, lighter toward the top in dithered thirds.
	float band = floor(p.y / max(fs.y - 1.0, 1.0) * 3.0 + (bayer4(T) - 0.5) * 0.6);
	c *= 1.0 + 0.03 * (band - 1.0) * soft;
	if (top < 1.0 && h21(T + 13.0) > 0.18) {
		c *= soft_k(1.2, soft);
	} else if (p.x < 1.0 && top > 0.0) {
		c *= soft_k(1.08, soft);
	}
	if (p.y < 1.0) {
		c *= soft_k(0.76, soft);
	} else if (right < 1.0) {
		c *= soft_k(0.88, soft);
	}
	if (p.x + top < 3.0) {
		c *= soft_k(1.1, soft); // glint
	}
	float k = block_crack(id, p, fs);
	if (k == 1.0) {
		c = mix(c, joint * 0.85, mix(0.4, 1.0, soft));
	} else if (k == 2.0) {
		c *= soft_k(1.08, soft);
	}
	return c;
}

void fragment() {
	// X-ray hole (the camera's view only: lights look along other axes).
	if (dot(INV_VIEW_MATRIX[2].xyz, view_back) > 0.999) {
		if (cutaway > 0.0 && bayer4(PX_ANCHOR) < cutaway) {
			discard;
		}
		vec3 fv = (VIEW_MATRIX * vec4(focus, 1.0)).xyz;
		if (VERTEX.z > fv.z + 0.8 && world_pos.y > focus.y - 0.45) {
			float d = length(VERTEX.xy - fv.xy) / cut_radius;
			if (d < 1.0 && (d < 0.55 || bayer4(PX_ANCHOR) > (d - 0.55) / 0.45)) {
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
	float zone = (edge_amount > 0.0 && world_pos.y > edge_from && world_pos.x > edge_area.x && world_pos.z > edge_area.y
		&& world_pos.x < edge_area.z && world_pos.z < edge_area.w) ? edge_amount : 0.0;
	deep_v = 0.0;
	if (zone > 0.0 && world_nrm.y > 0.6) {
		// A calm plane: the stains and patches mostly gone, the slabs' own
		// joints and tones kept.
		base = mix(base, mix(stone, stone_warm, 0.25), 0.8 * zone);
	}
	vec3 col = base;
	float grime = 0.0;

	if (mat == 0) {
		col = drafted_wall(base, T);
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
		col = soft_slab(base, T);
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
		if (zone == 0.0 && mat != 9 && mat != 11 && mat != 12 && world_nrm.y > 0.6 && world_pos.y > 1.2 && h21(floor(U / 0.27) + 3.0) > 0.78) {
			col = mix(col, moss, 0.5);
		}
	}
	if (zone > 0.0 && mat != 3 && mat != 8 && mat != 10 && mat != 14 && world_nrm.y < 0.6) {
		// Not the plane (a deck lives on its ambient): the sides, the
		// railings' fronts, posts and walls turned from the sun.
		deep_v = zone;
	}
	if (zone > 0.0 && mat != 3 && mat != 8 && mat != 9 && mat != 10 && mat != 14) {
		bool up = world_nrm.y > 0.6;
		bool side = abs(world_nrm.y) < 0.3;
		// Texels from the face's edges (its size from how UV, in metres,
		// runs against UV2, 0..1 across it); faces too small keep none.
		vec2 fe = UV2;
		vec2 lo = vec2(99.0);
		vec2 hi = vec2(99.0);
		if (fe.x >= 0.0) {
			vec2 du = fwidth(UV);
			vec2 de = fwidth(fe);
			vec2 size = vec2(de.x > 1e-6 ? du.x / de.x : 0.0, de.y > 1e-6 ? du.y / de.y : 0.0) / PIXEL;
			// Measured from the texel's center: whole texels, on the grid
			// the rest is painted on (a band off it breaks into dots).
			vec2 at = fe * size + (U - UV) / PIXEL;
			if (size.x > 2.5) { lo.x = at.x; hi.x = size.x - at.x; }
			if (size.y > 2.5) { lo.y = at.y; hi.y = size.y - at.y; }
		}
		float ring = min(min(lo.x, hi.x), min(lo.y, hi.y));
		if (up) {
			if (ring < 1.0) {
				col *= 1.0 + 0.12 * zone;   // the arris, faintly lit
			}
		} else if (side) {
			if (lo.y < 1.0) {
				col *= 1.0 - 0.42 * zone;   // a shaded foot
			} else if (min(lo.x, hi.x) < 1.0) {
				col *= 1.0 - 0.28 * zone;   // the corners turn away
			} else if (hi.y < 1.0) {
				col *= 1.0 + 0.1 * zone;    // the upper rim
			}
		}
	}
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	// Candle and fire light (mood_glow), the murk of the depths.
	vec3 glow = glow_count > 0 ? mood_glow(world_pos, world_nrm, PX_ANCHOR) : vec3(0.0);
	glow += mood_lift(world_pos);
	float murk = mood_murk(world_pos);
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
		lit = floor(lit * 5.0 + bayer4(PX_ANCHOR) * 0.999) / 5.0;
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
	// Deeper shade: the ambient loses it; light() gives the lit parts back.
	ALBEDO *= 1.0 - SHADE_DEEP * deep_v;
}

void light() {
	float ndl = dot(NORMAL, LIGHT) * (1.0 - wrap) + wrap;
	ndl = clamp(ndl, 0.0, 1.0);
	// Flat bands: the stone reads in a few tones, like painted pixel art.
	float b = ndl > 0.72 ? 1.0 : (ndl > 0.45 ? 0.72 : shade_floor);
	DIFFUSE_LIGHT += b * mood_pool(ATTENUATION, LIGHT_IS_DIRECTIONAL, PX_ANCHOR) * LIGHT_COLOR / PI
		/ (1.0 - SHADE_DEEP * deep_v);
}
