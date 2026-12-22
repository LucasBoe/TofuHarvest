class_name MapLook
extends RefCounted
## The one look every map shares: scenes/levels/map_environment.tres (the
## distance fog, ambient light, sky, tone mapping, contrast and saturation).
## Chapter I's scene uses it, so Sandbox and every map made from it (Aremol,
## Splintered Bog, the next ones) do too. A new map leaves its
## WorldEnvironment alone.
##
## A map may look different, for a good reason, written down: as the
## WorldEnvironment's metadata "look_exception" (the Prologue: its own lights
## and mood), or as a comment where code changes the look (the Bog's overcast
## sky in DayNightCycle). check() (from Level._ready) warns in debug builds
## about every value that differs from the shared look without such a reason.
##
## Not compared: what DayNightCycle sets every frame anyway (ambient and fog
## colour, ambient energy, the sky's colours down to the horizon).

const PATH := "res://scenes/levels/map_environment.tres"
## Metadata on the WorldEnvironment: why this level has its own look.
const EXCEPTION := &"look_exception"
const DRIVEN := ["ambient_light_color", "ambient_light_energy", "fog_light_color",
	"sky_top_color", "sky_horizon_color", "ground_horizon_color"]
const IGNORED := ["resource_local_to_scene", "resource_name", "resource_path",
	"resource_scene_unique_id", "script"]


## Warns if `level`'s environment differs from the shared look with no
## reason given. Call before anything changes the environment.
static func check(level: Node) -> void:
	if not OS.is_debug_build():
		return
	var found := level.find_children("*", "WorldEnvironment", true, false)
	if found.is_empty():
		return
	var we := found[0] as WorldEnvironment
	if we.environment == null or we.has_meta(EXCEPTION):
		return
	var shared := load(PATH) as Environment
	var diffs := PackedStringArray()
	_compare(shared, we.environment, "", diffs)
	var a: Material = shared.sky.sky_material if shared.sky else null
	var b: Material = we.environment.sky.sky_material if we.environment.sky else null
	_compare(a, b, "sky.", diffs)
	if diffs.is_empty():
		return
	push_warning("%s: its look differs from the shared map look (%s) in %s. Use the shared environment, or write the reason into the WorldEnvironment's \"%s\" metadata." % [
		level.scene_file_path, PATH, ", ".join(diffs), EXCEPTION])


static func _compare(a: Object, b: Object, prefix: String, diffs: PackedStringArray) -> void:
	if a == null and b == null:
		return
	if a == null or b == null or a.get_class() != b.get_class():
		diffs.append(prefix + "type")
		return
	for p in a.get_property_list():
		var key: String = p.name
		if not (p.usage & PROPERTY_USAGE_STORAGE) or key in DRIVEN or key in IGNORED:
			continue
		var va: Variant = a.get(key)
		var vb: Variant = b.get(key)
		if typeof(va) == TYPE_OBJECT or typeof(vb) == TYPE_OBJECT:
			continue # (the sky: compared on its own)
		if typeof(va) != typeof(vb) or not _same(va, vb):
			diffs.append("%s%s %s (shared %s)" % [prefix, key, _show(vb), _show(va)])


static func _show(v: Variant) -> String:
	return String.num(v, 3) if typeof(v) == TYPE_FLOAT else str(v)


static func _same(va: Variant, vb: Variant) -> bool:
	match typeof(va):
		TYPE_FLOAT:
			return is_equal_approx(va, vb)
		TYPE_COLOR, TYPE_VECTOR2, TYPE_VECTOR3, TYPE_VECTOR4:
			return va.is_equal_approx(vb)
	return va == vb
