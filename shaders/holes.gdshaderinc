// Holes cut into the ground (dig pits, Village.holes): x, z, radius (m), and
// 0 for a round one or the phase of an uneven one (BuildingGen.pit_uneven:
// the same sum).
uniform vec4 holes[24];

bool in_hole(vec2 xz) {
	for (int i = 0; i < 24; i++) {
		if (holes[i].z <= 0.0) {
			break; // (they fill up from the first)
		}
		vec2 to = xz - holes[i].xy;
		float reach = holes[i].z;
		float d = length(to);
		if (d > reach * 1.15) {
			continue;
		}
		if (holes[i].w > 0.0) {
			float a = atan(to.y, to.x);
			float s = holes[i].w;
			reach *= 0.92 + 0.085 * sin(a * 2.0 + s) + 0.07 * sin(a * 3.0 + s * 2.3) + 0.045 * sin(a * 5.0 + s * 4.1);
		}
		if (d < reach) {
			return true;
		}
	}
	return false;
}
