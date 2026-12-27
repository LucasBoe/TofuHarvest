class_name BuildSpots
extends Node3D
## Free building spots as ghost pegs: a pale, see-through wooden peg on each
## spot, standing EXACTLY where a building ordered on it will stand. The
## pegs rise out of the ground as the cursor comes near (all the way up close
## by, half sunk further out) and sink back as it moves on:
##   hover:    the pegs near the cursor; the one a left click would take
##             (the nearest in the cell under the cursor, `focus`) stands
##             fully up with the hover outline (Main draws it) - none while
##             a unit under the cursor takes the click (`unit_hovered`)
##   ring:     the ring opens on that peg (`chosen`): it stays up, the others
##             sink; the building ordered there is built on it, and the
##             site's flag grows out of it (Construction)
##   Alt held: every peg on explored ground, all the way up
##
## While a story places its own building (Zones.story_building), only its
## pegs (Zones.story_spots) show - invalidate() after setting it. A story's
## extra pegs (Zones.extra_spots) show beside the usual ones.
##
## A spot is a slot (Village.free_slots) whose building still fits
## there exactly: a zoned cell's free slots of its type; an open cell's
## settlement slots, plus by the water (shore, swamp) its shore slots (the
## fishers hut needs one on the bank). The slow bank search runs a slice per
## frame (Village.slots_ready): a cell's pegs show once it is done. The ring locks what does not fit on the chosen peg
## (Zones.options_at); one that doesn't fit exactly shifts a little
## (Village.fit_near). A spot with room for nothing but the shore's own
## buildings has a blue peg (SHORE_COLOR). Until a settlement's
## first workshop is placed only pegs where that can stand show (_offered).
## Storage has no slot of its own: it goes on a peg
## too, or (cells without pegs, e.g. the hall) wherever it fits.

signal focus_changed

## Pegs within NEAR of the cursor rise; all the way within NEAR_FULL (map units).
const NEAR := 9.0
const NEAR_FULL := 3.0
## A usual peg this near a story's own (Zones.story_anywhere) gives way to it.
const STORY_NEAR := 1.2
## Peg: a short post standing on the ground. Chunkier than a real peg, so it
## still reads at the low-res pixel scale from the steep camera.
const PEG_SIZE := Vector3(0.26, 0.55, 0.26)
const PEG_COLOR := Color(0.95, 0.92, 0.84, 0.7)
## Where only the shore's own buildings fit (the user's pick, 2026-12-27).
const SHORE_COLOR := Color(0.45, 0.78, 0.92, 0.8)
## A story's extra peg (Zones.extra_spots: the bridge's, in the river) is
## this much bigger, and stands up all the time once seen.
const EXTRA_SCALE := 1.6
## A faint glow, so the ghosts still read at night.
const PEG_GLOW := 0.35
## How fast pegs move to their height (1/s, real time: also while paused).
const RISE_SPEED := 9.0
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

var zones: Zones
## Has this map position been seen? (unset: everything counts)
var explored: Callable
## Every free spot on explored ground (Alt held).
var show_all := false:
	set(v):
		if v != show_all:
			show_all = v
			_dirty = true
## No hover pegs, e.g. while a tool is on or the cursor is over the HUD
## (Alt still raises them all).
var suppressed := false:
	set(v):
		if v != suppressed:
			suppressed = v
			_dirty = true
## A unit under the cursor takes a left click (units come first): the pegs
## stay up, but none is the focus.
var unit_hovered := false:
	set(v):
		if v != unit_hovered:
			unit_hovered = v
			_dirty = true
## The peg the ring is open on (NONE: none): it alone stays up.
var chosen := NONE:
	set(v):
		if v != chosen:
			chosen = v
			_dirty = true
## The peg a left click would take (or the chosen one), drawn on its own
## so it can carry the outline (focus_node). NONE: none.
var focus := NONE

## Cursor on the ground (map position), or null.
var _cursor: Variant = null
var _drawn_at := Vector2.INF
## Cell id -> its free spots (PackedVector3Array of x, z, yaw).
var _spots := {}
## Every cell, nearest the village first: worked out ahead a little each
## frame, so Alt finds them ready.
var _queue := PackedInt32Array()
var _queue_pos := 0
## Longest _process so far in µs (dev check: chapter_1.gd --spots).
var worst_us := 0
## Pegs up or on their way: spot (map position) -> [ground point (Vector3),
## height 0..1, target height 0..1]. Gone once sunk.
var _pegs := {}
var _multi: MultiMeshInstance3D
## The shore's own pegs, and which spots they are (map position -> true).
var _shore_multi: MultiMeshInstance3D
var _shore := {}
var _peg_mesh: Mesh
var _bank_mesh: Mesh
## Cell id -> {spot: whether the first workshop fits there} (_takes_shop).
var _shop_fits := {}
var _focus_node: MeshInstance3D
## The carpenters' range (BuildRange): its edge on the ground, the points
## it was drawn round (as text), and the points as worked out this frame.
var _range_node: MeshInstance3D
var _range_key := ""
var _range_at := PackedVector2Array()
var _range_frame := -1
## The workshops alone (BuildRange.shops), as of the same frame.
var _shops_at := PackedVector2Array()
var _moving := false
var _last_tick := 0
var _dirty := true


