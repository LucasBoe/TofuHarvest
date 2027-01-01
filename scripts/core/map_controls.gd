class_name MapControls
extends PlayerControls
## The core game's controls (Chapter1, chapter_1.gd): the player's, as on every
## map (PlayerControls), plus the settlement's units, buildings and orders:
##
##   Build bar (B, BuildBar): a building picked there is placed with a left
##      click on one of its pegs (Shift: another after it); Esc or a right
##      click puts it back. Soldiers selected meanwhile build it, if it is
##      one of theirs
##   Left click (no drag) on the bare ground: lets go of everyone
##   Road tool (Shift+B, chapter_1.gd): click to start, click to build, Shift+click
##      removes, Esc / right click cancels
##   Esc: close / cancel / deselect, else the pause menu
##   Left click the player / Space: select him (Space also follows him,
##   C only follows); then right click: he rides there (onto a storage: to
##   its door, to look in). Left click a unit or building selects that.
##   Left click a spearman: select him (Shift+click: add / remove one or
##   the player; left-drag: box-select several, the player too); then right
##   click a building or someone (the player, a villager, a spearman): they
##   guard it. Selected with the player, they escort him where he rides.
##   Double click a spearman: every man with his weapon, wherever they are; Shift:
##   on top of those selected.
##   1-9: select a control group (ControlGroups; twice: the camera goes there);
##   Ctrl or Cmd + 1-9: those selected become it (nobody: it is given up);
##   Shift + 1-9: they join it.
##   Right click an enemy - a monster or a nest - with the spearmen and/or
##   the player selected: they attack it (spearmen hunt a monster / poke a
##   nest; he charges and strikes with his torch: LordStrike).
##   Right click a fallen villager with the player selected: he rides over
##   and picks them up, to rest in the next village he comes to
##   (Villagers.carry_home; "[RMB] Pick up").
##   Outlaws (Outlaws, a level that has them): a left click on one selects
##   him (who he is, what he does); a right click on one with the spearmen
##   and/or the player selected: they attack him (Spearmen.attack;
##   Outlaws.lord_attack) - and the rest of his band near them after.
##   Units under the cursor get a light outline, selected ones a gold one

## Every kind of unit that can be hovered and picked.
const UNIT_KINDS := ["spearman", "villager", "player", "story", "outlaw"]
## A click on the ground this near (m) a story's own building peg opens
## takes it (Zones.story_spots), even across a cell's edge.
const STORY_SPOT_REACH := 3.0
## A unit counts as under the cursor this far (window pixels) outside its
## sprite's frame - the small figures are easy to miss.
const PICK_SLACK := UnitPicking.SLACK
## A fallen one counts as under the cursor this near (px).
const FALLEN_SLACK := 3.0
## How high over a fallen villager (lying) "[RMB] Pick up" floats (m).
const CARRY_LIFT := 1.0
## The cursor over a story's own target (story_target) with men selected.
const STORY_CURSOR := &"hand"

## Neutral places that teach (CraftVillages, MercenaryCamps).
var neutral: Array[Node] = []
var map: Land
var zones: Zones
## Ghost markers on the spots that take the building being placed.
var spots: BuildSpots
var build_bar: BuildBar
## Soldiers putting up what they were told to.
var soldier_builders: SoldierBuilders
var storage: Storage
## A click on a storage rides the player there; a bubble lists what it holds.
var storage_visit: StorageVisit
## The neighbouring hamlet's folk: the cursor talks over the one by the well.
var hamlet_folk: HamletFolk
## What lies about in a story's place to be taken (Neskon's village; null:
## none): find_at(screen_pos), take_at(screen_pos), fetch_at(screen_pos,
## spearmen) for the spearmen, and what a story has him
## look at there: look_at_point(screen_pos) -> its key, "" for none.
var finds: Node
## Splintered Bog's great stone, with a choice by night (CircleRefuge; null:
## none): find_at(screen_pos), take_at(screen_pos).
var circle: Node
## The selection box (left-drag), on the level's HUD (screen pixels, like
## the mouse), under the UI layer.
var box: SelectionBox
## A story's own right-click targets (RoadHome: the burning ruins):
## story_target(screen_pos) -> what is there, or null; a right click on one
## with spearmen selected goes to story_order(target, their indices, the
## player selected too) -> true if that took the order.
var story_target: Callable
var story_order: Callable
## The burning building outlined under the cursor (_outline_fire), and
## whether one is (it may be out and gone by now).
var _outlined_fire: CentralFire
var _fire_outlined := false
## A story's right click on a villager with the lord selected (Splintered
## Bog: a carpenter asked along to the Quarry): story_lead(worker, do) ->
## true if the story takes it (`do` false: only asked, for the cursor).
var story_lead: Callable
## Someone to talk to who is not one of the village's units (Guests at the
## fire): talk_to(screen pos, do) -> true if there is one there (`do`: the
## lord, selected, rides over and talks; false: only asked, for the cursor).
var talk_to: Callable
## The village is the player's to command (Chapter I: not until the lord is
## home): only then can its villagers and buildings be hovered and picked.
var village_ours := true
## A story's own people the player commands (RoadHome: the travellers):
## story_units() -> their figures (Sprite3D, null for one not out now - an
## index stays its person's), picked, Shift-picked and boxed like the
## spearmen; a right click with some of them selected goes to
## story_command(their indices, screen pos) -> true if they took it.
var story_units: Callable
var story_command: Callable
var story_selected: Array[int] = []
## Dev (--spots=all): show every spot, whatever goes there.
var all_spots := false
## The boat cursor's last answer (_boat_cursor): [key, kind] - a water path
## is not looked for again until the cursor or the boat moves on a step.
var _boat_cursor_memo := []
## The unit under the cursor: {kind: "spearman" / "villager" / "player",
## index, sprite}, or empty.
var hover_unit := {}
## The soldiers selected who take orders of their own: not those at a ram or a
## trebuchet, which is ordered about as a whole.
func _soldiers(all := false) -> Array[int]:
	var sp := map.spearmen()
	var out: Array[int] = []
	out.assign((range(sp.count()) if all else Array(sp.selection())).filter(func(i: int) -> bool:
		return sp.man(i) != null and sp.man(i).haul == null))
	return out


## The player's own attacks (a right click on an enemy with him selected).
var lord: LordStrike
## The outlaws (a level that has them: Chapter1), null if none.
var outlaws: Outlaws
## Building for the settlement: the build bar, its pegs and the road tool
## (off on a journey, with no village about to build for).
var settle := true
## Input prompts over the land (WorldPrompts; ours, made on first use).
var prompts: WorldPrompts
## The control groups, and what their number keys do (_group_key).
var groups: ControlGroups
## The building sites' tags (SiteLabels sets itself): a click on one picks
## its site.
var site_tags: SiteLabels


## The world's parts these controls work on (after setup).
func setup_world(p_map: Land, p_zones: Zones, p_spots: BuildSpots, p_build_bar: BuildBar,
		p_storage: Storage, p_storage_visit: StorageVisit) -> void:
	map = p_map
	zones = p_zones
	spots = p_spots
	build_bar = p_build_bar
	storage = p_storage
	storage_visit = p_storage_visit
	lord = LordStrike.new()
	lord.name = "LordStrike"
	add_child(lord)
	lord.setup(player, map.monsters(), map.nests())
	lord.beasts = map.beasts()
	groups = ControlGroups.new()
	groups.name = "ControlGroups"
	add_child(groups)
	groups.setup(map, player, rig)
	box = SelectionBox.new()
	box.name = "SelectionBox"
	box.grid = rig.view_scale
	(get_parent() as Level).hud.add_child(box)
	soldier_builders = SoldierBuilders.new()
	soldier_builders.name = "SoldierBuilders"
	add_child(soldier_builders)
	soldier_builders.setup(map)
	build_bar.allowed = func() -> bool: return settle and enabled and not map.road_tool
	build_bar.person = builder_picked
	build_bar.picked.connect(func(b: String) -> void:
		start_placing(b)
		sound.emit("plop_high"))


func _process(delta: float) -> void:
	if map == null:
		return
	super._process(delta)
	zones.soldiers = not _crew_men.is_empty() if placing() else builder_picked().get("soldiers", false)
	build_bar.soldiers = zones.soldiers
	if placing() and (not settle or map.road_tool or not enabled):
		stop_placing()
	spots.show_all = all_spots or placing()
	spots.suppressed = map.road_tool or _mouse_over_ui or not settle
	if placing():
		_show_placing()
	_carry_prompt()
	_climb_prompt()
	_ram_prompt()
	_trebuchet_prompt()


