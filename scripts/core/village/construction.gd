class_name Construction
extends Node
## Construction sites for the buildings the lord orders (Zones).
##
## Each order puts one site in the cell's next free slot
## (Village.add_site): at first only a flag in the zone's color marks
## where the building will stand. Two trades work on it (Villagers):
## - helpers (free villagers) ask for a task (take_task), fetch one unit of
##   the building's cost from the stock, carry it to a spot around the site
##   and set it down there (deliver): it lies at the site, a pile of one
##   (`piles`, its icon from `pile_icon`), the flag comes down at the first;
## - carpenters (the craft: a master carpenter, or an apprentice standing in
##   for one; their workshop need not stand) take a unit lying at a site
##   (take_build), go there and hammer it in (built): the site goes up by
##   its share. When the last unit is in, the site becomes a real building
##   (Village.finish_site) and `site_finished` fires (its crew moves in,
##   paths and grass update).
## Without a carpenter the materials pile up and nothing goes up - no one
## else builds.
##
## Before any material comes, the trees standing where the site clears its
## ground (Land.trees_to_fell, via `tree_finder`) are felled: helpers
## take them as tasks first, chop each down (it falls away from the site,
## `tree_felled`) and only then start bringing the materials - nothing falls
## on a building going up.
##
## The model goes up piece by piece (BuildingGen build timeline, shown with
## the `build_progress` instance parameter): each unit hammered in moves the
## goal on by its share of the cost, and the shown progress follows it over
## the time the carpenter hammers. Dust puffs only where one strikes
## (hammer_puff). Models without a timeline rise from flat. A cancelled
## site's piles go back into the stock where they lie (`refund`).

signal site_finished(building: PlacedBuilding)
## A site was laid out / a unit hammered into it (`progress`: built share
## of its cost, 0..1) / removed (its plan cancelled) - the ground around it
## is cleared as the work goes on (Land).
signal site_started(building: PlacedBuilding)
signal site_progress(building: PlacedBuilding, progress: float)
signal site_cancelled(building: PlacedBuilding)
## A helper felled the tree at `pos` (map position) for this site.
signal tree_felled(building: PlacedBuilding, pos: Vector2)
## A site was laid out or removed in this cell (paths around it change).
signal sites_changed(cell_id: int)
## Every site of the cell is done.
signal cell_finished(cell_id: int)

## Build dust: a 9-frame puff animation (24 px frames, white, tinted here).
const DUST_SHEET := preload("res://sprites/fx/build_dust.png")
const DUST_FRAMES := 9
const DUST_TINT := Color(0.58, 0.48, 0.36) # dirty brown
## Height of a fresh site (fraction of the finished model) - only for models
## without a build timeline.
const START_HEIGHT := 0.12
## Where helpers set their loads down: spots this far outside the footprint
## (clear of its blocked margin), about this far apart around it.
const SPOT_MARGIN := 0.55
const SPOT_GAP := 0.9

var village: Village
var _sites: Array[Site] = []
## Finished sites whose model is still catching up with its progress.
var _easing: Array[Site] = []
## Seconds of game time (the deliveries' hammering is timed on it).
var _clock := 0.0


class Site:
	var building: PlacedBuilding
	var cell := -1
	## Units still to fetch (one entry per unit, e.g. wood, wood, reed).
	var todo: Array[String] = []
	var total := 0
	## Units set down at the site, and of those hammered in.
	var delivered := 0
	var built := 0
	## The units lying at the site (a Pile each): not taken yet, and taken
	## by a carpenter on the way to it or hammering it in.
	var piles: Array[Pile] = []
	var taken: Array[Pile] = []
	var scale := 1.0
	## The entrance (where the first helper works), and the spots around
	## the site helpers take in turn (take_spot).
	var door := Vector2.ZERO
	var spots := PackedVector2Array()
	var next_spot := 0
	## True: a BuildingGen model with a build timeline.
	var timeline := false
	## Build progress shown (0..1), the one it moves toward, and when (on
	## the construction clock) it gets there: the end of the hammering.
	var shown := 0.0
	var goal := 0.0
	var until := 0.0
	var bounce_tween: Tween
	## Marks the planned building until its first load is set down.
	var flag: Node3D
	## Trees still to fell before the materials come (map positions), and
	## how many helpers are felling one right now.
	var fell: Array[Vector2] = []
	var felling := 0
	## Kept for a story's own crew (keep): the village's helpers and
	## carpenters leave it alone.
	var kept := false

	func clearing() -> bool:
		return not fell.is_empty() or felling > 0


