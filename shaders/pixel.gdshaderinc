// Shared pixel-art texturing: every object uses the same world-space texel
// size, unfiltered. Patterns are evaluated per texel, never interpolated.

const float PIXEL = 0.09; // world units per texel (keep equal to CameraController.TEXEL)

float px_hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

// Texel id on the face's dominant plane (triplanar, no blending).
vec3 px_cell(vec3 wp, vec3 n) {
	vec3 a = abs(n);
	vec3 q = floor(wp / PIXEL);
	if (a.y >= a.x && a.y >= a.z) return vec3(q.x, 0.5, q.z);
	if (a.x >= a.z) return vec3(1.5, q.y, q.z);
	return vec3(q.x, q.y, 2.5);
}

float px_noise(vec3 wp, vec3 n) {
	return px_hash(px_cell(wp, n));
}

// A screen texel's place on the view plane, fixed to the world: FRAGCOORD
// moved along with the texel-snapped camera (PixelView). Dither by this,
// not by FRAGCOORD, and a dither stays put on what it shades while the view
// pans instead of crawling over it (seen as flicker). Spatial shaders, in
// fragment() and light(); orthographic cameras.
#define PX_ANCHOR px_anchor(FRAGCOORD.xy, INV_VIEW_MATRIX, PROJECTION_MATRIX, VIEWPORT_SIZE)
vec2 px_anchor(vec2 fc, mat4 inv_view, mat4 proj, vec2 vp) {
	float texel = 2.0 / (abs(proj[1][1]) * vp.y);
	vec3 o = inv_view[3].xyz;
	vec2 cam = vec2(dot(o, inv_view[0].xyz), dot(o, inv_view[1].xyz)) / texel;
	return fc + vec2(round(cam.x), -round(cam.y));
}

// Ground position snapped to its texel center.
vec2 px_snap(vec2 xz) {
	return (floor(xz / PIXEL) + 0.5) * PIXEL;
}

// Crisp, dithered threshold of a soft mask (no gradients).
float px_mask(float m, float edge, float dither_rnd) {
	return step(edge + (dither_rnd - 0.5) * 0.18, m);
}

// Quantize a 0..1 value into flat bands.
float px_band(float v, float steps) {
	return floor(clamp(v, 0.0, 0.999) * steps) / (steps - 1.0);
}

// Seasons: x autumn, y snow cover, z spring, w bare broadleaves (each 0..1).
global uniform vec4 season;

vec3 snow_tone(float lit, float rnd) {
	return mix(vec3(0.50, 0.56, 0.65), vec3(0.74, 0.77, 0.80), px_band(lit, 4.0)) * (0.98 + floor(rnd * 3.0) * 0.015);
}

// Weather (Weather.set_weather): x wet ground, y rain falling, z gusts.
global uniform vec4 weather_now;

// Rings where drops hit, a cell of 7 texels each: 0 or their brightness.
float rain_rings(vec2 xz, float t, float rate) {
	vec2 q = floor(xz / PIXEL);
	vec2 cell = floor(q / 7.0);
	float own = px_hash(vec3(cell, 61.0));
	float beat = t * 1.5 + own * 7.0;
	float go = floor(beat);
	float age = fract(beat);
	vec2 mid = cell * 7.0 + 2.0 + floor(vec2(px_hash(vec3(cell, go + 3.0)), px_hash(vec3(cell, go + 19.0))) * 3.0);
	float ring = step(abs(distance(q, mid) - age * 3.0), 0.5) * step(age, 0.85);
	return ring * (1.0 - age * 0.8) * step(px_hash(vec3(cell, go + 41.0)), rate);
}
