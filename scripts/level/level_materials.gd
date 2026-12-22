class_name LevelMaterials
## Shared materials for hand-built levels' props: one material per kind, so
## every prop is one draw call and per-frame values (the x-ray hole) are set
## once for all of them.

const STONE := preload("res://shaders/level_stone.gdshader")
const LEAVES := preload("res://shaders/autumn_leaves.gdshader")

static var _stone: ShaderMaterial
static var _leaves: ShaderMaterial
static var _cutaway_stone: ShaderMaterial
static var _cutaway_leaves: ShaderMaterial
static var _painted_leaves: Array[Dictionary] = [{}, {}]


## Fade per instance only when a cutaway zone owns this prop or its parent.
## The Compatibility renderer reserves instance uniform storage per mesh.
static func uses_cutaway(node: Node) -> bool:
	var current := node
	while current != null:
		for group in current.get_groups():
			if String(group).begins_with("cutaway_"):
				return true
		current = current.get_parent()
	return false


## Stonework (StonePillar, StoneWall, GothicPortal, RuneDais' sides, ...):
## the material id in the mesh color's alpha (MeshKit.MAT_*).
static func stone(cutaway := false) -> ShaderMaterial:
	if cutaway:
		if _cutaway_stone == null:
			_cutaway_stone = _with_cutaway(STONE)
		return _cutaway_stone
	if _stone == null:
		_stone = ShaderMaterial.new()
		_stone.shader = STONE
	return _stone


## Autumn crowns and bark (AutumnTree): leaf cards cut out of the world's
## leaf atlas (TreeCards), recolored.
static func leaves(cutaway := false) -> ShaderMaterial:
	if cutaway:
		if _cutaway_leaves == null:
			_cutaway_leaves = _with_cutaway(LEAVES)
			_cutaway_leaves.set_shader_parameter("atlas", TreeCards._atlas())
		return _cutaway_leaves
	if _leaves == null:
		_leaves = ShaderMaterial.new()
		_leaves.shader = LEAVES
		_leaves.set_shader_parameter("atlas", TreeCards._atlas())
	return _leaves


## Hand-painted ivy shares the leaf lighting and cutaway, with its own image.
static func painted_leaves(art: Texture2D, cutaway: bool) -> ShaderMaterial:
	var variants := _painted_leaves[int(cutaway)]
	if not variants.has(art):
		var material := leaves(cutaway).duplicate() as ShaderMaterial
		material.set_shader_parameter("is_painted", true)
		material.set_shader_parameter("painted_art", art)
		variants[art] = material
	return variants[art]


static func _with_cutaway(base: Shader) -> ShaderMaterial:
	var shader := Shader.new()
	shader.resource_name = base.resource_path.get_file().get_basename()
	shader.code = "#define LEVEL_FADE_CUTAWAY\n" + base.code
	var material := ShaderMaterial.new()
	material.shader = shader
	return material


## Walls and pillars between the camera and `focus` (the player) get a
## dithered hole around him. `cam` is the camera that renders the image: the
## shaders tell its view from the lights' shadow views by its direction.
static func update_xray(focus: Vector3, cam: Camera3D) -> void:
	var materials: Array[ShaderMaterial] = [_stone, _leaves, _cutaway_stone, _cutaway_leaves]
	for variants in _painted_leaves:
		materials.append_array(variants.values())
	for m in materials:
		if m == null:
			continue
		m.set_shader_parameter("focus", focus)
		if cam:
			m.set_shader_parameter("view_back", cam.global_basis.z.normalized())