## A unit set down at a site: where the helper stood (a carpenter stands
## there too), where it lies (a little toward the site), what it is, its icon.
class Pile:
	var stand := Vector2.ZERO
	var at := Vector2.ZERO
	var res := ""
	var icon: Node3D


## Returns the trees a new site has to fell first: Callable(PlacedBuilding)
## -> Array of Vector2 (set by Main: Land.trees_to_fell).
var tree_finder: Callable
## The icon of a unit lying at a site: Callable(res: String, at: Vector2)
## -> Node3D (Storage.site_unit); none if unset.
var pile_icon: Callable
## A cancelled site's unit back into the stock where it lies:
## Callable(res: String, at: Vector2).
var refund: Callable
## Units of a material a helper could fetch now: Callable(res: String) -> int
## (Storage.available); unset: the stock's count. A unit counted but not to
## be had (in a hauler's hands) is passed over for the next site's, rather
## than every helper trying for it again and again.
var to_hand: Callable


func setup(p_village: Village) -> void:
	village = p_village
	for s in _sites:
		_clear_piles(s)
	_sites.clear()
	_easing.clear()


## Puts one site for b in the cell's next free slot (each order fills one
## slot; ordering again fills the next), or exactly on `at` (Vector3(x, z,
## yaw): the spot peg it was ordered on, BuildSpots). Returns false if it
## does not fit.
func start(cell_id: int, b: String, at := Vector3.INF) -> bool:
	var wb := village.add_site(cell_id, b, at)
	if wb == null:
		return false
	var s := Site.new()
	s.building = wb
	s.cell = cell_id
	var cost: Dictionary = Buildings.PLACEABLE[b].get("cost", {"wood": 2})
	for res: String in cost:
		for k in int(cost[res]):
			s.todo.append(res)
	s.total = s.todo.size()
	s.scale = wb.node.basis.get_scale().x
	s.door = Villagers._door(wb)
	s.spots = _work_spots(wb.footprint, s.door)
	var mi := wb.node as MeshInstance3D
	s.timeline = mi != null and mi.mesh != null and mi.mesh.has_meta("build_pieces")
	if s.timeline:
		mi.set_instance_shader_parameter("build_progress", 0.0)
	else:
		_rise(s)
	# A flag in the zone's color where the building will stand.
	s.flag = Zones.make_flag(Zones.building_color(b))
	mi.get_parent().add_child(s.flag)
	s.flag.global_position = mi.global_position
	# It grows out of the spot's peg (peg height -> flag post), with a bounce.
	s.flag.scale = Vector3(1.0, BuildSpots.PEG_SIZE.y / Zones.FLAG_HEIGHT, 1.0)
	s.flag.create_tween().set_ignore_time_scale(true).tween_property(s.flag, "scale", Vector3.ONE, 0.35) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_sites.append(s)
	sites_changed.emit(cell_id)
	site_started.emit(wb)
	if tree_finder.is_valid() and not s.kept: # (kept in site_started: keep)
		s.fell.assign(tree_finder.call(wb))
	return true


## Keeps the site of `b` (one just started: call it from site_started) for a
## story's own crew (RoadHome: Harl and Odo build the campfire). The
## village's helpers and carpenters leave it alone and no trees are felled
## for it; the crew takes its units (take_unit), sets them down at its spots
## (take_spot, deliver) and works them in (take_build with `only`, built).
## Null if `b` has no site.
func keep(b: PlacedBuilding) -> Site:
	for s in _sites:
		if s.building == b:
			s.kept = true
			s.fell.clear()
			return s
	return null


## The next unit kept site `s` still needs, taken ("" if none left).
func take_unit(s: Site) -> String:
	if not _sites.has(s) or s.todo.is_empty():
		return ""
	return s.todo.pop_back()


## Spots around a footprint (map space) where helpers set their loads
## down, ordered so helpers taking them in turn spread out: the one nearest
## the door first, then hopping around the site.
static func _work_spots(footprint: PackedVector2Array, door: Vector2) -> PackedVector2Array:
	var grown := Geometry2D.offset_polygon(footprint, SPOT_MARGIN)
	if grown.is_empty():
		return PackedVector2Array([door])
	var poly: PackedVector2Array = grown[0]
	var n := poly.size()
	var per := 0.0
	for i in n:
		per += poly[i].distance_to(poly[(i + 1) % n])
	var count := clampi(int(per / SPOT_GAP), 4, 10)
	# Evenly spaced along the outline.
	var pts := PackedVector2Array()
	var want := 0.0
	var walked := 0.0
	for i in n:
		var a := poly[i]
		var e := poly[(i + 1) % n]
		var l := a.distance_to(e)
		while want <= walked + l and pts.size() < count:
			pts.append(a.lerp(e, (want - walked) / maxf(l, 1e-4)))
			want += per / count
		walked += l
	var first := 0
	for i in pts.size():
		if pts[i].distance_to(door) < pts[first].distance_to(door):
			first = i
	var step := maxi(1, int(pts.size() * 0.38))
	while _gcd(step, pts.size()) != 1:
		step += 1
	var out := PackedVector2Array()
	for k in pts.size():
		out.append(pts[(first + k * step) % pts.size()])
	return out


