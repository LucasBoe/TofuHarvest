extends Node
## What beasts do to the buildings, on the maps where they can (`on`: only
## Splintered Bog). A blow (strike) takes some of what a building stands;
## from SHOWS on it looks damaged (BuildingHurt: holes, snapped posts, boards
## about), and once all is gone it is badly damaged: it stops working
## (Villagers.set_broken) and beasts strike it no further: they never bring one
## down for good. From the first blow a health bar hangs over it (the units' bar,
## Villagers.health_bar), until it is whole again.
##
## By day it is ordered mended (Construction.start_repair): the settlement's
## helpers fetch the material and mend it themselves, the carpenter only
## with nothing new to build (Villagers._mend_cycle; the user, 2026-12-22:
## "let's say mending costs other ressources then wood, mostly reed i would
## say but ofc. depending on the building. And also let normal villagers do
## the repairs!"). The badly damaged first, the lightly damaged after them
## ("Scratches can wait"). WOOD units for a badly damaged one, less for
## less, at least one - of its material (MEND: reed for most, wood if not
## listed). Each unit worked in makes it look better; with the last it is
## whole and works again. Without the material or free hands it waits.
##
## Men strike them on every map (`by_men`): a ram hard (Rams), a soldier's own
## weapon weakly (Spearmen.batter, Outlaws._raze) - stone towers and campfires
## too, which beasts leave alone. And men bring it down (the user, 2026-12-29:
## "destroyed buildings remain on the map as obstacles"): with their last blow
## it falls in and is gone (_fall), its ground free, the goods in it lying
## there. Only what a running quest needs (Construction.needed_by) stays, badly
## damaged, to be mended - and the clan hall, which can't be built again, until
## the player is out of the game (the user, 2026-12-29; player_out).
##
## Made by Land (`map.damage`). The old tower (PlacedBuilding.unbreakable),
## the village's fire, sites going up and buildings that are nobody's yet can't
## be harmed. Walls in between are the beast's matter (Palisades.bars).

## A blow landed on `b`, coming from `from` (map point).
signal struck(b: PlacedBuilding, from: Vector2)
## `b` is badly damaged now / whole again.
signal broke(b: PlacedBuilding)
signal mended(b: PlacedBuilding)
## Men brought `b` down: it is gone.
signal fell(b: PlacedBuilding)

## What a building stands, in the measure of a palisade's stakes
## (Palisades.STAKE_HEALTH, 18 each): a small one, and one of more than BIG
## square metres (the user, 2026-12-21: half as much again as 20 and 30).
const STANDS := 30.0
const STANDS_BIG := 45.0
const BIG := 22.0
## ... and what is neither (building -> what it stands; mine): solid stone; a
## heap of logs.
const STANDS_OWN := {"stone_tower": 90.0, "campfire": 9.0}
## What men can break though beasts can't (PlacedBuilding.unbreakable).
const MEN_ONLY: Array[String] = ["stone_tower", "campfire"]
## Falling in: seconds it takes, how far over it leans (radians).
const FALL := 0.85
const FALL_LEAN := 0.16
## It looks damaged once this share of it is gone (before: only its bar).
const SHOWS := 0.34
## Units to mend a badly damaged one (a damaged one: its share, rounded up).
const WOOD := 3
## What a building is mended with (the map session's list, 2026-12-22); one
## not listed, and a palisade's stakes (WallWorks), with wood.
const MEND := {
	"hut": "reed", "gatherers": "reed", "farm": "reed", "carpenter": "reed", "training_camp": "reed",
	"storage": "reed", "quarry": "reed", "ox_station": "reed", "woodcamp": "reed", "reedcamp": "reed",
	"digpit": "reed", "fishers": "reed", "boatyard": "reed", "healer": "reed", "ropewalk": "reed", "sawmill": "wood",
	"forge": "mud", "food_storage": "mud", "charcoal": "mud",
	"stone_tower": "stone", "town_house": "stone",
}
## Looked at this often (s), by day (as WallWorks).
const EVERY := 1.5
const DARK := 0.3
## No more than a puff of dust in this many ms, however many beasts strike.
const DUST := 150
## The bar's bottom over the building's top on screen (art pixels).
const BAR_LIFT := 2.0

const HURT := preload("res://scripts/core/village/building_hurt.gd")

