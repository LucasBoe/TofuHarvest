class_name MapControls
extends PlayerControls
## The core game's controls (Chapter1, chapter_1.gd): the player's, as on every
## map (PlayerControls), plus the settlement's units, buildings and orders:
##
##   Left click (no drag) on the ground: open the building ring on any
##      eligible cell (the player and spearmen stay selected)
##   Hover: free building spots near the cursor show   Alt: show them all
##      (on the outlined peg the cursor is a mallet: a left click builds)
##   Road tool (B, chapter_1.gd): click to start, click to build, Shift+click
##      removes, Esc / right click cancels
##   Esc: close / cancel / deselect, else the pause menu
##   Left click the player / Space: select him (Space also follows him,
##   C only follows); then right click: he rides there (onto a storage: to
##   its door, to look in). Left click a unit or building selects that.
##   Left click a spearman: select him (Shift+click: add / remove one or
##   the player; left-drag: box-select several, the player too); then right
##   click a building or someone (the player, a villager, a spearman): they
##   guard it. Selected with the player, they escort him where he rides.
##   Right click an enemy - a monster or a nest - with the spearmen and/or
##   the player selected: they attack it (spearmen hunt a monster / poke a
##   nest; he charges and strikes with his torch: LordStrike).
##   Units under the cursor get a light outline, selected ones a gold one

## Every kind of unit that can be hovered and picked.
const UNIT_KINDS := ["spearman", "villager", "player"]
## A unit counts as under the cursor this far (window pixels) outside its
## sprite's frame - the small figures are easy to miss.
const PICK_SLACK := UnitPicking.SLACK
## The building peg is under the cursor this far (window pixels) outside
## its post: the mallet shows (_on_peg). The posts are thin.
const PEG_SLACK := 8.0

var map: Land
var zones: Zones
## Ghost markers on the free building spots (near the cursor; all with Alt).
var spots: BuildSpots
var zone_ring: ZoneRing
var storage: Storage
## A click on a storage rides the player there; a bubble lists what it holds.
var storage_visit: StorageVisit
## The neighbouring hamlet's folk: the cursor talks over the one by the well.
var hamlet_folk: HamletFolk
## The selection box (left-drag), on the level's HUD (screen pixels, like
## the mouse), under the UI layer and its ring.
var box: SelectionBox
## Dev (--spots=all): show every spot without holding Alt.
var all_spots := false
## The unit under the cursor: {kind: "spearman" / "villager" / "player",
## index, sprite}, or empty.
var hover_unit := {}
## The player's own attacks (a right click on an enemy with him selected).
var lord: LordStrike
## Cell the ring is open on, and its spot peg (BuildSpots.NONE: the cell).
var ring_cell := -1
var ring_spot := BuildSpots.NONE


## The world's parts these controls work on (after setup); the selection
## box goes on the ring's layer, just under it.
func setup_world(p_map: Land, p_zones: Zones, p_spots: BuildSpots, p_zone_ring: ZoneRing,
		p_storage: Storage, p_storage_visit: StorageVisit) -> void:
	map = p_map
	zones = p_zones
	spots = p_spots
	zone_ring = p_zone_ring
	storage = p_storage
	storage_visit = p_storage_visit
	lord = LordStrike.new()
	lord.name = "LordStrike"
	add_child(lord)
	lord.setup(player, map.monsters(), map.nests())
	box = SelectionBox.new()
	box.name = "SelectionBox"
	box.grid = rig.pixel_scale
	(get_parent() as Level).hud.add_child(box)
	zone_ring.hovered.connect(func(b: String) -> void: zones.preview(ring_cell, b))
	zone_ring.picked.connect(func(b: String) -> void:
		zones.plan(ring_cell, b, ring_spot)
		if b != "":
			spots.consume(ring_spot) # the site's flag grows out of it
		sound.emit("builder_placing"))
	zone_ring.closed.connect(func() -> void:
		zones.active = false
		zones.preview(-1, "")
		ring_cell = -1
		ring_spot = BuildSpots.NONE
		spots.chosen = BuildSpots.NONE)


func _process(delta: float) -> void:
	if map == null:
		return
	super._process(delta)
	spots.show_all = all_spots or (Input.is_physical_key_pressed(KEY_ALT) and not DevConsole.is_open())
	spots.suppressed = zone_ring.is_open() or map.road_tool or _mouse_over_ui
	# (Over a unit - or beside the player - a click takes it, not a peg: the
	# pegs stay up, without the focus outline.)
	spots.unit_hovered = not hover_unit.is_empty()


