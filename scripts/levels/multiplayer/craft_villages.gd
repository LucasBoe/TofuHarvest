class_name CraftVillages
extends Node3D
## The neutral craft villages (the user, 2026-12-29):
## where one's people learn a craft. Each has a master of every craft
## (Village.crafts_taught) and teaches one person of each lord, whichever craft
## he picks (CraftPanel): "One for each lord. We take no side." There are as many
## as there are crafts, far from the homes (Village._plan_craft_villages), so
## whoever wants them all must reach them all. Known once seen. Each is a dense
## little town behind a stone wall (CraftTown).
##
## A right click on a village and a craft picked: the selected villager, else the
## nearest helper (learner), walks there, learn beside its master for DAYS days (indoors by night), and
## walk home a master. By the gate, the wall has a peg for each player; a cloth in
## a lord's colour hangs there once somebody of his was taught. If that one dies,
## the cloth comes down and he may send another.
##
## Also in the free game, with one lord alone (the user, 2026-12-30: "Can we
## have them for sandbox as well?"). A game with others sets who plays (slots,
## my_slot), their colours and how the others are told: every machine lays the
## same villages, looks after its own people and says what becomes of them (tell).

enum { FREE, COMING, LEARNING, TAUGHT }

## In-game days from their coming until they are a master.
const DAYS := 3.0
## The first cloths hang this far to the sides of the gate (m).
const GATE_SIDE := 1.75
## Its ground, round the yard (share of the cell size).
const GROUND := 0.8
## Its smoke shows over the unseen land once the lord is this near (cells).
const SMOKE_SEEN := 5.0
## Indoors from .. to (time of day).
const DUSK := 0.72
const DAWN := 0.28
## They set out for home before this (time of day), else the next morning.
const SET_OUT := 0.5
## What each master does, all day (Villagers.WORK_KINDS).
const WORK := {"smith": "pickaxe", "mason": "pickaxe", "boatwright": "axe", "charburner": "spade", "ropemaker": "tie"}
const BEAT := 6.0 # (strokes in a bout, s, then a breath)
const BREATH := 2.2
const WOOD := Color("6b4a30")
const WOOD_DARK := Color("4c3424")


class Place:
	var index := 0
	var at := Vector2.ZERO
	var buildings: Array = []
	var spots := {} # craft -> [the master's place, what he works at, his pupil's place]
	var masters := {} # craft -> Sprite3D
	var town := {} # CraftTown.lay's
	var gate: Node3D
	var fire: WatchFire # (a mercenary camp's)
	var smoke: SmokePlume # over the unseen land, until it is found
	var pegs := {} # slot -> Node3D (on the wall)
	var cloths := {} # slot -> Node3D
	## slot -> [stage, craft, name]
	var lords := {}


class Pupil:
	var who: Villagers.Worker
	var name := ""
	var place: Place
	var craft := ""
	var days := 0.0
	var stage := COMING
	var man: Spearmen.Spearman # (what became of him in a mercenary camp)


## What the mercenary camps (MercenaryCamps) have otherwise: the message to the
## others, the panel's title, the name in a sentence, the prompt, the cards' lines.
var word := &"craft"
var title := "Craft Village"
var named := "craft village"
var hint := "[RMB] Learn a craft here"
var opens := {
	"smith": "Makes tools, from bog ore",
	"mason": "Quarries stone, builds walls",
	"boatwright": "Builds boats",
	"charburner": "Burns wood to coal",
	"ropemaker": "Makes rope and nets",
}
var level: Chapter1
## The players' places at the table, and ours.
var slots := PackedInt32Array([0])
var my_slot := 0
## (slot) -> [cloth, its hem]; our lord's coat while there is only him.
var colours := func(_slot: int) -> Array: return [Color("b04a72"), Color("e8c878")]
## (word, [place, stage, craft, name]): the other machines hear of it.
var tell: Callable
## (slot) -> Control: a player's name in the panel (none: one lord alone).
var player_row: Callable
var map: Land
var places: Array[Place] = []
var crafts: Array[String] = []
## Ours: those away, and those who came home masters.
var pupils: Array[Pupil] = []
var panel: CraftPanel
var _tod := -1.0
var _t := 0.0
var _hover: Place
var _mark: Node3D
var _smiths := {} # Place -> its last stroke's bout


