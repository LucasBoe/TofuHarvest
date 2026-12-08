shader_type spatial;
// Light falling in through a window (PrologueMood): the sides of a slab
// swept from the glass along the light, added on top in fine
// steps - brightest just inside the window, fading out along it and toward
// its edges. UV: x across a side (0..1), y along the light (0 at the glass).
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
#include "res://shaders/level_mood.gdshaderinc"

uniform vec3 color : source_color = vec3(1.0, 0.58, 0.32);
// The mood fades it in and out (0: off).
uniform float strength = 0.0;
// Steps of brightness.
uniform float steps = 32.0;

void fragment() {
	float t = UV.y;
	float along = smoothstep(0.0, 0.06, t) * pow(1.0 - t, 1.7);
	float edge = 1.0 - pow(abs(UV.x * 2.0 - 1.0), 4.0);
	// Slow waves of brighter air drifting down the beam.
	float wave = 0.85 + 0.15 * sin(t * 18.0 - TIME * 0.6 + UV.x * 2.0);
	float a = strength * along * edge * wave;
	a = floor(a * steps + 0.5) / steps;
	ALBEDO = color;
	ALPHA = clamp(a, 0.0, 1.0);
}