static func _gcd(a: int, b: int) -> int:
	while b != 0:
		var t := b
		b = a % b
		a = t
	return a


## The next spot at the site for a helper to set a load down.
func take_spot(s: Site) -> Vector2:
	if s.spots.is_empty():
		return s.door
	var p := s.spots[s.next_spot % s.spots.size()]
	s.next_spot += 1
	return p


func _process(delta: float) -> void:
	_clock += delta
	for s in _sites:
		_ease(s, delta)
	for s in _easing.duplicate():
		if _ease(s, delta):
			_easing.erase(s)


## Moves the site's shown progress toward its goal, arriving when the
## hammering ends. True once it shows the finished building.
func _ease(s: Site, delta: float) -> bool:
	# (Checked before the cast: a finished building can be taken away - a
	# story's, Village.remove_building - while it still eases.)
	if not is_instance_valid(s.building.node) or not s.timeline:
		return true
	var node := s.building.node as MeshInstance3D
	if node == null:
		return true
	if s.shown < s.goal:
		var left := s.until - _clock
		s.shown = s.goal if left <= delta else s.shown + (s.goal - s.shown) * delta / left
		node.set_instance_shader_parameter("build_progress", s.shown)
	if s.shown < 1.0:
		return false
	node.set_instance_shader_parameter("build_progress", 2.0) # finished
	return true


func _remove_flag(s: Site) -> void:
	if s.flag and is_instance_valid(s.flag):
		s.flag.queue_free()
	s.flag = null


## Removes the cell's unfinished sites (finished buildings stay); the units
## lying there go back into the stock.
func cancel(cell_id: int) -> void:
	for s in _sites.duplicate():
		if s.cell == cell_id:
			_remove_flag(s)
			for p: Pile in s.piles + s.taken:
				if refund.is_valid():
					refund.call(p.res, p.at)
			_clear_piles(s)
			_sites.erase(s) # (gone before anyone hears of it: no new tasks there)
			site_cancelled.emit(s.building)
			village.remove_site(s.building)
			sites_changed.emit(cell_id)


## The unfinished sites' buildings, oldest first.
func sites() -> Array[PlacedBuilding]:
	var out: Array[PlacedBuilding] = []
	for s in _sites:
		out.append(s.building)
	return out


func has_sites(cell_id: int) -> bool:
	return _sites.any(func(s: Site) -> bool: return s.cell == cell_id)


## Next task for the asking helper (at `from`), reserved for them: a tree
## a site has to fell first, [Site, "fell", Vector2 position] (the nearest),
## else a unit some site still needs, [Site, resource] - only once its trees
## are down. [] if there is nothing to do (or none of it to hand:
## in_stock). The oldest site first.
func take_task(economy: Economy, from := Vector2.ZERO, fell := true) -> Array:
	for s in _sites:
		if s.kept:
			continue
		if not s.fell.is_empty() and not fell:
			continue # (no felling: a carpenter helping out)
		if not s.fell.is_empty():
			var best := 0
			for i in s.fell.size():
				if s.fell[i].distance_to(from) < s.fell[best].distance_to(from):
					best = i
			var pos := s.fell[best]
			s.fell.remove_at(best)
			s.felling += 1
			return [s, "fell", pos]
		if s.felling > 0:
			continue # the materials come once the ground is clear
		for i in s.todo.size():
			if in_stock(economy, s.todo[i]):
				var res := s.todo[i]
				s.todo.remove_at(i)
				return [s, res]
	return []


## A reserved task that was not done (no stock left, evening): a unit, or
## the tree at `tree` ("fell").
func release(s: Site, res: String, tree := Vector2.INF) -> void:
	if not _sites.has(s):
		return
	if res == "fell":
		s.felling -= 1
		if tree != Vector2.INF:
			s.fell.append(tree)
	elif res != "":
		s.todo.append(res)


