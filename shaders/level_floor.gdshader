shader_type spatial;
// The paved floor of a hand-built courtyard (PavedFloor), painted per world
// texel. The first court: concentric rings of stones around a circle (the
// dais), staggered flagstones elsewhere, light stone rays running out from
// the circle. Further courts (a garden, a passage): small square slabs,
// mottled. Planting beds: soil and grass inside a curb of small stones.
// Fallen leaves over all of it - thick along the edges and under the trees,
// a few anywhere. Outside the courts: dark earth under leaf litter, or
// (meadow) a grove's grass. Ponds (Pond, in group &"pond"): water with a
// ragged shore - depth bands, shimmering streaks, ripples, lily pads,
// floating leaves.
render_mode cull_back;
#include "res://shaders/pixel.gdshaderinc"
#include "res://shaders/level_mood.gdshaderinc"

// Paved areas: xy = min corner, zw = max corner (world x, z).
uniform vec4 courts[6];
uniform int court_count = 0;
// The first court's corners cut off square (45 degrees), this far along
// each side: x = the two at its low-z (north) end, y = the high-z end.
uniform vec2 court_cut = vec2(0.0);
// Planting beds (same layout), rounded.
uniform vec4 beds[10];
uniform int bed_count = 0;
uniform vec3 soil : source_color = vec3(0.1, 0.08, 0.06);
uniform vec3 grass : source_color = vec3(0.2, 0.28, 0.12);
uniform vec3 curb : source_color = vec3(0.42, 0.42, 0.37);
// Outside the courts: 0 = bare earth .. 1 = grass with earthy patches.
uniform float meadow = 0.0;
// The whole floor's color scaled (a court in the shade of tall buildings,
// wet stone).
uniform vec3 floor_tint : source_color = vec3(1.0);
uniform vec3 meadow_a : source_color = vec3(0.2, 0.25, 0.11);
uniform vec3 meadow_b : source_color = vec3(0.28, 0.32, 0.14);
// The bare patches in a meadow: trodden soil.
uniform vec3 meadow_bare : source_color = vec3(0.19, 0.15, 0.1);
// Trodden trails through a meadow (worn SteppingStones): legs a.xy -> b.zw
// (world x, z), each this wide; bare earth, the grass frayed at the edges,
// few leaves on it.
uniform vec4 trails[40];
uniform float trail_width[40];
uniform int trail_count = 0;
uniform vec3 trail_soil : source_color = vec3(0.27, 0.21, 0.14);
// Ponds: xy = middle, zw = radii (world x, z).
uniform vec4 ponds[4];
uniform int pond_count = 0;
// An authored shoreline, its vertices and bounding rectangle (world x/z).
uniform vec2 pond_outline[64];
uniform int pond_outline_count = 0;
uniform vec4 pond_outline_bounds;
uniform vec3 water_deep : source_color = vec3(0.07, 0.2, 0.25);
uniform vec3 water_shallow : source_color = vec3(0.16, 0.34, 0.36);
uniform vec3 water_sky : source_color = vec3(0.46, 0.6, 0.66);
uniform vec3 mud : source_color = vec3(0.17, 0.14, 0.09);
uniform vec3 pad : source_color = vec3(0.27, 0.42, 0.16);
// The water gives back some sky light (night: it would go black otherwise).
uniform float water_glow = 0.2;
uniform vec3 lily : source_color = vec3(0.93, 0.87, 0.84);
// Skipped stones (StoneSkipping): every touch on the water - xy where, z
// its age (s), w its size (1: a skip, less for the later light ones, more
// where it sinks). And the stone in flight: xy over the water (w 0: none),
// for its shadow.
#define SKIP_RINGS 12
uniform vec4 skip_rings[SKIP_RINGS];
uniform int skip_ring_count = 0;
uniform vec4 skip_stone = vec4(0.0);
uniform vec3 skip_foam : source_color = vec3(0.86, 0.93, 0.95);
// The ring paving's middle, the circle (dais) it starts at, and how far out.
uniform vec2 ring_center = vec2(0.0, 0.0);
uniform float ring_inner = 3.1;
uniform float ring_outer = 7.0;
// Light rays out of the circle: count, width, reach, glow at the circle.
uniform int rays = 8;
uniform float ray_turn = 0.0;
uniform float ray_width = 0.7;
uniform float ray_reach = 12.0;
uniform float ray_glow = 0.5;
uniform vec3 glow_color : source_color = vec3(1.0, 0.78, 0.42);

