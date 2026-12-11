@tool
class_name WallBanner
extends LevelProp
## A cloth banner hanging from a bronze rod on a wall face: the cloth is a
## pixel-art texture at the world's sprite scale (1 px = 1 world texel),
## the rod and its brackets are stone-shader bronze. Faces local +z; the
## node is the rod's middle. With a `pole` it stands free: the rod is a
## crossbar on a bronze pole that tall (down to the node's ground).

@export var art: Texture2D = preload("res://sprites/level/banner.png"):
	set(v):
		art = v
		queue_rebuild()
@export var tint := Color.WHITE:
	set(v):
		tint = v
		queue_rebuild()
@export var pole := 0.0:
	set(v):
		pole = v
		queue_rebuild()
## How much light comes through the cloth from behind (0 none .. 1): out
## against a low sun a banner glows red instead of going black.
@export_range(0.0, 1.0) var backlit := 0.0:
	set(v):
		backlit = v
		queue_rebuild()


func _cloth_size() -> Vector2:
	if art == null:
		return Vector2.ONE
	return Vector2(art.get_width(), art.get_height()) * CameraController.SPRITE_PIXEL


func _build(k: MeshKit) -> void:
	k.tint = tint
	var s := _cloth_size()
	var half := s.x * 0.5 + 0.18
	k.xf = MeshKit.along(Vector3(-half, 0, 0.16), Vector3(half, 0, 0.16))
	k.prism(Vector3.ZERO, 0.045, 0.045, half * 2.0, 6, MeshKit.MAT_METAL)
	k.xf = Transform3D.IDENTITY
	for sx: float in [-1.0, 1.0]:
		k.prism(Vector3(sx * (half + 0.04), -0.06, 0.16), 0.07, 0.0, 0.2, 6, MeshKit.MAT_METAL, -1, false)
		k.box(Vector3(sx * (s.x * 0.5 + 0.08), 0, 0.08), Vector3(0.06, 0.06, 0.16), MeshKit.MAT_METAL)
	if pole > 0.0:
		k.prism(Vector3(0, -pole, 0.0), 0.12, 0.08, pole + 0.45, 6, MeshKit.MAT_METAL, -1, false)
		k.prism(Vector3(0, 0.45, 0.0), 0.11, 0.0, 0.4, 6, MeshKit.MAT_METAL, -1, false)
		k.prism(Vector3(0, -pole, 0.0), 0.3, 0.22, 0.2, 6, MeshKit.MAT_METAL)
		k.box(Vector3(0, 0, 0.08), Vector3(0.1, 0.1, 0.18), MeshKit.MAT_METAL)
	var cloth := get_node_or_null("Cloth") as MeshInstance3D
	if cloth == null:
		cloth = MeshInstance3D.new()
		cloth.name = "Cloth"
		add_child(cloth)
	var q := QuadMesh.new()
	q.size = s
	q.center_offset = Vector3(0, -s.y * 0.5 - 0.02, 0)
	cloth.mesh = q
	cloth.position = Vector3(0, 0, 0.12)
	var m := StandardMaterial3D.new()
	m.albedo_texture = art
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 1.0
	m.albedo_color = tint
	if backlit > 0.0:
		m.backlight_enabled = true
		m.backlight = Color(backlit, backlit * 0.9, backlit * 0.85)
	cloth.material_override = m


func add_to_ground(g: GridGround) -> void:
	if pole > 0.0:
		g.add_solid_circle(map_point(Vector3.ZERO), 0.3)
