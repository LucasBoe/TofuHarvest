// Landscape ground color, shared by the terrain and everything that has to
// blend into it seamlessly (grass fades to exactly this color at its base).
#include "res://shaders/pixel.gdshaderinc"

// --- Landscape palette ---
uniform vec3 grass_low : source_color = vec3(0.29, 0.27, 0.16);
uniform vec3 grass_high : source_color = vec3(0.49, 0.46, 0.28);
uniform vec3 forest_floor : source_color = vec3(0.15, 0.17, 0.09);
uniform vec3 field_color : source_color = vec3(0.42, 0.37, 0.25);
uniform vec3 rock_color : source_color = vec3(0.42, 0.40, 0.34);
uniform vec3 dirt_color : source_color = vec3(0.47, 0.33, 0.18);
uniform vec3 mud_color : source_color = vec3(0.29, 0.23, 0.14);
uniform vec3 lush_floor : source_color = vec3(0.31, 0.38, 0.16);
uniform vec3 swamp_mud : source_color = vec3(0.17, 0.2, 0.11);
uniform vec3 swamp_water : source_color = vec3(0.17, 0.2, 0.2);
uniform float water_level = -1.7;
uniform float height_lo = -2.0;
uniform float height_hi = 6.0;

// --- Vegetation masks (baked by VegetationMasks) ---
uniform sampler2D biome : filter_linear, repeat_disable;
uniform vec2 biome_origin = vec2(0.0);
uniform float biome_size = 1.0;
// Second mask: r = lush forest, g = swamp.
uniform sampler2D biome2 : filter_linear, repeat_disable;
// Cleared forests' old dark floor, fading out (r; LandGenerator.scar_at).
uniform sampler2D scar : filter_linear, repeat_disable, hint_default_black;
// How far toward the forest floor a scar darkens the meadow.
const float SCAR_SHADE = 0.5;

// --- Built roads (TerrainBuilder.build_road_mask) ---
// Distance to the nearest road center line / road_range, over the biome area.
uniform sampler2D road_mask : filter_linear, repeat_disable, hint_default_white;
uniform float road_range = 1.25;
uniform float road_half = 0.45;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), u.x),
		mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), u.x), u.y);
}

// Baked fbm (FbmTexture): one texture sample instead of 3 value-noise octaves.
uniform sampler2D fbm_tex : filter_linear, repeat_enable;

float fbm(vec2 p) {
	return texture(fbm_tex, p / 64.0).r;
}

