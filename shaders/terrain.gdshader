shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/terrain_color.gdshaderinc"

// Round holes cut into the ground (dig pits, Village.holes): x, z and
// radius in world units (radius 0 = unused); the pit's own walls show below.
uniform vec3 holes[12];
// Diffuse light scattered into the exposed, rain-worn faces on overcast days.
uniform float cliff_daylight = 1.0;
uniform vec3 cliff_sun_dir = vec3(-0.7, 0.6, 0.3);
uniform sampler2D cliff_ground_heights : filter_nearest, repeat_disable, hint_default_black;
uniform vec2 cliff_grid_origin;
uniform float cliff_grid_step = 1.0;

// Firelight on the ground where men fight by night (NightFight): the torches
// they carry (x, z, how far it falls, how lit 0..1) and its color. Painted here, not by lights:
// the ground is one mesh and takes only 8 of them.
uniform vec4 fight_torches[48];
uniform int fight_count = 0;
uniform vec3 fight_light = vec3(0.0);

// How far the turf hangs over the rim of a tall wall, in metres.
const float GRASS_LIP = 1.7;

varying vec3 world_pos;
varying vec3 world_nrm;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// Height and gradient on the same raster triangles as LandGenerator.surface_at.
vec3 cliff_ground(vec2 p) {
	vec2 grid = (p - cliff_grid_origin) / cliff_grid_step;
	ivec2 cell = clamp(ivec2(floor(grid)), ivec2(0), textureSize(cliff_ground_heights, 0) - ivec2(2));
	vec2 f = clamp(grid - vec2(cell), 0.0, 1.0);
	float h00 = texelFetch(cliff_ground_heights, cell, 0).r;
	float h10 = texelFetch(cliff_ground_heights, cell + ivec2(1, 0), 0).r;
	float h01 = texelFetch(cliff_ground_heights, cell + ivec2(0, 1), 0).r;
	float h11 = texelFetch(cliff_ground_heights, cell + ivec2(1, 1), 0).r;
	vec2 slope = f.x + f.y <= 1.0 ? vec2(h10 - h00, h01 - h00) : vec2(h11 - h01, h11 - h10);
	float h = f.x + f.y <= 1.0 ? h00 + dot(f, slope) : h11 - dot(1.0 - f, slope);
	return vec3(h, slope / cliff_grid_step);
}

// Keep the lighting of exposed bedrock in broad facets on both sides
// of the join. Grass and shallow slopes use their original normals.
vec3 cliff_light_normal(vec3 n) {
	const float TURN = 0.39269908;
	float azimuth = round(atan(n.z, n.x) / TURN) * TURN;
	float up = round(clamp(n.y, -0.5, 1.0) * 6.0) / 6.0;
	return vec3(cos(azimuth) * sqrt(1.0 - up * up), up, sin(azimuth) * sqrt(1.0 - up * up));
}

// Turf hangs ragged over the rim of a wall, `depth` below it: 0 or 1.
float grass_lip(vec3 p, float depth) {
	vec3 q = (floor(p / PIXEL) + 0.5) * PIXEL;
	vec2 reach = cliff_reach(p.xz);
	float lobes = fbm(vec2(q.x * 0.83 + q.z * 0.56, q.z * 0.83 - q.x * 0.56) * 0.75 + 15.0);
	float blades = px_hash(vec3(floor(q.x / PIXEL), 5.0, floor(q.z / PIXEL)));
	// (Shorter on the low walls.)
	float hang = GRASS_LIP * clamp((reach.g - reach.r) / 7.0, 0.35, 1.0);
	return step(depth + p.y - q.y, hang * (0.08 + smoothstep(0.34, 0.68, lobes) * 0.73 + blades * 0.32));
}

// The meadow folded over the rim: its pattern runs on down the wall.
vec3 hanging_turf(vec3 p, vec3 normal, float depth) {
	vec2 out_dir = normalize(normal.xz + vec2(0.0001));
	vec3 turf = terrain_ground(vec3(p.x + out_dir.x * depth, p.y, p.z + out_dir.y * depth), vec3(0.0, 1.0, 0.0), 0.0).rgb;
	// Blades like the tufts on the meadow, and shade gathering under them.
	vec3 t = floor(p / PIXEL);
	float blade = px_hash(vec3(t.x, floor(t.y / 2.0), t.z));
	return turf * (0.88 + floor(blade * 4.0) * 0.09) * (1.0 - 0.30 * px_band(smoothstep(0.25, GRASS_LIP, depth), 5.0));
}

// Lit like the meadow at the rim, so no edge shows where it folds over.
vec3 hanging_normal(vec3 normal, float depth) {
	return normalize(mix(vec3(0.0, 1.0, 0.0), normal, 0.30 * smoothstep(0.2, GRASS_LIP, depth)));
}

// How lit the ground is by the fight's torches (0..1): falling off from
// each, a little more where several are together.
float fight_glow(vec2 xz) {
	float dark = 1.0;
	float r = (px_hash(vec3(floor(xz / PIXEL), 23.0).xzy) - 0.5) * 0.08;
	for (int i = 0; i < 48; i++) {
		if (i >= fight_count) {
			break;
		}
		float t = clamp(1.0 + r - distance(xz, fight_torches[i].xy) / fight_torches[i].z, 0.0, 1.0);
		dark *= 1.0 - 0.6 * t * t * fight_torches[i].w;
	}
	return 1.0 - dark;
}

