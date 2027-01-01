class_name QuarryDig
extends Node3D
## The pit of a quarry while it is worked on (the user, 2027-01-01: "can we have
## dig phases for the quarry?"): a small hole opens with the first load built in,
## widens, and the floor sinks step by step, ledge after ledge coming out, as far as the
## work has come (the site's `build_progress`); taken down, it fills up again the
## same way. Child of the building's node; once that stands, its own mesh has
## the pit, and this shows nothing. Nothing of it is saved.

const STEPS := 12
## Dug to the floor by this share of the building work.
const DUG_BY := 0.85

var _village: Node3D ## (the Village)
## The site it began as (null: it stood already).
var _site: PlacedBuilding
var _rim: PackedFloat32Array
## The building's mesh as it stands, and the one without a pit shown meanwhile.
var _whole: Mesh
var _bare: ArrayMesh
var _step := -1
var _pit := MeshInstance3D.new()
var _dust := MeshInstance3D.new()
## The ground's shadow over it (Village._contact_shadow), till the building has its own.
var _shade: MeshInstance3D


## On `node`, a quarry that stands, or the site `b` of one.
static func raise(node: MeshInstance3D, village: Node3D, b: PlacedBuilding = null) -> void:
	if node.has_meta("dig"):
		return
	var d := QuarryDig.new()
	d.name = "Dig"
	d._village = village
	d._site = b
	d._rim = node.mesh.get_meta("rim") if node.mesh.has_meta("rim") else village.call("pit_rim", node, "quarry")
	node.add_child(d)
	node.set_meta("dig", d)


func _ready() -> void:
	add_child(_pit)
	add_child(_dust)
	_process(0.0)


func _process(_delta: float) -> void:
	var node := get_parent() as MeshInstance3D
	visible = node.material_override != null
	if not visible:
		if _step >= 0:
			_step = -1
			_unshade()
			if node.mesh == _bare and _whole != null:
				node.mesh = _whole
		return
	if _bare == null:
		_bare = BuildingGen.quarry_site(_rim)
		_dust.material_override = BuildingGen.site_material()
		_dust.mesh = _village.call("_drape", _bare.get_meta("parts"), node.transform)
	if node.mesh != _bare:
		_whole = node.mesh
		node.mesh = _bare
	var done: Variant = node.get_instance_shader_parameter("build_progress")
	var step := ceili(clampf((float(done) if done != null else 0.0) / DUG_BY, 0.0, 1.0) * STEPS - 0.001)
	if step == _step:
		return
	_step = step
	_pit.visible = step > 0
	var stands := node.has_meta("attached_part") # (its own dust and shadow)
	var share := float(step) / STEPS
	_dust.visible = step > 0 and not stands
	_dust.set_instance_shader_parameter("build_progress", clampf((share - 0.3) / 0.6, 0.0, 1.0))
	if step > 0:
		_pit.mesh = BuildingGen.quarry_pit(_rim, share)
	if stands:
		_unshade()
	else:
		if _shade == null:
			_village.call("_contact_shadow", node)
			_shade = node.get_child(node.get_child_count() - 1)
		_shade.transparency = 1.0 - share
	_village.call("open_pit", node, "quarry", step > 0, _site, BuildingGen.pit_open(share))


func _unshade() -> void:
	if is_instance_valid(_shade):
		_shade.queue_free()
	_shade = null