## What a right click at `pos` would do (PlayerControls shows it as the
## cursor): the spearmen guard someone or something there, or attack a
## nest; the player carries a fallen villager home (the hand), looks into a
## storage, rides up to the hamlet's talker, or rides there (walk) - else
## the plain arrow (over him, off the ground, with the road tool out). While
## a building is placed: the mallet where a click puts it, striking while the
## button is down.
func _cursor_at(pos: Vector2) -> StringName:
	if map == null or map.road_tool:
		return &"pointer"
	if placing():
		var t := _try_at(pos)
		if t.is_empty() or not t[2].ok:
			return &"pointer"
		return &"build_down" if _lmb_down.x >= 0.0 else &"build"
	if not _fallen_at(pos).is_empty():
		return &"hand"
	if map.spearmen().selected() < 0 and neutral.any(func(n: Node) -> bool: return n.pointed(pos) != null):
		return &"talk"
	if _enemy_at(pos) != null:
		return &"attack"
	var throws := _trebuchet_does(pos)
	if throws != "":
		return &"attack" if throws == "throw" else &"pointer" if throws == "short" else &"hand"
	var ram_does := _ram_does(pos)
	if ram_does != "":
		return &"attack" if ram_does == "strike" else &"hand"
	if _story_at(pos) != null and (not map.spearmen().selection().is_empty() or not story_selected.is_empty()):
		return STORY_CURSOR
	if _lead_at(pos, false) or _talks_at(pos, false):
		return &"talk"
	if _carry_index(hover_unit) >= 0 or _down_man(hover_unit) >= 0:
		return &"hand" # (carry home: no cursor of its own yet)
	if _ladder_at(pos) != null:
		return &"guard"
	var target := _charge_at(pos)
	if target != null:
		return &"attack" if target is Nests.Nest else &"guard"
	var boat_kind := _boat_cursor(pos)
	if boat_kind != &"":
		return boat_kind
	if finds and not map.spearmen().selection().is_empty() and finds.fetch_under(pos):
		return &"hand"
	if not player.selected:
		return &"walk" if (not story_selected.is_empty() or not map.spearmen().selection().is_empty()) \
			and ground_at(pos) != null else &"pointer"
	var talker := hamlet_folk.talker_sprite() if hamlet_folk else null
	if talker and UnitPicking.nearest(pos, [talker], rig.camera, PICK_SLACK) >= 0:
		return &"talk"
	if circle and circle.find_at(pos):
		return &"guard"
	if finds and finds.find_at(pos) != null:
		return &"hand"
	if finds and finds.look_at_point(pos) != "":
		return &"look"
	if village_ours and not _pile_at(pos).is_empty():
		return &"hand" # (pick a loose pile up: StorageVisit.pick_up)
	var b := pick_building(pos)
	if _stores(b):
		return &"look"
	if hover_unit.get("kind", "") == "player" or ground_at(pos) == null:
		return &"pointer"
	return &"walk"


## The map's keys, over the player's: the control groups'.
func _key(k: InputEventKey) -> void:
	if not _group_key(k):
		super._key(k)


## A number key: Ctrl or Cmd saves those selected as that group, Shift adds
## them to it, on its own it selects the group (recall_group). (Alt is the
## test fight's: Chapter1.dev_fighter.)
func _group_key(k: InputEventKey) -> bool:
	var n := k.physical_keycode - KEY_0
	if n < 1 or n > ControlGroups.COUNT or k.alt_pressed or groups == null:
		return false
	if k.ctrl_pressed or k.meta_pressed:
		if groups.save(n):
			sound.emit("plop_high")
	elif k.shift_pressed:
		if groups.add(n):
			sound.emit("plop_high")
	else:
		recall_group(n)
	return true


## Selects group `n` and lets go of everyone else (its number key, a click on
## its card); again right away: the camera goes there.
func recall_group(n: int) -> void:
	if not enabled or groups == null:
		return
	var men := groups.men(n)
	var with_lord := groups.has_lord(n)
	if men.is_empty() and not with_lord:
		return
	if groups.twice(n):
		groups.look(n)
	close_bar()
	map.set_selected_building(null)
	map.drop_worker()
	story_selected.clear()
	_let_go_outlaw()
	for f in map.folks():
		if f.boats:
			f.boats.select(null)
	map.spearmen().select_many(men)
	player.selected = with_lord
	sound.emit("plop_high")


## Selects only the player (left click on him, Space): right clicks then
## ride him about. Selecting a villager, a building or (without Shift) a
## spearman lets go of him again.
func select_player() -> void:
	map.set_selected_building(null)
	map.drop_worker()
	map.spearmen().select(-1)
	story_selected.clear()
	_let_go_outlaw()
	player.selected = true


## The outlaw selected (his details shown) is let go.
func _let_go_outlaw() -> void:
	if outlaws:
		outlaws.select(-1)


## Esc puts back the building being placed, shuts the build bar, cancels the
## road (then puts the tool away), lets go
## of the player and spearmen, the villager, the building or cell - else
## opens the pause menu.
func _escape() -> void:
	if placing():
		stop_placing()
	elif build_bar.is_open():
		close_bar()
	elif map.road_tool and map.road_drawing():
		map.road_cancel()
	elif map.road_tool:
		map.set_road_tool(false)
	elif player.selected or map.spearmen().selected() >= 0 or not story_selected.is_empty():
		player.selected = false
		map.spearmen().select(-1)
		story_selected.clear()
	elif map.picked_folk().selected_worker() >= 0:
		map.drop_worker()
	elif outlaws and outlaws.selected() >= 0:
		outlaws.select(-1)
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
		hover_unit = {} if placing() else _fallen_or_unit(pos)
		var b := pick_building(pos) if hover_unit.is_empty() and not _dragging and not placing() else null
		map.set_hovered_building(b)
		map.set_hovered(map.cells[b.cell_id] if b else _cell_at(hit))


## The man the last left click was on (null: none), and whether the press
## under way is the second of a double click (_select_kind).
var _clicked_man: Spearmen.Spearman
var _double := false


## With the road tool a left press builds (Shift: removes).
func _left_pressed(mb: InputEventMouseButton) -> bool:
	_double = mb.double_click
	if map.road_tool:
		map.road_click(mb.shift_pressed)
		return true
	return false


## With the road tool a right press cancels the road being drawn, while a
## building is placed it puts that back (and gives no orders).
func _right_pressed(_mb: InputEventMouseButton) -> bool:
	if placing():
		stop_placing()
		sound.emit("plop_high")
		return true
	if not map.road_tool:
		return false
	if map.road_drawing():
		map.road_cancel()
	return true


func _left_drag(from: Vector2, to: Vector2) -> void:
	if placing():
		return
	box.show_box(from, to)


func _left_drag_end(_from: Vector2, to: Vector2, shift: bool) -> void:
	if placing(): # (a click, the hand slipped)
		_place_click(to, shift)
		return
	_finish_box(shift)


## Left click (released close to where it was pressed): the player, a
## spearman or a villager is selected (Shift+click: the player or a spearman
## joins or leaves the selection), else a building. On the ground
## the cell is selected and everyone let go of. While a building is placed:
## it goes there (_place_click).
func _left_click(pos: Vector2, shift: bool) -> void:
	if placing():
		_place_click(pos, shift)
		return
	var sp := map.spearmen()
	# The second click on a man: all of his kind (he may have walked on from
	# under the cursor since the first).
	var twice := _clicked_man if _double else null
	_clicked_man = null
	_double = false
	if twice != null and sp.index_of(twice) >= 0:
		sp.select_many(sp.of_arm(twice.arm, twice), shift)
		sound.emit("plop_high")
		return
	# Units first: they stand in front of buildings and ground.
	var u := pick_unit(pos)
	var b := pick_building(pos) if u.is_empty() else null
	if b == null and u.is_empty() and village_ours and site_tags != null:
		b = site_tags.site_at(pos) # (a palisade's site has no building to click)
	# A transport boat (Boats.CAPTAINED) under the cursor, units and
	# buildings first: it is selected alone.
	var fleet := _boats_at(pos) if u.is_empty() and b == null else null
	var bt: Boats.Boat = fleet.pick(pos, rig.camera) if fleet else null
	var hit := false
	for n in neutral: # (each of them: the others' panels shut)
		hit = n.left_click(pos, u.is_empty() and b == null and bt == null) or hit
	if hit:
		sound.emit("plop_high")
		return
	if bt != null:
		_let_go_outlaw()
		map.set_selected_building(null)
		map.drop_worker()
		map.spearmen().select(-1)
		story_selected.clear()
		player.selected = false
		for f in map.folks(): # (one boat at a time, whosever)
			if f.boats and f.boats != fleet:
				f.boats.select(null)
		fleet.select(bt)
		sound.emit("plop_high")
		return
	for f in map.folks():
		if f.boats:
			f.boats.select(null)
	if u.is_empty() and b == null:
		u = _near_player(pos) # (a miss beside him: he was meant)
	if u.get("kind", "") != "outlaw":
		_let_go_outlaw()
	if u.is_empty() and b == null:
		map.drop_worker()
		story_selected.clear()
		map.set_selected(_pick(pos))
		sound.emit("plop_high")
		# A click on nothing lets go of the lord and the spearmen too.
		player.selected = false
		map.spearmen().select(-1)
		return
	sound.emit("plop_high")
	match u.get("kind", ""):
		"player":
			if shift:
				map.set_selected_building(null)
				map.drop_worker()
				player.selected = not player.selected
			else:
				select_player()
		"spearman":
			map.set_selected_building(null)
			map.drop_worker()
			_clicked_man = sp.man(u["index"]) if sp.man(u["index"]).haul == null else null
			if shift:
				sp.toggle(u["index"])
			else:
				player.selected = false
				story_selected.clear()
				sp.select(u["index"])
		"story":
			map.set_selected_building(null)
			map.drop_worker()
			var k: int = u["index"]
			if shift:
				if story_selected.has(k):
					story_selected.erase(k)
				else:
					story_selected.append(k)
			else:
				player.selected = false
				sp.select(-1)
				story_selected = [k]
		"villager":
			map.set_selected_building(null)
			sp.select(-1)
			story_selected.clear()
			(u["folk"] as Villagers).select_worker(u["index"]) # (lets go of the player)
		"cart":
			# An ox cart: its driver, or the station while nobody drives it.
			story_selected.clear()
			var w: Villagers.Worker = u["cart"].driver
			if w != null and w.cart == u["cart"]:
				map.set_selected_building(null)
				sp.select(-1)
				w.folk.select_worker(w.folk.index_of_worker(w))
			else:
				map.set_selected_building(u["cart"].station)
		"outlaw":
			# (Who he is, what he does: lets go of everyone else.)
			map.set_selected_building(null)
			map.drop_worker()
			sp.select(-1)
			story_selected.clear()
			player.selected = false
			outlaws.select(u["index"])
		_:
			story_selected.clear()
			map.set_selected_building(b) # (lets go of the player and spearmen)


