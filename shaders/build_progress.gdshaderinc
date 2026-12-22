// Construction (BuildingGen pieces, Construction): CUSTOM0 = (slot
// start, slot end, min, max) of the vertex's piece - its slot on the 0..1
// build timeline and its extent along its build axis (model units);
// CUSTOM1.x = that axis (0 up, 1 x, 2 z: flat pieces are laid along their
// longer side). `build_progress` above 1 (the default) means finished:
// everything shows.
// Only a building going up has that parameter (BuildingGen.site_material
// defines BUILDING_SITE): the GL renderer has room for 256 objects with
// instance parameters on a whole map, and any past that vanish.
//   not started: collapsed (nothing drawn)
//   long enough along its axis: built course by course (fragments past
//     build_clip are cut, see build_cut)
//   too small for that: drops in and settles
#ifdef BUILDING_SITE
instance uniform float build_progress = 2.0;
#else
const float build_progress = 2.0;
#endif
// World units: one course (a log, a plank, a row of thatch), and how far
// small pieces fall.
const float BUILD_COURSE = 0.14;
const float BUILD_DROP = 0.3;

// The vertex's coordinate along its piece's build axis.
float build_coord(vec3 v, float axis) {
	return axis < 0.5 ? v.y : (axis < 1.5 ? v.x : v.z);
}

vec3 build_vertex(vec3 v, vec4 c, float scale, out float clip) {
	clip = 1e6;
	float f = (build_progress - c.x) / max(c.y - c.x, 1e-4);
	if (f >= 1.0) {
		return v;
	}
	if (f <= 0.0) {
		return vec3(0.0);
	}
	float s = max(scale, 1e-3);
	float course = BUILD_COURSE / s;
	float h = c.w - c.z;
	if (h < course * 1.5) {
		// Ease out back: falls fast, dips a hair below its place, settles.
		float t = f - 1.0;
		float e = 1.0 + 2.70158 * t * t * t + 1.70158 * t * t;
		v.y += (1.0 - e) * BUILD_DROP / s;
		return v;
	}
	float n = ceil(h / course);
	clip = c.z + ceil(f * n) / n * h + 1e-4;
	return v;
}

// Fragment: true where a piece is not built that far yet.
bool build_cut(float coord, float clip) {
	return coord > clip;
}
