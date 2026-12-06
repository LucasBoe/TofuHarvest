class_name LevelMaterials
## Shared materials for hand-built levels' props: one material per kind, so
## every prop is one draw call and per-frame values (the x-ray hole) are set
## once for all of them.

const STONE := preload("res://shaders/level_stone.gdshader")
const LEAVES := preload("res://shaders/autumn_leaves.gdshader")

static var _stone: ShaderMaterial
static var _leaves: ShaderMaterial


## Stonework (StonePillar, StoneWall, GothicPortal, RuneDais' sides, ...):
## the material id in the mesh color's alpha (MeshKit.MAT_*).
static func stone() -> ShaderMaterial:
	if _stone == null:
		_stone = ShaderMaterial.new()
		_stone.shader = STONE
	return _stone


## Autumn crowns and bark (AutumnTree): leaf cards cut out of the world's
## leaf atlas (TreeCards), recolored.
static func leaves() -> ShaderMaterial:
	if _leaves == null:
		_leaves = ShaderMaterial.new()
		_leaves.shader = LEAVES
		_leaves.set_shader_parameter("atlas", TreeCards._atlas())
	return _leaves


## Walls and pillars between the camera and `focus` (the player) get a
## dithered hole around him. `cam` is the camera that renders the image: the
## shaders tell its view from the lights' shadow views by its direction.
static func update_xray(focus: Vector3, cam: Camera3D) -> void:
	for m: ShaderMaterial in [stone(), leaves()]:
		m.set_shader_parameter("focus", focus)
		if cam:
			m.set_shader_parameter("view_back", cam.global_basis.z.normalized())
