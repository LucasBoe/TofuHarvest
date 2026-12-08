class_name CutawayZones
extends Node
## Interiors seen from above: while the player is inside a zone, the nodes
## in its group (&"cutaway_<zone name>") - a hall's roof and outer walls,
## tall things between the camera and the room - dissolve in the camera's
## view (the level shaders' per-instance `cutaway`, dithered) and then drop
## out of it (shadows only: the room stays in their shade). When he leaves,
## they come back. A node may belong to several zones' groups.

## Zone name -> where it is (world x, z): a Rect2, an Array of Rect2 (a
## room that isn't one rectangle), or a Dictionary {"rects": [Rect2...],
## "min_y": float, "max_y": float} - only while the player's height is in
## that range (a pit under a floor, a gallery over a hall).
@export var zones: Dictionary = {}
@export var fade_time := 0.35

var _level: Level
var _amount := {}   # Node -> 0 (whole) .. 1 (cut away)
var _parts := {}    # Node -> Array[GeometryInstance3D]


func _ready() -> void:
	var n := get_parent()
	while n and not n is Level:
		n = n.get_parent()
	_level = n as Level


## Whether the player is inside the zone `zone_name` now.
func is_inside(zone_name: String) -> bool:
	var p: Node3D = _level.player if _level else null
	return p != null and contains(zone_name, p.global_position)


## Whether world point `at` is in the zone (anyone's place, not just the
## player's).
func contains(zone_name: String, at: Vector3) -> bool:
	if not zones.has(zone_name):
		return false
	var z: Variant = zones[zone_name]
	var rects: Array = [z] if z is Rect2 else (z as Array if z is Array else (z as Dictionary).get("rects", []))
	if z is Dictionary:
		if at.y < float(z.get("min_y", -INF)) or at.y > float(z.get("max_y", INF)):
			return false
	var flat := Vector2(at.x, at.z)
	for r: Rect2 in rects:
		if r.has_point(flat):
			return true
	return false


func _process(delta: float) -> void:
	if _level == null or _level.player == null:
		return
	var want := {}
	for zone_name: String in zones:
		var inside := is_inside(zone_name)
		for node in get_tree().get_nodes_in_group(StringName("cutaway_" + zone_name)):
			want[node] = want.get(node, false) or inside
	for node: Node in want:
		var target := 1.0 if want[node] else 0.0
		var a: float = _amount.get(node, 0.0)
		if is_equal_approx(a, target):
			continue
		a = move_toward(a, target, delta / fade_time)
		_amount[node] = a
		_apply(node, a)


func _apply(node: Node, a: float) -> void:
	if not _parts.has(node):
		var list: Array[GeometryInstance3D] = []
		_collect(node, list)
		for g in list:
			g.set_meta(&"cutaway_shadow", g.cast_shadow)
		_parts[node] = list
	for g: GeometryInstance3D in _parts[node]:
		if not is_instance_valid(g):
			continue
		if a >= 1.0:
			if g.get_meta(&"cutaway_shadow") != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			else:
				g.visible = false
		else:
			g.cast_shadow = g.get_meta(&"cutaway_shadow")
			g.visible = true
			if g is MeshInstance3D:
				g.set_instance_shader_parameter(&"cutaway", a)


func _collect(n: Node, out: Array[GeometryInstance3D]) -> void:
	if n is GeometryInstance3D:
		out.append(n)
	for c in n.get_children():
		_collect(c, out)