## What a right click at `pos` would do (PlayerControls shows it as the
## cursor): the spearmen guard someone or something there, or attack a
## nest; the player looks into a storage, rides up to the hamlet's talker,
## or rides there (walk) - else the plain arrow (over him, off the ground,
## with the road tool out or the ring open). One left-click action shows
## too: on a building peg the mallet (the ring opens there), striking while
## the button is down.
func _cursor_at(pos: Vector2) -> StringName:
	if map == null or map.road_tool or zone_ring.is_open():
		return &"pointer"
	if _enemy_at(pos) != null:
		return &"attack"
	var target := _charge_at(pos)
	if target != null:
		return &"attack" if target is Nests.Nest else &"guard"
	if _on_peg(pos):
		return &"build_down" if _lmb_down.x >= 0.0 else &"build"
	if not player.selected:
		return &"pointer"
	var talker := hamlet_folk.talker_sprite() if hamlet_folk else null
	if talker and UnitPicking.nearest(pos, [talker], rig.camera, PICK_SLACK) >= 0:
		return &"talk"
	var b := pick_building(pos)
	if b and storage.storages().has(b):
		return &"look"
	if hover_unit.get("kind", "") == "player" or ground_at(pos) == null:
		return &"pointer"
	return &"walk"


## Selects only the player (left click on him, Space): right clicks then
## ride him about. Selecting a villager, a building or (without Shift) a
## spearman lets go of him again.
func select_player() -> void:
	map.set_selected_building(null)
	map.villagers().select_worker(-1)
	map.spearmen().select(-1)
	player.selected = true


## Esc closes the ring, cancels the road (then puts the tool away), lets go
## of the player and spearmen, the villager, the building or cell - else
## opens the pause menu.
func _escape() -> void:
	if zone_ring.is_open():
		close_ring()
	elif map.road_tool and map.road_drawing():
		map.road_cancel()
	elif map.road_tool:
		map.set_road_tool(false)
	elif player.selected or map.spearmen().selected() >= 0:
		player.selected = false
		map.spearmen().select(-1)
	elif map.villagers().selected_worker() >= 0:
		map.villagers().select_worker(-1)
	elif map.selected_building or map.selected:
		map.set_selected_building(null)
		map.set_selected(null)
	else:
		pause_menu.open()


func _mouse_moved(pos: Vector2) -> void:
	var hit: Variant = ground_at(pos)
	map.set_cursor(hit)
	spots.set_cursor(hit)
	if map.road_tool:
		map.road_hover(hit)
	else:
		# Units first, then buildings: hovering one also hovers the cell
		# it stands in.
		hover_unit = pick_unit(pos)
		var b := pick_building(pos) if hover_unit.is_empty() and not _dragging else null
		map.set_hovered_building(b)
		map.set_hovered(map.cells[b.cell_id] if b else _cell_at(hit))


## A left press beside the open ring only closes it; with the road tool it
## builds (Shift: removes).
func _left_pressed(mb: InputEventMouseButton) -> bool:
	if zone_ring.is_open():
		close_ring()
		return true
	if map.road_tool:
		map.road_click(mb.shift_pressed)
		return true
	return false


## With the road tool a right press cancels the road being drawn (and gives
## no orders).
func _right_pressed(_mb: InputEventMouseButton) -> bool:
	if not map.road_tool:
		return false
	if map.road_drawing():
		map.road_cancel()
	return true


func _left_drag(from: Vector2, to: Vector2) -> void:
	box.show_box(from, to)


func _left_drag_end(_from: Vector2, _to: Vector2, shift: bool) -> void:
	_finish_box(shift)


