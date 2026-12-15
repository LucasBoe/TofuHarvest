@tool
class_name BuildingModel
extends MeshInstance3D
## A procedural building (BuildingGen) as a scene node: it builds its model in
## the editor too, at the size it has in the village, so the buildings can be
## looked at - and tweaked - in scenes (scenes/buildings/). Its look comes
## from the building type's style (res://buildings/<kind>.tres, shown below as
## `style`): change values there and the model rebuilds. The game itself
## places buildings through Village, not through these nodes.

## BuildingGen key (kind / variant): huts 0-1 stand on the ground, 2-3 on stilts.
@export_enum("clan_hall", "hut/0", "hut/1", "hut/2", "hut/3", "reedcamp", "farm", "gatherers",
		"fishers", "woodcamp", "digpit", "storage", "food_storage", "training_camp", "carpenter", "quarry",
		"boatyard") var kind: String = "hut/0":
	set(v):
		kind = v
		style = BuildingGen.style(v)
		_build()
## The building type's tweakable style (shared by every building of the type,
## in the game too): sizes, roof, size in the village, turn, deco pool.
@export var style: Resource
## Show the parts fixed to the building (awnings, pools under stilts, the
## digpit's winch ...) instead of its base shape.
@export var attached := false:
	set(v):
		attached = v
		_build()
## Show this free-standing deco item instead (BuildingGen.ITEMS).
@export_enum("none", "bell_tower", "barrel", "barrels", "bucket", "firewood", "log_pyramid", "hide_rack",
		"reed_stack", "sacks", "haystack", "garden", "baskets_produce", "drying_rack", "basket_berries",
		"basket_mushrooms", "basket_roots", "basket_fish", "fish_rack", "net_rack", "chopping_block",
		"sawhorse", "tarp", "spoil_heap", "shade", "barrow", "shovels", "stones") var item: String = "none":
	set(v):
		item = v
		_build()
## Preview: the building's deco pool (its style's deco entries) in a row in
## front of it - in the village these are placed wherever a cell has room.
@export var show_pool := false:
	set(v):
		show_pool = v
		_build()
## Builds the model again from building_gen.gd (models are cached per session).
@export_tool_button("Rebuild", "Reload") var rebuild := _rebuild

var _seen := ""
var _poll := 0.0


func _ready() -> void:
	if style == null:
		style = BuildingGen.style(kind)
	set_process(Engine.is_editor_hint())
	_build()


## In the editor: rebuild when the style changes (inspector edits).
func _process(delta: float) -> void:
	_poll -= delta
	if _poll > 0.0 or style == null or not style.has_method("signature"):
		return
	_poll = 0.25
	var sig: String = style.signature()
	if sig != _seen:
		var first := _seen == ""
		_seen = sig
		if not first:
			_rebuild()


func _rebuild() -> void:
	BuildingGen.clear_cache()
	_build()


func _build() -> void:
	var id := kind.split("/")[0]
	var is_item := item != "none" and item != ""
	if is_item:
		mesh = BuildingGen.item(item)
	else:
		mesh = BuildingGen.attached(kind) if attached else BuildingGen.mesh(kind)
	var st: Resource = BuildingGen.style(id)
	var s: float = float(st.scale) if st and not is_item else 1.0
	scale = Vector3.ONE * LandSettings.new().cell_size / 6.0 * Village.SCALE * s
	for c in get_children(true):
		if c.has_meta("pool_preview"):
			c.queue_free()
	if not show_pool or is_item or st == null:
		return
	var keys: Array[String] = []
	for e: Resource in st.deco:
		if e and not keys.has(e.item):
			keys.append(e.item)
	var depth: float = (BuildingGen.mesh(kind).get_meta("footprint", Vector2.ONE) as Vector2).y
	var x := 0.0
	var row: Array[MeshInstance3D] = []
	for k in keys:
		var mi := MeshInstance3D.new()
		mi.mesh = BuildingGen.item(k)
		mi.set_meta("pool_preview", true)
		var w: float = (mi.mesh.get_meta("footprint", Vector2.ONE) as Vector2).x
		mi.position = Vector3(x + w * 0.5, 0, depth * 0.5 + 0.7)
		x += w + 0.25
		row.append(mi)
	for mi in row:
		mi.position.x -= (x - 0.25) * 0.5
		add_child(mi, false, Node.INTERNAL_MODE_BACK)
