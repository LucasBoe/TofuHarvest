class_name BuildSpots
extends Node3D
## Free building spots as fireflies: a small swarm over a soft pool of light
## on each spot, right where a building ordered on it will stand (a "peg" in
## the code's names, from the wooden pegs they were until the user's pick,
## 2026-12-30: "This should feel more organic!!" - "Fireflies!"). They
## show only while a building is being placed (Zones.placing, picked in the
## bar; the user, 2026-12-27) - on explored ground that takes it they rise
## out of the grass, elsewhere they stay down. The swarm a left click would
## take (the nearest in the cell under the cursor, `focus`) draws together
## and glows brighter; the building ordered there is built on it,
## and the site's flag grows out of it (Construction).
##
## While a story places its own building (Zones.story_building), only its
## pegs (Zones.story_spots) show - invalidate() after setting it. A story's
## extra pegs (Zones.extra_spots) show beside the usual ones.
##
## A spot is a slot (Village.free_slots) whose building still fits
## there exactly: a zoned cell's free slots of its type; an open cell's
## settlement slots, plus by the water (shore, swamp) its shore slots (the
## fishers hut needs one on the bank). The slow bank search runs a slice per
## frame (Village.slots_ready): a cell's pegs show once it is done, and what
## fits on each is asked of Zones.option_for (_offered) - one that doesn't fit
## exactly shifts a little (Village.fit_near). A spot with room for nothing
## but the shore's own buildings has blue ones (the shader's shore colors). Storage has no
## slot of its own: it goes on a peg
## too, or (cells without pegs, e.g. the hall) wherever it fits.

signal focus_changed

## A usual peg this near a story's own (Zones.story_anywhere) gives way to it.
const STORY_NEAR := 1.2
const SHADER := preload("res://shaders/spot_fireflies.gdshader")
## Flies over a spot, and how far its light reaches: the building's own size
## (_radius: half its footprint's side, times REACH), within RADIUS (m).
const FLIES := 10
const REACH := 0.62
const RADIUS := Vector2(1.3, 3.4)
## The site's flag starts this high as it grows out of the spot (m).
const FLAG_FROM := 0.55
## A story's extra peg (Zones.extra_spots: the bridge's, in the river) is
## this much bigger.
const EXTRA_SCALE := 1.6
## How fast they rise, sink and draw together (1/s, real time: also while
## paused).
const RISE_SPEED := 6.0
## Peg heights are worked out again once the cursor moved this far.
const MOVE_STEP := 0.4
## Time per frame for working out spots (ms).
const BUDGET_MS := 3.0
## The same while nobody waits for a peg (working ahead, for a minute or two
## after a map starts): every frame pays for it.
const AHEAD_MS := 1.0
## An open cell's shore slot this close to a settlement slot is left out.
const MERGE := 1.5
const NONE := Vector3.INF
## The building with the smallest footprint: where not even it fits (shifted
## too), a spot on the bank is the shore's own buildings' alone.
const SMALLEST := "training_camp"
## Its spots take long to find: worked out ahead (_warm_yards).
const YARD := "boatyard"

var zones: Zones
## Has this map position been seen? (unset: everything counts)
var explored: Callable
## The pegs show (a building is being placed; dev: --spots).
var show_all := false:
	set(v):
		if v != show_all:
			show_all = v
			_dirty = true
## None is the focus, e.g. while the cursor is over the HUD.
var suppressed := false:
	set(v):
		if v != suppressed:
			suppressed = v
			_dirty = true
## The peg a left click would take. NONE: none.
var focus := NONE

