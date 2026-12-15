class_name UnitPicking
## Picking the small billboard figures on screen (the player, villagers,
## spearmen, a level's NPCs): the same rules on every level, so a click takes
## the same figure on generated land (Chapter I) and in a hand-built scenario.

## A figure counts as under the cursor this far (window pixels) outside its
## sprite's frame - the small figures are easy to miss.
const SLACK := 10.0


## Where billboard sprite `s`'s figure covers the screen (window pixels)
## through `cam`: the drawn pixels of its current frame (the frames are
## bigger than the figures - room for loads and tools - and the sprite's own
## AABB is bigger still: a cube round every way it could face); empty if it
## isn't shown.
static func screen_rect(s: Sprite3D, cam: Camera3D) -> Rect2:
	if not is_instance_valid(s) or not s.is_visible_in_tree() or s.texture == null:
		return Rect2()
	var src: Rect2i
	if s.region_enabled:
		src = Rect2i(s.region_rect)
	else:
		var fs := Vector2i(s.texture.get_size() / Vector2(maxi(s.hframes, 1), maxi(s.vframes, 1)))
		src = Rect2i(Vector2i(s.frame % maxi(s.hframes, 1) * fs.x, s.frame / maxi(s.hframes, 1) * fs.y), fs)
	if src.size.x <= 0 or src.size.y <= 0:
		return Rect2()
	var used := _drawn(s.texture, src) # (in the frame, from its top left)
	if s.flip_h:
		used.position.x = src.size.x - used.end.x
	if s.flip_v:
		used.position.y = src.size.y - used.end.y
	# The frame in the sprite's plane (pixels, y up), as SpriteBase3D lays it.
	var ofs := s.offset
	if s.centered:
		ofs -= Vector2(src.size) * 0.5
	var px := s.pixel_size
	var k := s.global_basis.get_scale()
	var right := cam.global_basis.x if s.billboard != BaseMaterial3D.BILLBOARD_DISABLED else s.global_basis.x.normalized()
	var up := cam.global_basis.y if s.billboard == BaseMaterial3D.BILLBOARD_ENABLED \
		else (Vector3.UP if s.billboard == BaseMaterial3D.BILLBOARD_FIXED_Y else s.global_basis.y.normalized())
	var corner := func(x: float, y: float) -> Vector2:
		return cam.unproject_position(s.global_position + right * (x * px * k.x) + up * (y * px * k.y))
	var a := corner.call(ofs.x + used.position.x, ofs.y + src.size.y - used.position.y) as Vector2
	var b := corner.call(ofs.x + used.end.x, ofs.y + src.size.y - used.end.y) as Vector2
	return Rect2(a, Vector2.ZERO).expand(b)


## The drawn (not clear) pixels of frame `src` of `tex`, in the frame (from
## its top left); the whole frame if they can't be read. Kept per texture and
## frame.
static var _drawn_cache := {}

static func _drawn(tex: Texture2D, src: Rect2i) -> Rect2i:
	var key := [tex.get_instance_id(), src]
	if _drawn_cache.has(key):
		return _drawn_cache[key]
	var out := Rect2i(Vector2i.ZERO, src.size)
	var img := tex.get_image()
	if img != null and not img.is_empty():
		if img.is_compressed():
			img.decompress()
		var r := src.intersection(Rect2i(Vector2i.ZERO, img.get_size()))
		if r.size.x > 0 and r.size.y > 0:
			var u := img.get_region(r).get_used_rect()
			if u.size.x > 0 and u.size.y > 0:
				out = Rect2i(u.position + r.position - src.position, u.size)
	if _drawn_cache.size() > 4096:
		_drawn_cache.clear()
	_drawn_cache[key] = out
	return out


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