void fragment() {
	for (int i = 0; i < 12; i++) {
		if (holes[i].z <= 0.0) {
			break; // (they fill up from the first)
		}
		if (distance(world_pos.xz, holes[i].xy) < holes[i].z) {
			discard;
		}
	}
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;
	if (highland) {
		vec3 terrain_normal = normalize(world_nrm);
		float rock;
		float dry = smoothstep(water_level + 0.3, water_level + 1.55, world_pos.y);
		if (UV.x > 0.5) {
			// Weathered, pixel-stepped transition where a slab sinks into turf.
			vec3 ground = cliff_ground(world_pos.xz);
			vec2 tile = (floor(world_pos.xz / STONE_TEXEL) + 0.5) * STONE_TEXEL;
			float edge = (fbm(tile * 1.7 + 37.0) - 0.5) * 0.58;
			float rise = world_pos.y - ground.x + edge;
			float crown = smoothstep(0.38, 0.79, terrain_normal.y);
			float turf_reach = mix(1.02, 1.82, crown);
			// Fresh crown chips keep a little more exposed stone on their edges.
			turf_reach = mix(turf_reach, turf_reach * 0.74, min(UV.y, 1.0));
			float contact = 1.0 - px_band(smoothstep(0.13, turf_reach, rise), 5.0);
			vec2 biome_uv = (px_snap(world_pos.xz) - biome_origin) / biome_size;
			ALBEDO = highland_cliff(world_pos, terrain_normal, 0.025 + texture(biome2, biome_uv).g * 0.10);
			rock = 1.0;
			if (contact > 0.0) {
				vec3 ground_normal = normalize(vec3(-ground.y, 1.0, -ground.z));
				vec3 soil_normal = normalize(mix(ground_normal, vec3(0.0, 1.0, 0.0), crown * 0.55));
				vec4 soil = terrain_surface(vec3(world_pos.x, ground.x, world_pos.z), soil_normal);
				ALBEDO = mix(ALBEDO, soil.rgb, contact);
				rock = mix(rock, soil.a, contact);
				terrain_normal = normalize(mix(terrain_normal, ground_normal, contact * 0.83));
			}
			// The top carries the meadow: the terrain's own ground, lit like it.
			// (UV.y 0.5: loose rubble stays bare; 2: all turf.)
			float turf = step(0.76 + edge * 0.10, normalize(world_nrm).y);
			// Backs and flanks that barely clear the upper meadow are turf too.
			turf = max(turf, step(0.5, cliff_upper(vec3(world_pos.x, ground.x, world_pos.z))) * step(rise, 1.3));
			turf = max(turf, step(1.5, UV.y));
			// (UV2: the block's crest, and 1 where turf may hang over it.)
			float depth = max(UV2.x - world_pos.y, 0.0);
			if (turf < 0.5 && UV2.y > 0.5) {
				turf = grass_lip(world_pos, depth);
			} else {
				depth = 0.0;
			}
			turf *= 1.0 - step(0.25, UV.y) * step(UV.y, 0.75);
			if (turf > 0.0) {
				if (depth > 0.0) {
					ALBEDO = hanging_turf(world_pos, world_nrm, depth);
					terrain_normal = hanging_normal(normalize(world_nrm), depth);
				} else {
					ALBEDO = terrain_ground(world_pos, vec3(0.0, 1.0, 0.0), 0.0).rgb;
					terrain_normal = normalize(mix(normalize(world_nrm), vec3(0.0, 1.0, 0.0), 0.85));
				}
				rock = 0.0;
			}
		} else {
			vec3 facet = normalize(cross(dFdx(world_pos), dFdy(world_pos)));
			// Use the wall triangle itself, with no interpolation from the bench.
			facet *= sign(facet.y);
			if (facet.y < 0.69) {
				terrain_normal = facet;
			}
			// The rounded shoulder above a wall is meadow, however it leans.
			// (UV2: how far below the rim, and 1 beside a wall: HighlandCliffs.)
			bool shoulder = UV2.y > 0.001 && UV2.x < 0.3 * UV2.y;
			vec4 surface = shoulder ? terrain_ground(world_pos, vec3(0.0, 1.0, 0.0), 0.0) : terrain_surface(world_pos, terrain_normal);
			ALBEDO = surface.rgb;
			rock = surface.a;
			if (facet.y < 0.69 && UV2.y > 0.001 && grass_lip(world_pos, UV2.x) > 0.5) {
				ALBEDO = hanging_turf(world_pos, facet, UV2.x);
				rock = 0.0;
				terrain_normal = hanging_normal(facet, UV2.x);
			}
		}
		float face = smoothstep(0.08, 0.38, 1.0 - terrain_normal.y);
		vec3 lit_normal = terrain_normal;
		if (face > 0.0 && dot(terrain_normal.xz, terrain_normal.xz) > 0.000001) {
			lit_normal = normalize(mix(terrain_normal, cliff_light_normal(terrain_normal), face * dry * 0.63));
		}
		NORMAL = normalize((VIEW_MATRIX * vec4(lit_normal, 0.0)).xyz);
		ROUGHNESS = 1.0;
		SPECULAR = 0.0;
		// The same bedrock receives the same light on the hillside and slabs.
		float shade = 1.0 - smoothstep(0.06, 0.60, dot(terrain_normal, cliff_sun_dir));
		float fill = 0.32 + 0.20 * shade * face * rock;
		float skylight = mix(1.0, 0.48, rock) * cliff_daylight * mix(0.48, 0.62, face);
		float color_exponent = OUTPUT_IS_SRGB ? 1.0 / 2.2 : 1.0;
		EMISSION = ALBEDO * pow(skylight * 0.39, color_exponent);
		ALBEDO *= pow(1.0 - skylight, color_exponent);
		EMISSION += ALBEDO * fill * cliff_daylight * max(face, 0.75 * rock) * dry;
	} else {
		ALBEDO = terrain_surface(world_pos, world_nrm).rgb;
	}
	if (fight_light.r > 0.0) {
		EMISSION += ALBEDO * fight_light * fight_glow(world_pos.xz);
	}
}