## Cursor on the ground (map position), or null.
var _cursor: Variant = null
var _drawn_at := Vector2.INF
## Cell id -> its free spots (PackedVector3Array of x, z, yaw).
var _spots := {}
## Whether a spot takes the building being placed (_takes), and which
## building that was asked for.
var _asked := {}
var _asked_for := ""
## Spot -> where the building being placed really stands if ordered there
## (stands_at; map position). Asked anew with _asked.
var _stands := {}
## Where the focus's swarm is.
var _focus_at := Vector2.INF
## Building -> {cell id: whether its ground takes it} - kept
## until the map changes (looking takes long, and pegs are gone through
## again each frame till all are up).
var _ground := {}
## Every cell, nearest the village first: worked out ahead a little each
## frame, so the pegs come up at once.
var _queue := PackedInt32Array()
var _queue_pos := 0
## The shore cells in range whose boatyard spots are still to be worked out
## ahead, and the range they were listed for.
var _yards := PackedInt32Array()
var _yards_for := ""
## Longest _process so far in µs (dev check: chapter_1.gd --spots).
var worst_us := 0
## Pegs up or on their way: spot (map position) -> [ground point (Vector3),
## height 0..1, target height 0..1, focus 0..1, a shore's own]. Gone once sunk.
var _pegs := {}
var _multi: MultiMeshInstance3D
var _mat: ShaderMaterial
## The shore's own spots (map position -> true).
var _shore := {}
## Building -> how far its spots' light reaches (_radius).
var _radii := {}
## The carpenters' range (BuildRange): its edge on the ground, the points
## it was drawn round (as text), and the points as worked out this frame.
var _range_node: MeshInstance3D
var _range_key := ""
var _range_at := PackedVector2Array()
var _range_frame := -1
var _moving := false
var _last_tick := 0
var _dirty := true


func setup(p_zones: Zones) -> void:
	zones = p_zones
	_add_slots_command()
	if _multi == null:
		_mat = ShaderMaterial.new()
		_mat.shader = SHADER
		_mat.render_priority = 2 # (over the range's edge)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = _swarm_mesh()
		_multi = MultiMeshInstance3D.new()
		_multi.name = "SpotFireflies"
		_multi.multimesh = mm
		_multi.material_override = _mat
		_multi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_multi)
		var range_mat := GridOverlay._flat_mat(Color.WHITE)
		range_mat.render_priority = 1
		_range_node = MeshInstance3D.new()
		_range_node.name = "BuildRange"
		_range_node.material_override = range_mat
		_range_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_range_node.visible = false
		add_child(_range_node)
	_range_key = ""
	_pegs.clear()
	_set_focus(NONE)
	_write()
	Village.warm_slot_models()
	invalidate()


## One spot's swarm: the pool of light (a unit square on the ground, grown a
## little past the radius for its ragged edge), then FLIES squares the shader
## puts in the air (UV: the corner, UV2.x: which fly, -1 the light).
static func _swarm_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for fly in range(-1, FLIES):
		for k: int in [0, 1, 2, 0, 2, 3]:
			var c: Vector2 = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)][k]
			st.set_uv(c)
			st.set_uv2(Vector2(fly, 0.0))
			st.add_vertex(Vector3(c.x, 0.0, c.y) * 1.45 if fly < 0 else Vector3.ZERO)
	var mesh := st.commit()
	mesh.custom_aabb = AABB(Vector3(-1.6, -1.0, -1.6), Vector3(3.2, 4.0, 3.2))
	return mesh


## How far the light of a spot for the building being placed reaches (m).
func _radius() -> float:
	var b := zones.placing if zones else ""
	if b == "" or not Buildings.DEFS.has(b):
		return RADIUS.x
	if not _radii.has(b):
		var side := sqrt(Village._footprint_area(b)) * zones.gen.settings.cell_size / 6.0 * Village.SCALE
		_radii[b] = clampf(side * REACH, RADIUS.x, RADIUS.y)
	return _radii[b]