## Beasts can harm buildings on this map (its level says so).
var on := false
var land: Land
var _hurt := {} # PlacedBuilding -> Harm
var _in := 0.0
## Nobody mends a building within so many (game) seconds of men striking at it
## (as at a rammed wall, Palisades.RAM_HOLDS).
const HOLD_MENDING := 8.0
var _clock := 0.0
## A blow this strong makes the whole building lean (a ram's), a weaker one
## only shake.
const HEAVY := 5.0


class Harm:
	var share := 0.0
	var broken := false
	var struck_at := -INF
	## Where the first blow came from (the building's own direction).
	var side := Vector2.ZERO
	## Shown now (0 whole, 1 damaged, 2 badly) and its own meshes.
	var stage := 0
	var whole: Mesh
	var parts: MeshInstance3D
	var whole_parts: Mesh
	var site: Construction.Site
	var shake: Tween
	var dust := -DUST # (ms: the last puff of dust off it)
	## Its health bar; the building's upper points (from its foot, world
	## axes: the highest on screen is its top) and its box's corners (how far
	## toward the eye it reaches); the bar's place from its foot, for the
	## eye's turn `seen`.
	var bar: Sprite3D
	var tops := PackedVector3Array()
	var box := PackedVector3Array()
	var seen := Basis()
	var lift := Vector3.ZERO


func setup(p_land: Land) -> void:
	land = p_land
	var con := land.get_node_or_null("/root/Console") as DevConsole
	if con:
		con.add_command("wreck", _wreck, "Blows on the selected building, as a beast's (15: damaged, 30-45: badly).",
			"wreck [blows]", Callable(), self)


func _wreck(a: PackedStringArray) -> String:
	var b := land.selected_building
	if not can_strike(b):
		return "Nothing to break: select a building first." if on else "Buildings can't be damaged on this map."
	var blows := clampi(int(a[0]), 1, 60) if a.size() > 0 else 10
	var view := get_viewport().get_camera_3d().global_position
	for i in blows:
		strike(b, 1.0, Vector2(view.x, view.z))
	return "%s: %s." % [Buildings.building_name(b.def_id), "badly damaged" if broken(b) else "%d%% damaged" % roundi(hurt(b) * 100.0)]


## A beast's blow of `amount` (as Palisades.butt) at building `b`, coming from
## `from`. False: nothing to break there.
## `by_men`: a battering ram's, on any map.
func strike(b: PlacedBuilding, amount: float, from: Vector2, by_men := false) -> bool:
	if not can_strike(b, by_men) or amount <= 0.0:
		return false
	var h: Harm = _hurt.get(b)
	if h == null:
		h = Harm.new()
		_hurt[b] = h
	if h.stage == 0:
		var at := b.node.to_local(Vector3(from.x, b.node.global_position.y, from.y))
		h.side = Vector2(at.x, at.z).normalized()
	if by_men:
		h.struck_at = _clock
		if h.site and land.town_of(b).construction:
			land.town_of(b).construction.drop_repair(h.site)
			h.site = null
	h.share = minf(h.share + amount / stands(b) + 1e-6, 1.0) # (so many blows of a share add up to all)
	struck.emit(b, from)
	if h.share >= 1.0 and by_men and falls(b):
		_fall(b, h, from)
		return true
	if h.share >= 1.0 and not h.broken:
		h.broken = true
		land.folk_at(b).set_broken(b, true)
		broke.emit(b)
	_show(b, h)
	_bar(b, h)
	if by_men and amount >= HEAVY:
		_shove(b, h, from)
	else:
		_shake(b, h)
	var work := land.town_of(b).construction
	# (A ram by night: no pale cloud, its own dust and splinters are enough.)
	if work and Time.get_ticks_msec() - h.dust > DUST and not (by_men and land.heat().night > DARK):
		h.dust = Time.get_ticks_msec()
		work.hammer_puff(wall_point(b, from))
	return true


## Whether a blow would do anything to `b`.
func can_strike(b: PlacedBuilding, by_men := false) -> bool:
	return (on or by_men) and b != null and b.def_id != "fire" \
		and (not b.unbreakable or (by_men and MEN_ONLY.has(b.def_id))) and (not broken(b) or (by_men and falls(b))) \
		and is_instance_valid(b.node) and land.village().buildings.has(b) and not _coming_down(b)


## Whether `b` comes down for good under men's blows: what can be ordered anew
## and no running quest needs.
func falls(b: PlacedBuilding) -> bool:
	if b.def_id == "campfire":
		return not b.has_meta(&"own_fire") # (ForwardFires.OWN_FIRE: a story's)
	if not Construction.can_come_down(b) and not (b.def_id == "clan_hall" and player_out()):
		return false
	var work := land.town_of(b).construction
	return work != null and (not work.needed_by.is_valid() or String(work.needed_by.call(b)) == "")


