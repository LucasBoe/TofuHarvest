@tool
class_name WallIvy
extends LevelProp
## Creeper climbing a wall: leaf cards (the trees' leaf atlas, autumn red)
## laid flat on the wall's face along a few vines growing up from the foot,
## thinning out as they climb. Faces local +z: place it on the wall face,
## its foot on the ground. Not solid.

## The patch's spread (x) and how high it climbs (y).
@export var size := Vector2(4, 7):
	set(v):
		size = v
		queue_rebuild()
@export_range(1, 8) var vines := 3:
	set(v):
		vines = v
		queue_rebuild()
@export_range(2, 30) var cards_per_vine := 6:
	set(v):
		cards_per_vine = v
		queue_rebuild()
@export_range(0.0, 1.0) var hue := 0.6:
	set(v):
		hue = v
		queue_rebuild()
@export_range(0.0, 1.0) var greenness := 0.15:
	set(v):
		greenness = v
		queue_rebuild()
@export var crimson := true:
	set(v):
		crimson = v
		queue_rebuild()
@export var ivy_seed := 1:
	set(v):
		ivy_seed = v
		queue_rebuild()


func _ready() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	super._ready()


func _material() -> Material:
	return LevelMaterials.leaves()


func _build(k: MeshKit) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = ivy_seed
	var card := AutumnTree.CARD
	var half := card * 0.5
	var n := 0
	for v in vines:
		# Each vine wanders up from the foot, leaning a little.
		var x := rng.randf_range(-0.5, 0.5) * maxf(size.x - card, 0.0)
		var drift := rng.randf_range(-0.35, 0.35)
		var reach := size.y * rng.randf_range(0.55, 1.0)
		for j in cards_per_vine:
			var t := float(j) / maxf(cards_per_vine - 1, 1)
			var y := half * 0.7 + t * maxf(reach - card * 0.85, 0.0)
			x = clampf(x + drift * card * 0.4 + rng.randf_range(-0.4, 0.4), -size.x * 0.5 + half * 0.6, size.x * 0.5 - half * 0.6)
			var p := Vector3(x, y, 0.05 + n * 0.006)
			n += 1
			# Quarter turns and flips only: the pixels stay on the grid.
			var r := TreeCards._tile_uv(rng.randi() % TreeCards.PER_ROW)
			var uvs: Array[Vector2] = [Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.end.y),
				Vector2(r.end.x, r.position.y), r.position]
			var turn := rng.randi() % 4
			for q in turn:
				uvs = [uvs[1], uvs[2], uvs[3], uvs[0]]
			if rng.randf() < 0.5:
				uvs = [uvs[1], uvs[0], uvs[3], uvs[2]]
			var s := half # (full size: the leaf pixels stay one texel)
			var corners: Array[Vector3] = [p + Vector3(-s, -s, 0), p + Vector3(s, -s, 0),
				p + Vector3(s, s, 0), p + Vector3(-s, s, 0)]
			var nrm: Array[Vector3] = []
			for c in corners:
				nrm.append((Vector3(0, 0.45, 1) + (c - p) * Vector3(0.25, 0.25, 0)).normalized())
			var g := 1.0 if rng.randf() < greenness else 0.0
			k.tint = Color(clampf(hue + rng.randf_range(-0.3, 0.3), 0.0, 1.0), g, 1 if crimson and rng.randf() < 0.75 else 0)
			k.card(corners, uvs, nrm, 0)
