shader_type spatial;
// Wild grass clusters (Grass). Each blade starts in exactly the terrain's
// own color at its base (terrain_surface, same code as the ground) and turns
// into the grass color toward the tip in flat, dithered bands - so the clumps
// grow out of the ground instead of sitting on it.
// Vertex color: r = height along the blade (0 base .. 1 tip),
//               g = per-blade random, b = seed head (1 at the tip).
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/terrain_color.gdshaderinc"

uniform vec3 green_tip : source_color = vec3(0.64, 0.68, 0.28);
uniform vec3 dry_tip : source_color = vec3(0.74, 0.65, 0.33);
uniform vec3 seed_color : source_color = vec3(0.70, 0.62, 0.40);
uniform float wind_strength = 0.10;
// How far the blade colors are pulled toward the ground color (muting).
uniform float ground_blend = 0.52;
// Tweakables (debug panel "Grass"):
uniform float brightness = 1.06;      // overall value of the blades
uniform float saturation = 1.0;      // 0 = grey, 1 = as is, >1 = more color
uniform float dryness = 0.61;         // -1 all green .. +1 all dry
uniform float shade = 0.22;           // darkening low in the stand

// Roads stay in sight: a tuft stands only as high as it can without covering
// the road behind it, as the camera sees it (road_room), and none grows nearer
// to a road's middle than about this (m).
uniform float road_bare = 0.8;
// Places kept low so the men there are seen (Village.open_spots): x, z, radius,
// the tallest blades (m) in it.
uniform vec4 low_spots[8];
uniform int low_count = 0;
// Where the lord's horse grazes or sleeps (PlayerRider.rested): map x, z,
// radius, how far the tufts there are down (0 none .. 1), so they don't hide it.
uniform vec4 rested = vec4(0.0);

varying vec3 world_pos;
varying vec3 vcol;
varying float ground_y;
varying vec2 origin_xz;

// (m) Taller than this nothing is held back.
const float TALL = 2.0;

// Distance (m) to the nearest road's middle (100: none within road_range).
float road_off(vec2 xz) {
	float d = textureLod(road_mask, (xz - biome_origin) / biome_size, 0.0).r;
	return d > 0.98 ? 100.0 : d * road_range;
}

// How high (m) a tuft at `xz` may stand without hiding a road from the camera
// (`eye`: the way to it): looks along the ground its blades would cover.
float road_room(vec2 xz, vec3 eye) {
	vec2 back = -normalize(eye.xz);
	float climb = eye.y / length(eye.xz);
	float room = TALL;
	for (int i = 0; i < 6; i++) {
		float t = float(i) * 0.45;
		float off = max(road_off(xz + back * t) - road_half, 0.0);
		room = min(room, 0.12 + t * climb + off * 1.7);
	}
	return room;
}