## A helper felled the tree at `pos` for site `s`.
func fell_done(s: Site, pos: Vector2) -> void:
	if not _sites.has(s):
		return
	s.felling -= 1
	tree_felled.emit(s.building, pos)


func alive(s: Site) -> bool:
	return _sites.has(s)


## Units of `res` the sites still need from the stock (on their lists, not
## fetched yet) - not a kept site's: a story's own crew gathers for it.
## (Villagers.promised: builds first, no fire burns them.)
func needed(res: String) -> int:
	var n := 0
	for s in _sites:
		if not s.kept:
			n += s.todo.count(res)
	return n


## Is there a unit some site needs that is in stock? (Idle helpers check.)
func has_task(economy: Economy, fell := true) -> bool:
	for s in _sites:
		if s.kept:
			continue
		if not s.fell.is_empty():
			if fell:
				return true
			continue
		if s.felling > 0:
			continue
		for res in s.todo:
			if in_stock(economy, res):
				return true
	return false


## Can a helper fetch a unit of `res` now? (to_hand, else the stock's count.)
func in_stock(economy: Economy, res: String) -> bool:
	if to_hand.is_valid():
		return int(to_hand.call(res)) > 0
	return economy != null and economy.amount(res) > 0


## A helper standing at `stand` set a unit of `res` down at `at`: it lies
## there until a carpenter works it in (the flag comes down at the first).
func deliver(s: Site, res: String, stand: Vector2, at: Vector2) -> void:
	if not _sites.has(s):
		return
	s.delivered += 1
	var p := Pile.new()
	p.stand = stand
	p.at = at
	p.res = res
	p.icon = pile_icon.call(res, at) if pile_icon.is_valid() else null
	s.piles.append(p)
	_remove_flag(s)


## Is a unit lying at some site for a carpenter? (Idle carpenters check.)
func has_build() -> bool:
	return _sites.any(func(s: Site) -> bool: return not s.kept and not s.piles.is_empty())


## Next unit for the asking carpenter (at `from`) to work in, reserved for
## them: [Site, Pile] - the oldest site first, there the unit nearest to
## them. [] if none lies anywhere. `only`: at that site alone (a kept one's
## crew: keep).
func take_build(from := Vector2.ZERO, only: Site = null) -> Array:
	for s in _sites:
		if s.piles.is_empty() or (only != null and s != only) or (only == null and s.kept):
			continue
		var best := 0
		for i in s.piles.size():
			if s.piles[i].stand.distance_to(from) < s.piles[best].stand.distance_to(from):
				best = i
		var p := s.piles[best]
		s.piles.remove_at(best)
		s.taken.append(p)
		return [s, p]
	return []


## A reserved unit not worked in (evening, called away): it lies there for
## the next carpenter.
func release_build(s: Site, p: Pile) -> void:
	if _sites.has(s) and s.taken.has(p):
		s.taken.erase(p)
		s.piles.append(p)


## A carpenter has worked unit `p` in: the site goes up by its share over
## `work` seconds (the hammering); the last one finishes it.
func built(s: Site, p: Pile, work := 1.0) -> void:
	if not _sites.has(s) or not s.taken.has(p):
		return
	s.taken.erase(p)
	_free_icon(p)
	_add_built(s, work)


func _add_built(s: Site, work: float) -> void:
	s.built += 1
	s.goal = maxf(s.goal, float(s.built) / s.total)
	site_progress.emit(s.building, float(s.built) / s.total)
	s.until = maxf(s.until, _clock + work)
	_remove_flag(s)
	if s.timeline:
		_bounce(s, 0.03)
	else:
		_rise(s)
	if s.built < s.total:
		return
	_clear_piles(s)
	_sites.erase(s)
	if s.timeline:
		_easing.append(s)
	village.finish_site(s.building)
	site_finished.emit(s.building)
	if not has_sites(s.cell):
		cell_finished.emit(s.cell)


## Dev: finishes the cell's sites at once (their trees felled, every unit
## delivered).
func finish_now(cell_id: int) -> void:
	for s in _sites.duplicate():
		if s.cell != cell_id:
			continue
		for t in s.fell:
			tree_felled.emit(s.building, t)
		s.fell.clear()
		s.felling = 0
		_clear_piles(s)
		s.delivered = s.total
		while _sites.has(s):
			_add_built(s, 0.0)


## Total progress of a cell's sites (0..1), -1 without sites.
func cell_progress(cell_id: int) -> float:
	var done := 0
	var total := 0
	for s in _sites:
		if s.cell == cell_id:
			done += s.built
			total += s.total
	return float(done) / total if total > 0 else -1.0