## Nobody of the player's is left, villager or soldier, in any settlement (the
## lord alone holds nothing): out of the game.
func player_out() -> bool:
	return land.spearmen().count() == 0 \
		and land.settlements.all(func(t: Settlement) -> bool: return t.villagers == null or t.villagers.population() == 0)


## `b` falls in, away from `from`: whoever is in it comes out, the goods in it
## lie before its door, and it is gone.
func _fall(b: PlacedBuilding, h: Harm, from: Vector2) -> void:
	if h.shake and h.shake.is_valid():
		h.shake.custom_step(10.0)
	_show(b, h)
	if not h.broken:
		h.broken = true
		land.folk_at(b).set_broken(b, true)
		broke.emit(b)
	_drop_bar(h)
	var away := (Vector2(b.node.global_position.x, b.node.global_position.z) - from).normalized()
	for mi in Construction._models(b):
		_sink(mi, away)
	_hurt.erase(b)
	land.town_of(b).construction.wreck(b)
	fell.emit(b)


## A picture of model `mi` leans over and sinks into the ground.
func _sink(mi: MeshInstance3D, away: Vector2) -> void:
	var g := MeshInstance3D.new()
	g.name = "Falling"
	g.mesh = mi.mesh
	g.material_override = mi.material_override
	mi.get_parent().add_child(g)
	g.global_transform = mi.global_transform
	var rest := g.basis
	var y := g.position.y
	var deep := mi.get_aabb().size.y * rest.get_scale().y + 0.3
	var axis := Vector3(away.y, 0.0, -away.x)
	var t := g.create_tween()
	t.tween_method(func(k: float) -> void:
		var q := k * k
		g.basis = (Basis(axis, FALL_LEAN * q) if axis.length_squared() > 0.5 else Basis()) * rest
		g.position.y = y - deep * q, 0.0, 1.0, FALL)
	t.tween_callback(g.queue_free)


## The lord has `b` taken down: nobody mends or strikes it meanwhile.
func _coming_down(b: PlacedBuilding) -> bool:
	var work := land.town_of(b).construction
	return work != null and work.coming_down(b)


## The nearest building to p a beast can still strike, its walls within
## `reach`; null if there is none.
func target_near(p: Vector2, reach: float) -> PlacedBuilding:
	if not on:
		return null
	var best: PlacedBuilding = null
	var best_d := reach
	for b in land.village().buildings:
		if b.footprint.is_empty() or b.footprint[0].distance_to(p) > reach + 14.0 or not can_strike(b):
			continue
		var d := wall_point(b, p).distance_to(p)
		if d < best_d:
			best = b
			best_d = d
	return best


## The point of `b`'s outline nearest to p.
func wall_point(b: PlacedBuilding, p: Vector2) -> Vector2:
	var best := Vector2(b.node.global_position.x, b.node.global_position.z)
	var d := INF
	var n := b.footprint.size()
	for i in n:
		var q := Geometry2D.get_closest_point_to_segment(p, b.footprint[i], b.footprint[(i + 1) % n])
		if q.distance_to(p) < d:
			d = q.distance_to(p)
			best = q
	return best


## How much of `b` is gone (0 whole .. 1 badly damaged).
func hurt(b: PlacedBuilding) -> float:
	return (_hurt[b] as Harm).share if _hurt.has(b) else 0.0


## Badly damaged, and not mended yet.
func broken(b: PlacedBuilding) -> bool:
	return _hurt.has(b) and (_hurt[b] as Harm).broken


## What `b` stands.
static func stands(b: PlacedBuilding) -> float:
	if STANDS_OWN.has(b.def_id):
		return STANDS_OWN[b.def_id]
	var a := 0.0
	for i in b.footprint.size():
		a += b.footprint[i].cross(b.footprint[(i + 1) % b.footprint.size()])
	return STANDS_BIG if absf(a) * 0.5 > BIG else STANDS


## The units it takes to mend `b` now (of material_of).
func units_for(b: PlacedBuilding) -> int:
	return ceili(hurt(b) * WOOD - 0.001)


## What a building of kind `def_id` is mended with (MEND).
static func material_of(def_id: String) -> String:
	return MEND.get(def_id, "wood")


