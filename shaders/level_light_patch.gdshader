shader_type spatial;
// The evening light where it lands (PrologueMood): a window's shape cast
// along the light onto the floor - the pointed arch, the lead's shadow (the
// mullion, the bars) - added on top in steps, a little over-bright (it
// blooms); softer and fainter toward its far end (the light from high up
// the window, cast furthest). UV: x across the window (-1..1), y up it (m from the sill); UV2:
// the window's width and where its arch springs (m).
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform vec3 color : source_color = vec3(1.0, 0.6, 0.32);
// The mood fades it in and out (0: off).
uniform float strength = 0.0;
uniform float gain = 1.2;
uniform float steps = 12.0;
// The lead: the bars' spacing up the window and how thick the lead is (m).
uniform float bar_spacing = 1.15;
uniform float lead = 0.07;

void fragment() {
	float w = UV2.x;
	float spring = UV2.y;
	vec2 p = vec2(UV.x * w * 0.5, UV.y);
	// Inside the pointed arch: within reach of both springing points.
	float inside = 1.0;
	if (p.y > spring) {
		vec2 q = vec2(abs(p.x) + w * 0.5, p.y - spring);
		inside = step(length(q), w);
	}
	float mullion = step(lead * 0.5, abs(p.x));
	float bar = step(lead / bar_spacing, abs(fract(p.y / bar_spacing + 0.5) - 0.5) * 2.0);
	float shade = mix(0.35, 1.0, mullion * (p.y > spring ? 1.0 : bar));
	float far = clamp(p.y / (spring + w * 0.87), 0.0, 1.0);
	float edge = 1.0 - pow(abs(UV.x), mix(8.0, 2.5, far));
	float shimmer = 0.88 + 0.12 * sin(UV.x * 5.0 + TIME * 0.05) * sin(UV.y * 1.3 - TIME * 0.08);
	float a = strength * inside * shade * edge * shimmer * mix(1.0, 0.45, far);
	a = floor(a * steps + 0.5) / steps;
	ALBEDO = color * gain;
	ALPHA = clamp(a, 0.0, 1.0);
}