uniform vec3 stone : source_color = vec3(0.40, 0.44, 0.41);
uniform vec3 stone_warm : source_color = vec3(0.47, 0.46, 0.40);
uniform vec3 ray_stone : source_color = vec3(0.64, 0.60, 0.48);
uniform vec3 mortar : source_color = vec3(0.23, 0.25, 0.24);
uniform vec3 moss : source_color = vec3(0.22, 0.27, 0.17);
uniform vec3 earth : source_color = vec3(0.075, 0.065, 0.055);
uniform vec3 leaf_a : source_color = vec3(0.78, 0.36, 0.12);
uniform vec3 leaf_b : source_color = vec3(0.60, 0.20, 0.09);
uniform vec3 leaf_c : source_color = vec3(0.86, 0.52, 0.18);
uniform vec3 leaf_d : source_color = vec3(0.36, 0.13, 0.08);

// Leaves: everywhere / along the court's edges (within edge_reach) / under
// the trees (x, z, radius each).
uniform float leaf_base = 0.05;
uniform float leaf_edge = 0.55;
uniform float edge_reach = 2.4;
uniform float leaf_tree = 0.6;
uniform vec3 trees[16];
uniform int tree_count = 0;

uniform float wrap = 0.2;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float h(vec2 p, float s) {
	return px_hash(vec3(p, s));
}

// Smooth value noise for clumps.
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i, 1.0), h(i + vec2(1, 0), 1.0), f.x), mix(h(i + vec2(0, 1), 1.0), h(i + vec2(1, 1), 1.0), f.x), f.y);
}