## By day: the damaged buildings ordered mended. Their bars kept over them.
func _process(delta: float) -> void:
	_clock += delta
	if _hurt.is_empty():
		return
	_place_bars()
	_in -= delta
	if _in > 0.0:
		return
	_in = EVERY
	var day := land.heat().night <= DARK
	for b: PlacedBuilding in _hurt.keys():
		var h: Harm = _hurt[b]
		var work := land.town_of(b).construction
		if not is_instance_valid(b.node) or not land.village().buildings.has(b):
			if h.site and work:
				work.drop_repair(h.site)
			_drop_bar(h)
			_hurt.erase(b)
		elif _coming_down(b):
			pass
		elif day and work and _clock - h.struck_at > HOLD_MENDING:
			if h.site == null:
				h.site = work.start_repair(b, units_for(b), _worked_in.bind(b), not h.broken, material_of(b.def_id))
			else:
				var more := units_for(b) - (h.site.total - h.site.built)
				if more > 0:
					work.more_repair(h.site, more)
				if h.broken:
					work.hurry(h.site) # (badly damaged since: ahead of the new sites)


## `b` is to be taken down: its mending is off (Construction.take_down dropped
## it) - ordered anew if it is to stay after all.
func let_go(b: PlacedBuilding) -> void:
	if _hurt.has(b):
		(_hurt[b] as Harm).site = null


## A unit was worked into `b`, `left` more to come.
func _worked_in(left: int, b: PlacedBuilding) -> void:
	var h: Harm = _hurt.get(b)
	if h == null:
		return
	h.share *= float(left) / (left + 1)
	_shake(b, h)
	if left > 0:
		_show(b, h)
		_bar(b, h)
		return
	h.share = 0.0
	_show(b, h)
	_drop_bar(h)
	_hurt.erase(b)
	if h.broken:
		land.folk_at(b).set_broken(b, false)
	mended.emit(b)


## `b` is built anew (Construction.house_raised): whatever harm it had goes
## with the old walls.
func forget(b: PlacedBuilding) -> void:
	var h: Harm = _hurt.get(b)
	if h == null:
		return
	if h.shake and h.shake.is_valid():
		h.shake.custom_step(10.0)
	var work := land.town_of(b).construction
	if h.site and work:
		work.drop_repair(h.site)
	_worked_in(0, b)


## The building as it looks at its share of harm.
func _show(b: PlacedBuilding, h: Harm) -> void:
	var stage := 2 if h.share >= 1.0 else (1 if h.share >= SHOWS or (h.stage > 0 and h.share > 0.0) else 0)
	var node := b.node as MeshInstance3D
	if stage == h.stage or node == null:
		return
	if h.stage == 0:
		h.whole = node.mesh
		h.parts = node.get_meta("attached_part") if node.has_meta("attached_part") else null
		h.whole_parts = h.parts.mesh if h.parts else null
	h.stage = stage
	var made: Array = HURT.meshes(h.whole, b.def_id, stage, h.side) if stage > 0 else [h.whole, null]
	if made.is_empty():
		return
	node.mesh = made[0]
	if stage == 0:
		if h.parts and h.whole_parts:
			h.parts.mesh = h.whole_parts
		elif h.parts:
			node.remove_meta("attached_part")
			h.parts.queue_free()
			h.parts = null
		return
	if made[1] == null:
		return
	if h.parts == null:
		h.parts = MeshInstance3D.new()
		h.parts.name = String(node.name) + "_attached"
		h.parts.transform = node.transform
		node.get_parent().add_child(h.parts)
		node.set_meta("attached_part", h.parts)
	h.parts.mesh = land.village()._drape(made[1], node.transform)


## Building `b` gets model `mesh` (an upgrade, its fixed parts `parts`): at
## once, or - it looks damaged now - as what it is mended back to.
func remodel(b: PlacedBuilding, mesh: Mesh, parts: Mesh) -> void:
	var node := b.node as MeshInstance3D
	var h: Harm = _hurt.get(b)
	var part := node.get_meta("attached_part") as MeshInstance3D if node.has_meta("attached_part") else null
	var draped: Mesh = land.village()._drape(parts, node.transform) if parts != null and part != null else null
	if h != null and h.stage > 0:
		h.whole = mesh
		if draped:
			h.whole_parts = draped
		return
	node.mesh = mesh
	if draped:
		part.mesh = draped