func setup(p_zones: Zones) -> void:
	zones = p_zones
	_add_slots_command()
	if _multi == null:
		_peg_mesh = _peg_box(PEG_COLOR)
		_bank_mesh = _peg_box(SHORE_COLOR)
		_multi = _peg_multi("SpotPegs", _peg_mesh)
		_shore_multi = _peg_multi("ShorePegs", _bank_mesh)
		_focus_node = MeshInstance3D.new()
		_focus_node.name = "FocusPeg"
		_focus_node.mesh = _peg_mesh
		_focus_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_focus_node.visible = false
		add_child(_focus_node)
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
	chosen = NONE
	_set_focus(NONE)
	_write()
	Village.warm_slot_models()
	invalidate()


func _peg_multi(p_name: String, mesh: Mesh) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	var mi := MultiMeshInstance3D.new()
	mi.name = p_name
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


static func _peg_box(col: Color) -> Mesh:
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = Color(col, 1.0)
	mat.emission_energy_multiplier = PEG_GLOW
	var box := BoxMesh.new()
	box.size = PEG_SIZE
	box.material = mat
	return box


## The map changed: work every cell's spots out again (cheap after the first
## time: Village caches the slots themselves).
func invalidate() -> void:
	_spots.clear()
	_shore.clear()
	_shop_fits.clear()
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


## A site was laid out or removed in this cell: its spots change.
func invalidate_cell(id: int) -> void:
	_spots.erase(id)
	_shop_fits.erase(id)
	_dirty = true


## The peg at `at` is used up (a building was ordered on it): gone at once,
## the site's flag grows there instead.
func consume(at: Vector3) -> void:
	if at == NONE:
		return
	_pegs.erase(Vector2(at.x, at.y))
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
		if not _offered(id, s):
			continue
		var d := sp.distance_squared_to(p)
		if d < best_d:
			best_d = d
			best = s
	return best


## The peg node to outline (null: no focus peg).
func focus_node() -> Node3D:
	return _focus_node if focus != NONE else null


## Whether the usual peg `s` (in cell `id`) is offered now: a story's own
## and extra pegs always; else only within the carpenters' range
## (BuildRange: the drawn one, _range_points) and, while a story wants one
## building (Zones.story_building), only on ground it may stand on. In range
## of nothing but the fire of a settlement without a workshop, only the
## workshop can be ordered: only where it fits (_takes_shop).
func _offered(id: int, s: Vector3) -> bool:
	if zones.is_story_spot(s) or zones.extra_at(s) != "":
		return true
	var b := zones.story_building
	if not BuildRange.binds(b):
		return true
	if b != "" and zones.ground_reason(id, b) != "":
		return false
	var p := Vector2(s.x, s.y)
	if not _within(_range_points(), p):
		return false
	return b != "" or _within(_shops_at, p) or _takes_shop(id, s)


func _within(points: PackedVector2Array, p: Vector2) -> bool:
	var r := BuildRange.radius(zones)
	for a: Vector2 in points:
		if a.distance_to(p) <= r:
			return true
	return false


## Whether the carpenter's workshop can go on peg `s` of cell `id`.
func _takes_shop(id: int, s: Vector3) -> bool:
	var t := zones.gen.cells[id].cell_type
	if zones.ground_reason(id, "carpenter") != "" \
			or not (t in [Buildings.CellType.NONE, Buildings.PLACEABLE["carpenter"].type]):
		return false
	var known: Dictionary = _shop_fits.get_or_add(id, {})
	if not known.has(s):
		known[s] = zones.village.fit_near(id, "carpenter", s) != Vector3.INF
	return known[s]


## Whether one of the shore's own buildings can go on spot `s` of cell `id`.
func _takes_shore(id: int, s: Vector3) -> bool:
	for b: String in Buildings.PLACEABLE:
		if Buildings.PLACEABLE[b].type == Buildings.CellType.SHORE and zones.ground_reason(id, b) == "" \
				and zones.village.fit_near(id, b, s) != Vector3.INF:
			return true
	return false


## The points the range shown (and the pegs offered) is measured from: the
## story's building's (BuildRange.anchors), else the workshops' - with no
## workshop yet, the village's fire (only the first one can go there).
## Worked out once a frame.
func _range_points() -> PackedVector2Array:
	var frame := Engine.get_process_frames()
	if frame != _range_frame:
		_range_frame = frame
		var b := zones.story_building
		_range_at = BuildRange.all_anchors(zones, b)
		_shops_at = BuildRange.shops(zones)
	return _range_at


