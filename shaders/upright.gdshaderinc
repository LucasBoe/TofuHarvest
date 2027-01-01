// A figure's picture turns to the camera, so its plane leans back: the head
// lies deeper in the scene than the feet, and what he stands in front of cut
// it off. Drawn with the depth of someone standing upright instead: each
// point moved toward the camera by what it leans back - nothing moves on
// screen (the camera is orthographic). Hand-placed parts of a figure (bars,
// flames, packs) go along with CameraController.upright.

const float UPRIGHT_MAX = 3.0; // (CameraController.UPRIGHT_MAX)

// How far toward the camera, `up` above the feet in the picture (world
// units); `inv_view`: INV_VIEW_MATRIX.
float upright(float up, mat4 inv_view) {
	return max(up, 0.0) * clamp(inv_view[2].y / max(inv_view[1].y, 0.01), 0.0, UPRIGHT_MAX);
}