func setup(p_level: Chapter1) -> void:
	level = p_level
	map = level.map
	crafts = _taught()
	_lay_all()
	_mark = Node3D.new()
	add_child(_mark)
	# (A new map, N: laid anew.)
	map.generated.connect(func(_stats: Dictionary) -> void:
		panel.shut()
		_clear()
		_lay_all())
	panel = CraftPanel.new()
	panel.name = "CraftPanel" if word == &"craft" else "CampPanel"
	panel.villages = self
	level.ui.add_child(panel)
	level.world_input.neutral.append(self)
	map.villagers().selected_changed.connect(func(i: int) -> void:
		if i >= 0:
			panel.shut())
	map.selected_building_changed.connect(func(b: PlacedBuilding) -> void:
		if b:
			panel.shut())
	map.spearmen().selected_changed.connect(func(i: int) -> void:
		if i >= 0:
			panel.shut())


func _lay_all() -> void:
	crafts = _taught()
	map.villagers().far_paths = map.player_paths
	for id in _ids():
		_lay(id)


func _clear() -> void:
	pupils.clear()
	places.clear()
	_hover = null
	for c in get_children():
		if c != _mark:
			c.queue_free()


## A line of news on the screen.
func _say(text: String) -> void:
	level.build_bar.say(text)


func _ids() -> PackedInt32Array:
	return map.village().craft_ids


func _taught() -> Array[String]:
	return map.village().crafts_taught()


## What one who learned `craft` is called.
func called(craft: String) -> String:
	return Buildings.craft_name(craft)


## The lord has somebody already who teaches `craft` at home.
func has_one(craft: String) -> bool:
	return map.villagers().has_master(craft)


func picture(craft: String) -> AtlasTexture:
	var folk := map.villagers()
	var sheet: Texture2D = folk._craft_sheets(craft)[""]
	var art := AtlasTexture.new()
	art.atlas = sheet
	art.region = Rect2(0, 0, sheet.get_width() / Villagers.FRAMES, sheet.get_height() / folk.sheet_rows())
	return art


## (No word of other lords where there are none.)
func rule() -> String:
	return CraftPanel.RULE if slots.size() > 1 else CraftPanel.RULE_ALONE


func question(who: String) -> String:
	return "What shall %s learn? It takes %d days. %s" % [who, int(DAYS), rule()]


# ---------------------------------------------------------------------------
# The village
# ---------------------------------------------------------------------------

func _lay(id: int) -> void:
	var yaw := deg_to_rad(Chapter1.START_YAW)
	var op := map.add_craft_town(id, yaw)
	if op.is_empty():
		push_warning("CraftVillages: no town in cell %d" % id)
		return
	var p := Place.new()
	p.index = places.size()
	p.town = op.town
	p.at = p.town.mid
	places.append(p)
	p.buildings = op.buildings
	var to_cam := Vector2(sin(yaw), cos(yaw))
	var side := Vector2(to_cam.y, -to_cam.x)
	_lay_gate(p)
	# (Those at a building first: the others keep clear of them.)
	for craft: String in ["smith", "charburner", "mason", "boatwright", "ropemaker"]:
		if not crafts.has(craft):
			continue
		var stand := Vector2.INF
		var face := Vector2.INF
		for b: PlacedBuilding in p.buildings:
			var m: Mesh = (b.node as MeshInstance3D).mesh
			if craft == "smith" and b.def_id == "forge":
				stand = _flat(b.node.transform * (m.get_meta("smith") as Vector3))
				face = _flat(b.node.transform * (m.get_meta("anvil") as Vector3))
			elif craft == "charburner" and b.def_id == "charcoal":
				face = _flat(b.node.position)
				stand = face + (p.town.gate + p.town.out * 1.5 - face).normalized() * (_size(b) + 0.5)
		if not stand.is_finite():
			var s := -1.0 if craft == "mason" else 1.0
			face = _outside(p, side, to_cam) if craft == "ropemaker" else Vector2.INF
			if not face.is_finite():
				face = _open(p, p.town.center + side * s * 1.9 + to_cam * 0.7)
			stand = face - side * s * (0.75 if craft == "mason" else 0.85)
			if craft == "ropemaker": # (before the posts, not behind them)
				stand += to_cam * 0.45 + side * 0.1
			add_child(_net_rack(face, yaw) if craft == "ropemaker" else _block(face) if craft == "mason" else _hull(face, atan2(to_cam.x, to_cam.y)) if craft == "boatwright" else _logs(face))
		stand = _reach(p, stand)
		var off := (stand - face).normalized().rotated(2.2) if stand.distance_to(face) > 0.1 else side
		p.spots[craft] = [stand, face, _reach(p, face + off * maxf(stand.distance_to(face), 0.7) * 1.15)]
		var sheets := map.villagers()._craft_sheets(craft, Villagers.OUTSIDER_TUNIC)
		var f := _figure(sheets[""])
		f.position = _ground(stand)
		add_child(f)
		p.masters[craft] = f
	_lay_smoke(p)


