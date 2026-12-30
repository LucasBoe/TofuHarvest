extends Node
## The stone towers (Buildings "stone_tower") as something to climb: once one
## stands, soldiers sent to it go in at its door and come out on top, two of
## them (Spearmen, HugeRock.inside), and archers up there shoot what they can
## reach (Spearmen._from_above). Beasts can't harm it (PlacedBuilding.unbreakable;
## the user, 2026-12-21). On every map (Chapter1).

const ROCK := preload("res://scripts/core/land/huge_rock.gd")
const KIND := "stone_tower"
## The lookout: a ladder up the outside, room for one (Lookouts).
const LADDER := "lookout"
## How often it looks for towers finished, broken or gone (s).
const EVERY := 0.5

var map: Land
## PlacedBuilding -> its climb (HugeRock); and the ways it had while whole.
var _climbs := {}
var _ways := {}
var _t := 0.0


func setup(p_map: Land) -> void:
	map = p_map


func _process(delta: float) -> void:
	_t -= delta
	if map == null or _t > 0.0:
		return
	_t = EVERY
	var standing := {}
	for t in map.settlements:
		var sites := t.construction.sites() if t.construction else []
		for b in t.buildings():
			if b.def_id in [KIND, LADDER] and is_instance_valid(b.node) and not sites.has(b):
				standing[b] = true
				if b.def_id == KIND:
					b.unbreakable = true # (the user, 2026-12-21: no Badgehorn harms it)
	for b: PlacedBuilding in _climbs.keys():
		if not standing.has(b):
			_drop(b)
	for b: PlacedBuilding in standing:
		if not _climbs.has(b):
			_add(b)
		var c: ROCK = _climbs[b]
		var work := map.town_of(b).construction
		var broken := (map.damage != null and map.damage.broken(b)) \
			or (work != null and work.coming_down(b)) # (nobody up there while it is taken down)
		if broken and not c.ways.is_empty():
			c.ways.clear()
		elif not broken and c.ways.is_empty():
			c.ways.assign(_ways[b])


## What there is to climb at `b` (null: nothing), whose it is, and the
## lookouts'.
func climb_of(b: PlacedBuilding) -> ROCK:
	return _climbs.get(b)


func building_of(c: ROCK) -> PlacedBuilding:
	return _climbs.find_key(c)


func ladders() -> Array:
	return _climbs.values().filter(func(c: ROCK) -> bool: return c.ladder)


func _add(b: PlacedBuilding) -> void:
	var mi := b.node as MeshInstance3D
	var mesh: Mesh = mi.mesh if mi else null
	var xf := b.node.global_transform
	var deck := float(mesh.get_meta("deck", 2.4)) if mesh else 2.4
	var door: Vector3 = mesh.get_meta("door", Vector3(0, 0, 0.5)) if mesh else Vector3(0, 0, 0.5)
	var stands: PackedVector2Array = mesh.get_meta("stands", PackedVector2Array([Vector2(-0.2, 0.1), Vector2(0.2, 0.1)])) if mesh else PackedVector2Array()
	var c := ROCK.new()
	c.ladder = b.def_id == LADDER
	c.title = "lookout" if c.ladder else "stone tower"
	c.inside = not c.ladder
	c.cell = b.cell_id
	c.pos = Vector2(xf.origin.x, xf.origin.z)
	c.footprint = b.footprint
	for p in b.footprint:
		c.radius = maxf(c.radius, p.distance_to(c.pos))
	c.radius += 0.9
	var gen := map.generator
	if c.ladder:
		var up: PackedVector3Array = xf * (mesh.get_meta("ladder", PackedVector3Array([Vector3(0, 0, 0.9), Vector3(0, 3.1, 0)])) as PackedVector3Array)
		up[0].y = gen.surface_at(Vector2(up[0].x, up[0].z))
		deck = (mesh.get_aabb().end.y if mesh else 3.5) - 0.7
		c.ways.append(up)
		c.last_way = up
		stands.clear()
	for s in stands:
		var foot := xf * (door + Vector3(0, 0, 0.15))
		foot.y = gen.surface_at(Vector2(foot.x, foot.z))
		c.ways.append(PackedVector3Array([foot, xf * Vector3(door.x, 0.02, door.z - 0.2),
			xf * Vector3(door.x, deck, 0.0), xf * Vector3(s.x, deck, s.y)]))
	_ways[b] = c.ways.duplicate()
	# What a click meets: a plain box round it, not drawn (HugeRock.ray_distance).
	var pick := MeshInstance3D.new()
	pick.name = "StoneTowerPick"
	var box := BoxMesh.new()
	var top := (xf * Vector3(0, deck + 0.7, 0)).y - xf.origin.y
	var w := (xf.basis * Vector3(0.9, 0, 0)).length()
	box.size = Vector3(w, top, w)
	var st := SurfaceTool.new()
	st.append_from(box, 0, Transform3D(Basis(Vector3.UP, xf.basis.get_euler().y), Vector3(0, top * 0.5, 0)))
	pick.mesh = st.commit()
	pick.position = xf.origin
	pick.layers = 0
	pick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pick)
	c.node = pick
	c._tris = pick.mesh.generate_triangle_mesh()
	_climbs[b] = c
	gen.rocks.append(c)


## Gone (pulled down, or its place lost): nobody climbs it any more.
func _drop(b: PlacedBuilding) -> void:
	var c: ROCK = _climbs[b]
	c.ways.clear()
	map.generator.rocks.erase(c)
	if is_instance_valid(c.node):
		c.node.queue_free()
	_climbs.erase(b)
	_ways.erase(b)