## Left click (released close to where it was pressed): the player, a
## spearman or a villager is selected (Shift+click: the player or a spearman
## joins or leaves the selection), else a building. On the ground the
## building ring opens (else the cell is selected) - the player and the
## spearmen stay selected.
func _left_click(pos: Vector2, shift: bool) -> void:
	var sp := map.spearmen()
	# Units first: they stand in front of buildings and ground.
	var u := pick_unit(pos)
	var b := pick_building(pos) if u.is_empty() else null
	if u.is_empty() and b == null:
		u = _near_player(pos) # (a miss beside him: he was meant)
	if u.is_empty() and b == null:
		map.villagers().select_worker(-1)
		map.set_selected(_pick(pos))
		if not _zone_click(pos): # (the ring plops itself)
			sound.emit("plop_high")
		return
	sound.emit("plop_high")
	match u.get("kind", ""):
		"player":
			if shift:
				map.set_selected_building(null)
				map.villagers().select_worker(-1)
				player.selected = not player.selected
			else:
				select_player()
		"spearman":
			map.set_selected_building(null)
			map.villagers().select_worker(-1)
			if shift:
				sp.toggle(u["index"])
			else:
				player.selected = false
				sp.select(u["index"])
		"villager":
			map.set_selected_building(null)
			sp.select(-1)
			map.villagers().select_worker(u["index"]) # (lets go of the player)
		_:
			map.set_selected_building(b) # (lets go of the player and spearmen)


## Right click: orders for whoever is selected - on an enemy (a monster or
## a nest) all of them attack it (_attack_click); else the spearmen guard
## what is under the cursor (_assign_click; Shift: every spearman), the
## player rides there (ride_click). Spearmen selected with him, given
## nothing to guard, escort him.
func _right_click(pos: Vector2, shift: bool) -> void:
	close_ring()
	if _attack_click(pos, shift):
		return
	var guarding := _assign_click(pos, shift)
	if not player.selected:
		return
	if not guarding:
		var sp := map.spearmen()
		for i in sp.selection():
			if sp.man(i).charge != player:
				sp.assign(i, player)
	ride_click(pos)
	if not guarding: # (else _assign_click plopped)
		sound.emit("plop_high")


## The player rides to the spot - onto a storage, to its door to look in
## (its bubble opens there).
func ride_click(screen_pos: Vector2) -> void:
	var b := pick_building(screen_pos)
	if b and storage.storages().has(b):
		storage_visit.visit(b)
		return
	var hit: Variant = ground_at(screen_pos)
	if hit == null:
		return
	var p: Vector3 = hit
	storage_visit.end()
	player.walk_to(Vector2(p.x, p.z))


## A selection box was dragged: the spearmen and the player in it are
## selected (Shift: added to those selected). An empty box clears the
## selection (Shift: keeps it).
func _finish_box(add: bool) -> void:
	var picked := spearmen_in(box.box())
	var with_player := in_box(player.sprite(), box.box())
	box.hide_box()
	if picked.is_empty() and not with_player and add:
		return
	if not picked.is_empty() or with_player:
		map.set_selected_building(null)
		map.villagers().select_worker(-1)
		sound.emit("plop_high")
	map.spearmen().select_many(picked, add)
	player.selected = with_player or (add and player.selected)


## Spearmen whose figure's middle lies in `r` (window pixels).
func spearmen_in(r: Rect2) -> Array[int]:
	var out: Array[int] = []
	var sp := map.spearmen()
	for i in sp.count():
		if in_box(sp.man(i).sprite, r):
			out.append(i)
	return out


## Whether billboard sprite `s`'s figure has its middle in `r` (window
## pixels).
func in_box(s: Sprite3D, r: Rect2) -> bool:
	return UnitPicking.in_box(s, r, rig.camera)


## Whether screen point `p` is on the outlined building peg (BuildSpots.focus:
## the one a left click opens the ring on), within PEG_SLACK window pixels -
## and a left click there would take it, not a unit, a building or him.
func _on_peg(p: Vector2) -> bool:
	var peg := spots.focus_node() if spots else null
	if peg == null or not hover_unit.is_empty():
		return false
	var cam := rig.camera
	var mid := peg.global_position
	if cam.is_position_behind(mid):
		return false
	var per_unit := cam.get_viewport().get_visible_rect().size.y / maxf(cam.size, 0.01)
	var up := Vector3.UP * BuildSpots.PEG_SIZE.y * 0.5
	var top := cam.unproject_position(mid + up)
	var foot := cam.unproject_position(mid - up)
	var half_w := BuildSpots.PEG_SIZE.x * 0.5 * per_unit
	var r := Rect2(minf(top.x, foot.x) - half_w, minf(top.y, foot.y), absf(top.x - foot.x) + half_w * 2.0, absf(top.y - foot.y))
	if not r.grow(PEG_SLACK).has_point(p):
		return false
	return pick_building(p) == null and _near_player(p).is_empty()