func _lay_smoke(p: Place) -> void:
	p.smoke = SmokePlume.new()
	add_child(p.smoke)
	p.smoke.build(_ground(p.at, 2.0))
	p.smoke.set_strength(1)
	p.smoke.visible = false


## (The way a building's ground reaches out from its middle, toward the yard.)
static func _size(b: PlacedBuilding) -> float:
	var c := Vector2(b.node.position.x, b.node.position.z)
	var r := 0.0
	for q in b.footprint:
		r = maxf(r, q.distance_to(c))
	return r * 0.8


## As near to `to` as one gets on foot from the gate.
func _reach(p: Place, to: Vector2) -> Vector2:
	var goal := map.player_paths.walkable_position(to)
	var way := map.player_paths.path(map.player_paths.walkable_position(p.town.gate + p.town.out * 1.5), goal)
	return way[-1] if not way.is_empty() else goal


## The free place nearest to `near` on the square.
func _open(p: Place, near: Vector2) -> Vector2:
	for ring in 9:
		for k in 1 if ring == 0 else 10:
			var q := near + Vector2.from_angle(TAU * k / 10.0) * ring * 0.3
			if Geometry2D.is_point_in_polygon(q, p.town.inner) \
					and p.spots.values().all(func(s: Array) -> bool: return q.distance_to(s[0]) > 1.5 and q.distance_to(s[2]) > 1.2) \
					and q.distance_to(p.town.gate) > 1.6 \
					and map.player_paths.walkable_position(q).distance_to(q) < 0.5:
				return q
	return near


## Room for the ropemaker's rack before the wall, not far from the gate, off the
## way in and clear of the clamp (the square is full with the others); INF: none.
func _outside(p: Place, side: Vector2, to_cam: Vector2) -> Vector2:
	var clear: Array[Vector2] = []
	var yard := 0.0
	for b: PlacedBuilding in p.buildings:
		if b.def_id == "charcoal":
			clear.append(_flat(b.node.position))
			yard = _size(b)
	var best := Vector2.INF
	var least := INF
	for ring in range(4, 17):
		for k in 24:
			var q: Vector2 = p.town.gate + Vector2.from_angle(TAU * k / 24.0) * ring * 0.5
			var s := ring * 0.5 - (q - (p.town.mid as Vector2)).normalized().dot(to_cam) * 3.0 # (rather on the side one sees)
			if s >= least or clear.any(func(c: Vector2) -> bool: return c.distance_to(q) < yard + 1.8):
				continue
			var ok := true
			for x: float in [-1.5, -0.8, 0.0, 0.8, 1.5]:
				var at := q + side * x
				ok = ok and map.player_paths.walkable_position(at).distance_to(at) < 0.35 and not map.generator.is_water(at) \
					and absf(map.generator.walk_at(at) - map.generator.walk_at(q)) < 0.3 and not Geometry2D.is_point_in_polygon(at, p.town.region) \
					and Geometry2D.get_closest_point_to_segment(at, p.town.gate, p.town.gate + p.town.out * 3.0).distance_to(at) > 1.0
				for i in (p.town.way as PackedVector2Array).size() - 1:
					ok = ok and Geometry2D.get_closest_point_to_segment(at, p.town.way[i], p.town.way[i + 1]).distance_to(at) > 1.0
				if not ok:
					break
			if ok:
				for i in (p.town.region as PackedVector2Array).size():
					var r: PackedVector2Array = p.town.region
					ok = ok and Geometry2D.get_closest_point_to_segment(q, r[i], r[(i + 1) % r.size()]).distance_to(q) > 1.4
			if ok:
				best = q
				least = s
	return best


