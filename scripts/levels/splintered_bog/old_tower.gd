extends "res://scripts/core/land/huge_rock.gd"
## The Watchtower's old tower, the middle of that place: how it looks
## (old_tower_look.gd), something to climb - soldiers sent to guard it go in
## at its door and come out on the gallery (Spearmen, HugeRock.inside) - and,
## once the place is the player's and stands, its hall (open): beds, the
## helpers' base, the pile at its door, as the home village's clan hall.

const LOOK := preload("res://scripts/levels/splintered_bog/old_tower_look.gd")
## Turned so from the view: two of its sides show.
const YAW := deg_to_rad(30.0) - 0.5
## The ground it takes: free round its middle; how far its walls reach; and
## its outline with the side hall, the shed and the porch (its own metres).
const FREE := 5.2
const SOLID := 4.2
const OUTLINE := [[-4.0, -2.3], [4.7, -2.3], [4.7, 1.4], [1.3, 3.3], [-1.1, 3.3], [-4.0, 1.6]]

## Beds in it: more than a clan hall's (the user, 2026-12-21: it takes 8).
const TOWER_BEDS := 8

## What people call it, instead of a clan hall.
class Hall extends PlacedBuilding:
	func display_name() -> String:
		return "Old Tower"

var model: MeshInstance3D
## The beacon's place (world) and size.
var fire := Vector3.ZERO
var fire_size := 0.8
## Its PlacedBuilding, whether it is one of the place's buildings now or not.
var hall: PlacedBuilding


func raise(gen: LandGenerator, at: Vector2, parent: Node3D, wood: Material) -> void:
	title = "old tower"
	inside = true
	cell = gen.cell_at(at)
	pos = at
	var ground := gen.surface_at(at) - 0.08
	var made := LOOK.make(wood)
	var look: LOOK = made[1]
	model = made[0]
	model.name = "OldTower"
	model.transform = Transform3D(Basis(Vector3.UP, YAW), Vector3(at.x, ground, at.y))
	model.mesh.set_meta("footprint", Vector2(8.7, 7.7)) # (people come and go at its door)
	parent.add_child(model)
	fire = model.transform * look.fire
	fire_size = look.fire_size
	for q: Array in OUTLINE:
		var w := model.transform * Vector3(q[0], 0, q[1])
		footprint.append(Vector2(w.x, w.z))
	radius = SOLID + 0.9
	_pick(look.deck, parent)
	# In at the door, up the stairs, out on the gallery.
	for s: Vector2 in look.stands:
		var foot: Vector3 = model.transform * (look.door[0] as Vector3)
		foot.y = gen.surface_at(Vector2(foot.x, foot.z))
		ways.append(PackedVector3Array([foot, model.transform * (look.door[1] as Vector3),
			model.transform * Vector3(look.door[1].x, look.deck, 0.4), model.transform * Vector3(s.x, look.deck, s.y)]))
	var smoke := ForgeFire.smoke_column(0.7, 12)
	smoke.position = look.chimney
	model.add_child(smoke)
	hall = Hall.new("clan_hall", cell, model, AABB(Vector3(-4.1, 0, -2.5), Vector3(9.0, 12.5, 6.0)), footprint)
	hall.unbreakable = true
	hall.own_beds = TOWER_BEDS


## What a click meets: a plain block, not drawn.
func _pick(deck: float, parent: Node3D) -> void:
	node = MeshInstance3D.new()
	node.name = "TowerPick"
	var box := BoxMesh.new()
	box.size = Vector3(4.2, deck + 2.6, 4.2)
	var st := SurfaceTool.new()
	st.append_from(box, 0, Transform3D(Basis(Vector3.UP, YAW), Vector3(0, box.size.y * 0.5, 0)))
	node.mesh = st.commit()
	node.position = model.position
	node.layers = 0
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	_tris = node.mesh.generate_triangle_mesh()


## From now on it is the hall of place `pl` (Village.places), which may have
## joined already. (Not listed in its cell's `buildings`: it stands on none of
## its spots, and would take one from the huts.)
func open(land: Land, pl: Dictionary) -> void:
	if (pl.buildings as Array).has(hall) or land.village().buildings.has(hall):
		return
	if not pl.joined:
		pl.buildings.append(hall)
		return
	for t in land.settlements:
		if t.title == pl.title:
			hall.town = t.id
			land.village().buildings.append(hall)
			t.villagers.add_building(hall)