## The map changed: work every cell's spots out again (cheap after the first
## time: Village caches the slots themselves).
func invalidate() -> void:
	_spots.clear()
	_shore.clear()
	_asked.clear()
	_stands.clear()
	_ground.clear()
	_dirty = true
	_queue = PackedInt32Array()
	_queue_pos = 0
	if zones == null or zones.gen == null or zones.village == null:
		return
	var gen := zones.gen
	var home := gen.cells[zones.village.hearth_cell].centroid if zones.village.hearth_cell >= 0 else Vector2.ZERO
	var ids: Array = []
	for c in gen.cells:
		if c.playable and not c.rim:
			ids.append(c.id)
	ids.sort_custom(func(a: int, b: int) -> bool:
		return gen.cells[a].centroid.distance_squared_to(home) < gen.cells[b].centroid.distance_squared_to(home))
	_queue = PackedInt32Array(ids)
	_yards_for = ""


## A site was laid out or removed in this cell: its spots change.
func invalidate_cell(id: int) -> void:
	_spots.erase(id)
	_yards_for = "" # (what is still right is at hand at once)
	_asked.clear() # (its neighbours' room too)
	_stands.clear()
	_dirty = true


## Another building is placed, or by others: what each peg takes is asked anew.
func invalidate_asked() -> void:
	_asked.clear()
	_stands.clear()
	_dirty = true


## The peg at `at` is used up (a building was ordered on it): gone at once,
## the site's flag grows there instead.
func consume(at: Vector3) -> void:
	if at == NONE:
		return
	# (Laying the site out may have cleared _stands: the focus's is kept.)
	_pegs.erase(_focus_at if focus == at else _stands.get(at, Vector2(at.x, at.y)))
	if focus == at:
		_set_focus(NONE)
	_write()


## The cursor's ground point (Vector3) or null (off the ground / hidden).
func set_cursor(hit: Variant) -> void:
	if hit == null:
		if _cursor != null:
			_cursor = null
			_dirty = true
		return
	var h := hit as Vector3
	_cursor = Vector2(h.x, h.z)
	if (_cursor as Vector2).distance_to(_drawn_at) > MOVE_STEP:
		_dirty = true


## The cell's free spots (Vector3(x, z, yaw)), empty if nothing fits there.
## Worked out to the end now if they are not ready (see _ready_in_time).
func free_spots(id: int) -> PackedVector3Array:
	if not _spots.has(id):
		_spots[id] = _work_out(id)
	return _spots[id]


## The peg a left click at map position p takes: the nearest seen spot in
## the cell there (NONE if it has none). `deadline` (Time.get_ticks_usec,
## 0: none): NONE as well if the cell's spots are not ready by then.
func spot_near(p: Vector2, deadline := 0) -> Vector3:
	if zones == null or zones.gen == null:
		return NONE
	var id := zones.gen.cell_at(p)
	if id < 0:
		return NONE
	if deadline > 0 and not _ready_in_time(id, deadline):
		return NONE
	var best := NONE
	var best_d := INF
	for s: Vector3 in free_spots(id):
		var sp := Vector2(s.x, s.y)
		if explored.is_valid() and not explored.call(sp):
			continue
		if not _offered(id, s, deadline):
			continue
		var d := stands_at(id, s).distance_squared_to(p)
		if d < best_d:
			best_d = d
			best = s
	return best


## Whether the peg `s` (in cell `id`) is offered now: it takes the building
## being placed (with none, dev: any). What is quick to tell comes first
## (its ground, the range), then Zones.option_for - remembered (_asked).
## `deadline` (Time.get_ticks_usec, 0: none): null if not worked out by then.
func _offered(id: int, s: Vector3, deadline := 0) -> Variant:
	var b := zones.placing
	if b != _asked_for:
		_asked_for = b
		_asked.clear()
		_stands.clear()
	if b == "":
		return true
	if zones.extra_at(s) != "":
		return zones.extra_at(s) == b
	if Zones.is_palisade(b):
		return false # (round a whole cell: no peg)
	if _asked.has(s):
		return _asked[s]
	if not zones.is_story_spot(s):
		if not _ground_takes(id, b):
			return false
		if BuildRange.binds(b):
			var r := BuildRange.radius(zones)
			var p := Vector2(s.x, s.y)
			if not Array(_range_points()).any(func(a: Vector2) -> bool: return a.distance_to(p) <= r):
				_asked[s] = false
				return false
	if deadline > 0 and (Time.get_ticks_usec() > deadline \
			or (b == YARD and not zones.village.yard_ready(zones.gen.cells[id], s, deadline))):
		return null
	_asked[s] = bool(zones.option_for(id, b, s).ok)
	if _asked[s] and not Village.shifts(b):
		# (Two spots the shore's own search sends to the same place: one swarm.)
		var here := stands_at(id, s)
		for o: Vector3 in _asked:
			if o != s and _asked[o] and _stands.has(o) and here.distance_to(_stands[o]) < MERGE:
				_asked[s] = false
				break
	return _asked[s]