void fragment() {
	vec2 T = floor(world_pos.xz / PIXEL);
	vec2 P = (T + 0.5) * PIXEL;
	vec3 col;
	vec3 emit = vec3(0.0);
	// The nearest court's edge (inside: positive), a little ragged.
	float edge_d = -1000.0;
	int court = -1;
	for (int i = 0; i < court_count; i++) {
		vec2 lo = P - courts[i].xy;
		vec2 hi = courts[i].zw - P;
		float d = min(min(lo.x, hi.x), min(lo.y, hi.y));
		if (i == 0 && court_cut.x > 0.0) {
			d = min(d, (min(lo.x, hi.x) + lo.y - court_cut.x) * 0.7071);
		}
		if (i == 0 && court_cut.y > 0.0) {
			d = min(d, (min(lo.x, hi.x) + hi.y - court_cut.y) * 0.7071);
		}
		if (d > edge_d) {
			edge_d = d;
			court = i;
		}
	}
	edge_d += (vnoise(P * 1.3) - 0.5) * 0.5;
	bool inside = edge_d > 0.0;
	// In a bed: how far in (positive), rounded corners.
	float bed_d = -1000.0;
	for (int i = 0; i < bed_count; i++) {
		vec2 c = (beds[i].xy + beds[i].zw) * 0.5;
		vec2 half_size = (beds[i].zw - beds[i].xy) * 0.5;
		vec2 q = abs(P - c) - (half_size - 0.8);
		float sd = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 0.8;
		bed_d = max(bed_d, -sd);
	}
	bed_d += (vnoise(P * 2.1 + 7.0) - 0.5) * 0.3;
	// On a trail: how far in from its ragged edge, 0 (off it) .. 1 (its middle).
	float trail_in = -1.0;
	for (int i = 0; i < trail_count; i++) {
		vec2 a = trails[i].xy;
		vec2 ab = trails[i].zw - a;
		float t = clamp(dot(P - a, ab) / max(dot(ab, ab), 0.0001), 0.0, 1.0);
		float half_w = trail_width[i] * 0.5;
		trail_in = max(trail_in, 1.0 - distance(P, a + ab * t) / half_w);
	}
	if (trail_count > 0) {
		trail_in = clamp(trail_in + (vnoise(P * 1.6 + 5.0) - 0.5) * 0.6, 0.0, 1.0);
	}
	trail_in = max(trail_in, 0.0);
	// In a pond: how far from the shore (inside: negative), ragged.
	float pond_d = 1000.0;
	vec4 pond = vec4(0.0);
	for (int i = 0; i < pond_count; i++) {
		vec2 q = (P - ponds[i].xy) / ponds[i].zw;
		float d = (length(q) - 1.0) * min(ponds[i].z, ponds[i].w);
		if (d < pond_d) {
			pond_d = d;
			pond = ponds[i];
		}
	}
	if (pond_outline_count >= 3 && all(greaterThanEqual(P, pond_outline_bounds.xy - vec2(1.0))) && all(lessThanEqual(P, pond_outline_bounds.zw + vec2(1.0)))) {
		float closest = 1000.0;
		bool wet = false;
		vec2 a = pond_outline[pond_outline_count - 1];
		for (int i = 0; i < pond_outline_count; i++) {
			vec2 b = pond_outline[i];
			vec2 ab = b - a;
			float t = clamp(dot(P - a, ab) / max(dot(ab, ab), 0.0001), 0.0, 1.0);
			closest = min(closest, length(P - a - ab * t));
			if ((a.y > P.y) != (b.y > P.y)) {
				if (P.x < a.x + (P.y - a.y) * ab.x / ab.y) wet = !wet;
			}
			a = b;
		}
		float d = wet ? -closest : closest;
		if (d < pond_d) {
			pond_d = d;
			pond = vec4((pond_outline_bounds.xy + pond_outline_bounds.zw) * 0.5, (pond_outline_bounds.zw - pond_outline_bounds.xy) * 0.5);
		}
	}
	pond_d += (vnoise(P * 0.9 + 40.0) - 0.5) * 0.7;
	bool in_water = pond_d < 0.0;
	vec2 rc = P - ring_center;
	float r = length(rc);
	float ang = atan(rc.y, rc.x);
	// Ray: within half its width of one of the spokes.
	float sector = TAU / float(rays);
	float k = round((ang - ray_turn) / sector);
	float across = abs(r * sin(ang - ray_turn - k * sector));
	bool on_ray = r > ring_inner - 0.2 && r < ray_reach && across < ray_width * 0.5 && cos(ang - ray_turn - k * sector) > 0.0;
	on_ray = on_ray && court == 0;

	if (in_water) {
		// Water: depth bands (dithered), streaks of sky drifting across,
		// moonlight glinting in them, rings spreading out.
		float depth = clamp(-pond_d / 1.8, 0.0, 1.0);
		float band = floor(depth * 3.0 + h(T, 51.0) * 0.7) / 3.0;
		col = mix(water_shallow, water_deep, band);
		float wob = vnoise(vec2(P.x * 0.5, P.y * 2.6) + vec2(TIME * 0.12, 0.0));
		if (wob > 0.77) {
			col = mix(col, water_sky, 0.4);
			if (h(T + vec2(floor(TIME * 2.0), 0.0), 52.0) > 0.985) emit += vec3(0.45, 0.5, 0.55);
		}
		for (int k = 0; k < 3; k++) {
			float per = 3.1 + float(k) * 0.9;
			float tk = TIME / per + float(k) * 0.37;
			float cyc = floor(tk);
			float ph = fract(tk);
			vec2 o = vec2(h(vec2(cyc, float(k)), 61.0), h(vec2(cyc, float(k)), 62.0)) - 0.5;
			float dd = length(P - (pond.xy + o * pond.zw * 1.1));
			if (ph < 0.75 && abs(dd - ph * 1.5) < PIXEL * 0.6) col = mix(col, water_sky, 0.7 * (1.0 - ph));
		}
		// Skipped stones: a foam ring running out from each touch, bright at
		// first, fading a texel at a time (dithered), a fainter one inside it;
		// a burst of foam where it struck; the flying stone's shadow.
		for (int i = 0; i < skip_ring_count; i++) {
			vec4 s = skip_rings[i];
			float u = s.z / (0.9 + 0.5 * s.w);
			if (u >= 1.0) {
				continue;
			}
			float dd = length(P - s.xy);
			float rad = (0.45 + 0.75 * s.w) * (1.0 - (1.0 - u) * (1.0 - u));
			float fade = 1.0 - u;
			float dith = h(T, 81.0);
			if (abs(dd - rad) < PIXEL * 0.6 && dith < fade * 1.3) {
				col = skip_foam;
				emit += skip_foam * 0.35 * fade;
			} else if (u < 0.6 && abs(dd - rad * 0.55) < PIXEL * 0.6 && dith < fade) {
				col = mix(col, water_sky, 0.8);
			}
			if (s.z < 0.22 && dd < PIXEL * (1.5 + 1.5 * s.w) && h(T + floor(s.z * 20.0), 82.0) > 0.45) {
				col = skip_foam;
				emit += skip_foam * 0.4;
			}
		}
		if (skip_stone.w > 0.0) {
			vec2 sd = abs(P - skip_stone.xy);
			if (sd.x < PIXEL * 1.1 && sd.y < PIXEL * 0.7) {
				col *= 0.45;
			}
		}
		// Lily pads, more of them near the shore: a disc with a notch, a
		// dark rim, now and then a flower.
		vec2 cell = floor(P);
		bool on_pad = false;
		if (h(cell, 71.0) < 0.16 + (1.0 - depth) * 0.45) {
			vec2 pc = cell + 0.38 + vec2(h(cell, 72.0), h(cell, 73.0)) * 0.24;
			float pr = 0.2 + h(cell, 74.0) * 0.14;
			vec2 dv = P - pc;
			float dl = length(dv);
			float notch = h(cell, 75.0) * TAU;
			bool cut = abs(mod(atan(dv.y, dv.x) - notch + PI, TAU) - PI) < 0.4 && dl > PIXEL;
			if (dl < pr && !cut) {
				on_pad = true;
				col = pad * (0.8 + h(cell, 76.0) * 0.3);
				if (dv.y < -pr * 0.35) col *= 1.15;
				if (dl > pr - PIXEL) col *= 0.7;
				if (h(cell, 77.0) > 0.68) {
					float fd = length(P - pc - vec2(0.03, -0.02));
					if (fd < 0.11) col = lily * (fd < PIXEL ? 1.0 : 0.88);
					if (fd < PIXEL * 0.6 && h(cell, 78.0) > 0.5) col = vec3(0.95, 0.74, 0.3);
				}
			}
		}
		if (!on_pad) emit += col * water_glow;
	} else if (pond_d < 0.3) {
		// The wet shore.
		col = mud * (0.85 + h(floor(P / 0.27), 53.0) * 0.3);
		if (h(T, 54.0) > 0.8) col = meadow_a * 0.8;
	} else if (bed_d > 0.0) {
		// Soil with grass, inside a curb of small stones.
		col = soil * (0.85 + h(floor(P / 0.27), 41.0) * 0.3);
		float g = h(T, 42.0) + vnoise(P * 1.7) * 0.5;
		if (g > 0.95) col = grass * (0.8 + h(T, 43.0) * 0.4);
		else if (g > 0.8) col = grass * 0.6;
		if (bed_d < 0.2) {
			col = curb * (0.8 + h(floor(P / 0.18), 44.0) * 0.3);
			if (bed_d < PIXEL) col *= 0.6;
		}
	} else if (inside) {
		vec2 sid;
		bool joint;
		if (court > 0) {
			// Garden paving: squarish slabs, deeper than wide (from the
			// tilted view they read square), every other row half a slab
			// on; a few split in two.
			vec2 sz = vec2(0.99, 1.26);
			float row = floor(P.y / sz.y);
			float off = mod(row, 2.0) * sz.x * 0.5;
			float c = floor((P.x + off) / sz.x);
			vec2 l = vec2(mod(P.x + off, sz.x), mod(P.y, sz.y));
			joint = l.x < PIXEL || l.y < PIXEL;
			if (h(vec2(c, row), 9.0) > 0.8 && abs(l.x - sz.x * 0.5) < PIXEL * 0.5) joint = true;
			sid = vec2(c, row) + 100.0;
		} else if (r < ring_outer) {
			// Rings of stones: ring width 0.72, stones about 1 long.
			float rw = 0.72;
			float ring = floor((r - ring_inner) / rw);
			float rr = mod(r - ring_inner, rw);
			float n = max(6.0, floor(TAU * (ring_inner + (ring + 0.5) * rw) / 1.0));
			float a = (ang / TAU + 0.5) * n + h(vec2(ring, 2.0), 3.0);
			float seg = floor(a);
			float arc = fract(a) * TAU * r / n;
			joint = rr < PIXEL || arc < PIXEL;
			sid = vec2(ring, seg);
		} else {
			// Staggered flagstones in rows along x.
			float rh = 0.9;
			float row = floor(P.y / rh);
			float w = 1.0 + h(vec2(row, 4.0), 5.0) * 0.8;
			float off = h(vec2(row, 6.0), 5.0) * w;
			float c = floor((P.x + off) / w);
			vec2 l = vec2(mod(P.x + off, w), mod(P.y, rh));
			joint = l.x < PIXEL || l.y < PIXEL;
			// Some stones split in two.
			if (h(vec2(c, row), 8.0) > 0.75 && abs(l.y - rh * 0.5) < PIXEL * 0.5) joint = true;
			sid = vec2(c, row);
		}
		float sv = h(sid, 11.0);
		col = mix(stone, stone_warm, h(sid, 12.0)) * (0.88 + sv * 0.16);
		if (court > 0) {
			// Warmer, mottled.
			col = mix(stone, stone_warm, 0.35 + h(sid, 12.0) * 0.65) * (0.86 + sv * 0.2);
			col *= 0.93 + h(floor(P / 0.18), 33.0) * 0.1;
		}
		if (on_ray) {
			float t = clamp((r - ring_inner) / (ray_reach - ring_inner), 0.0, 1.0);
			col = mix(col, ray_stone * (0.9 + sv * 0.15), 1.0 - t * 0.6);
			// Glows faintly near the circle, fading out in dithered steps.
			float g = (1.0 - t) * (1.0 - t);
			if (h(T, 13.0) < g * 1.4) emit = glow_color * ray_glow * g;
		}
		if (joint) {
			col = mortar;
			// Moss in the joints, toward the edges.
			// (The garden's joints grown over all through.)
			float m = court > 0 ? 0.42 + edge_d * 0.02 : 0.6 + edge_d * 0.12;
			if (h(T, 14.0) > m) col = moss * 0.75;
		}
		if (h(T, 15.0) > 0.985) col *= 0.8; // chips
		// Worn darker toward the walls.
		col *= 0.78 + 0.22 * clamp(edge_d / 3.0, 0.0, 1.0);
	} else {
		// Earth, roots and dark tufts.
		col = earth * (0.85 + h(floor(P / 0.36), 16.0) * 0.3);
		if (h(T, 17.0) > 0.95) col = vec3(0.09, 0.11, 0.06);
		if (meadow > 0.0) {
			// Grass in two tones, blades catching the light, bare earth in
			// patches where it's thin.
			float g = vnoise(P * 0.45 + 11.0) * 0.6 + vnoise(P * 1.9) * 0.4;
			vec3 gr = mix(meadow_a, meadow_b, step(0.55, h(T, 18.0) * 0.45 + g * 0.75));
			if (h(T, 19.0) > 0.92) gr *= 1.2;
			if (g * meadow + h(T, 20.0) * 0.08 > 0.24) col = gr;
			else col = meadow_bare * (0.85 + h(floor(P / 0.36), 16.0) * 0.3);
			// A trail: bare earth with pebbles, grass tufts thinning in from
			// its ragged edges.
			if (trail_in > 0.0 && h(T, 26.0) < trail_in * 2.2) {
				col = trail_soil * (0.82 + h(floor(P / 0.27), 27.0) * 0.3);
				if (h(T, 28.0) > 0.94) col = trail_soil * 1.35;
			}
		}
	}

	// Fallen leaves: one per 3x3 texel cell, 2 wide and 3 deep (seen from
	// the slanted camera the ground's depth shrinks: they come out about
	// 2x2 on screen), a corner nipped off at each end.
	float tdens = 0.0;
	for (int i = 0; i < tree_count; i++) {
		float d = distance(P, trees[i].xy) / trees[i].z;
		tdens += leaf_tree * clamp(1.0 - d, 0.0, 1.0);
	}
	float dens = leaf_base + tdens;
	dens += leaf_edge * clamp(1.0 - edge_d / edge_reach, 0.0, 1.0);
	// In drifts: thick where the clump noise is high, bare between.
	float clump = smoothstep(0.42, 0.78, vnoise(P * 0.7 + 3.1) * 0.7 + vnoise(P * 2.3) * 0.3);
	dens *= 0.02 + clump * clump * 2.2;
	if (!inside) dens = meadow > 0.0 ? (leaf_base + tdens) * (0.25 + clump * 1.8) : 0.12 + clump * 0.55;
	dens *= 1.0 - 0.75 * clamp(trail_in * 2.0, 0.0, 1.0); // kicked off the trail
	if (in_water) dens = 0.02 + clump * 0.08 + tdens * 0.06; // floating
	if (on_ray) dens *= 0.3; // the light stones kept clear
	vec2 L = floor(T / 3.0);
	vec2 sub = T - L * 3.0;
	float lh = h(L, 21.0);
	float lx = sub.x - step(0.5, h(L, 22.0));
	if (lh < dens * 1.4 && lx >= 0.0 && lx <= 1.0) {
		float c = step(0.5, h(L, 25.0));
		bool nip = (sub.y == 0.0 && lx == c) || (sub.y == 2.0 && lx == 1.0 - c);
		if (!nip) {
			float pick = h(L, 23.0);
			vec3 lc = pick < 0.35 ? leaf_a : (pick < 0.6 ? leaf_b : (pick < 0.85 ? leaf_c : leaf_d));
			// The near half a touch darker (a leaf's shaded side).
			col = lc * (sub.y > 1.5 ? 0.82 : 1.0) * ((inside || meadow > 0.0) ? 1.0 : 0.55);
			emit *= 0.3;
		}
	}
	ALBEDO = col * floor_tint;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	// Candle and fire light, the murk of the depths (level_mood).
	vec3 glow = glow_count > 0 ? mood_glow(world_pos, vec3(0.0, 1.0, 0.0), PX_ANCHOR) : vec3(0.0);
	glow += mood_lift(world_pos);
	float murk = mood_murk(world_pos);
	EMISSION = emit + ALBEDO * glow * (1.0 - murk * 0.5);
	ALBEDO *= 1.0 - murk;
	EMISSION = EMISSION * (1.0 - murk * 0.6) + murk_color * murk;
}

void light() {
	float ndl = clamp(dot(NORMAL, LIGHT) * (1.0 - wrap) + wrap, 0.0, 1.0);
	DIFFUSE_LIGHT += ndl * mood_pool(ATTENUATION, LIGHT_IS_DIRECTIONAL, PX_ANCHOR) * LIGHT_COLOR / PI;
}