## Its bar shows what is left of it (made at the first blow).
func _bar(b: PlacedBuilding, h: Harm) -> void:
	var node := b.node as VisualInstance3D
	if node == null or node.get_parent() == null:
		return
	if h.bar == null or not is_instance_valid(h.bar):
		h.bar = Villagers.health_bar()
		h.bar.name = String(node.name) + "_bar"
		h.bar.no_depth_test = true # (seen over what stands before it, as its tag is)
		node.get_parent().add_child(h.bar)
		_shape(node, h)
		h.bar.visible = node.is_visible_in_tree()
	h.bar.texture = Villagers.health_bar_texture(1.0 - h.share, 1.0)
	_place_bars()


## The building's upper points and box (its own mesh and its attached part's,
## whole), for its bar.
func _shape(node: VisualInstance3D, h: Harm) -> void:
	var meshes: Array[Mesh] = [h.whole if h.whole else (node as MeshInstance3D).mesh]
	var box := node.get_aabb()
	var part := node.get_meta("attached_part") as MeshInstance3D if node.has_meta("attached_part") else null
	if part and is_instance_valid(part) and part.mesh:
		meshes.append(h.whole_parts if h.whole_parts else part.mesh)
		box = box.merge(part.get_aabb())
	var half := box.position.y + box.size.y * 0.5
	var xf := node.global_basis
	h.tops.clear()
	for m in meshes:
		for i in (m.get_surface_count() if m else 0):
			for v: Vector3 in m.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
				if v.y >= half:
					h.tops.append(xf * v)
	h.box.clear()
	for i in 8:
		h.box.append(xf * box.get_endpoint(i))
	if h.tops.is_empty():
		h.tops = h.box
	h.seen = Basis()


func _drop_bar(h: Harm) -> void:
	if h.bar and is_instance_valid(h.bar):
		h.bar.queue_free()
	h.bar = null


## The bars over their buildings' tops as the eye sees them, a little toward
## it (in front of the building itself, which would hide them).
func _place_bars() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var up := cam.global_basis.y
	var eye := cam.global_basis.z
	for b: PlacedBuilding in _hurt:
		var h: Harm = _hurt[b]
		if h.bar == null or not is_instance_valid(h.bar) or not is_instance_valid(b.node):
			continue
		if h.seen != cam.global_basis: # (only as the view turns)
			h.seen = cam.global_basis
			var top := 0.0
			var near := 0.0
			for c in h.tops:
				top = maxf(top, c.dot(up))
			for c in h.box:
				near = maxf(near, c.dot(eye))
			h.lift = up * (top + BAR_LIFT * CameraController.SPRITE_PIXEL) + eye * (near + 0.2)
		h.bar.global_position = b.node.global_position + h.lift
		h.bar.visible = (b.node as Node3D).is_visible_in_tree()


## Where `b`'s bar ends on top (a little over it; INF: it has none) - a tag
## over it hangs there.
func bar_top(b: PlacedBuilding) -> Vector3:
	var h: Harm = _hurt.get(b)
	if h == null or h.bar == null or not is_instance_valid(h.bar) or not h.bar.visible:
		return Vector3.INF
	var cam := get_viewport().get_camera_3d()
	return h.bar.global_position + cam.global_basis.y * (Villagers.BAR_H + 1.0) * CameraController.SPRITE_PIXEL if cam else Vector3.INF


## It gives a little under the blow (or the hammer).
func _shake(b: PlacedBuilding, h: Harm) -> void:
	var node := b.node
	if h.shake and h.shake.is_valid():
		h.shake.custom_step(10.0)
	var rest := node.scale
	node.scale = rest * Vector3(1.02, 0.965, 1.02)
	h.shake = node.create_tween()
	h.shake.tween_property(node, "scale", rest, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## A ram's blow: the whole building leans away from it and comes back.
const SHOVE := 0.05
func _shove(b: PlacedBuilding, h: Harm, from: Vector2) -> void:
	var node := b.node
	if h.shake and h.shake.is_valid():
		h.shake.custom_step(10.0)
	var rest := node.basis
	var dir := (Vector2(node.global_position.x, node.global_position.z) - from).normalized()
	var axis := Vector3(dir.y, 0.0, -dir.x)
	h.shake = node.create_tween()
	h.shake.tween_method(func(t: float) -> void:
		node.basis = Basis(axis, SHOVE * exp(-5.0 * t) * cos(t * 17.0)) * rest, 0.0, 0.9, 0.9)
	h.shake.tween_callback(func() -> void: node.basis = rest)