## Where the building being placed stands if ordered on spot `s` of cell `id`:
## the sawmill, the boatyard and the fishers' hut look for their place on the
## bank by themselves, metres off it, others shift to fit (the user, 2026-12-30:
## "for the sawmill the firefly marked spots differ from the actual building
## location").
func stands_at(id: int, s: Vector3) -> Vector2:
	if s == NONE:
		return Vector2.INF
	var b := zones.placing
	if b == "" or Buildings.is_wild(b) or Zones.is_palisade(b) or zones.extra_at(s) != "" or zones.is_story_spot(s):
		return Vector2(s.x, s.y)
	if not _stands.has(s):
		var at := Vector2(s.x, s.y)
		var near := zones.village.fit_near(id, b, s)
		var foot := zones.village.site_footprint(id, b, near) if near != Vector3.INF else PackedVector2Array()
		if not foot.is_empty():
			at = Vector2.ZERO
			for q in foot:
				at += q / foot.size()
		_stands[s] = at
	return _stands[s]


## The points the range shown (and the pegs offered) is measured from: the
## placed building's (BuildRange.anchors), else the workshops' - with no
## workshop yet, the village's fire (the first one can go there).
## Worked out once a frame.
func _range_points() -> PackedVector2Array:
	var frame := Engine.get_process_frames()
	if frame != _range_frame:
		_range_frame = frame
		var b := zones.placing
		_range_at = BuildRange.all_anchors(zones, b)
	return _range_at


## The range's edge on the ground (BuildRange.mesh) while building is in
## hand - redrawn
## when a workshop comes or goes.
func _show_range() -> void:
	var on := zones != null and zones.gen != null and zones.village != null and show_all \
			and (BuildRange.binds(zones.placing) or Zones.is_palisade(zones.placing))
	if on:
		var pts := _range_points()
		var key := str(pts)
		if key != _range_key:
			_range_key = key
			_range_node.mesh = BuildRange.mesh(zones, pts)
	_range_node.visible = on and _range_node.mesh != null


## Same rules as Zones.options (only the slot types in question are
## searched). `deadline` (Time.get_ticks_usec, 0: none): null if the slots
## are not worked out by then (Village.slots_ready - the bank search
## for the fishers hut takes a few hundred ms; it goes on next call).
func _work_out(id: int, deadline := 0) -> Variant:
	var got: Variant = _work_out_story(id, deadline)
	if got == null or zones.extra_spots.is_empty():
		return got
	# A story's extra pegs (Zones.extra_spots) in this cell, beside the rest.
	var out: PackedVector3Array = (got as PackedVector3Array).duplicate()
	for s: Vector3 in zones.extra_spots:
		if zones.gen.cell_at(Vector2(s.x, s.y)) == id:
			out.append(s)
	return out


