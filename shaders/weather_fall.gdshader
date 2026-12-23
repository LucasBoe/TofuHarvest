shader_type spatial;
// What falls from the sky (Weather): flakes, rain or leaves, one mesh of
// quads placed here. Each has its place in a box of the world that repeats
// around the view, so it stays put in the world while the camera pans, goes
// behind trees and houses, and is drawn in whole screen texels.
// CUSTOM0: place in the box, order (drawn while under `share`); CUSTOM1: random.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://shaders/pixel.gdshaderinc"
#include "res://shaders/weather_common.gdshaderinc"

uniform int kind = 0;       // 0 flakes, 1 rain, 2 leaves
uniform float share = 1.0;
uniform vec3 drift;         // how far everything has moved (wraps at 1280)
uniform vec3 speed;         // metres per second
uniform float streak = 0.0; // seconds of movement a streak shows
uniform float box = 80.0;

const float HIGH = 20.0; // the box's height

varying flat vec4 paint;

void vertex() {
	vec4 a = CUSTOM0;
	vec4 b = CUSTOM1;
	if (a.w >= share) {
		POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	} else {
		// Own pace in eighths, so the wrapped drift never jumps.
		float pace = 1.0 + (floor(b.x * 5.0) - 2.0) / 8.0;
		vec3 size = vec3(box, HIGH, box);
		vec3 p = a.xyz * size + drift * pace;
		float t = TIME + b.y * 60.0;
		if (kind == 0) {
			p.xz += vec2(sin(t * (0.6 + b.z)), cos(t * (0.5 + b.w))) * 0.45;
		} else if (kind == 2) {
			// Leaves swing as they sink, and lift again in the gusts.
			p.xz += vec2(sin(t * 1.3), cos(t * 1.7)) * 0.9;
			p.y += sin(t * 1.9) * 0.55 + sin(t * 0.7) * 1.2;
			size.y = 10.0;
		}
		// Around where the middle of the view meets the ground.
		vec3 eye = INV_VIEW_MATRIX[3].xyz;
		vec3 fwd = -INV_VIEW_MATRIX[2].xyz;
		vec3 mid = eye + fwd * ((eye.y - size.y * 0.5) / max(-fwd.y, 0.1));
		mid.y = size.y * 0.5 - 1.0;
		p = mid + mod(p - mid + size * 0.5, size) - size * 0.5;
		vec4 clip = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
		vec2 vp = VIEWPORT_SIZE;
		float texel = 2.0 / (abs(PROJECTION_MATRIX[1][1]) * vp.y); // world size of a screen texel
		float s = max(1.0, round(PIXEL / texel));
		vec2 at = floor((clip.xy * 0.5 + 0.5) * vp);
		vec2 px;
		vec3 c = vec3(1.0);
		float alpha = 1.0;
		if (streak > 0.0) {
			// A slanting line one texel wide, along its way over the screen.
			vec2 way = (VIEW_MATRIX * vec4(speed * pace, 0.0)).xy * streak / texel;
			way.y *= sign(PROJECTION_MATRIX[1][1]); // (the low-res view is drawn upside down)
			way = length(way) < 2.0 ? normalize(way) * 2.0 : way;
			way *= 0.7 + 0.6 * b.z;
			float wide = kind == 0 && b.w > 0.8 ? s * 2.0 : s;
			if (kind == 0) {
				way *= b.w > 0.8 ? 0.6 : (b.z < 0.45 ? 0.3 : 1.0); // (clumps, specks, lines)
			}
			vec2 across = abs(way.y) > abs(way.x) ? vec2(wide, 0.0) : vec2(0.0, wide);
			px = at + way * UV.x + across * UV.y;
			c = kind == 1 ? mix(vec3(0.50, 0.58, 0.66), vec3(0.72, 0.79, 0.85), step(0.7, b.w)) : vec3(0.93, 0.96, 1.0);
			alpha = kind == 1 ? 0.26 + 0.24 * b.w : 0.55 + 0.4 * b.w;
		} else if (kind == 2) {
			float turn = fract(t * (0.9 + b.z * 0.8));
			vec2 leaf = turn < 0.3 ? vec2(3.0, 1.0) : (turn < 0.55 ? vec2(2.0, 2.0) : (turn < 0.8 ? vec2(1.0, 2.0) : vec2(2.0, 1.0)));
			px = at + UV * leaf * s;
			c = b.w < 0.35 ? vec3(0.66, 0.42, 0.10) : (b.w < 0.65 ? vec3(0.58, 0.25, 0.07) : (b.w < 0.85 ? vec3(0.40, 0.13, 0.06) : vec3(0.76, 0.58, 0.20)));
			c *= turn < 0.55 ? 1.0 : 0.72;
			c = c * c * 3.4;
			// Only near the trees that shed them, thinning out with the wind.
			alpha *= smoothstep(0.0, 0.1, weather_ground(p.xz).b * 1.7 - fract(b.y * 7.3) - 0.02);
		} else {
			px = at + UV * (b.w > 0.62 ? 2.0 : 1.0) * s;
			// Farther ones greyer: depth in the air.
			c = mix(vec3(0.70, 0.76, 0.84), vec3(1.0), step(0.35, b.w));
			alpha = 0.92;
		}
		// Fades in at the top and out near the ground.
		alpha *= smoothstep(-1.2, 0.2, p.y) * smoothstep(size.y - 1.0, size.y - 3.0, p.y);
		clip.xy = (px / vp * 2.0 - 1.0) * clip.w;
		POSITION = clip;
		paint = vec4(c * (tint * light + weather_glow(p) * (kind == 1 ? 0.7 : 2.4)), alpha);
	}
}

void fragment() {
	ALBEDO = paint.rgb;
	ALPHA = paint.a;
}