## Right click: orders for whoever is selected - on an enemy (a monster or
## a nest) all of them attack it (_attack_click); else the spearmen guard
## what is under the cursor (_assign_click; Shift: every spearman), the
## player rides there (ride_click). Spearmen selected with him, given
## nothing to guard, escort him; without him, they go there (_send_click).
func _right_click(pos: Vector2, shift: bool) -> void:
	if neutral.any(func(n: Node) -> bool: return n.right_click(pos)):
		sound.emit("plop_high")
		return
	if _boat_click(pos) or _trip_click(pos) or _watch_click(pos):
		return
	if not _fallen_at(pos).is_empty(): # (before the beasts round them)
		_carry_click(pos, shift)
		return
	if _attack_click(pos, shift):
		return
	if _trebuchet_click(pos) or _ram_click(pos):
		return
	if _lead_at(pos, true) or _talks_at(pos, true):
		sound.emit("plop_high")
		return
	# A story's own people selected: their order first (they go along with
	# the spearmen's and his).
	var told := not story_selected.is_empty() and story_command.is_valid() \
		and bool(story_command.call(story_selected.duplicate(), pos))
	if _story_click(pos):
		return
	if told and map.spearmen().selection().is_empty() and not player.selected:
		sound.emit("plop_high")
		return
	# A story place's find (Neskon's village): the spearmen fetch it home,
	# he rides along and packs what he can.
	if finds and not map.spearmen().selection().is_empty() and finds.fetch_at(pos, map.spearmen().selection()):
		if player.selected:
			ride_click(pos)
		sound.emit("plop_high")
		return
	var guarding := _assign_click(pos, shift)
	if not player.selected:
		if not guarding:
			_send_click(pos, shift)
		return
	if not guarding:
		var sp := map.spearmen()
		for i in _soldiers():
			sp.assign(i, player, true) # (a new order each time: off with him, whatever they fight)
	ride_click(pos)
	if not guarding: # (else _assign_click plopped)
		sound.emit("plop_high")


## `b` is a storage of one of the settlements.
func _stores(b: PlacedBuilding) -> bool:
	return b != null and map.town_of(b).storage.storages().has(b)


## The loose pile's stack at `pos`, whichever settlement's (Storage.pile_stack_at).
func _pile_at(pos: Vector2) -> Array:
	for t in map.settlements:
		var stack := t.storage.pile_stack_at(pos, rig.camera)
		if not stack.is_empty():
			return stack
	if map.ox_carts: # (an ox cart's load, spilled on the road)
		return map.ox_carts.loose.pile_stack_at(pos, rig.camera)
	return []


## An ox carriers' station selected, a right click on another place's fire or
## building: its cart drives there, or no more (OxCarts).
func _trip_click(pos: Vector2) -> bool:
	if map.ox_carts == null or map.selected_building == null:
		return false
	var c: Node3D = map.ox_carts.cart_at(map.selected_building)
	var to := pick_building(pos) if c != null else null
	if to == null or to.town == c.town or map.town_of(to).id != to.town:
		return false
	map.ox_carts.toggle_place(c, to.town)
	sound.emit("plop_high")
	return true


## The settlement's boats one of which is under the cursor (else null).
func _boats_at(pos: Vector2) -> Boats:
	for f in map.folks():
		if f.boats and f.boats.pick(pos, rig.camera) != null:
			return f.boats
	return null


## Right clicks for boats (Boats, Villagers.boat_order): spearmen selected
## and a transport boat under the cursor - they walk to it and go aboard;
## a boat selected - on a storage or a loose pile by the water it lands
## there and its captain loads the goods aboard, on open water it sails
## there, on the ground it lands at the bank nearest (whoever is aboard
## steps off, the goods are set down on the bank). False: not for boats.
func _boat_click(pos: Vector2) -> bool:
	var boats := map.boat_folk().boats
	if boats == null:
		return false
	for f in map.folks():
		if f.boats:
			f.boats.spearmen = map.spearmen()
			f.boats.lord = player
			if f.boats.lord_boat != null:
				boats = f.boats
	# The lord aboard: a right click ashore, with the boat lying at a bank,
	# takes him off there and on to it; out on the water he stays aboard.
	if player.selected and boats.lord_boat != null:
		var lb := boats.lord_boat
		var at := boats.landing_of(lb)
		var hit: Variant = ground_at(pos)
		if at.is_finite() and hit != null and not map.generator.is_water(Vector2((hit as Vector3).x, (hit as Vector3).z), 0.05):
			boats.lord_off(at)
			return false # (on to ride_click: he rides there)
		if _soldiers().is_empty():
			return true
	var men := _soldiers()
	if not men.is_empty() or player.selected:
		var aboard := boats.lord_boat != null
		boats = _boats_at(pos)
		if boats == null:
			return false
		var target := boats.pick(pos, rig.camera)
		var went := boats.board_men(target, men) if not men.is_empty() else 0
		if player.selected and not aboard and boats.board_lord(target, player):
			went += 1
		if went > 0:
			sound.emit("plop_high")
			show_walk(Vector3(boats.landing_of(target).x, 0.0, boats.landing_of(target).y))
		return true
	var vs := map.boat_folk()
	boats = vs.boats
	var b := boats.selected
	if b == null or not boats.fleet.has(b):
		return false
	var hit: Variant = ground_at(pos)
	# Goods to load: a storage, or a loose pile's stack.
	var store := pick_building(pos)
	if store and vs.storage.storages().has(store) and int(Boats.CARGO_CAP.get(b.kind, 0)) > 0:
		var door := Storage.door(store)
		if vs.boat_order(b, "load", door, store):
			sound.emit("plop_high")
			show_sail(Vector3(door.x, map.generator.surface_at(door), door.y))
		return true
	var stack := vs.storage.pile_stack_at(pos, rig.camera) if int(Boats.CARGO_CAP.get(b.kind, 0)) > 0 else []
	if not stack.is_empty():
		var pile: Storage.Pile = stack[0]
		if vs.boat_order(b, "load", pile.pos, pile):
			sound.emit("plop_high")
			show_sail(stack[2])
		return true
	# A boatyard (any: its piers, shed, slip): there, into the slip or
	# alongside.
	var yard := _yard_under(pos, hit)
	if yard:
		var spot := boats.dock(b, yard, false)
		if vs.boat_order(b, "dock", _yard_point(yard), yard):
			sound.emit("plop_high")
			if not spot.is_empty():
				show_sail(Vector3(spot[0].x, boats.water_y(spot[0]), spot[0].y))
		return true
	if hit == null:
		return true
	var p: Vector3 = hit
	var at := Vector2(p.x, p.z)
	var kind := "sail" if map.generator.is_water(at, -0.05) else "land"
	if kind == "sail":
		var to := boats.clear_spot(b, at)
		if to != at:
			at = to
			p = Vector3(at.x, p.y, at.y)
	if vs.boat_order(b, kind, at):
		sound.emit("plop_high")
		show_sail(Vector3(p.x, boats.water_y(at) if kind == "sail" else p.y, p.z))
	return true


## What a right click at `pos` would have the selected boat do, as a
## PixelCursor kind (as _boat_click takes it): the hand over goods it can
## load, the pennant over water it can sail to or a bank it can land at,
## the plain arrow where its captain could not go (no captain, no way
## there). &"": no boat selected - the other rules decide.
func _boat_cursor(pos: Vector2) -> StringName:
	var boats := map.boat_folk().boats
	if boats == null or player.selected or not map.spearmen().selection().is_empty():
		return &""
	var b := boats.selected
	if b == null or not boats.fleet.has(b):
		return &""
	if not Boats.captained(b) or b.captain == null:
		return &"pointer"
	var vs := map.boat_folk()
	var loads := int(Boats.CARGO_CAP.get(b.kind, 0)) > 0
	var store := pick_building(pos)
	if store and vs.storage.storages().has(store) and loads:
		return _boat_cursor_for(b, "load", Storage.door(store), &"hand")
	var stack := vs.storage.pile_stack_at(pos, rig.camera) if loads else []
	if not stack.is_empty():
		return _boat_cursor_for(b, "load", (stack[0] as Storage.Pile).pos, &"hand")
	var hit: Variant = ground_at(pos)
	var yard := _yard_under(pos, hit)
	if yard:
		return _boat_cursor_for(b, "dock", _yard_point(yard), &"sail")
	if hit == null:
		return &"pointer"
	var at := Vector2((hit as Vector3).x, (hit as Vector3).z)
	var kind := "sail" if map.generator.is_water(at, -0.05) else "land"
	return _boat_cursor_for(b, kind, at, &"sail")