func _work_out_story(id: int, deadline := 0) -> Variant:
	if zones.story_building == "" or zones.story_spots.is_empty():
		return _work_out_rules(id, deadline)
	# A story's order (Zones.story_spots): its own pegs - only those, or
	# (Zones.story_anywhere) the usual ones as well.
	var mine := PackedVector3Array()
	for s: Vector3 in zones.story_spots:
		if zones.gen.cell_at(Vector2(s.x, s.y)) == id:
			mine.append(s)
	if not zones.story_anywhere:
		return mine
	var rest: Variant = _work_out_rules(id, deadline)
	if rest == null:
		return null
	var out := mine.duplicate()
	for s: Vector3 in rest:
		if not Array(mine).any(func(m: Vector3) -> bool: return Vector2(m.x, m.y).distance_to(Vector2(s.x, s.y)) < STORY_NEAR):
			out.append(s)
	return out


func _work_out_rules(id: int, deadline := 0) -> Variant:
	var none := PackedVector3Array()
	var c := zones.gen.cells[id]
	var v := zones.village
	if not c.playable or c.rim or c.terrain == Cell.Terrain.LAKE \
			or v.foreign(id) or id == v.hearth_cell or c.kept:
		return none
	var used := v.slots_used(c) # (a field on part of it too)
	if c.cell_type != Buildings.CellType.NONE:
		if Buildings.slots(c.cell_type) == 0:
			return none
		if not v.slots_ready(c, c.cell_type, deadline):
			return null
		if used >= v.slot_capacity(c, c.cell_type):
			return none
		var free := v.free_slots(c, c.cell_type)
		if c.cell_type != Buildings.CellType.SHORE:
			return free
		for s: Vector3 in free:
			_shore[Vector2(s.x, s.y)] = true
		return free
	# Open cell: settlement slots (gatherers fit anywhere), and by the water
	# the shore slots too - the fishers hut needs one on the bank, the reed
	# camp one by the reeds.
	var tags := zones._terrain_tags(c)
	var shore := tags.has("shore") or tags.has("swamp")
	if not v.slots_ready(c, Buildings.CellType.SETTLEMENT, deadline) \
			or (shore and not v.slots_ready(c, Buildings.CellType.SHORE, deadline)):
		return null
	var out := v.free_slots(c, Buildings.CellType.SETTLEMENT)
	if shore:
		for s: Vector3 in v.free_slots(c, Buildings.CellType.SHORE):
			var apart := true
			for o: Vector3 in out:
				if Vector2(s.x, s.y).distance_to(Vector2(o.x, o.y)) < MERGE:
					apart = false
					break
			if not apart:
				continue
			var at := Vector2(s.x, s.y)
			_shore.erase(at)
			if v.fit_near(id, SMALLEST, s) == Vector3.INF:
				_shore[at] = true
			out.append(s)
	return out


## Works the cell's spots out within this frame's budget (going on where
## the last call stopped): true once they are ready.
## Dev: console `slots` shows every candidate spot coloured by outcome
## (slots_debug.gd), again to hide it.
const SLOTS_DEBUG := preload("res://scripts/core/village/slots_debug.gd")
var _slots_debug: Node3D


func _add_slots_command() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var con := tree.root.get_node_or_null("Console") as DevConsole if tree else null
	if con == null:
		return
	con.add_command("slots", func(_a: PackedStringArray) -> String:
		if _slots_debug and _slots_debug.shown():
			_slots_debug.hide_them()
			return "slots: off"
		if _slots_debug == null:
			_slots_debug = SLOTS_DEBUG.new()
			_slots_debug.name = "SlotsDebug"
			add_child(_slots_debug)
		_slots_debug.setup(zones)
		return _slots_debug.show_them(),
		"Shows every building spot the slot search tries, coloured by why it is kept or dropped (again: off).",
		"slots", Callable(), self)


func _ready_in_time(id: int, deadline: int) -> bool:
	if _spots.has(id):
		return true
	if Time.get_ticks_usec() > deadline:
		return false
	var r: Variant = _work_out(id, deadline)
	if r == null:
		return false
	_spots[id] = r
	return true