static func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


func _ground(p: Vector2, up := 0.03) -> Vector3:
	return Vector3(p.x, map.generator.walk_at(p) + up, p.y)


func _figure(tex: Texture2D) -> Sprite3D:
	var s := level.hamlet_folk._sprite(tex, map.villagers().sheet_rows())
	s.modulate = Villagers.SPEC_LIGHT
	return s


static func _box(size: Vector3, at: Vector3, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 1.0
	mat.metallic_specular = 0.0
	m.material = mat
	mi.mesh = m
	mi.position = at
	return mi


## What the mason is at: a big stone, two cut ones beside it.
func _block(at: Vector2) -> Node3D:
	var n := Node3D.new()
	n.position = _ground(at, 0.0)
	n.rotation.y = 0.5
	n.add_child(_box(Vector3(0.8, 0.5, 0.55), Vector3(0, 0.25, 0), Color("8b8780")))
	n.add_child(_box(Vector3(0.45, 0.28, 0.35), Vector3(0.05, 0.14, -0.65), Color("a09b92")))
	n.add_child(_box(Vector3(0.4, 0.26, 0.32), Vector3(0.12, 0.41, -0.63), Color("96918a")))
	return n


## The charburner's without a clamp: a heap of logs.
func _logs(at: Vector2) -> Node3D:
	var n := Node3D.new()
	n.position = _ground(at, 0.0)
	n.rotation.y = 0.4
	for k in 6:
		n.add_child(_box(Vector3(0.95, 0.17, 0.17), Vector3(0.03 * (k % 2), 0.09 + 0.17 * (k / 3), (k % 3 - 1) * 0.2), WOOD if k % 2 else WOOD_DARK))
	return n


## The ropemaker's: a net hung up between two posts to knot on at.
func _net_rack(at: Vector2, yaw: float) -> Node3D:
	var n := Node3D.new()
	n.position = _ground(at, 0.0)
	n.rotation.y = yaw
	for x: float in [-0.7, 0.7]:
		n.add_child(_box(Vector3(0.12, 1.15, 0.12), Vector3(x, 0.57, 0), WOOD_DARK))
	n.add_child(_box(Vector3(1.6, 0.1, 0.1), Vector3(0, 1.1, 0), WOOD))
	# (Meshes of a few texels: finer ones fall apart into specks. Flat strips
	# lit as the ground is, for the same reason.)
	const HALF := Vector2(0.2, 0.24)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for row in 4:
		for i in 7:
			var up := (i + row) % 2 == 0
			var a := Vector3(-0.7 + i * HALF.x, 1.0 - (row + (0 if up else 1)) * HALF.y, 0.08)
			var z := Vector3(a.x + HALF.x, 1.0 - (row + (1 if up else 0)) * HALF.y, 0.08)
			var w := (z - a).cross(Vector3.BACK).normalized() * 0.05
			for v: Vector3 in [a - w, z + w, a + w, a - w, z - w, z + w]:
				st.add_vertex(v)
	var net := MeshInstance3D.new()
	net.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = ClimbRopes.HEMP
	mat.roughness = 1.0
	mat.metallic_specular = 0.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	net.material_override = mat
	net.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(net)
	return n


## The boatwright's: a punt on two logs.
func _hull(at: Vector2, yaw: float) -> Node3D:
	var n := Node3D.new()
	n.position = _ground(at, 0.0)
	n.rotation.y = yaw + 0.35
	var hull := MeshInstance3D.new()
	hull.mesh = BoatGen.build(&"punt", 0)
	var box := hull.mesh.get_aabb()
	var k := 2.3 / maxf(box.size.x, box.size.z)
	hull.scale = Vector3.ONE * k
	hull.position.y = 0.16 - box.position.y * k
	n.add_child(hull)
	for z: float in [-0.55, 0.55]:
		var along := box.size.x >= box.size.z
		n.add_child(_box(Vector3(0.14, 0.16, 1.0) if along else Vector3(1.0, 0.16, 0.14),
			Vector3(z, 0.08, 0) if along else Vector3(0, 0.08, z), WOOD_DARK))
	return n


## The pegs for the cloths: on the wall's outside, either side of the gate.
func _lay_gate(p: Place) -> void:
	p.gate = Node3D.new()
	p.gate.position = _ground(p.town.gate, 0.0)
	var o: Vector2 = p.town.out
	p.gate.rotation.y = atan2(o.x, o.y)
	add_child(p.gate)
	for k in slots.size():
		var x := (GATE_SIDE + (k / 2) * 0.55) * (-1.0 if k % 2 == 0 else 1.0)
		# (Where the wall really runs there.)
		var q: Vector2 = _flat(p.gate.transform * Vector3(x, 0, 0))
		var on := Palisades._walk(p.town.region)
		var best := on[0]
		for r in on:
			if r.distance_squared_to(q) < best.distance_squared_to(q):
				best = r
		var there := CraftTown._outward(p.town.region, best)
		var peg := Node3D.new()
		peg.position = _ground(best + there * 0.34, 1.3)
		peg.rotation.y = atan2(there.x, there.y)
		add_child(peg)
		peg.add_child(_box(Vector3(0.46, 0.06, 0.1), Vector3.ZERO, WOOD_DARK))
		p.pegs[k] = peg


## The cloths at the gate as things stand.
func _hang(p: Place) -> void:
	for slot: int in p.pegs:
		var on: bool = p.lords.has(slot) and p.lords[slot][0] == TAUGHT
		if on == p.cloths.has(slot):
			continue
		if not on:
			p.cloths[slot].queue_free()
			p.cloths.erase(slot)
			continue
		var c := colours.call(slot) as Array
		var cloth := Node3D.new()
		cloth.position = Vector3(0, 0, 0.05)
		for part: Array in [[Vector3(0.38, 0.8, 0.03), Vector3(0, -0.42, 0), c[0]],
				[Vector3(0.38, 0.1, 0.035), Vector3(0, -0.7, 0), c[1]]]:
			var mi := _box(part[0], part[1], part[2])
			var mat := (mi.mesh as BoxMesh).material as StandardMaterial3D
			mat.emission_enabled = true # (in the beam's shade: the colour must be told from afar)
			mat.emission = part[2]
			mat.emission_energy_multiplier = 0.45
			cloth.add_child(mi)
		p.pegs[slot].add_child(cloth)
		p.cloths[slot] = cloth


func on_ground(at: Vector2) -> bool:
	return places.any(func(p: Place) -> bool: return p.at.distance_to(at) < GROUND * map.settings.cell_size)


# ---------------------------------------------------------------------------
# Every frame
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if map == null or level.day_night == null:
		return
	_t += delta
	var tod := level.day_night.time_of_day
	var days := 0.0
	if _tod >= 0.0:
		days = fposmod(tod - _tod, 1.0)
		if days > 0.5: # (the host's clock set a little back)
			days = 0.0
	_tod = tod
	var night := tod > DUSK or tod < DAWN
	for p in places:
		_work(p, night)
		if p.town.node and p.town.node.has_node("Lit"):
			(p.town.node.get_node("Lit") as Node3D).visible = tod > DUSK or tod < DAWN - 0.04
		p.smoke.visible = not map.fog_of_war().explored(p.at) \
			and level.player.map_position().distance_to(p.at) < SMOKE_SEEN * map.settings.cell_size
	for u: Pupil in pupils.duplicate():
		_pupil(u, days, night)
	_point()


func _work(p: Place, night: bool) -> void:
	for craft: String in p.masters:
		var f: Sprite3D = p.masters[craft]
		f.visible = not night
		if night:
			continue
		var t := _t + (p.index * 1.7 + crafts.find(craft) * 2.3)
		_stroke(f, craft, t, p.spots[craft][1], p.index == 0 or map.fog_of_war().seen(p.at))


## `f` at the work of `craft`, `t` s into it.
func _stroke(f: Sprite3D, craft: String, t: float, face: Vector2, heard := false) -> void:
	_turn(f, face)
	var part := fmod(t, BEAT + BREATH)
	var got: Array = map.villagers().work_frame_at(_kind(craft), part) if part < BEAT else [0, -1]
	var frame := maxi(int(got[0]), 0)
	if heard and craft == "smith" and frame != f.frame and int(got[1]) == Villagers.work_hit_frame(_kind(craft)) \
			and map.fog_of_war().seen(face):
		level.audio.clang(face)
	f.frame = frame


func _kind(craft: String) -> String:
	return WORK[craft]


func _turn(f: Sprite3D, face: Vector2) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam:
		var d := face - _flat(f.global_position)
		var sx := d.x * cam.global_basis.x.x + d.y * cam.global_basis.x.z
		if absf(sx) > 0.05:
			f.flip_h = sx < 0.0


func _lives(u: Pupil) -> bool:
	return map.villagers().has_worker(u.who)


func _learns(u: Pupil) -> void:
	_stroke(u.who.sprite, u.craft, _t + 1.1, u.place.spots[u.craft][1])


## `u` has learned it.
func _done(u: Pupil) -> void:
	map.villagers().learned(u.who, u.craft)
	_say("%s is a %s now, and on the way home." % [u.name, called(u.craft).to_lower()])


func _pupil(u: Pupil, days: float, night: bool) -> void:
	var folk := map.villagers()
	if not _lives(u):
		pupils.erase(u)
		_record(u.place, my_slot, FREE, "", "")
		return
	if u.stage == TAUGHT:
		return
	var state := folk.story_state(folk.index_of_worker(u.who))
	if state == 0: # (something else took hold of them)
		if u.stage == COMING or u.stage == LEARNING:
			_drop(u)
		return
	if state == 1:
		u.who.story_line = "On the way to the %s." % named
		return
	if u.stage == COMING:
		if u.who.pos.distance_to(u.place.at) > map.settings.cell_size * 1.5: # (no way there after all)
			_say("%s found no way to the %s." % [u.name, named])
			call_home(u.place)
			return
		u.stage = LEARNING
		_record(u.place, my_slot, LEARNING, u.craft, u.name)
	u.days += days
	u.who.story_line = "Learning beside the %s, %s." % [called(u.craft).to_lower(), days_left(u)]
	u.who.sprite.visible = not night
	if not night:
		_learns(u)
	if u.days >= DAYS and not night and _tod < SET_OUT: # (home before it is dark)
		u.stage = TAUGHT
		_record(u.place, my_slot, TAUGHT, u.craft, u.name)
		_done(u)


func days_left(u: Pupil) -> String:
	return "day %d of %d" % [mini(floori(u.days) + 1, int(DAYS)), int(DAYS)]


func _drop(u: Pupil) -> void:
	pupils.erase(u)
	map.villagers().learned(u.who, "")
	_record(u.place, my_slot, FREE, "", "")


# ---------------------------------------------------------------------------
# Sending someone
# ---------------------------------------------------------------------------

func ours(p: Place) -> Pupil:
	for u in pupils:
		if u.place == p:
			return u
	return null


## Why villager `index` can't be sent to `p` ("": they can).
func reason(p: Place, index: int) -> String:
	if ours(p) != null:
		return "They teach one for each lord" if slots.size() > 1 else "They have taught one of yours already"
	return "No free helper to send" if index < 0 else map.villagers().learn_reason(index)


func send(p: Place, index: int, craft: String) -> bool:
	if reason(p, index) != "" or not p.spots.has(craft):
		return false
	var spot: Array = p.spots[craft]
	var w := map.villagers().send_to_learn(index, spot[2], spot[1])
	if w == null:
		return false
	var u := Pupil.new()
	u.who = w
	u.name = w.name
	u.place = p
	u.craft = craft
	pupils.append(u)
	_record(p, my_slot, COMING, craft, w.name)
	return true


## The one of ours still away comes home, no wiser.
func call_home(p: Place) -> void:
	var u := ours(p)
	if u != null and u.stage != TAUGHT:
		_drop(u)


func _record(p: Place, slot: int, stage: int, craft: String, who: String) -> void:
	p.lords[slot] = [stage, craft, who]
	_hang(p)
	if slot == my_slot:
		if tell.is_valid():
			tell.call(word, [p.index, stage, craft, who])
	panel.changed()


## Another player's machine: what became of theirs.
func told(slot: int, index: int, stage: int, craft: String, who: String) -> void:
	if index < 0 or index >= places.size() or stage < FREE or stage > TAUGHT or not (stage == FREE or crafts.has(craft)):
		return
	var p := places[index]
	p.lords[slot] = [stage, craft, who.left(40)]
	_hang(p)
	panel.changed()


# ---------------------------------------------------------------------------
# The mouse
# ---------------------------------------------------------------------------

## The village under the cursor, once it has been seen (null: none).
func pointed(pos: Vector2) -> Place:
	var cam := level.rig.camera
	var from := cam.project_ray_origin(pos)
	var dir := cam.project_ray_normal(pos)
	for p in places:
		if not map.fog_of_war().explored(p.at):
			continue
		for h: float in [0.2, 1.2, 2.2, 3.2]:
			var at := from + dir * ((map.generator.surface_at(p.at) + h - from.y) / dir.y)
			if Geometry2D.is_point_in_polygon(_flat(at), p.town.region):
				return p
		for b: PlacedBuilding in p.buildings:
			if b.ray_distance(from, dir) >= 0.0:
				return p
		for q: Vector3 in [p.gate.global_position + Vector3(0, 1.0, 0)] + p.masters.values().map(func(f: Sprite3D) -> Vector3:
				return f.global_position + Vector3(0, 0.6, 0)):
			if cam.unproject_position(q).distance_to(pos) < 16.0:
				return p
	return null


## The panel opens (the user, 2026-12-30: "LMB for opening choice dialogue does
## not make sense. it should be RMB", "remove requirement to select a villager
## beforehand") - unless soldiers are picked: theirs is an order.
func right_click(pos: Vector2) -> bool:
	if map.spearmen().selected() >= 0:
		return false
	var p := pointed(pos)
	if p == null:
		return false
	panel.open(p, map.villagers().selected_worker())
	return true


## A click anywhere shuts the panel, and selects as ever.
func left_click(_pos: Vector2, _free: bool) -> bool:
	panel.shut()
	return false


## Who would go to `p`: villager `index` if they can, else the nearest helper
## (-1: nobody).
func learner(p: Place, index: int) -> int:
	return index if index >= 0 and map.villagers().learn_reason(index) == "" else map.villagers().free_learner(p.at)


func _point() -> void:
	var input := level.world_input
	var p: Place = null
	if not input._mouse_over_ui and not input.placing() and not map.road_tool and map.spearmen().selected() < 0:
		p = pointed(input._mouse_pos)
	if p == _hover:
		return
	_hover = p
	input._make_prompts()
	if p == null:
		input.prompts.remove(String(word) + "_place")
		return
	_mark.position = _ground(p.at)
	input.prompts.put(String(word) + "_place", hint, _mark, 3.6)