// Ground albedo at a world position with the given (world) normal.
vec3 terrain_albedo(vec3 world_pos, vec3 world_nrm) {
	// Everything is evaluated per texel: snapped position, flat bands, dithered
	// mask edges - no filtering, same texel size as every other object.
	vec2 xz = px_snap(world_pos.xz);
	float r = px_hash(vec3(floor(world_pos.xz / PIXEL), 7.0).xzy);
	float r2 = px_hash(vec3(floor(world_pos.xz / PIXEL), 13.0).xzy);
	float up = clamp(world_nrm.y, 0.0, 1.0);
	float n = fbm(xz * 0.12);

	// --- Grass: lush in hollows, sunlit on the crests, in flat bands. ---
	float hgt = clamp((world_pos.y - height_lo) / (height_hi - height_lo), 0.0, 1.0);
	float g = px_band(hgt * 0.8 + (n - 0.5) * 0.5 + (r - 0.5) * 0.12, 5.0);
	vec3 col = mix(grass_low, grass_high, g);
	col *= 0.97 + floor(r2 * 3.0) * 0.02;
	// Layers in the meadow: moss in the damp hollows, bare soil showing
	// through in thin patches, dry grass on exposed spots - each a clump of
	// many texels, never single-pixel noise.
	float m1 = fbm(xz * 0.22 + 5.0);
	float m2 = fbm(xz * 0.45 + 71.0);
	col = mix(col, vec3(0.24, 0.31, 0.15), px_mask(m1 * (1.2 - hgt), 0.62, r) * 0.6);
	col = mix(col, vec3(0.42, 0.36, 0.22), px_mask(m2, 0.72, r) * 0.45);
	col = mix(col, grass_high * vec3(1.08, 1.0, 0.82), px_mask(m1 + hgt * 0.4, 0.95, r2) * 0.35);

	// Worn patches of bare ochre earth on the open ground.
	float worn = fbm(xz * 0.05 + 31.0) + fbm(xz * 0.3) * 0.25;
	col = mix(col, mix(dirt_color, mud_color, 0.5) * (0.9 + floor(r2 * 3.0) * 0.06), px_mask(worn, 0.88, r) * 0.5);
	col = mix(col, mix(col, mud_color, 0.3), px_mask(worn, 0.8, r2));

	vec4 b = texture(biome, (xz - biome_origin) / biome_size);
	// Forest floor (mostly hidden under the trees).
	// Forest floor: dark soil with leaf litter and needle-brown patches.
	float lit = fbm(xz * 0.6 + 13.0);
	vec3 floor_col = mix(forest_floor, vec3(0.34, 0.25, 0.15), px_mask(lit, 0.6, r) * 0.6);
	floor_col = mix(floor_col, vec3(0.2, 0.26, 0.13), px_mask(fbm(xz * 0.3 + 3.0), 0.66, r2) * 0.5);
	col = mix(col, floor_col, px_mask(b.r, 0.45, r));
	// A forest felled to its last tree, meadow now: still a shade of its
	// dark floor, in dithered patches that shrink as it fades.
	float scar_v = texture(scar, (xz - biome_origin) / biome_size).r;
	col = mix(col, floor_col, px_mask(scar_v, 0.4, r) * SCAR_SHADE);
	vec4 b2 = texture(biome2, (xz - biome_origin) / biome_size);
	// Lush forest floor: mossy, brighter green with leaf litter.
	col = mix(col, lush_floor * (0.92 + floor(r2 * 3.0) * 0.05), px_mask(b2.r, 0.4, r));
	// Swampland: the ground darkens toward the bog in dithered steps (a wide,
	// soft edge); pools of standing water only in the swamp's core.
	float sw = px_band(smoothstep(0.05, 0.9, b2.g + (r - 0.5) * 0.3), 4.0);
	vec3 bog = swamp_mud * (0.9 + floor(r2 * 3.0) * 0.06);
	col = mix(col, bog, sw);
	// Trampled footpaths: worn earth with tufts left at the edges.
	// Trampled yards and footpaths: bare brown earth, tufts at the edges.
	col = mix(col, vec3(0.36, 0.3, 0.22) * (0.93 + floor(r2 * 3.0) * 0.05), px_mask(b2.b, 0.5, r) * 0.85);
	// Many small pools between the hummocks: dark water, a lighter rim.
	// Larger, calm pools with clean edges (light dither only).
	float pools = fbm(xz * 0.5 + 17.0) + fbm(xz * 1.4) * 0.12;
	float pool_edge = 0.68 - sw * 0.05;
	float in_pool = step(pool_edge + (r - 0.5) * 0.08, pools) * step(0.33, sw);
	float rim = step(pool_edge - 0.03 + (r - 0.5) * 0.04, pools) * step(0.33, sw) * (1.0 - in_pool);
	col = mix(col, mud_color * 0.75, rim * 0.8);
	// Still water: calm slate with a soft band of reflected sky (no speckle).
	// Reflected sky in soft bands, brighter toward the far (upper) side.
	vec3 pw = swamp_water * (0.92 + px_band(fbm(xz * 1.4 + 51.0), 3.0) * 0.3);
	col = mix(col, pw, in_pool);
	// Golden fields: irregular clumps of stubble and soil, no straight rows.
	float st = fbm(xz * 0.9 + 41.0) + fbm(xz * 2.3) * 0.3;
	vec3 fc = field_color * (0.9 + px_band(st, 3.0) * 0.14);
	fc = mix(fc, dirt_color * 0.9, px_mask(fbm(xz * 0.35 + 9.0), 0.72, r) * 0.5);
	// Weedy green creeping into the stubble.
	fc = mix(fc, grass_low, px_mask(fbm(xz * 0.7 + 23.0), 0.62, r2) * 0.55);
	col = mix(col, fc, px_mask(b.g, 0.45, r));
	// Wildflower speckles: one texel each - white, pink, yellow.
	float speck = step(0.88, r2) * step(0.45, n + 0.15);
	vec3 flower = r < 0.4 ? vec3(0.80, 0.78, 0.68) : (r < 0.75 ? vec3(0.62, 0.42, 0.52) : vec3(0.80, 0.66, 0.30));
	col = mix(col, flower, speck * px_mask(b.b, 0.4, r));
	// Rock outcrops and pebbly river banks.
	col = mix(col, rock_color * (0.9 + floor(r2 * 3.0) * 0.07), px_mask(b.a, 0.45, r) * 0.45);
	// Bare earth on steep slopes - dark and mossy on the river banks.
	vec3 slope_col = mix(dirt_color, mix(mud_color, forest_floor, 0.5), px_mask(b2.a, 0.3, r));
	col = mix(col, slope_col, px_mask(1.0 - up, 0.26, r) * 0.85);
	// River banks / shores: dark, damp mud-green instead of pale pebbles.
	vec3 bank = mix(swamp_mud, forest_floor, 0.5) * (0.92 + floor(r2 * 3.0) * 0.05);
	col = mix(col, bank, px_mask(b2.a, 0.5, r) * 0.8);
	// Old roads: one slim footpath worn into the ground, its edge wandering
	// in and out, the grass beside it trampled thin in patches.
	float rd = texture(road_mask, (xz - biome_origin) / biome_size).r * road_range;
	if (rd < road_range * 0.98) {
		float edge = road_half * (1.0 + (fbm(xz * 0.9 + 3.0) - 0.5) * 0.5);
		float ragged = (fbm(xz * 2.6 + 11.0) - 0.5) * 0.5;
		float verge = 1.0 - rd / (edge * 3.0) + (fbm(xz * 1.8 + 29.0) - 0.5) * 0.7;
		col = mix(col, mix(col, vec3(0.36, 0.3, 0.22), 0.45), px_mask(verge, 0.45, r));
		vec3 road = vec3(0.44, 0.36, 0.25) * (0.94 + px_band(fbm(xz * 0.8 + 61.0), 3.0) * 0.1);
		road = mix(road, mud_color * 1.1, px_mask(fbm(xz * 0.45 + 17.0), 0.68, r2) * 0.5); // darker damp stretches
		road = mix(road, rock_color * 1.15, step(0.95, r2) * 0.6); // pebbles
		col = mix(col, road, px_mask(1.0 - rd / edge + ragged * 0.4, 0.0, r));
	}
	// Mud band at the water line.
	col = mix(col, mud_color * 0.8, 1.0 - step(water_level + 0.25 + r * 0.15, world_pos.y));

	return col;
}