## Site of this building: {delivered, built, total, todo, trees, taken (units
## a carpenter is working in now), kept (a story's own crew builds it, not
## the carpenters: keep)}, or {} if it is finished (the building details
## panel, the site tags).
func site_info(b: PlacedBuilding) -> Dictionary:
	for s in _sites:
		if s.building == b:
			return {"delivered": s.delivered, "built": s.built, "total": s.total,
				"todo": s.todo.duplicate(), "trees": s.fell.size() + s.felling, "taken": s.taken.size(),
				"kept": s.kept}
	return {}


## The units lying at a site go, icons and all (built, cancelled, new map).
func _clear_piles(s: Site) -> void:
	for p: Pile in s.piles + s.taken:
		_free_icon(p)
	s.piles.clear()
	s.taken.clear()


static func _free_icon(p: Pile) -> void:
	if p.icon != null and is_instance_valid(p.icon):
		p.icon.queue_free()
	p.icon = null


## Models without a build timeline: squashed flat, rising as it is built.
func _rise(s: Site) -> void:
	var f := lerpf(START_HEIGHT, 1.0, float(s.built) / maxf(s.total, 1))
	s.building.node.scale = Vector3(s.scale, s.scale * f, s.scale)


## Squash and stretch of the site's model (wider and lower, springing back).
func _bounce(s: Site, amount: float) -> void:
	var node := s.building.node
	if not is_instance_valid(node):
		return
	if s.bounce_tween:
		s.bounce_tween.kill()
	var rest := Vector3.ONE * s.scale
	node.scale = rest * Vector3(1.0 + amount, 1.0 - amount * 1.4, 1.0 + amount)
	s.bounce_tween = node.create_tween()
	s.bounce_tween.tween_property(node, "scale", rest, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## A carpenter's hammer strike at `at` (map position, where the material
## lies): a small puff of dust there - the only build dust.
func hammer_puff(at: Vector2) -> void:
	if village == null or village.gen == null:
		return
	_dust_emitter(village, Vector3(at.x, village.gen.surface_at(at) + 0.05, at.y), 0.0, 0.18, 3, 0.3, 1.3)


## A one-shot burst of dust under `parent` at `at` (world) that frees
## itself: puffs rise from a ring of radius r0..r1 around it, `size` scales
## them.
func _dust_emitter(parent: Node, at: Vector3, r0: float, r1: float, amount: int, size: float,
		lifetime := 2.0) -> void:
	var p := CPUParticles3D.new()
	p.emitting = false # only once it stands in place (else it spawns at the origin)
	p.one_shot = true
	p.explosiveness = 0.8
	p.amount = amount
	p.lifetime = lifetime
	var q := QuadMesh.new()
	q.size = Vector2.ONE * CameraController.SPRITE_PIXEL * 32.0
	q.material = _dust_mat()
	p.mesh = q
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = r1
	p.emission_ring_inner_radius = r0
	p.emission_ring_height = 0.1
	p.direction = Vector3.UP
	p.spread = 35.0
	p.gravity = Vector3(0, 0.25, 0)
	p.initial_velocity_min = 0.3 * (0.4 + size)
	p.initial_velocity_max = 0.6 + 0.4 * size
	p.scale_amount_min = 0.6 + 0.3 * size
	p.scale_amount_max = 0.8 + 0.5 * size
	p.anim_speed_min = 1.0 # one full pass of the sheet per lifetime
	p.anim_speed_max = 1.0
	p.color = DUST_TINT
	# Slight per-puff hue shift (reddish to olive dirt).
	p.hue_variation_min = -0.06
	p.hue_variation_max = 0.06
	# Each puff its own opacity (random pick along this ramp)...
	var opacity := Gradient.new()
	opacity.set_color(0, Color(1, 1, 1, 0.3))
	opacity.set_color(1, Color(1, 1, 1, 0.85))
	p.color_initial_ramp = opacity
	# ...and all fade out over the last third of their life.
	var fade := Gradient.new()
	fade.add_point(0.65, Color.WHITE)
	fade.set_color(0, Color.WHITE)
	fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0))
	p.color_ramp = fade
	parent.add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)


static var _dust_material: StandardMaterial3D

static func _dust_mat() -> StandardMaterial3D:
	if _dust_material == null:
		var m := StandardMaterial3D.new()
		m.albedo_texture = DUST_SHEET
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.particles_anim_h_frames = DUST_FRAMES
		m.particles_anim_v_frames = 1
		m.particles_anim_loop = false
		m.vertex_color_use_as_albedo = true
		_dust_material = m
	return _dust_material