## The boatyard under the cursor: picked (its shed, piers) or its footprint
## holding the ground or water there (its slip). Any yard, ours or not.
func _yard_under(pos: Vector2, hit: Variant) -> PlacedBuilding:
	var cam := rig.camera
	var boats := map.boat_folk().boats
	var at := Vector2((hit as Vector3).x, (hit as Vector3).z) if hit != null else Vector2.INF
	# (On another building's ground - a fishers hut's pier beside the yard,
	# whose box the yard's reaches over - that one, not the yard.)
	if at.is_finite():
		var on := boats.building_at(at)
		if on and on.def_id != "boatyard":
			return null
	var bd := map.pick_building(cam.project_ray_origin(pos), cam.project_ray_normal(pos))
	if bd and bd.def_id == "boatyard":
		return bd
	if at.is_finite():
		return boats.yard_at(at)
	return null


## A point inside `yard`'s footprint (Boats.yard_at finds it by this).
func _yard_point(yard: PlacedBuilding) -> Vector2:
	var c := Vector2.ZERO
	for q in yard.footprint:
		c += q
	return c / maxf(yard.footprint.size(), 1.0) if not yard.footprint.is_empty() else Vector2(yard.node.global_position.x, yard.node.global_position.z)


## `shows` if the boat would take the order (Villagers.can_order), else the
## plain arrow - remembered while the spot and the boat stay on one step.
func _boat_cursor_for(b: Boats.Boat, kind: String, to: Vector2, shows: StringName) -> StringName:
	var key := [b, kind, Vector2i((to / 0.8).round()), Vector2i((b.pos / 2.0).round()), map.boat_folk().boats.cargo_total(b)]
	if _boat_cursor_memo.size() == 2 and _boat_cursor_memo[0] == key:
		return _boat_cursor_memo[1]
	var kind_shown := shows if map.boat_folk().can_order(b, kind, to) else &"pointer"
	_boat_cursor_memo = [key, kind_shown]
	return kind_shown


## A story's target under the cursor (story_target), or null.
func _story_at(pos: Vector2) -> Variant:
	return story_target.call(pos) if story_target.is_valid() else null


## A right click on a story's target with spearmen selected: the story
## gives them their order (story_order). False if nothing took it.
func _story_click(pos: Vector2) -> bool:
	var t: Variant = _story_at(pos)
	var men := map.spearmen().selection()
	if t == null or men.is_empty() or not story_order.is_valid() or not story_order.call(t, men, player.selected):
		return false
	sound.emit("plop_high")
	return true


## The lord selected, a villager under the cursor the story asks along
## (story_lead; `do`: the click itself).
func _lead_at(pos: Vector2, do: bool) -> bool:
	if not story_lead.is_valid() or not player.selected or map == null:
		return false
	var u := pick_unit(pos, ["villager"])
	if u.get("kind", "") != "villager":
		return false
	return bool(story_lead.call((u["folk"] as Villagers).worker(u["index"]), do))


func _talks_at(pos: Vector2, do: bool) -> bool:
	return talk_to.is_valid() and player.selected and map != null and bool(talk_to.call(pos, do))


## The villager selected, with neither soldiers nor the lord (null: none).
func _picked_villager() -> Villagers.Worker:
	if map == null or player.selected or not map.spearmen().selection().is_empty():
		return null
	return map.picked_folk().worker(map.picked_folk().selected_worker())


## The lookout under the cursor that the villager or the lord selected (no
## soldiers with him: they go) can be sent up (null: none).
func _ladder_at(pos: Vector2) -> Spearmen.HUGE_ROCK:
	if map == null or map.watch == null or not map.spearmen().selection().is_empty() or map.generator.rocks.is_empty():
		return null
	var who: Object = player if player.selected else _picked_villager()
	if who == null or not map.watch._can(who):
		return null
	var rock := _rock_at(pos)
	return rock if rock != null and rock.ladder else null


## A right click with a villager selected: up the lookout there - one who
## keeps watch already, anywhere else: down from it (Lookouts).
func _watch_click(pos: Vector2) -> bool:
	var w := _picked_villager()
	if w == null or map.watch == null:
		return false
	var rock := _ladder_at(pos)
	if rock != null:
		if not map.watch.send(w, rock):
			return false
	elif map.watch.keeps(w):
		map.watch.call_off(w)
	else:
		return false
	sound.emit("plop_high")
	return true


## The fallen one (villager, or his own man) right under `pos` while the lord
## is selected, as pick_unit; else empty. They come before whatever stands
## about them (the user, 2026-12-23: "I could not carry the fallen mason",
## the clicks went to the beasts near by).
func _fallen_at(pos: Vector2) -> Dictionary:
	if not player.selected or map == null:
		return {}
	var down := units_of(["spearman", "villager"]).filter(func(u: Dictionary) -> bool:
		return _carry_index(u) >= 0 or _down_man(u) >= 0)
	if down.is_empty():
		return {}
	var i := UnitPicking.nearest(pos, down.map(func(u: Dictionary) -> Sprite3D: return u.sprite), rig.camera, FALLEN_SLACK)
	return down[i] if i >= 0 else {}


func _fallen_or_unit(pos: Vector2) -> Dictionary:
	var u := _fallen_at(pos)
	return u if not u.is_empty() else pick_unit(pos)


## The lord goes for the fallen at `pos`; the soldiers selected with him
## fight the beast there, if one is, else they come along.
func _carry_click(pos: Vector2, shift: bool) -> void:
	var sp := map.spearmen()
	var enemy := _enemy_at(pos)
	for i in _soldiers(shift and enemy != null):
		if enemy is Nests.Nest:
			sp.assign(i, enemy)
		elif enemy != null:
			sp.attack(i, enemy)
		elif not sp.is_down(i):
			sp.assign(i, player, true)
	ride_click(pos)
	sound.emit("plop_high")


## The player rides to the spot - onto a storage, to its door to look in
## (its bubble opens there); onto a loose pile, to pack its good; onto a
## fallen villager, to carry them home.
func ride_click(screen_pos: Vector2) -> void:
	var under := _fallen_or_unit(screen_pos)
	var fallen := _carry_index(under)
	var folk: Villagers = under.get("folk")
	if fallen < 0 and _down_man(under) >= 0 and map.spearmen().carry_back(_down_man(under), player):
		storage_visit.end()
		_let_go_lord_attack()
		show_walk(under.sprite.global_position)
		return
	if fallen >= 0 and folk.carry_home(fallen, player, map.settlements):
		storage_visit.end()
		_let_go_lord_attack()
		show_walk(folk.worker(fallen).sprite.global_position)
		return
	if circle and circle.take_at(screen_pos):
		_let_go_lord_attack()
		return
	if finds and finds.take_at(screen_pos):
		_let_go_lord_attack()
		return
	# A loose pile's stack: he rides over and packs that good (no list).
	var stack := _pile_at(screen_pos) if village_ours else []
	if not stack.is_empty():
		_let_go_lord_attack()
		storage_visit.pick_up(stack)
		show_walk(stack[2])
		return
	var b := pick_building(screen_pos)
	if _stores(b):
		storage_visit.visit(b)
		return
	var hit: Variant = ground_at(screen_pos)
	var rock := _rock_at(screen_pos)
	if _ladder_at(screen_pos) != null:
		storage_visit.end()
		_let_go_lord_attack()
		if map.watch.send(player, rock):
			show_walk(rock.ways[0][0])
		return
	if rock != null:
		hit = rock.ways[0][0] # (no horse climbs: he waits at its foot)
	if hit == null:
		return
	var p: Vector3 = hit
	storage_visit.end()
	_let_go_lord_attack()
	player.walk_to(Vector2(p.x, p.z))
	show_walk(p)


## The fallen villager (Villagers.is_down) that picked unit `u` is, whom a
## right click would have the player carry home: their index, -1 if none (or
## he is not selected).
func _carry_index(u: Dictionary) -> int:
	if not player.selected or player.carries_person() or u.get("kind", "") != "villager":
		return -1
	var i: int = u["index"]
	return i if (u["folk"] as Villagers).is_down(i) else -1


## As _carry_index, for one of his own men lying unconscious
## (Spearmen.is_down: Harl, Odo, Neskon).
func _down_man(u: Dictionary) -> int:
	if not player.selected or player.carries_person() or u.get("kind", "") != "spearman":
		return -1
	return u["index"] if map.spearmen().is_down(u["index"]) else -1


