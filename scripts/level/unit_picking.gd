class_name UnitPicking
## Picking the small billboard figures on screen (the player, villagers,
## spearmen, a level's NPCs): the same rules on every level, so a click takes
## the same figure on generated land (Chapter I) and in a hand-built scenario.

## A figure counts as under the cursor this far (window pixels) outside its
## sprite's frame - the small figures are easy to miss.
const SLACK := 10.0


## Where billboard sprite `s` covers the screen (its whole frame, window
## pixels) through `cam`; empty if it isn't shown.
static func screen_rect(s: Sprite3D, cam: Camera3D) -> Rect2:
	if not is_instance_valid(s) or not s.is_visible_in_tree():
		return Rect2()
	var ab := s.get_aabb()
	var k := s.global_basis.get_scale()
	var c := s.global_position + cam.global_basis.x * (ab.get_center().x * k.x) \
		+ cam.global_basis.y * (ab.get_center().y * k.y)
	var per_unit := cam.get_viewport().get_visible_rect().size.y / maxf(cam.size, 0.01)
	var half := Vector2(ab.size.x * k.x, ab.size.y * k.y) * 0.5 * per_unit
	return Rect2(cam.unproject_position(c) - half, half * 2.0)


## Index of the sprite under screen point `p` among `sprites`: the closest
## whose frame is within `slack` window pixels (among frames under the
## cursor, the closest middle); -1 if none.
static func nearest(p: Vector2, sprites: Array, cam: Camera3D, slack := SLACK) -> int:
	var best := -1
	var best_score := INF
	for i in sprites.size():
		var r := screen_rect(sprites[i], cam)
		if r.size == Vector2.ZERO:
			continue
		var dx := maxf(maxf(r.position.x - p.x, 0.0), p.x - r.end.x)
		var dy := maxf(maxf(r.position.y - p.y, 0.0), p.y - r.end.y)
		var d := Vector2(dx, dy).length()
		if d > slack:
			continue
		var score := d * 100.0 + p.distance_to(r.get_center())
		if score < best_score:
			best_score = score
			best = i
	return best


## Whether screen point `p` is near sprite `s`: within `px` window pixels of
## its frame, or half its height when zoomed in closer (clicks that hit
## nothing else take the player like this).
static func is_near(p: Vector2, s: Sprite3D, cam: Camera3D, px: float) -> bool:
	var r := screen_rect(s, cam)
	return r.size != Vector2.ZERO and r.grow(maxf(px, r.size.y * 0.5)).has_point(p)


## Whether sprite `s`'s figure has its middle in `box` (window pixels).
static func in_box(s: Sprite3D, box: Rect2, cam: Camera3D) -> bool:
	var r := screen_rect(s, cam)
	return r.size != Vector2.ZERO and box.grow(4.0).has_point(r.get_center())