func _process(_delta: float) -> void:
	if _mat and not _pegs.is_empty():
		_mat.set_shader_parameter("clock", fmod(Time.get_ticks_msec() / 1000.0, 3600.0))
	var deadline := Time.get_ticks_usec() + int(BUDGET_MS * 1000.0)
	if _dirty:
		_retarget(deadline)
	_animate()
	if _range_node:
		_show_range()
	var ahead := deadline
	if not show_all:
		ahead = mini(deadline, Time.get_ticks_usec() + int(AHEAD_MS * 1000.0))
	_warm_yards(ahead)
	while _queue_pos < _queue.size() and Time.get_ticks_usec() < ahead:
		var id := _queue[_queue_pos]
		if not _ready_in_time(id, ahead):
			break # (goes on with this cell next frame)
		_queue_pos += 1
		if show_all and not (_spots[id] as PackedVector3Array).is_empty():
			_dirty = true
	worst_us = maxi(worst_us, Time.get_ticks_usec() - deadline + int(BUDGET_MS * 1000.0))


## The boatyard's spots worked out before anyone asks (the user,
## 2026-12-27: "precompute that then!"): every peg of the shore cells in its
## range, a slice a frame, the nearest first. Again once something was built
## or the range changed.
func _warm_yards(deadline: int) -> void:
	if zones == null or zones.gen == null or zones.village == null or not zones.offered(YARD):
		return
	var at := BuildRange.all_anchors(zones, YARD)
	var key := str(at)
	if key != _yards_for:
		_yards_for = key
		_yards = PackedInt32Array()
		for id in _queue:
			if _near_range(id, at) and _ground_takes(id, YARD):
				_yards.append(id)
	while not _yards.is_empty() and Time.get_ticks_usec() < deadline:
		var id := _yards[0]
		if not _ready_in_time(id, deadline):
			return
		for s: Vector3 in _spots[id]:
			if not zones.village.yard_ready(zones.gen.cells[id], s, deadline):
				return
		_yards.remove_at(0)


func _ground_takes(id: int, b: String) -> bool:
	var known: Dictionary = _ground.get_or_add(b, {})
	if not known.has(id):
		known[id] = zones.ground_reason(id, b) == ""
	return known[id]


## Whether some of cell `id` lies within the range round `points`.
func _near_range(id: int, points: PackedVector2Array) -> bool:
	var r := BuildRange.radius(zones) + zones.gen.settings.cell_size
	var mid := zones.gen.cells[id].centroid
	for p in points:
		if p.distance_to(mid) <= r:
			return true
	return false


## Still working the map's spots out in the background.
func prewarming() -> bool:
	return _queue_pos < _queue.size()


## Sets which pegs stand up: those that take the building being placed
## (show_all), nearest the village first; every other peg sinks. Then picks
## the focus peg.
func _retarget(deadline: int) -> void:
	_dirty = false
	if zones == null or zones.gen == null:
		return
	for p: Vector2 in _pegs:
		_pegs[p][2] = 0.0
	_moving = true
	var gen := zones.gen
	var hover := _cursor != null and not suppressed and show_all
	var cur: Vector2 = _cursor if _cursor != null else Vector2.INF
	_drawn_at = cur if hover else Vector2.INF
	if show_all:
		var b := zones.placing
		var bound := b != "" and not Zones.is_palisade(b) and BuildRange.binds(b)
		for id in _queue:
			# (Out of range: no peg there can take it, no need to search.)
			if bound and not (_near_range(id, _range_points()) and _ground_takes(id, b)) and not _story_in(id):
				continue
			if not _ready_in_time(id, deadline):
				_dirty = true # the rest next frame
				continue
			for s: Vector3 in _spots[id]:
				var p := Vector2(s.x, s.y)
				if explored.is_valid() and not explored.call(p):
					continue
				var takes: Variant = _offered(id, s, deadline)
				if takes == null:
					_dirty = true
				elif takes:
					_raise(stands_at(id, s), 1.0, _shore.has(p))
	var near := spot_near(cur, maxi(deadline, Time.get_ticks_usec() + 1)) if hover else NONE
	if hover and near == NONE and gen.cell_at(cur) >= 0 and not _spots.has(gen.cell_at(cur)):
		_dirty = true # the cell under the cursor is not worked out yet
	_set_focus(near)