## "[RMB] Pick up" over the fallen villager under the cursor while the
## player is selected.
func _carry_prompt() -> void:
	var i := _carry_index(hover_unit) if enabled else -1
	var man := _down_man(hover_unit) if enabled and i < 0 else -1
	var nurse := false # (soldiers alone selected: they stay by him, _assign_click)
	if enabled and i < 0 and man < 0 and hover_unit.get("kind", "") == "spearman" \
			and not map.spearmen().selection().is_empty() and map.spearmen().is_down(hover_unit["index"]):
		man = hover_unit["index"]
		nurse = true
	if (i >= 0 or man >= 0) and _fallen_at(_mouse_pos).is_empty() and _enemy_at(_mouse_pos) != null:
		i = -1 # (a click here goes to the beast)
		man = -1
	_ride_prompt()
	if i < 0 and man < 0:
		if prompts:
			prompts.remove("carry_home")
		return
	_make_prompts()
	if man >= 0:
		prompts.put("carry_home", "[RMB] Look after him" if nurse else "[RMB] Carry him back", map.spearmen().man(man).sprite, CARRY_LIFT)
		return
	prompts.put("carry_home", "[RMB] Pick up", (hover_unit["folk"] as Villagers).worker(i).sprite, CARRY_LIFT)


func _make_prompts() -> void:
	if prompts == null:
		prompts = WorldPrompts.new()
		prompts.setup(get_parent() as Level)
		get_parent().add_child(prompts)


## Someone picked up and he stands: where to with them.
func _ride_prompt() -> void:
	var on := enabled and player.selected and player.carries_person() and not player.is_moving() and map.settlements.size() > 1
	if not on:
		if prompts and prompts.has("ride_home"):
			prompts.remove("ride_home")
	else:
		_make_prompts()
		prompts.put("ride_home", "[RMB] Ride to a village", player, 2.6)


## A selection box was dragged: the spearmen and the player in it are
## selected (Shift: added to those selected). An empty box clears the
## selection (Shift: keeps it).
func _finish_box(add: bool) -> void:
	var picked := spearmen_in(box.box())
	var with_player := in_box(player.sprite(), box.box())
	var stories := story_in(box.box())
	box.hide_box()
	if picked.is_empty() and not with_player and stories.is_empty() and add:
		return
	if not picked.is_empty() or with_player or not stories.is_empty():
		map.set_selected_building(null)
		map.drop_worker()
		_let_go_outlaw()
		sound.emit("plop_high")
	map.spearmen().select_many(picked, add)
	player.selected = with_player or (add and player.selected)
	if add:
		for k in stories:
			if not story_selected.has(k):
				story_selected.append(k)
	else:
		story_selected = stories


## A story's people (story_units) whose figure's middle lies in `r`.
func story_in(r: Rect2) -> Array[int]:
	var out: Array[int] = []
	for u in units_of(["story"]):
		if in_box(u.sprite, r):
			out.append(int(u.index))
	return out


## The figures of the story's people selected (still out).
func _story_selected_sprites() -> Array[Sprite3D]:
	var out: Array[Sprite3D] = []
	if not story_units.is_valid():
		return out
	var list: Array = story_units.call()
	for k in story_selected:
		if k < list.size() and list[k] != null and (list[k] as Sprite3D).visible:
			out.append(list[k])
	return out


## Spearmen whose figure's middle lies in `r` (window pixels).
func spearmen_in(r: Rect2) -> Array[int]:
	var out: Array[int] = []
	var sp := map.spearmen()
	for i in sp.count():
		if in_box(sp.man(i).sprite, r) and not sp.not_ours.has(sp.man(i)):
			out.append(i)
	return out


## Whether billboard sprite `s`'s figure has its middle in `r` (window
## pixels).
func in_box(s: Sprite3D, r: Rect2) -> bool:
	return UnitPicking.in_box(s, r, rig.camera)


## The player as a picked unit ({kind, index, sprite}) if screen point `p`
## is near him (PLAYER_NEAR_PX), else empty. For clicks that hit nothing.
func _near_player(p: Vector2) -> Dictionary:
	if not UnitPicking.is_near(p, player.sprite(), rig.camera, PLAYER_NEAR_PX):
		return {}
	return {"kind": "player", "index": -1, "sprite": player.sprite()}


## The unit under screen point `p` among `kinds` ("spearman", "villager",
## "player"): {kind, index, sprite} - the nearest whose sprite's frame is
## within PICK_SLACK window pixels; empty if none. Over a building only one
## right under it (no slack): a worker idling before its door doesn't take
## the building's clicks.
func pick_unit(p: Vector2, kinds: Array = UNIT_KINDS) -> Dictionary:
	var list := units_of(kinds)
	var slack := PICK_SLACK if pick_building(p) == null else 0.0
	var i := UnitPicking.nearest(p, list.map(func(u: Dictionary) -> Sprite3D: return u.sprite), rig.camera, slack)
	if i < 0 and village_ours and map.ox_carts and slack > 0.0 and kinds.has("villager"):
		var c: Node3D = map.ox_carts.pick(p, rig.camera)
		if c != null:
			return {"kind": "cart", "index": -1, "sprite": c.sprite, "cart": c}
	if i < 0 and kinds.has("spearman"):
		return _engine_at(p)
	return list[i] if i >= 0 else {}


## The ram or trebuchet under screen point `p` that is manned, as the first of
## its men (pick_unit; whoever picks one of them picks it); else empty.
func _engine_at(p: Vector2) -> Dictionary:
	var e: Object = trebuchets.pick(p, rig.camera) if trebuchets != null else null
	if e == null and rams != null:
		e = rams.pick(p, rig.camera)
	if e == null or (e.men as Array).is_empty():
		return {}
	var m: Spearmen.Spearman = e.men[0]
	return {"kind": "spearman", "index": map.spearmen().index_of(m), "sprite": m.sprite}