## The range's edge on the ground (BuildRange.mesh) while building is in
## hand - the ring open, or every peg up (Alt, a story's order) - redrawn
## when a workshop comes or goes.
func _show_range() -> void:
	var on := zones != null and zones.gen != null and zones.village != null and (chosen != NONE or show_all) \
			and BuildRange.binds(zones.story_building)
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
		var banks := PackedVector3Array()
		for s: Vector3 in free:
			if _takes_shore(id, s):
				_shore[Vector2(s.x, s.y)] = true
				banks.append(s)
		return banks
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
				if not _takes_shore(id, s):
					continue # (nothing would go there)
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
	var deadline := Time.get_ticks_usec() + int(BUDGET_MS * 1000.0)
	if _dirty:
		_retarget(deadline)
	_animate()
	if _range_node:
		_show_range()
	var ahead := deadline
	if not show_all:
		ahead = mini(deadline, Time.get_ticks_usec() + int(AHEAD_MS * 1000.0))
	while _queue_pos < _queue.size() and Time.get_ticks_usec() < ahead:
		var id := _queue[_queue_pos]
		if not _ready_in_time(id, ahead):
			break # (goes on with this cell next frame)
		_queue_pos += 1
		if show_all and not (_spots[id] as PackedVector3Array).is_empty():
			_dirty = true
	worst_us = maxi(worst_us, Time.get_ticks_usec() - deadline + int(BUDGET_MS * 1000.0))


## Still working the map's spots out in the background.
func prewarming() -> bool:
	return _queue_pos < _queue.size()


## Sets how far up each peg should stand: the chosen one alone while the
## ring is open, else by the cursor's distance (all of them with Alt); every
## other peg sinks. Then picks the focus peg.
func _retarget(deadline: int) -> void:
	_dirty = false
	if zones == null or zones.gen == null:
		return
	for p: Vector2 in _pegs:
		_pegs[p][2] = 0.0
	_moving = true
	var gen := zones.gen
	var hover := _cursor != null and not suppressed and chosen == NONE
	var cur: Vector2 = _cursor if _cursor != null else Vector2.INF
	_drawn_at = cur if hover else Vector2.INF
	if chosen != NONE:
		_raise(Vector2(chosen.x, chosen.y), 1.0)
	if show_all or hover:
		var reach := NEAR + gen.settings.cell_size
		for c in gen.cells:
			if not c.playable or (not show_all and c.centroid.distance_to(cur) > reach):
				continue
			if not _ready_in_time(c.id, deadline):
				_dirty = true # the rest next frame
				continue
			for s: Vector3 in _spots[c.id]:
				var p := Vector2(s.x, s.y)
				if explored.is_valid() and not explored.call(p):
					continue
				if not _offered(c.id, s):
					continue
				var target := 1.0
				if not show_all:
					var d := p.distance_to(cur)
					if d >= NEAR:
						continue
					target = 1.0 - smoothstep(NEAR_FULL, NEAR, d)
				if chosen == NONE:
					_raise(p, target)
	# A story's extra pegs (Zones.extra_spots: the bridge's) stand up all the
	# time once seen - not only near the cursor.
	for s: Vector3 in zones.extra_spots:
		var p := Vector2(s.x, s.y)
		if (chosen == NONE or chosen == s) and (not explored.is_valid() or explored.call(p)):
			_raise(p, 1.0)
	var near := spot_near(cur, maxi(deadline, Time.get_ticks_usec() + 1)) if hover and not unit_hovered else NONE
	if hover and not unit_hovered and near == NONE and not _spots.has(zones.gen.cell_at(cur)):
		_dirty = true # the cell under the cursor is not worked out yet
	_set_focus(chosen if chosen != NONE else near)


func _raise(p: Vector2, target: float) -> void:
	if not _pegs.has(p):
		_pegs[p] = [Vector3(p.x, _base(p), p.y), 0.0, 0.0]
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


## The focus peg stands fully up, drawn by its own node (outlined).
func _set_focus(s: Vector3) -> void:
	if s == focus:
		return
	focus = s
	if _focus_node:
		_focus_node.visible = s != NONE
		if s != NONE:
			var p := Vector2(s.x, s.y)
			_raise(p, 1.0 if chosen == NONE or s == chosen else 0.0)
			var k := _scale(p)
			_focus_node.mesh = _bank_mesh if _shore.has(p) else _peg_mesh
			_focus_node.scale = Vector3.ONE * k
			_focus_node.position = Vector3(p.x, _base(p) + PEG_SIZE.y * 0.5 * k, p.y)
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
		if h <= 0.0 and t <= 0.0:
			gone.append(p)
	for p in gone:
		_pegs.erase(p)
	_write()
	_moving = not still


## Puts the pegs into the multimeshes (the focus peg has its own node): each
## slides out of the ground (buried at height 0, standing on it at 1).
func _write() -> void:
	var skip := Vector2(focus.x, focus.y) if focus != NONE else Vector2.INF
	var n := _pegs.size()
	for mi in [_multi, _shore_multi]:
		var mm: MultiMesh = mi.multimesh
		if mm.instance_count < n:
			mm.instance_count = maxi(maxi(n, mm.instance_count * 2), 64)
		var i := 0
		for p: Vector2 in _pegs:
			if p == skip or _shore.has(p) != (mi == _shore_multi):
				continue
			var peg: Array = _pegs[p]
			var base: Vector3 = peg[0]
			var k := _scale(p)
			var y := base.y + PEG_SIZE.y * k * (float(peg[1]) - 0.5)
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * k), Vector3(base.x, y, base.z)))
			i += 1
		mm.visible_instance_count = i