## Whether a story's own peg stands in cell `id`.
func _story_in(id: int) -> bool:
	for s: Vector3 in Array(zones.story_spots) + zones.extra_spots.keys():
		if zones.gen.cell_at(Vector2(s.x, s.y)) == id:
			return true
	return false


func _raise(p: Vector2, target: float, shore: bool) -> void:
	if not _pegs.has(p):
		_pegs[p] = [Vector3(p.x, _base(p), p.y), 0.0, 0.0, 0.0, shore]
	_pegs[p][2] = target


## Where the peg at `p` stands: on the ground, or on the water over it (the
## bridge's, in the river).
func _base(p: Vector2) -> float:
	return maxf(zones.gen.surface_at(p), zones.gen.water_at(p))


## How big the peg at `p` is: a story's extra one bigger (EXTRA_SCALE).
func _scale(p: Vector2) -> float:
	if zones == null or zones.extra_spots.is_empty():
		return 1.0
	return EXTRA_SCALE if zones.extra_at(Vector3(p.x, p.y, 0.0)) != "" else 1.0


## The focus peg's flies draw together and glow brighter (_animate).
func _set_focus(s: Vector3) -> void:
	if s == focus:
		return
	focus = s
	_focus_at = stands_at(zones.gen.cell_at(Vector2(s.x, s.y)), s) if s != NONE else Vector2.INF
	if s != NONE:
		_raise(_focus_at, 1.0, _shore.has(Vector2(s.x, s.y)))
	_moving = true
	focus_changed.emit()


## Moves every peg toward its height; drops the ones sunk away.
func _animate() -> void:
	var now := Time.get_ticks_usec()
	var dt := minf((now - _last_tick) / 1e6, 0.1)
	_last_tick = now
	if not _moving:
		return
	var k := 1.0 - exp(-RISE_SPEED * dt)
	var still := true
	var gone: Array[Vector2] = []
	var at := _focus_at
	for p: Vector2 in _pegs:
		var peg: Array = _pegs[p]
		var h: float = peg[1]
		var t: float = peg[2]
		if absf(t - h) < 0.005:
			h = t
		else:
			h = lerpf(h, t, k)
			still = false
		peg[1] = h
		var near := 1.0 if p == at else 0.0
		if absf(near - float(peg[3])) < 0.005:
			peg[3] = near
		else:
			peg[3] = lerpf(peg[3], near, k)
			still = false
		if h <= 0.0 and t <= 0.0:
			gone.append(p)
	for p in gone:
		_pegs.erase(p)
	_write()
	_moving = not still


## Puts the pegs into the multimesh, each one's light laid along the ground
## there; the shader does the rest (custom data: out, seed, focus, shore).
func _write() -> void:
	if _multi == null:
		return
	var mm := _multi.multimesh
	var n := _pegs.size()
	if mm.instance_count < n:
		mm.instance_count = maxi(maxi(n, mm.instance_count * 2), 64)
	var r := _radius()
	var i := 0
	for p: Vector2 in _pegs:
		var peg: Array = _pegs[p]
		var k := r * _scale(p)
		var dx := (_base(p + Vector2(k, 0.0)) - _base(p - Vector2(k, 0.0))) * 0.5
		var dz := (_base(p + Vector2(0.0, k)) - _base(p - Vector2(0.0, k))) * 0.5
		mm.set_instance_transform(i, Transform3D(Basis(Vector3(k, dx, 0.0), Vector3(0.0, k, 0.0), Vector3(0.0, dz, k)), peg[0]))
		mm.set_instance_custom_data(i, Color(peg[1], fposmod(sin(p.x * 12.9 + p.y * 78.2) * 437.5, 1.0), peg[3], 1.0 if peg[4] else 0.0))
		i += 1
	mm.visible_instance_count = n
