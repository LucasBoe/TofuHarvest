shader_type spatial;
// A painted view far below and beyond (Vista): a pixel-art picture shown as
// it is, unlit and unfogged (it carries its own light and haze). A mask
// beside it marks the flames (r = 1; 0.5: their light, as painted), held
// steady (no flicker) and pushed redder.
//
// The picture may come as depth layers stacked top to bottom in one texture,
// farthest first (`layers`), each with `margin_px` spare pixels round its
// view: they are drawn front to back, the first opaque one wins. As the
// camera pans off `parallax_origin` the far
// layers lag behind the near ones (`parallax` for the farthest, in whole
// pixels), so the depth shows though the level camera is orthographic.
render_mode unshaded, fog_disabled, cull_disabled;
#include "res://shaders/pixel.gdshaderinc"

uniform sampler2D art : source_color, filter_nearest;
uniform sampler2D mask : filter_nearest;
// One layer's size, margins included.
uniform vec2 size_px = vec2(889.0, 378.0);
uniform int layers = 1;
uniform vec2 margin_px = vec2(0.0);
uniform float parallax = 0.0;
uniform vec3 parallax_origin = vec3(0.0);
uniform float pitch = 0.698;
uniform float pixel_m = 0.09;
uniform float gain = 1.0;
uniform float fire_saturation = 1.4;
// Sparks rising over the city, 0 for none (the share of cells holding one).
uniform float embers = 0.0;
uniform vec3 ember_color : source_color = vec3(1.0, 0.62, 0.3);

// How far (in picture pixels, y down) the view has panned off the parallax
// origin: where the camera's line of sight meets the picture's plane.
vec2 pan_px(mat4 model, mat4 inv_view) {
	vec3 right = normalize(model[0].xyz);
	vec3 up = normalize((model * vec4(0.0, cos(pitch), -sin(pitch), 0.0)).xyz);
	vec3 n = cross(right, up);
	vec3 cam = inv_view[3].xyz;
	vec3 fwd = -inv_view[2].xyz;
	float dn = dot(fwd, n);
	float s = abs(dn) > 1e-4 ? dot(parallax_origin - cam, n) / dn : 0.0;
	vec3 d = cam + fwd * s - parallax_origin;
	return vec2(dot(d, right), -dot(d, up)) / pixel_m;
}

void fragment() {
	vec2 view = size_px - 2.0 * margin_px;
	vec2 vpx = min(floor(UV * view), view - 1.0);
	vec2 pan = (parallax > 0.0 && layers > 1) ? pan_px(MODEL_MATRIX, INV_VIEW_MATRIX) : vec2(0.0);
	float t = TIME;
	float n_layers = float(layers);
	vec3 c = vec3(0.0);
	vec2 px = vpx;
	for (int i = layers - 1; i >= 0; i--) {
		// The farther the layer, the more it holds still while the view pans.
		float depth = layers > 1 ? float(layers - 1 - i) / (n_layers - 1.0) : 0.0;
		vec2 off = clamp(floor(pan * parallax * depth + 0.5), -margin_px, margin_px);
		px = clamp(vpx + margin_px + off, vec2(0.0), size_px - 1.0);
		vec2 uv = vec2((px.x + 0.5) / size_px.x, (float(i) * size_px.y + px.y + 0.5) / (size_px.y * n_layers));
		vec4 a = texture(art, uv);
		vec4 m = texture(mask, uv);
		if (a.a > 0.5 || i == 0) {
			c = a.rgb;
			if (m.r > 0.75) {
				// Flames kept under white and pushed redder: the level's
				// tonemapping bleaches anything bright.
				float l = dot(c, vec3(0.3, 0.5, 0.2));
				c = max(mix(vec3(l), c, fire_saturation), 0.0) * 0.85;
				c *= vec3(1.0, 0.74, 0.48);
			} else if (m.r > 0.02) {
				c *= 0.92;   // the light round a fire, a touch under the flames
			}
			break;
		}
	}
	if (embers > 0.0) {
		// Sparks: a texel each, rising and swaying with the wind, blinking.
		vec2 q = vpx + vec2(-t * 5.0, t * 16.0);
		vec2 cell = floor(q / 11.0);
		float h = px_hash(vec3(cell, 11.0));
		float low = clamp(vpx.y / view.y * 1.6 - 0.2, 0.0, 1.0);
		if (h < embers * low) {
			vec2 at = floor(vec2(px_hash(vec3(cell, 12.0)), px_hash(vec3(cell, 13.0))) * 10.0);
			at.x += floor(sin(t * 1.7 + h * 60.0) * 1.5 + 0.5);
			float blink = step(0.35, fract(t * (0.6 + h * 3.0) + h * 7.0));
			if (floor(q - cell * 11.0) == at && blink > 0.5) {
				c = mix(c, ember_color, 0.85);
			}
		}
	}
	ALBEDO = c * gain;
}
