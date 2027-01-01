class_name SawPlace
extends Node3D
## The place a sawing woodcamp saws at (Village.lay_saw), come to life: the
## planks set down before its pole lean on it as boards, one for every load a
## helper carries off - they come one by one and go as they are fetched -, and
## the saw leans on the trestle while no trunk is on it. Child of the pole's
## node ("saw_rack"); nothing of it is saved, the planks are Storage's.

const GEN := preload("res://scripts/core/village/woodcamp_gen.gd")
## Planks to a board, and how many lean there at most.
const PER_BOARD := Storage.HAUL_LOAD
const HOLDS := GEN.BOARDS * PER_BOARD
## Seconds from one board set up to the next.
const PACE := 0.35

var camp: PlacedBuilding
var folk: Villagers
## Where the planks are set down and taken (map space), the trestle's top
## (x: the way the boards go).
var spot := Vector2.ZERO
var top := Transform3D.IDENTITY
var _shown := -1
var _wait := 0.0
var _boards := MeshInstance3D.new()
var _saw := MeshInstance3D.new()


## The saw place of `b`, if it has been laid: made of its pole's node.
static func of(b: PlacedBuilding) -> SawPlace:
	if b == null or not is_instance_valid(b.node):
		return null
	var place: Variant = b.node.get_meta("saw_place") if b.node.has_meta("saw_place") else null
	return place if is_instance_valid(place) and not (place as Node).is_queued_for_deletion() else null


## The pole's node by `b` (null: nothing laid there yet).
static func rack_by(b: PlacedBuilding) -> MeshInstance3D:
	for it: Array in b.node.get_meta("deco", []):
		if is_instance_valid(it[0]) and (it[0] as Node).get_meta("item", "") == "saw_rack":
			return it[0]
	return null


func setup(b: PlacedBuilding, p_folk: Villagers) -> void:
	camp = b
	folk = p_folk
	var rack := rack_by(b)
	rack.add_child(self)
	b.node.set_meta("saw_place", self)
	var at := rack.global_transform
	var s := at * GEN.SPOT
	spot = Vector2(s.x, s.z)
	top = at * Transform3D(Basis.IDENTITY, GEN.TRESTLE)
	top.origin.y = folk.gen.surface_at(Vector2(top.origin.x, top.origin.z)) + GEN.TRESTLE.y * at.basis.get_scale().y
	add_child(_boards)
	_saw.mesh = folk.village._drape(BuildingGen.item("saw_idle"), rack.transform)
	add_child(_saw)
	folk.storage.racks[spot] = self
	folk.storage._dirty = true
	_show(_wanted()) # (a saved game's stand there already)


func _wanted() -> int:
	return mini(ceili(float(folk.storage.on_rack(spot)) / PER_BOARD), GEN.BOARDS)


func _process(delta: float) -> void:
	_saw.visible = not folk.logs.on_trestle(camp)
	_wait = maxf(_wait - delta, 0.0)
	var n := _wanted()
	if n < _shown:
		_show(n)
	elif n > _shown and _wait <= 0.0:
		_show(_shown + 1)
		_wait = PACE


func _show(n: int) -> void:
	if n == _shown:
		return
	_shown = n
	_boards.visible = n > 0
	if n > 0:
		_boards.mesh = folk.village._drape(BuildingGen.item("saw_boards%d" % n), (get_parent() as Node3D).transform)


## Where the boards are on the screen (window pixels, seen through `cam`).
func screen_box(cam: Camera3D) -> Rect2:
	if not _boards.visible or _boards.mesh == null:
		return Rect2()
	var box := _boards.get_aabb()
	var out := Rect2(cam.unproject_position(_boards.global_transform * box.position), Vector2.ZERO)
	for i in 8:
		out = out.expand(cam.unproject_position(_boards.global_transform * box.get_endpoint(i)))
	return out


func _exit_tree() -> void:
	if is_instance_valid(folk) and is_instance_valid(folk.storage) and folk.storage.racks.get(spot) == self:
		folk.storage.racks.erase(spot)
		folk.storage._dirty = true