void vertex() {
	vcol = COLOR.rgb;
	ground_y = MODEL_MATRIX[3].y;
	origin_xz = MODEL_MATRIX[3].xz;
	// Trodden down where people walk a lot, tuft by tuft, up again where not.
	float trod = worn_at(origin_xz);
	if (trod > 0.05) {
		float stands = 0.14 + 0.34 * fract(sin(dot(origin_xz, vec2(12.99, 78.23))) * 43758.5);
		float down = smoothstep(stands, stands + 0.16, trod);
		VERTEX.y *= 1.0 - down;
		VERTEX.xz *= 1.0 - step(0.98, down);
	}
	float rise = road_room(origin_xz, normalize(INV_VIEW_MATRIX[2].xyz));
	for (int i = 0; i < low_count; i++) {
		// (The edge runs in and out, and the stand rises over a few metres.)
		float away = distance(origin_xz, low_spots[i].xy) + (fbm(origin_xz * 0.35 + 51.0) - 0.5) * 4.0;
		rise = min(rise, mix(low_spots[i].w, TALL, smoothstep(low_spots[i].z, low_spots[i].z + 5.0, away)));
	}
	if (rise < TALL) {
		// (Low blades hardly change, tall ones are kept under `rise`.)
		float cap = rise / (1.0 - rise / TALL);
		float tall = max(VERTEX.y * length(MODEL_MATRIX[1].xyz), 0.001);
		float k = cap / tall * tanh(tall / cap);
		VERTEX.y *= k;
		VERTEX.xz *= mix(1.0, k, 0.6);
	}
	VERTEX *= step(road_bare * (0.75 + 0.5 * fract(sin(dot(origin_xz, vec2(27.17, 61.7))) * 43758.5)), road_off(origin_xz));
	if (rested.w > 0.0) {
		VERTEX.y *= 1.0 - 0.88 * rested.w * smoothstep(rested.z, rested.z * 0.65, distance(origin_xz, rested.xy));
	}
	// Pressed down under the snow: only the taller tufts still show.
	float buried = smoothstep(0.50, 0.40, fbm(origin_xz * 0.16 + 77.0)) + 0.55 * fract(sin(dot(origin_xz, vec2(39.3, 11.1))) * 43758.5);
	float sunk = clamp(season.y * (0.25 + buried), 0.0, 1.0);
	// Trodden down along the tracks.
	if (tracks_side > 0 && season.y > 0.02) {
		ivec2 tt = ivec2(floor(origin_xz / PIXEL));
		vec2 tr = max(max(tracks_at(tt), tracks_at(tt + ivec2(2, 1))), max(tracks_at(tt - ivec2(2, 1)), max(tracks_at(tt + ivec2(-1, 2)), tracks_at(tt + ivec2(1, -2)))));
		sunk = max(sunk, step(0.30, max(tr.r * 0.5, tr.g) * smoothstep(0.02, 0.25, season.y)));
	}
	VERTEX.y *= 1.0 - sunk * 0.8;
	VERTEX *= 1.0 - step(0.72, sunk);
	mat3 inv = inverse(mat3(MODEL_MATRIX));
	// Wind: tips sway, bases stay put.
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float phase = dot(wp.xz, vec2(0.21, 0.17)) + COLOR.g * 2.0;
	float sway = sin(TIME * 1.3 + phase) * 0.6 + sin(TIME * 2.9 + phase * 1.7) * 0.4;
	vec3 offset = vec3(0.8, 0.0, 0.3) * sway * wind_strength * COLOR.r * COLOR.r;
	if (weather_now.z > 0.0) {
		// Gusts run over the meadow in waves and press the blades over.
		float wave = 0.5 + 0.5 * sin(dot(wp.xz, vec2(0.30, 0.11)) - TIME * 2.6 + sin(dot(wp.xz, vec2(-0.09, 0.2))) * 1.5);
		offset += vec3(0.8, -0.22, 0.3) * (0.16 + 0.42 * wave * wave + 0.07 * sin(TIME * 9.0 + phase * 3.0)) * weather_now.z * COLOR.r * COLOR.r;
	}
	VERTEX += inv * offset;
	world_pos = wp + offset;
	// Lit like the ground under it (flat up normal), so the base matches.
	NORMAL = inv * vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec3 ground = terrain_surface(vec3(world_pos.x, ground_y, world_pos.z), vec3(0.0, 1.0, 0.0)).rgb;
	float r = px_hash(vec3(floor(world_pos / PIXEL)) + vec3(5.0));
	// Dry and green stands in patches, plus a little per-blade variation.
	float dry = clamp(fbm(origin_xz * 0.06 + 17.0) * 1.6 - 0.45 + (vcol.g - 0.5) * 0.4 + dryness, 0.0, 1.0);
	vec3 tip = mix(green_tip, dry_tip, px_band(dry, 4.0));
	tip *= 0.95 + vcol.g * 0.1;
	// Blade body: darker green low down, light at the tip (flat bands, per
	// blade - per-pixel dithering would turn thin blades into speckle).
	float t = vcol.r;
	vec3 body = mix(tip * 0.9, tip, px_band(smoothstep(0.3, 1.0, t), 3.0));
	// An extension of the meadow, not a prop on it: blades take the ground's
	// brightness and only keep a hint of their own hue; slightly darker low
	// in the stand, the ground's own value at the tips.
	vec3 hue = body / max(dot(body, vec3(0.333)), 1e-3) * dot(ground, vec3(0.333));
	body = mix(hue, ground, ground_blend) * mix(1.0 - shade, 1.0, px_band(smoothstep(0.3, 1.0, t), 3.0));
	body = mix(vec3(dot(body, vec3(0.299, 0.587, 0.114))), body, saturation) * brightness;
	body = mix(body, vec3(0.42, 0.37, 0.27) * mix(0.8, 1.0, t), season.y * 0.9);
	// Reeds (swamp, river banks): straw / olive stalks that stand out from
	// the bog instead of melting into it.
	vec4 wet = texture(biome2, (origin_xz - biome_origin) / biome_size);
	float reed = max(wet.g, wet.a);
	vec3 straw = mix(vec3(0.4, 0.37, 0.22), vec3(0.27, 0.3, 0.16), vcol.g);
	if (highland) {
		straw = mix(vec3(0.58, 0.40, 0.22), vec3(0.36, 0.32, 0.18), vcol.g);
	}
	body = mix(body, straw * mix(0.7, 1.05, px_band(smoothstep(0.3, 1.0, t), 3.0)), step(0.4, reed) * 0.85);
	// Fade into the exact ground color over the lowest third of the blade.
	float g = px_band(clamp(t * 3.2, 0.0, 1.0), 4.0);
	vec3 col = mix(ground, body, g);
	col = mix(col, mix(seed_color, ground * 1.05, ground_blend) * (0.95 + r * 0.05), step(0.6, vcol.b));
	ALBEDO = col;
	// Both blade sides lit like the ground (back faces would get a flipped,
	// downward normal and turn black).
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;
}