## The units of `kinds` that are out (shown): [{kind, index, sprite}].
func units_of(kinds: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if kinds.has("spearman"):
		var sp := map.spearmen()
		for i in sp.count():
			if sp.not_ours.has(sp.man(i)) or not sp.man(i).sprite.visible: # (or carried)
				continue
			out.append({"kind": "spearman", "index": i, "sprite": sp.man(i).sprite})
	if kinds.has("villager") and village_ours:
		for vs in map.folks():
			for i in vs.villager_count():
				var w := vs.worker(i)
				if w and w.sprite.visible:
					out.append({"kind": "villager", "index": i, "sprite": w.sprite, "folk": vs})
	if kinds.has("player") and player.sprite():
		out.append({"kind": "player", "index": -1, "sprite": player.sprite()})
	if kinds.has("story") and story_units.is_valid():
		var list: Array = story_units.call()
		for i in list.size():
			var st: Sprite3D = list[i]
			if st and st.visible:
				out.append({"kind": "story", "index": i, "sprite": st})
	if kinds.has("outlaw") and outlaws:
		for i in outlaws.count():
			var o := outlaws.outlaw(i)
			if o.sprite.visible and o.state != Outlaws.St.GONE:
				out.append({"kind": "outlaw", "index": i, "sprite": o.sprite})
	return out


## Outlines on units like the buildings': gold around the selected spearmen,
## villager or player, warm white around the one under the cursor (or, while
## a box is dragged, the spearmen and player in it).
func _update_outlines() -> void:
	var sp := map.spearmen()
	if _mouse_over_ui or map.road_tool or _dragging or placing():
		hover_unit = {}
	else:
		# (Units walk under a still cursor too.)
		hover_unit = _fallen_or_unit(_mouse_pos)
		if hover_unit.is_empty() and map.hovered_building == null:
			hover_unit = _near_player(_mouse_pos) # (what a click there takes)
		if not hover_unit.is_empty() and map.hovered_building:
			map.set_hovered_building(null)
	var targets := []
	var shown := {}
	var engines := {} # (a ram or trebuchet, for the men at it: its node -> selected)
	for i in sp.selection():
		shown[sp.man(i).sprite] = true
		if sp.man(i).haul != null:
			engines[sp.man(i).haul.node] = true
			continue
		targets.append([sp.man(i).sprite, true])
	var w := map.picked_folk().worker(map.picked_folk().selected_worker())
	if w and w.sprite.visible:
		targets.append([w.sprite, true])
		shown[w.sprite] = true
	if player.selected and player.sprite():
		targets.append([player.sprite(), true])
		shown[player.sprite()] = true
	for st in _story_selected_sprites():
		targets.append([st, true])
		shown[st] = true
	var o := outlaws.outlaw(outlaws.selected()) if outlaws else null
	if o and o.sprite.visible:
		targets.append([o.sprite, true])
		shown[o.sprite] = true
	if _dragging:
		for i in spearmen_in(box.box()):
			if shown.has(sp.man(i).sprite):
				continue
			if sp.man(i).haul != null:
				engines[sp.man(i).haul.node] = false
			else:
				targets.append([sp.man(i).sprite, false])
		for u in units_of(["story"]):
			if not shown.has(u.sprite) and in_box(u.sprite, box.box()):
				targets.append([u.sprite, false])
		if not shown.has(player.sprite()) and in_box(player.sprite(), box.box()):
			targets.append([player.sprite(), false])
	elif not hover_unit.is_empty() and not shown.has(hover_unit.sprite):
		var at := sp.man(hover_unit["index"]) if hover_unit.get("kind", "") == "spearman" else null
		if at != null and at.haul != null:
			engines[at.haul.node] = false
		else:
			targets.append([hover_unit.sprite, false])
	view.set_sprite_outlines(targets)
	view.set_engine_outlines(engines.keys().map(func(n: Node3D) -> Array: return [n, engines[n]]))
	# A transport boat under the cursor (nothing else there): its outline.
	for f in map.folks():
		var boats := f.boats
		if boats == null:
			continue
		var over := hover_unit.is_empty() and map.hovered_building == null and not _mouse_over_ui \
			and not _dragging and not placing() and not map.road_tool
		boats.set_hovered(boats.pick(_mouse_pos, rig.camera) if over else null)
	_outline_fire()


## The burning building under the cursor (the story's: story_target) in the
## hovered look, like the buildings - not while the cursor is on someone or
## a building, except with men selected: a right click sends them to the fire.
func _outline_fire() -> void:
	var fire: CentralFire = null
	if story_target.is_valid() and not (_mouse_over_ui or _dragging or map.road_tool or placing()) \
			and ((hover_unit.is_empty() and map.hovered_building == null)
				or not map.spearmen().selection().is_empty() or not story_selected.is_empty()):
		fire = _story_at(_mouse_pos) as CentralFire
	if fire == _outlined_fire and (fire != null or not _fire_outlined):
		return
	_outlined_fire = fire
	_fire_outlined = fire != null
	view.set_look_outlines(map.village().burning_parts(fire) if fire else [])


func _cell_at(hit: Variant) -> Cell:
	if hit == null:
		return null
	var p: Vector3 = hit
	var id := map.generator.cell_at(Vector2(p.x, p.z))
	return map.cells[id] if id >= 0 and map.cells[id].playable else null


## A right click on the ground with spearmen selected, not the player: they go
## and stand there (Spearmen.send; Shift: every spearman). False if it was no
## ground, or no one is selected.
func _send_click(pos: Vector2, all := false) -> bool:
	var sp := map.spearmen()
	var hit: Variant = ground_at(pos)
	var men := _soldiers(all)
	if _soldiers().is_empty() or hit == null:
		return false
	var at := Vector2((hit as Vector3).x, (hit as Vector3).z)
	sp.send(men, at, true) # (held there: Spearman.hold)
	show_walk(hit)
	sound.emit("plop_high")
	return true


## With spearmen selected: right-clicking a building or someone (another
## spearman, a villager, the player) makes it their charge - a monster nest,
## they attack it; with `all` (Shift) every spearman gets it. False if there
## was nothing to guard under the cursor (or no spearman selected).
func _assign_click(screen_pos: Vector2, all := false) -> bool:
	var sp := map.spearmen()
	if _soldiers().is_empty():
		return false
	var target := _guardable_at(screen_pos)
	if target == null:
		return false
	var given := false
	var men: Array = _soldiers(all)
	if target is Spearmen.HUGE_ROCK: # (room on top for few: the archers first)
		men = men.filter(func(i: int) -> bool: return sp.man(i).archer) + men.filter(func(i: int) -> bool: return not sp.man(i).archer)
	for i: int in men:
		if sp.man(i) != target: # (not the one it is)
			sp.assign(i, target, not (target is Nests.Nest))
			given = true
	if not given:
		return false
	sound.emit("plop_high")
	return true


## The enemy under the cursor that the selected can attack - a monster
## (first: they fly in front), an outlaw or a nest - or null (none there, or
## no spearman and not the player selected).
func _enemy_at(screen_pos: Vector2) -> Object:
	if not player.selected and map.spearmen().selection().is_empty():
		return null
	var cam := rig.camera
	if not player.selected and _soldiers().is_empty(): # (a ram or a trebuchet alone: only what stands still)
		return map.nests().pick(cam.project_ray_origin(screen_pos), cam.project_ray_normal(screen_pos))
	var m: Object = map.monsters().pick(screen_pos, cam)
	if m != null:
		return m
	m = map.beasts().pick(screen_pos, cam)
	if m != null:
		return m
	var o: Object = outlaws.pick(screen_pos, cam) if outlaws else null
	if o != null:
		return o
	return map.nests().pick(cam.project_ray_origin(screen_pos), cam.project_ray_normal(screen_pos))


## A right click on an enemy: the selected spearmen (Shift: every one) hunt
## the monster or poke the nest, the player (if selected) charges it. False
## if there is no enemy there.
func _attack_click(screen_pos: Vector2, all := false) -> bool:
	var enemy := _enemy_at(screen_pos)
	if enemy == null:
		return false
	var sp := map.spearmen()
	for i in _soldiers(all):
		if enemy is Nests.Nest:
			sp.assign(i, enemy)
		else:
			sp.attack(i, enemy)
	if enemy is Nests.Nest and rams != null:
		for r in rams.of(Array(sp.selection())):
			rams.ram_nest(r, enemy)
	if enemy is Nests.Nest and trebuchets != null:
		for e in trebuchets.of(Array(sp.selection())):
			if e.men.size() == Trebuchets.MEN:
				trebuchets.throw_at_nest(e, enemy)
	if player.selected and not player.carries_person(): # (his hands are full)
		storage_visit.end()
		# (One attack at a time: the other's let go first, his pace with it.)
		if enemy is Outlaws.Outlaw:
			lord.stop()
			outlaws.lord_attack(enemy)
		else:
			_let_go_lord_attack()
			lord.attack(enemy)
	sound.emit("plop_high")
	return true


## The lord's attack on an outlaw (Outlaws.lord_attack) ends.
func _let_go_lord_attack() -> void:
	if outlaws:
		outlaws.lord_stop()


## The selected spearmen guarding someone draw a line to them (and the
## player to whom he follows, as everywhere).
func _follow_pairs() -> Array:
	var out := super._follow_pairs()
	if map == null:
		return out
	var sp := map.spearmen()
	for i in sp.selection():
		var s := sp.man(i)
		var to: Variant = _unit_feet(s.charge) if s else null
		if to != null:
			out.append([s.sprite.global_position, to])
	return out


## The feet (world) of `t` if it is a unit out in the open - the player, a
## spearman, a villager not indoors - else null (a building, a nest, gone).
func _unit_feet(t: Object) -> Variant:
	if t == null or not is_instance_valid(t):
		return null
	if t == player:
		return player.sprite().global_position if player.sprite() else null
	if t is Spearmen.Spearman:
		return (t as Spearmen.Spearman).sprite.global_position if map.spearmen().index_of(t) >= 0 else null
	if t is Villagers.Worker:
		var w := t as Villagers.Worker
		return w.sprite.global_position if w.folk.has_worker(w) and w.sprite.visible else null
	return null


## What the spearmen would guard (or attack) at the cursor: someone, a
## monster nest or a building (else null).
func _guardable_at(screen_pos: Vector2) -> Object:
	var sp := map.spearmen()
	var u := pick_unit(screen_pos)
	match u.get("kind", ""):
		"spearman":
			return sp.man(u["index"])
		"villager":
			return (u["folk"] as Villagers).worker(u["index"])
		"player":
			return player
		"cart":
			return u["cart"]
	var cam := rig.camera
	var nest: Object = map.nests().pick(cam.project_ray_origin(screen_pos), cam.project_ray_normal(screen_pos))
	if nest != null:
		return nest
	var b := pick_building(screen_pos)
	var rock := _rock_at(screen_pos)
	if rock == null:
		return b
	# (A house standing before the rock is the house.)
	var origin := cam.project_ray_origin(screen_pos)
	var before := b != null and (b.node.global_position - origin).dot(cam.project_ray_normal(screen_pos)) \
		< rock.ray_distance(origin, cam.project_ray_normal(screen_pos))
	return b if before else rock


## The huge rock under the cursor that soldiers can climb (else null).
func _rock_at(screen_pos: Vector2) -> Spearmen.HUGE_ROCK:
	var cam := rig.camera
	var origin := cam.project_ray_origin(screen_pos)
	var dir := cam.project_ray_normal(screen_pos)
	var best: Spearmen.HUGE_ROCK = null
	var best_d := INF
	for rock: Spearmen.HUGE_ROCK in map.generator.rocks:
		var d := rock.ray_distance(origin, dir)
		if d < best_d:
			best = rock
			best_d = d
	if best == null or not map.spearmen().climbable(best):
		return null
	var fog := map.fog_of_war()
	return best if not fog.enabled or fog.explored(best.pos) else null


## The battering rams (Rams; null: none on this map).
var rams: Rams
var _ram_mark: Node3D


## What a right click at `pos` does with a ram: "take" it up (or a free place
## at it), lay it "down", "few" (too few men selected), "strike" what is there -
## "" (nothing).
func _ram_does(pos: Vector2) -> String:
	if rams == null or rams.all.is_empty() or map.spearmen().selection().is_empty():
		return ""
	var sel := Array(map.spearmen().selection())
	var r := rams.pick(pos, rig.camera)
	if r != null:
		return _crew_does(r, sel, Rams.MEN, Rams.LEAST, "down")
	if rams.of(sel).is_empty():
		return ""
	return "strike" if rams.can_ram(pick_building(pos)) or _ram_wall_at(pos).is_finite() else ""


## What a right click on `r` (a ram, a trebuchet) does with `sel` selected:
## "take" the free places at it, "few", `off` for its own crew.
func _crew_does(r: Object, sel: Array, men: int, least: int, off: String) -> String:
	var at := (r.men as Array).size()
	var free := rams.free_men(sel).size()
	if at < men and free > 0:
		return "take" if at + free >= least else "few"
	return off if at > 0 and sel.any(func(i: int) -> bool: return map.spearmen().man(i).haul == r) else ""


## The words for that: `what` they do, with how many of the `men` it takes.
func _crew_words(r: Object, does: String, what: String, men: int, least: int) -> String:
	if does == "few":
		return "Takes %d men, better %d" % [least, men]
	var at := (r.men as Array).size()
	var all := mini(at + rams.free_men(Array(map.spearmen().selection())).size(), men)
	if at > 0:
		what = "Help at it"
	return "[RMB] " + (what if all == men else "%s (%d of %d men)" % [what, all, men])


func _ram_wall_at(pos: Vector2) -> Vector2:
	var hit: Variant = ground_at(pos)
	return rams.wall_at(Vector2(hit.x, hit.z)) if hit != null else Vector2.INF


## The ram or trebuchet `r` has its crew: it is what is selected now, alone.
func _take_command(r: Object) -> void:
	player.selected = false
	story_selected.clear()
	map.spearmen().select_crew(r)


## A right click with a ram in play: those selected take it up, its bearers lay
## it down, carry it there or strike with it. The other soldiers selected
## come along beside it (and the lord, if he is).
func _ram_click(pos: Vector2) -> bool:
	var does := _ram_does(pos)
	var sp := map.spearmen()
	var sel := Array(sp.selection())
	var mine: Array[Rams.Ram] = rams.of(sel) if rams != null else []
	if does == "few":
		return true # (the prompt says why)
	if does == "take" or does == "down":
		var r := rams.pick(pos, rig.camera)
		if does == "take":
			rams.take(r, sel)
			_take_command(r)
		else:
			rams.set_down(r)
		sound.emit("plop_high")
		return true
	if mine.is_empty():
		return false
	var hit: Variant = ground_at(pos)
	if does == "" and (hit == null or rams.pick(pos, rig.camera) != null):
		return false
	var b := pick_building(pos)
	var to := Vector2(hit.x, hit.z) if hit != null else mine[0].pos
	for r in mine:
		if does == "strike" and rams.can_ram(b):
			rams.ram_building(r, b)
			to = map.damage.wall_point(b, r.pos)
		elif does == "strike":
			rams.ram_wall(r, _ram_wall_at(pos))
		else:
			rams.go(r, to)
	var rest := sel.filter(func(i: int) -> bool: return sp.man(i).haul == null)
	if not rest.is_empty():
		var from := mine[0].pos
		var beside := (to - from).normalized().orthogonal() * 3.0 if to.distance_to(from) > 0.5 else Vector2.ZERO
		sp.send(rest, to - (to - from).limit_length(3.0 if does == "strike" else 0.0) + beside, true)
		rams.escort(mine[0], rest.map(sp.man))
	if player.selected:
		ride_click(pos)
	elif does == "" and hit != null:
		show_walk(hit)
	sound.emit("plop_high")
	return true


func _ram_prompt() -> void:
	var foe := _enemy_at(_mouse_pos) if enabled and not _mouse_over_ui else null
	var nest := foe as Nests.Nest
	var does := _ram_does(_mouse_pos) if enabled and not _mouse_over_ui and foe == null else ""
	if nest != null and rams != null and not rams.all.is_empty() and not rams.of(Array(map.spearmen().selection())).is_empty():
		does = "strike"
	if does == "":
		if prompts and prompts.has("ram"):
			prompts.remove("ram")
		return
	_make_prompts()
	if does != "strike":
		var r := rams.pick(_mouse_pos, rig.camera)
		prompts.put("ram", "[RMB] Lay it down" if does == "down" else _crew_words(r, does, "Take it up", Rams.MEN, Rams.LEAST), r.mark, 1.4)
		return
	if _ram_mark == null:
		_ram_mark = Node3D.new()
		map.add_child(_ram_mark)
	var b := pick_building(_mouse_pos)
	var at := _ram_wall_at(_mouse_pos)
	if rams.can_ram(b):
		at = Vector2(b.node.global_position.x, b.node.global_position.z)
	if nest != null:
		at = nest.pos
	_ram_mark.position = Vector3(at.x, map.generator.surface_at(at), at.y)
	prompts.put("ram", "[RMB] Ram it", _ram_mark, 2.6)


## The trebuchets (Trebuchets; null: none on this map).
var trebuchets: Trebuchets
var _trebuchet_mark: Node3D


## What a right click at `pos` does with a trebuchet: "take" it over (or a free
## place at it), "leave" it, "few" (too few men selected), "throw" at what is
## there, "short" (it lacks men to throw) - "" (nothing).
func _trebuchet_does(pos: Vector2) -> String:
	if trebuchets == null or trebuchets.all.is_empty() or map.spearmen().selection().is_empty():
		return ""
	var sel := Array(map.spearmen().selection())
	var e := trebuchets.pick(pos, rig.camera)
	if e != null:
		return _crew_does(e, sel, Trebuchets.MEN, Trebuchets.LEAST, "leave")
	if trebuchets.of(sel).is_empty() or not (rams.can_ram(pick_building(pos)) or _ram_wall_at(pos).is_finite()):
		return ""
	return "throw" if _can_throw(sel) else "short" if rams.of(sel).is_empty() else ""


## One of the trebuchets of `sel` has all its men.
func _can_throw(sel: Array) -> bool:
	return trebuchets.of(sel).any(func(e: Trebuchets.Thrower) -> bool: return e.men.size() == Trebuchets.MEN)


## A right click with a trebuchet in play: those selected take it over; its
## crew leave it, roll it there or throw at what is there. The other soldiers
## selected come along beside it.
func _trebuchet_click(pos: Vector2) -> bool:
	var does := _trebuchet_does(pos)
	if does == "few" or does == "short":
		return true # (the prompt says why)
	var sp := map.spearmen()
	var sel := Array(sp.selection())
	if does == "take" or does == "leave":
		var e := trebuchets.pick(pos, rig.camera)
		if does == "take":
			trebuchets.take(e, sel)
			_take_command(e)
		else:
			trebuchets.leave(e)
		sound.emit("plop_high")
		return true
	var mine: Array[Trebuchets.Thrower] = []
	if trebuchets != null:
		mine = trebuchets.of(sel)
	if mine.is_empty():
		return false
	var hit: Variant = ground_at(pos)
	if does == "" and (hit == null or trebuchets.pick(pos, rig.camera) != null or _ram_does(pos) != ""):
		return false
	var b := pick_building(pos)
	for r in rams.of(sel): # (rams selected with it do the same)
		if does == "":
			rams.go(r, Vector2(hit.x, hit.z) + (Vector2(hit.x, hit.z) - r.pos).normalized().orthogonal() * -3.0)
		elif rams.can_ram(b):
			rams.ram_building(r, b)
		else:
			rams.ram_wall(r, _ram_wall_at(pos))
	for e in mine:
		if does == "throw" and e.men.size() < Trebuchets.MEN:
			continue
		if does == "throw" and rams.can_ram(b):
			trebuchets.throw_at_building(e, b)
		elif does == "throw":
			trebuchets.throw_at_wall(e, _ram_wall_at(pos))
		else:
			trebuchets.go(e, Vector2(hit.x, hit.z))
	var rest := sel.filter(func(i: int) -> bool: return sp.man(i).haul == null)
	if does == "" and not rest.is_empty():
		var to := Vector2(hit.x, hit.z)
		sp.send(rest, to + (to - mine[0].pos).normalized().orthogonal() * 3.0, true)
	if does == "" and player.selected:
		ride_click(pos)
	elif does == "" and hit != null:
		show_walk(hit)
	sound.emit("plop_high")
	return true


func _trebuchet_prompt() -> void:
	var over := enabled and not _mouse_over_ui
	var nest := _enemy_at(_mouse_pos) as Nests.Nest if over else null
	var does := _trebuchet_does(_mouse_pos) if over and nest == null else ""
	var mine: Array[Trebuchets.Thrower] = []
	if trebuchets != null and not map.spearmen().selection().is_empty():
		mine = trebuchets.of(Array(map.spearmen().selection()))
	if trebuchets != null:
		trebuchets.show_reach(mine[0] if enabled and mine.size() == 1 else null)
	if nest != null and not mine.is_empty():
		does = "throw" if _can_throw(Array(map.spearmen().selection())) else "short"
	if does == "":
		if prompts and prompts.has("trebuchet"):
			prompts.remove("trebuchet")
		return
	_make_prompts()
	if does not in ["throw", "short"]:
		var e := trebuchets.pick(_mouse_pos, rig.camera)
		prompts.put("trebuchet", "[RMB] Leave it" if does == "leave" else _crew_words(e, does, "Take it over", Trebuchets.MEN, Trebuchets.LEAST),
			e.mark, 1.4)
		return
	if _trebuchet_mark == null:
		_trebuchet_mark = Node3D.new()
		map.add_child(_trebuchet_mark)
	var b := pick_building(_mouse_pos)
	var at := nest.pos if nest != null else Vector2(b.node.global_position.x, b.node.global_position.z) if rams.can_ram(b) \
		else _ram_wall_at(_mouse_pos)
	_trebuchet_mark.position = Vector3(at.x, map.generator.surface_at(at), at.y)
	var words: String = {"closer": "[RMB] Roll closer, then throw", "back": "[RMB] Too near: roll back, then throw"}.get(
		trebuchets.first(mine[0], at), "[RMB] Throw at it")
	if does == "short":
		words = "Throwing takes %d men" % Trebuchets.MEN
	prompts.put("trebuchet", words, _trebuchet_mark, 2.6)


## "[RMB] Climb" over the huge rock under the cursor while soldiers are
## selected.
func _climb_prompt() -> void:
	var rock: Spearmen.HUGE_ROCK = null
	if enabled and not map.generator.rocks.is_empty() and not _mouse_over_ui and not map.spearmen().selection().is_empty():
		rock = _charge_at(_mouse_pos) as Spearmen.HUGE_ROCK
	elif enabled and not _mouse_over_ui:
		rock = _ladder_at(_mouse_pos)
	if rock == null:
		if prompts:
			prompts.remove("climb")
		return
	if prompts == null:
		prompts = WorldPrompts.new()
		prompts.setup(get_parent() as Level)
		get_parent().add_child(prompts)
	prompts.put("climb", "[RMB] Climb", rock.node, rock.node.mesh.get_aabb().end.y + 0.8)


## What a right click at the cursor would give the selected spearmen to
## guard (null: none selected, nothing there, or only the one it is).
func _charge_at(screen_pos: Vector2) -> Object:
	var chosen := _soldiers()
	if chosen.is_empty():
		return null
	var target := _guardable_at(screen_pos)
	if chosen.size() == 1 and map.spearmen().man(chosen[0]) == target:
		return null
	return target


func pick_building(screen_pos: Vector2) -> PlacedBuilding:
	if not village_ours:
		return null
	var cam := rig.camera
	return map.pick_building(cam.project_ray_origin(screen_pos), cam.project_ray_normal(screen_pos))


func _pick(screen_pos: Vector2) -> Cell:
	var cam := rig.camera
	return map.pick(cam.project_ray_origin(screen_pos), cam.project_ray_normal(screen_pos))


## A building is picked in the bar and waits for its place.
func placing() -> bool:
	return zones != null and zones.placing != ""


## Who is selected to build something (BuildBar.person): a villager, else the
## soldiers; {} for nobody (the lord builds nothing himself).
func builder_picked() -> Dictionary:
	var folk := map.picked_folk()
	var i := folk.selected_worker()
	if i >= 0:
		var trades := folk.trades_of(i)
		if trades.is_empty():
			return {}
		var home: Settlement = map.settlements[0]
		for t: Settlement in map.settlements:
			if t.villagers == folk:
				home = t
		return {"key": str(folk.worker(i).get_instance_id()), "soldiers": false, "trades": trades, "town": home}
	if _soldiers().is_empty():
		return {}
	return {"key": "soldiers", "soldiers": true, "trades": [], "town": (get_parent() as Level).get("shown_town")}


## Picks building `b` to place ("": puts it back): its pegs show, the next
## left click on one orders it.
func start_placing(b: String) -> void:
	zones.soldiers = builder_picked().get("soldiers", false)
	zones.placing = b if b == "" or build_bar.reason_of(b) == "" or zones.menu_reason(b) == "" else ""
	_try_key = []
	_hide_yield()
	_crew_men.assign(_soldiers().map(map.spearmen().man) if zones.placing != "" and zones.soldiers else [])
	zones.preview(-1, "")
	spots.invalidate_asked()
	build_bar.chosen = zones.placing


func _hide_yield() -> void:
	if prompts and prompts.has("yield"):
		prompts.remove("yield")


func stop_placing() -> void:
	if placing():
		start_placing("")


## The bar is shut (a story takes over).
func close_bar() -> void:
	if build_bar:
		build_bar.close()
	stop_placing()


## Where a click at `pos` would put the building being placed: [cell, peg
## (BuildSpots.NONE: anywhere in the cell), Zones.option_for's answer], [] off
## the map.
func _try_at(pos: Vector2) -> Array:
	var c := _pick(pos)
	var hit: Variant = ground_at(pos)
	if c == null or hit == null:
		return []
	var b := zones.placing
	var p := Vector2((hit as Vector3).x, (hit as Vector3).z)
	var spot := BuildSpots.NONE
	if not Zones.is_palisade(b):
		# A story's own peg near the click wins, whatever cell it is in
		# (RoadHome: a click on the old workshop's ruin; the bridge's).
		var near := STORY_SPOT_REACH
		for s: Vector3 in Array(zones.story_spots) + zones.extra_spots.keys():
			var d := Vector2(s.x, s.y).distance_to(p)
			if d < near and (zones.extra_at(s) == b or (zones.extra_at(s) == "" and zones.story_building == b)):
				near = d
				spot = s
		if spot == BuildSpots.NONE:
			spot = spots.spot_near(p)
	var id := c.id if spot == BuildSpots.NONE else map.generator.cell_at(Vector2(spot.x, spot.y))
	var key := [id, spot, b]
	if _try_key != key:
		_try_key = key
		_try = [id, spot, zones.option_for(id, b, spot)]
	return _try


## The last place looked at (_try_at) and its answer.
var _try_key := []
var _try := []


## While placing: the ground it would take marked, and the bar says what a
## click does here, or why it can't go here.
func _show_placing() -> void:
	if _mouse_over_ui:
		zones.preview(-1, "")
		_shown_try = []
		_hide_yield()
		return
	var t := _try_at(_mouse_pos)
	if t == _shown_try:
		return
	_shown_try = t
	_hide_yield()
	if t.is_empty():
		zones.preview(-1, "")
		build_bar.tell("")
		return
	var o: Dictionary = t[2]
	if not o.ok:
		zones.preview(-1, "")
		build_bar.tell(o.reason, true)
		return
	zones.preview(t[0], o.id, t[1])
	var says := "Click to place it"
	if o.id == Zones.PALISADE_OFF:
		says = "Click to pull this one down"
	elif Zones.is_palisade(zones.placing):
		var what := "stone" if zones.placing == Zones.STONE_WALL else "wood"
		says = "Click: %d %s round this cell" % [int((o.get("cost", {}) as Dictionary).get(what, 0)), what]
	elif zones.placing == "sawmill" and zones.villagers != null:
		says = zones.villagers.logs.hint(map.cells[t[0]].centroid if t[1] == BuildSpots.NONE else spots.stands_at(t[0], t[1]))
	build_bar.tell(says)
	_show_yield(t)


## While placing a hut that gathers: how much there is of its good round the
## spot, over it (Villagers.spot_yields) - three pips, for a hut with one
## good in words too.
func _show_yield(t: Array) -> void:
	var town := zones.town()
	if town == null or town.villagers == null or not Villagers.YIELD_GOODS.has(zones.placing):
		return
	var at := map.cells[t[0]].centroid if t[1] == BuildSpots.NONE else spots.stands_at(t[0], t[1])
	var parts := PackedStringArray()
	var all := town.villagers.spot_yields(zones.placing, t[0], at)
	for y: Array in all:
		parts.append("[GOOD:%s][PIPS:%d]" % [YIELD_ICON.get(y[0], y[0]), y[1]] + (String(y[2]).left(1).to_upper() + String(y[2]).substr(1) if all.size() == 1 else ""))
	if parts.is_empty():
		return
	_make_prompts()
	prompts.put("yield", "[SEP]".join(parts), Vector3(at.x, map.generator.surface_at(at), at.y), YIELD_LIFT)


const YIELD_LIFT := 2.6
## Good -> its icon, where they differ.
const YIELD_ICON := {"reed": "grain", "ore": "bog_ore"}


var _shown_try := []
## The soldiers selected as the building was picked: they build it, if it is
## one of theirs (SoldierBuilders).
var _crew_men: Array[Spearmen.Spearman] = []


## A left click while placing: the building is ordered there; with Shift
## another of it can be placed right after, and palisades go on, cell by
## cell. Where it can't go nothing happens (the bar says why).
func _place_click(pos: Vector2, shift: bool) -> void:
	var t := _try_at(pos)
	if t.is_empty() or not t[2].ok:
		_shown_try = []
		_show_placing()
		sound.emit("plop_high")
		return
	var b: String = t[2].id
	var id: int = t[0]
	var spot: Vector3 = t[1]
	zones.take(id, spot)
	var crew := _crew_men.filter(func(s: Spearmen.Spearman) -> bool: return map.spearmen().index_of(s) >= 0)
	if crew.is_empty() or not Buildings.SOLDIERS_BUILD.has(b):
		zones.plan(id, b, spot)
	else:
		soldier_builders.order(crew, zones.construction, func() -> void: zones.plan(id, b, spot))
	if not Zones.is_palisade(b):
		spots.consume(spot) # (the site's flag grows out of it)
	sound.emit("builder_placing")
	_try_key = []
	_shown_try = []
	if not shift and not Zones.is_palisade(b):
		stop_placing()