## The player as a picked unit ({kind, index, sprite}) if screen point `p`
## is near him (PLAYER_NEAR_PX), else empty. For clicks that hit nothing.
func _near_player(p: Vector2) -> Dictionary:
	if not UnitPicking.is_near(p, player.sprite(), rig.camera, PLAYER_NEAR_PX):
		return {}
	return {"kind": "player", "index": -1, "sprite": player.sprite()}


## The unit under screen point `p` among `kinds` ("spearman", "villager",
## "player"): {kind, index, sprite} - the nearest whose sprite's frame is
## within PICK_SLACK window pixels; empty if none.
func pick_unit(p: Vector2, kinds: Array = UNIT_KINDS) -> Dictionary:
	var list := units_of(kinds)
	var i := UnitPicking.nearest(p, list.map(func(u: Dictionary) -> Sprite3D: return u.sprite), rig.camera, PICK_SLACK)
	return list[i] if i >= 0 else {}


## The units of `kinds` that are out (shown): [{kind, index, sprite}].
func units_of(kinds: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if kinds.has("spearman"):
		var sp := map.spearmen()
		for i in sp.count():
			out.append({"kind": "spearman", "index": i, "sprite": sp.man(i).sprite})
	if kinds.has("villager"):
		var vs := map.villagers()
		for i in vs.villager_count():
			var w := vs.worker(i)
			if w and w.sprite.visible:
				out.append({"kind": "villager", "index": i, "sprite": w.sprite})
	if kinds.has("player") and player.sprite():
		out.append({"kind": "player", "index": -1, "sprite": player.sprite()})
	return out


## Outlines on units like the buildings': gold around the selected spearmen,
## villager or player, warm white around the one under the cursor (or, while
## a box is dragged, the spearmen and player in it).
func _update_outlines() -> void:
	var sp := map.spearmen()
	if _mouse_over_ui or map.road_tool or _dragging or zone_ring.is_open():
		hover_unit = {}
	else:
		# (Units walk under a still cursor too.)
		hover_unit = pick_unit(_mouse_pos)
		if hover_unit.is_empty() and map.hovered_building == null:
			hover_unit = _near_player(_mouse_pos) # (what a click there takes)
		if not hover_unit.is_empty() and map.hovered_building:
			map.set_hovered_building(null)
	var targets := []
	var shown := {}
	for i in sp.selection():
		targets.append([sp.man(i).sprite, true])
		shown[sp.man(i).sprite] = true
	var w := map.villagers().worker(map.villagers().selected_worker())
	if w and w.sprite.visible:
		targets.append([w.sprite, true])
		shown[w.sprite] = true
	if player.selected and player.sprite():
		targets.append([player.sprite(), true])
		shown[player.sprite()] = true
	if _dragging:
		for i in spearmen_in(box.box()):
			if not shown.has(sp.man(i).sprite):
				targets.append([sp.man(i).sprite, false])
		if not shown.has(player.sprite()) and in_box(player.sprite(), box.box()):
			targets.append([player.sprite(), false])
	elif not hover_unit.is_empty() and not shown.has(hover_unit.sprite):
		targets.append([hover_unit.sprite, false])
	view.set_sprite_outlines(targets)


func _cell_at(hit: Variant) -> Cell:
	if hit == null:
		return null
	var p: Vector3 = hit
	var id := map.generator.cell_at(Vector2(p.x, p.z))
	return map.cells[id] if id >= 0 and map.cells[id].playable else null


## With spearmen selected: right-clicking a building or someone (another
## spearman, a villager, the player) makes it their charge - a monster nest,
## they attack it; with `all` (Shift) every spearman gets it. False if there
## was nothing to guard under the cursor (or no spearman selected).
func _assign_click(screen_pos: Vector2, all := false) -> bool:
	var sp := map.spearmen()
	var chosen := sp.selection()
	if chosen.is_empty():
		return false
	var target := _guardable_at(screen_pos)
	if target == null:
		return false
	var given := false
	for i: int in (range(sp.count()) if all else chosen):
		if sp.man(i) != target: # (not the one it is)
			sp.assign(i, target)
			given = true
	if not given:
		return false
	sound.emit("plop_high")
	return true


## The enemy under the cursor that the selected can attack - a monster
## (first: they fly in front) or a nest - or null (none there, or no
## spearman and not the player selected).
func _enemy_at(screen_pos: Vector2) -> Object:
	if not player.selected and map.spearmen().selection().is_empty():
		return null
	var cam := rig.camera
	var m: Object = map.monsters().pick(screen_pos, cam)
	if m != null:
		return m
	return map.nests().pick(cam.project_ray_origin(screen_pos), cam.project_ray_normal(screen_pos))


## A right click on an enemy: the selected spearmen (Shift: every one) hunt
## the monster or poke the nest, the player (if selected) charges it. False
## if there is no enemy there.
func _attack_click(screen_pos: Vector2, all := false) -> bool:
	var enemy := _enemy_at(screen_pos)
	if enemy == null:
		return false
	var sp := map.spearmen()
	for i: int in (range(sp.count()) if all else sp.selection()):
		if enemy is Nests.Nest:
			sp.assign(i, enemy)
		else:
			sp.hunt(i, enemy)
	if player.selected:
		storage_visit.end()
		lord.attack(enemy)
	sound.emit("plop_high")
	return true


## What the spearmen would guard (or attack) at the cursor: someone, a
## monster nest or a building (else null).
func _guardable_at(screen_pos: Vector2) -> Object:
	var sp := map.spearmen()
	var u := pick_unit(screen_pos)
	match u.get("kind", ""):
		"spearman":
			return sp.man(u["index"])
		"villager":
			return map.villagers().worker(u["index"])
		"player":
			return player
	var cam := rig.camera
	var nest: Object = map.nests().pick(cam.project_ray_origin(screen_pos), cam.project_ray_normal(screen_pos))
	return nest if nest != null else pick_building(screen_pos)


## What a right click at the cursor would give the selected spearmen to
## guard (null: none selected, nothing there, or only the one it is).
func _charge_at(screen_pos: Vector2) -> Object:
	var chosen := map.spearmen().selection()
	if chosen.is_empty():
		return null
	var target := _guardable_at(screen_pos)
	if chosen.size() == 1 and map.spearmen().man(chosen[0]) == target:
		return null
	return target


func pick_building(screen_pos: Vector2) -> PlacedBuilding:
	var cam := rig.camera
	return map.pick_building(cam.project_ray_origin(screen_pos), cam.project_ray_normal(screen_pos))


func _pick(screen_pos: Vector2) -> Cell:
	var cam := rig.camera
	return map.pick(cam.project_ray_origin(screen_pos), cam.project_ray_normal(screen_pos))


## Opens the building ring on cell `id`: on its spot peg `spot` (Vector3(x,
## z, yaw), BuildSpots - the building goes exactly there), or, for a cell
## without pegs, on its middle. False if there is nothing to build there.
func open_ring(id: int, spot := BuildSpots.NONE) -> bool:
	var opts := zones.options(id) if spot == BuildSpots.NONE else zones.options_at(id, spot)
	if opts.is_empty():
		return false
	var c := map.cells[id]
	ring_cell = id
	ring_spot = spot
	spots.chosen = spot
	zones.active = true
	var at := c.centroid if spot == BuildSpots.NONE else Vector2(spot.x, spot.y)
	zone_ring.open(Vector3(at.x, map.generator.surface_at(at), at.y), opts, c.terrain_name())
	sound.emit("plop_high")
	return true


func close_ring() -> void:
	if zone_ring and zone_ring.is_open():
		zone_ring.close()


## Left click (not a drag) on the ground: open the building ring immediately,
## regardless of the lord's position - on the nearest spot peg in the cell
## (the one outlined), else on the cell. False if it didn't open.
func _zone_click(screen_pos: Vector2) -> bool:
	close_ring()
	var c := _pick(screen_pos)
	if c == null:
		return false
	var hit: Variant = ground_at(screen_pos)
	var spot := BuildSpots.NONE
	if hit != null:
		var hp := hit as Vector3
		spot = spots.spot_near(Vector2(hp.x, hp.z))
		if spot != BuildSpots.NONE and map.generator.cell_at(Vector2(spot.x, spot.y)) != c.id:
			spot = BuildSpots.NONE # (the ray picked a neighbour)
	return open_ring(c.id, spot)
