extends Node3D
## Neskon's village on Splintered Bog (Chapter II): houses still standing,
## the things in them left where they were, and nobody there. A story's
## place, no settlement: nothing here is in village.buildings / cells, it has
## no stock, beds or folk, and nothing can be built on its ground (Cell.kept).
##
## A child of the Land in scenes/levels/splintered_bog.tscn: lays itself on
## every map the Land makes (Land.generated), round its green, which stands
## where the node's settings say (`place`, `turned`). Laid out by hand in
## places (r, u): metres to the right on the screen and away from the camera
## (yaw 30) from the green; a turn of 0 faces the camera, more turns to the
## right.
##
## Down at the lake, on the nearest fitting bank (_find_bank), an old fishing
## hut: long given up, run down but standing, its jetty broken.
##
## A few finds lie about (wood, food, tools): a right click rides the lord
## there and packs them (StorageVisit.receive), as a loose pile does. The most
## is the food left in the store (STORE_FOOD): soldiers sent to it (a right
## click with them selected) carry FETCH_LOAD each up to the home settlement's
## store (or its fire, as the old tower has none; the lord's pack comes off
## there by itself) and go back for more till it is empty. A story counts it with
## food_fetched().
##
## A story's things to look at (the table, the open door, the drag marks) get
## an outline under the cursor, and a right click rides there, while it has
## them on: look_spots(["table", "door", "drag"]), look_spots([]) ends it.
##
## Everything is in its place, the table laid, as if they had only just stood
## up. No bodies, and nothing that could be taken for one (the user's word).

const THINGS := preload("res://scripts/levels/splintered_bog/neskons_things.gd")
const WATCH := preload("res://scripts/levels/splintered_bog/last_watch.gd")
const PRINT_SHADER := preload("res://shaders/ground_prints.gdshader")
const DRAG_SHADER := preload("res://shaders/worm_drag.gdshader")
const VIEW := deg_to_rad(30.0)
## The kit's model units in world units (as Village places buildings).
const UNIT := 9.8 / 6.0 * 1.1
## The fishing hut's bank: how far at most from where it is looked for, how
## far out from the bank the lake must be open, how far it stays off houses.
const BANK_REACH := 26.0
const OPEN_WATER := [3.5, 6.0, 9.0]
const BANK_CLEAR := 4.0
## No trees this far round the houses, and on their camera side.
const TREE_GAP := 1.4
## The finds: he packs them this near; gives up when he stopped short of it.
const NEAR := 2.4
const STOPPED_NEAR := 3.6
const GIVE_UP := 0.6
const PICK_SLACK := 4.0
## The food left in the store; what a soldier carries of it at once, how long
## he takes to load up (s), where it goes (a settlement's title; else the
## nearest store); his work's tag (Spearmen.work).
const STORE_FOOD := 30
const FETCH_LOAD := 3
const FETCH_TIME := 1.2
const FETCH_HOME := "Watchtower"
const FETCH := "neskon_fetch"
## Where loads go down at a place without a store for food: so far from its
## central fire (m); the lord unpacks there when he stops this near it, the
## fire or one of its stores.
const DROP_OFF := 3.0
const UNPACK_NEAR := 6.0
## What a story can have him look at: key -> where (places r, u) he rides to.
## The cursor is on it this near its shape on the screen (px); of the drag
## marks so much (m to either side of the spot) is outlined.
const LOOKS := {"table": Vector2(-1.9, -2.6), "door": Vector2(5.2, 4.9), "drag": Vector2(11.2, -1.4)}
const LOOK_SLACK := 6.0
const LOOK_TRACK := 2.3
## The prints up the old road end this far before the Last Watch (m); the
## ground is trampled bare this wide (radius) up to the road.
const TRACKS_END := 9.0
const TRAMPLED := 1.25
## A door left open swings a little in the wind (radians) and knocks now and
## then (s between).
const DOOR_SWING := 0.16
const KNOCK := Vector2(7.0, 19.0)
const KNOCK_R := 26.0
## The land's own sounds sink to this share in the village; out to HUSH_R.
const HUSH := 0.12
const HUSH_R := Vector2(13.0, 30.0)
## A foot's print (its toes up, the way it walks): # deep, + shallow, - mud
## pushed up round it.
const PRINT := [
	".-++-.",
	"-+##+-",
	"-####-",
	"-####-",
	"-+##+-",
	".-##-.",
	".-##-.",
	"-+##+-",
	"-+##+-",
	".-++-.",
]

## The place. `houses`: [kind, r, u, turn, {k size, door (how
## far it stands open; none: shut)}].
## `things`: [kind, r, u, turn, size, solid radius (0: walked over)].
## `ways`: trodden lines, `yards`: (r, u, radius), 
## `finds`: [good, how many, r, u], `crows`: (r, u, height), `cloths`:
## [r, u, turn] of a washing line, `drags`: [line, how wide] where something
## huge dragged itself over the ground, `feet`: [line, how many walked there],
## `up`: the same from the green to the old road, and on along it to the Last
## Watch (_tracks_up),
## `weather`: how worn the houses are.
const PLACE := {
	"weather": 0.35, "mist": 0.5,
	"houses": [
		["hut/2", 5.2, 6.2, -14, {"k": 1.35, "door": 1.5, "look": "door"}],
		["hut/0", 10.6, 2.2, -42, {"door": 1.2}],
		["hut/1", -9.6, 1.6, 32, {"door": 1.9}],
		["hut/3", -13.8, 0.4, 24, {}],
		["hut/0", -7.6, -5.4, 58, {"door": 0.7}],
		["hut/1", 8.2, -4.6, -62, {}],
		["food_storage", 12.4, 7.6, -28, {"k": 0.85}],
		["woodcamp", -13.4, -6.6, 40, {"k": 0.95}],
	],
	"things": [
		["hearth", 1.6, -0.4, 10, 1.0, 1.0], ["table", -1.9, -2.6, 8, 1.15, 0.9],
		["bench", -1.9, -1.9, 8, 1.1, 0.0], ["bench_over", -1.7, -3.5, 14, 1.1, 0.0],
		["bench", 3.6, -1.2, 70, 1.0, 0.0], ["bench", 1.4, 1.3, -6, 1.0, 0.0],
		["loom", 7.4, 4.0, -20, 1.0, 0.5], ["garden", 9.0, 8.0, -10, 1.15, 0.9],
		["fish", 5.4, -6.6, -20, 1.0, 0.4], ["boat", 2.2, -8.4, 70, 1.0, 1.0],
		["net_rack", 5.0, -8.4, 10, 1.0, 0.4], ["chopping_block", -10.6, -5.6, 0, 1.0, 0.35],
		["barrels", -11.0, 2.9, 0, 1.0, 0.4], ["bucket", -0.2, 0.6, 0, 1.0, 0.0],
		["basket_roots", 8.6, 0.9, 0, 1.1, 0.0], ["toy", -4.3, -0.5, 30, 1.2, 0.0],
		["drying_rack", -6.0, 3.2, 70, 1.0, 0.4], ["firewood", -15.4, -4.8, 30, 1.2, 0.5],
	],
	"lines": [[-5.0, -2.0, -48]],
	"ways": [[0, 0, 5.2, 4.2], [0, 0, 10.0, 1.0], [0, 0, -8.8, 0.4], [-8.8, 0.4, -13.2, -1.6], [0, 0, -6.4, -5.0],
		[0, 0, 7.0, -4.2], [5.2, 4.2, 11.6, 5.6], [-6.4, -5.0, -12.0, -5.8], [7.0, -4.2, 3.0, -7.2]],
	"yards": [Vector3(0.2, -1.2, 4.6), Vector3(-11.6, -5.6, 1.8), Vector3(4.4, -7.4, 2.0)],
	"drags": [[[25, -8, 19, -7.2, 14.6, -3.4, 11.2, -1.4, 7.0, -1.9, 3.2, -4.6, -1.0, -5.4, -4.4, -8.2, -6.0, -12.5, -5.6, -17, -4.0, -22, -2.0, -27, 1.0, -33], 2.3],
		[[27, -13, 25.2, -9.5, 22.6, -5.4, 17.6, 0.6, 15.4, 4.4, 15.8, 8.6, 19.4, 11.4, 24, 12.4], 1.7]],
	"feet": [[[3.6, 3.6, 0.8, 5.0, -2.2, 7.4], 2], [[-7.4, 2.0, -5.4, 4.2, -3.6, 7.6], 2], [[-5.0, -3.4, -3.8, 0.6, -3.2, 5.0], 2]],
	"up": [[-1.4, -1.2, -1.6, 1.8, -2.8, 4.8, -3.6, 8.4, -3.2, 12.4, -1.9, 17.3], 5],
	"finds": [["food", STORE_FOOD, 11.2, 5.4], ["wood", 12, -11.4, -4.9], ["tools", 4, -11.6, 0.4]],
	"crows": [Vector3(10.2, 2.2, 2.3), Vector3(-13.4, -6.4, 1.6), Vector3(-13.6, 0.2, 3.5)],
}

## Where the green lies: cells from the middle of the map (as the Land's
## settings). The land's clearing and the old road belong there too.
@export var place := Vector2(-1.8, 8.3)
## The whole village turned round its green (degrees, to the right).
@export_range(-180.0, 180.0, 1.0) var turned := 0.0
## Where by the lake the old fishing hut goes, in places (r, u): it takes the
## nearest fitting bank, turned to the water there.
@export var bank := Vector2(16, -15)

## The green on the map and the village's turn (radians), from the settings
## above: what the story (opening.gd) finds its points by, with at().
static var GREEN := Vector2.ZERO
static var TURN := 0.0

class Find:
	var res := ""
	var n := 0
	var pos := Vector2.ZERO
	var sprite: Sprite3D

var land: Land
## The old fishing hut: where it stands on the bank and the way out over the
## water; ZERO where the map has no bank for it.
var hut := Vector2.ZERO
var hut_out := Vector2.ZERO
## What still lies to be found.
var finds: Array[Find] = []
## The village's cells (kept: nothing is built on them).
var cells := PackedInt32Array()
var _shed: MeshInstance3D
var _gen: LandGenerator
var _level: Level
var _mat: ShaderMaterial
var _rng := RandomNumberGenerator.new()
## Ground walkers keep off (Village.deco_footprints), and what is clear of trees.
var _solid: Array[PackedVector2Array] = []
var _clear: Array = []
var _marks := PackedVector3Array() # no grass: x, z, radius
## The prints up to the Last Watch (map); what there is to look at: key ->
## its meshes; those the story has on now, and the one under the cursor.
var _up := PackedVector2Array()
var _look_meshes := {}
var _looking: Array = []
var _look := ""
## Doors that swing: [node, turn at rest, phase]; washing the same.
var _doors: Array = []
var _cloths: Array = []
var _knock_in := 9.0
var _t := 0.0
var _night := -1.0
## The find he rides to, and for how long.
var _goal: Find
## Soldiers fetching: Spearman -> [the find, how many he took from it].
var _fetchers := {}
## Food brought home (by them, or out of the lord's pack), and what of it the
## lord still has on his horse.
var _fetched := 0
var _lord_food := 0
var _drop: Node3D
## His food last frame (what lands on the horse comes in later), and how much
## is coming off it at home now.
var _lord_seen := 0
var _handing := 0
var _goal_t := 0.0


func _enter_tree() -> void:
	land = get_parent() as Land
	GREEN = place * land.settings.cell_size
	TURN = deg_to_rad(turned)
	land.generated.connect(func(_s: Dictionary) -> void: build())
	# After PixelView and AudioManager: prompts on the figures, sounds hushed.
	process_priority = 110


## Map space of the place (r, u) (see the header).
static func at(r: float, u: float) -> Vector2:
	return GREEN + Vector2(cos(VIEW + TURN), -sin(VIEW + TURN)) * r - Vector2(sin(VIEW + TURN), cos(VIEW + TURN)) * u


func build() -> void:
	clear()
	_gen = land.generator
	var m := PLACE
	_rng.seed = hash("supper")
	_mat = _worn(m.weather)
	for h: Array in m.houses:
		_house(h[0], at(h[1], h[2]), VIEW + TURN + deg_to_rad(h[3]), h[4])
	for t: Array in m.things:
		_thing(t[0], at(t[1], t[2]), VIEW + TURN + deg_to_rad(t[3]), t[4], t[5])
	for l: Array in m.lines:
		_washing(at(l[0], l[1]), VIEW + TURN + deg_to_rad(l[2]))
	for w: Array in m.ways:
		_gen.trodden.append(at(w[0], w[1]))
		_gen.trodden.append(at(w[2], w[3]))
	for y: Vector3 in m.yards:
		var c := at(y.x, y.y)
		_gen.trodden_yards.append(Vector3(c.x, c.y, y.z))
		_clear.append([c, y.z + 1.0])
		_marks.append(Vector3(c.x, c.y, y.z * 0.7))
	_clear.append([at(1.5, -7.5), 4.5]) # (an open view in from the camera's side)
	_fishing_hut(bank)
	_drags(m.drags)
	_tracks_up(m.up[0])
	_feet(m.feet, _up, m.up[1])
	_crows(m.crows)
	_mist(m.mist)
	for f: Array in m.finds:
		var it := Find.new()
		it.res = f[0]
		it.n = f[1]
		it.pos = at(f[2], f[3])
		_marks.append(Vector3(it.pos.x, it.pos.y, 0.5))
		finds.append(it)
	_settle_in()


func clear() -> void:
	for f in finds:
		if is_instance_valid(f.sprite):
			f.sprite.queue_free()
	finds.clear()
	for c in get_children():
		c.queue_free()
	_solid.clear()
	_clear.clear()
	_marks.clear()
	_look_meshes.clear()
	_look = ""
	_doors.clear()
	_cloths.clear()
	cells.clear()
	_goal = null
	_night = -1.0
	_fetchers.clear()
	_fetched = 0
	_lord_food = 0
	_handing = 0
	hut = Vector2.ZERO


## The ground round it: its cells kept, trees and grass off it, the paths
## painted, the walkers' ways round the houses.
func _settle_in() -> void:
	var village := land.village()
	var box := Rect2(GREEN, Vector2.ZERO)
	for poly in _solid:
		village.deco_footprints.append(poly)
		for q in poly:
			box = box.expand(q)
			var id := _gen.cell_at(q)
			if id >= 0 and not cells.has(id):
				cells.append(id)
				_gen.cells[id].kept = true
	for q in _up:
		box = box.expand(q)
	village.clear_spots.append_array(_clear)
	box = box.grow(5.0)
	land.overlay.repaint(box, true)
	var trees := func(p: Vector2) -> bool:
		for s: Array in _clear:
			if p.distance_to(s[0]) < s[1]:
				return true
		return false
	Vegetation.hide_instances(land.get_node("Props"), box, trees)
	var solid: Array = _solid.map(func(s: PackedVector2Array) -> Array:
		var r := Rect2(s[0], Vector2.ZERO)
		for q in s:
			r = r.expand(q)
		return [r, s])
	Vegetation.hide_instances(land.get_node("Grass"), box, func(p: Vector2) -> bool:
		for k in _marks:
			if Vector2(k.x, k.y).distance_to(p) < k.z:
				return true
		for s: Array in solid:
			if (s[0] as Rect2).has_point(p) and Geometry2D.is_point_in_polygon(p, s[1]):
				return true
		return false)
	land._refresh_paths(box)


## The buildings' look gone grey with the weather (`worn` 0..1), no light
## behind any window, ever.
func _worn(worn: float) -> ShaderMaterial:
	var m := BuildingGen.material().duplicate() as ShaderMaterial
	m.set_shader_parameter("glow", 0.0)
	for k: String in ["thatch", "planks", "logs", "timber", "wattle", "cloth", "shingles"]:
		var v: Variant = m.get_shader_parameter(k)
		if v is Color:
			var c := v as Color
			var g := c.get_luminance()
			m.set_shader_parameter(k, c.lerp(Color(g * 0.94, g * 0.98, g * 0.96), 0.62 * worn).darkened(0.12 * worn))
	m.set_shader_parameter("town_moss", lerpf(0.7, 1.0, worn))
	return m


func _mesh(mesh: ArrayMesh, p: Vector2, basis: Basis, y: float, parent: Node3D = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat
	mi.transform = Transform3D(basis, Vector3(p.x, y, p.y))
	parent.add_child(mi)
	return mi


func _house(kind: String, p: Vector2, yaw: float, o: Dictionary) -> void:
	var sc := UNIT * float(o.get("k", 1.0)) * Village._style_scale(kind.get_slice("/", 0))
	var mesh := BuildingGen.mesh(kind)
	var fp: Vector2 = mesh.get_meta("footprint")
	var y := INF
	for x: float in [-0.5, 0.0, 0.5]:
		for z: float in [-0.5, 0.0, 0.5]:
			y = minf(y, _gen.surface_at(p + Village._turned(Vector2(fp.x * x, fp.y * z) * sc, yaw)))
	y -= 0.05
	var node := _mesh(mesh, p, Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), y)
	node.name = "House_" + kind.replace("/", "_")
	var extra := BuildingGen.attached(kind)
	if extra:
		var e := _mesh(extra, Vector2.ZERO, Basis.IDENTITY, 0.0, node)
		e.name = "Parts"
	land.village()._contact_shadow(node)
	if o.has("door") and kind.begins_with("hut"):
		var parts := _open_door(node, kind, float(o.door))
		if o.has("look"):
			_look_meshes[o.look] = parts
	var shape := Village._rect(p, fp * sc, yaw, 0.25)
	_solid.append(shape)
	var r := (fp * sc).length() * 0.5
	var to_cam := Vector2(sin(VIEW), cos(VIEW))
	_clear.append([p, r + TREE_GAP])
	_clear.append([p + to_cam * (r + 2.5), r + 1.5])
	if _gen.is_water(p):
		push_warning("Neskon's village: a house stands in the water (%s), see its place and turn" % kind)


## A hut's door open by `turn`, in the place BuildingGen._hut gives it (the
## ridge's length rolled as there).
func _open_door(house: Node3D, kind: String, turn: float) -> Array:
	var st: Resource = BuildingGen.style("hut")
	var r := RandomNumberGenerator.new()
	r.seed = hash(kind)
	var z: float = st.length * (1.0 + r.randf_range(-st.variation, st.variation)) * 0.5
	var y: float = st.stilt_height if int(kind.get_slice("/", 1)) >= 2 else 0.0
	var hole := _mesh(THINGS.make("doorway", 1), Vector2.ZERO, Basis.IDENTITY, 0.0, house)
	hole.position = Vector3(0, y, z + 0.022)
	var leaf := _mesh(THINGS.make("door", hash(kind)), Vector2.ZERO, Basis.IDENTITY, 0.0, house)
	leaf.position = Vector3(-0.122, y, z + 0.03)
	leaf.rotation.y = -turn
	_doors.append([leaf, -turn, _rng.randf() * TAU])
	return [hole, leaf]


func _thing(kind: String, p: Vector2, yaw: float, k: float, solid: float) -> MeshInstance3D:
	var sc := UNIT * k
	var xf := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), Vector3(p.x, _gen.surface_at(p) - 0.03, p.y))
	var src := BuildingGen.mesh("bench") if kind == "bench" else THINGS.make(kind, _rng.randi())
	var mi := _mesh(land.village()._drape(src, xf), p, xf.basis, xf.origin.y)
	mi.name = kind
	if kind == "table":
		_look_meshes["table"] = [mi]
	if solid > 0.0:
		_solid.append(Village._circle(p, solid))
	_clear.append([p, 1.6])
	_marks.append(Vector3(p.x, p.y, maxf(solid, 0.45 * k)))
	return mi


## A washing line, the washing still on it.
func _washing(p: Vector2, yaw: float) -> void:
	var pole := _thing("line", p, yaw, 1.0, 0.0)
	for s: float in [-0.85, 0.85]:
		_solid.append(Village._circle(p + Village._turned(Vector2(s * UNIT, 0), yaw), 0.3))
	for i in 4:
		var t := (i + 0.6) / 4.4
		var c := _mesh(THINGS.make("cloth", _rng.randi()), Vector2.ZERO, Basis.IDENTITY, 0.0, pole)
		c.position = Vector3(lerpf(-0.8, 0.88, t), 0.65 - sin(t * PI) * 0.07, 0)
		_cloths.append([c, 0.0, _rng.randf() * TAU])


## Where something huge dragged itself over the ground: a trough as wide as
## a cart along each line, its mud pushed up at the sides, in one mesh laid
## over the ground (worm_drag.gdshader). UV: how far along (m), how far from
## the middle (-1 .. 1 at the trough's edge); UV2: its width, how it fades out
## at either end.
func _drags(lines: Array) -> void:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	const ACROSS := 10
	const OVER := 1.5 # (the mesh reaches past the trough: the mud beside it)
	for l: Array in lines:
		var curve := Curve2D.new()
		var raw: Array = l[0]
		var n := raw.size() / 2
		for i in n:
			var a := at(raw[maxi(i - 1, 0) * 2], raw[maxi(i - 1, 0) * 2 + 1])
			var b := at(raw[mini(i + 1, n - 1) * 2], raw[mini(i + 1, n - 1) * 2 + 1])
			curve.add_point(at(raw[i * 2], raw[i * 2 + 1]), (a - b) / 6.0, (b - a) / 6.0)
		var half := float(l[1]) * 0.5
		var pts := LandGenerator._resample(curve.tessellate_even_length(5, 0.4), 0.4)
		var row := PackedVector3Array()
		for i in pts.size():
			var d := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
			_marks.append(Vector3(pts[i].x, pts[i].y, half * 1.2))
			_clear.append([pts[i], half + 1.0])
			for k in ACROSS + 1:
				var q := pts[i] + d.orthogonal() * half * OVER * (k * 2.0 / ACROSS - 1.0)
				row.append(Vector3(q.x, _gen.surface_at(q) + 0.05, q.y))
		if l == lines[0]:
			_look_meshes["drag"] = [_track_piece(pts, half)]
		for i in pts.size() - 1:
			if _gen.is_water(pts[i]) or _gen.is_water(pts[i + 1]):
				continue # (it came up out of the water)
			for k in ACROSS:
				for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
					var j := i + c.y
					v.append(row[j * (ACROSS + 1) + k + c.x])
					uv.append(Vector2(j * 0.4, OVER * ((k + c.x) * 2.0 / ACROSS - 1.0)))
					uv2.append(Vector2(half * 2.0, minf(minf(j, pts.size() - 1 - j) * 0.4 / 3.0, 1.0)))
	var m := ShaderMaterial.new()
	m.shader = DRAG_SHADER
	_lay("Drags", v, uv, uv2, PackedColorArray(), m)


## A piece of the drag marks to outline, round the spot to look at: their
## shape as a flat mesh no camera sees (only the outline's mask copies it).
func _track_piece(pts: PackedVector2Array, half: float) -> MeshInstance3D:
	var mid := at(LOOKS.drag.x, LOOKS.drag.y)
	var near := 0
	for i in pts.size():
		if pts[i].distance_to(mid) < pts[near].distance_to(mid):
			near = i
	var n := int(LOOK_TRACK / 0.4)
	var v := PackedVector3Array()
	const ACROSS := 6
	for i in range(maxi(near - n, 1), mini(near + n, pts.size() - 2)):
		for s in ACROSS:
			var quad := PackedVector3Array()
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var j := i + c.y
				var d := (pts[j + 1] - pts[j - 1]).normalized()
				var t := clampf(float(j - near) / n, -1.0, 1.0)
				# (rounded off at its ends, its sides as uneven as the mud's)
				var wide := half * sqrt(maxf(1.0 - pow(absf(t), 5.0), 0.0)) * (1.08 + 0.1 * sin(j * 1.9) * cos(j * 0.8))
				var q := pts[j] + d.orthogonal() * wide * ((s + c.x) * 2.0 / ACROSS - 1.0)
				quad.append(Vector3(q.x, _gen.surface_at(q) + 0.12, q.y))
			for k: int in [0, 1, 2, 0, 2, 3]:
				v.append(quad[k])
	_lay("DragPiece", v, PackedVector2Array(), PackedVector2Array(), PackedColorArray(), StandardMaterial3D.new())
	var mi := get_child(-1) as MeshInstance3D
	mi.layers = 0
	return mi


## The way everyone went: over the green's grass, trampled bare, to the old
## road, and on along it nearly to the Last Watch.
func _tracks_up(line: Array) -> void:
	_up = PackedVector2Array()
	for i in range(0, line.size(), 2):
		_up.append(at(line[i], line[i + 1]))
	for q in LandGenerator._resample(_up, 1.1):
		if q.distance_to(GREEN) > 4.0:
			q += Vector2.from_angle(_rng.randf() * TAU) * 0.35
			_gen.trodden_yards.append(Vector3(q.x, q.y, TRAMPLED * _rng.randf_range(0.65, 1.15)))
			_marks.append(Vector3(q.x, q.y, TRAMPLED))
			_clear.append([q, TRAMPLED + 1.0])
	var gate := WATCH.spot(WATCH.POSTS[0])
	var cur := _gen.nearest_road_node(_up[-1], 8.0)
	var to := _gen.nearest_road_node(gate, 20.0)
	if cur < 0 or to < 0:
		push_warning("Neskon's village: no old road for the prints up to the Last Watch")
		return
	for e in _gen.road_path(cur, to):
		var l := _gen.road_edge_line[e].duplicate()
		if _gen.road_edge_a[e] != cur:
			l.reverse()
			cur = _gen.road_edge_a[e]
		else:
			cur = _gen.road_edge_b[e]
		for q in l:
			if q.distance_to(gate) < TRACKS_END:
				return
			_up.append(q)


func _lay(title: String, v: PackedVector3Array, uv: PackedVector2Array, uv2: PackedVector2Array, col: PackedColorArray, m: Material) -> void:
	if v.is_empty():
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	if not uv.is_empty():
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_TEX_UV2] = uv2
	if not col.is_empty():
		arr[Mesh.ARRAY_COLOR] = col
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.name = title
	mi.mesh = mesh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Where people ran: prints of feet, several side by side, along each line
## (places), and along the way `up` (map).
func _feet(lines: Array, up: PackedVector2Array, up_men: int) -> void:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var col := PackedColorArray()
	const LONG := 0.8 # (bigger than life, or they would not read)
	for l: Array in lines + [[up, up_men]]:
		var pts := PackedVector2Array()
		if l[0] is PackedVector2Array:
			pts = l[0]
		else:
			for i in range(0, (l[0] as Array).size(), 2):
				pts.append(at(l[0][i], l[0][i + 1]))
		for who in int(l[1]):
			var off := (who - (int(l[1]) - 1) * 0.5) * 0.62
			var steps := LandGenerator._resample(pts, _rng.randf_range(0.95, 1.2))
			for i in steps.size() - 1:
				var d := (steps[i + 1] - steps[i]).normalized()
				var c := steps[i] + d.orthogonal() * (off + (0.17 if i % 2 == 0 else -0.17)) + d * _rng.randf_range(-0.3, 0.3)
				d = d.rotated(_rng.randf_range(-0.25, 0.25))
				if _rng.randf() < 0.12 or _gen.is_water(c, 0.1):
					continue
				_marks.append(Vector3(c.x, c.y, 0.4))
				for k: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
					var q := c + k * LONG * 1.5
					v.append(Vector3(q.x, _gen.surface_at(q) + 0.06, q.y))
					uv.append(c)
					uv2.append(d)
					col.append(Color(LONG / 8.0, _rng.randf_range(0.5, 0.75), 0))
	var img := Image.create((PRINT[0] as String).length(), PRINT.size(), false, Image.FORMAT_R8)
	for y in img.get_height():
		for x in img.get_width():
			img.set_pixel(x, y, Color({"#": 1.0, "+": 0.6, "-": 0.2}.get(PRINT[y][x], 0.0), 0, 0))
	var m := ShaderMaterial.new()
	m.shader = PRINT_SHADER
	m.set_shader_parameter("mask", ImageTexture.create_from_image(img))
	_lay("Feet", v, uv, uv2, col, m)


func _crows(spots: Array) -> void:
	var f := CrowFlock.new()
	f.name = "Crows"
	var pts := PackedVector3Array()
	for s: Vector3 in spots:
		var p := at(s.x, s.y)
		pts.append(Vector3(p.x, _gen.surface_at(p) + s.z, p.y))
	if hut != Vector2.ZERO:
		pts.append(_shed.transform * THINGS.JETTY_POST)
	f.perches = pts
	f.scare_radius = 5.0
	add_child(f)


## Mist of its own over the village: the swamp's (GroundFog feeds it the
## hour and the light), there at dusk, night and dawn, a breath of it by day.
func _mist(much: float) -> void:
	var fog := land.ground_fog()
	var old := fog.get_node_or_null("NeskonFog")
	if old:
		fog.remove_child(old)
		old.queue_free()
	var src := fog.get_node_or_null("SwampFog") as FogEmitter
	if src == null or much <= 0.0:
		return
	var e := src.duplicate() as FogEmitter
	e.name = "NeskonFog"
	e.mesh = src.mesh.duplicate(true)
	e.amount = int(26 * much)
	var curve := Curve.new()
	for q: Vector2 in [Vector2(0, 0.9), Vector2(0.25, 1.0), Vector2(0.36, 0.3 * much), Vector2(0.64, 0.3 * much), Vector2(0.78, 0.9), Vector2(1, 0.9)]:
		curve.add_point(q)
	e.amount_curve = curve
	fog.add_child(e)
	var pts := PackedVector3Array()
	for i in 60:
		var p := at(_rng.randf_range(-16, 14), _rng.randf_range(-9, 8))
		pts.append(Vector3(p.x, _gen.surface_at(p), p.y))
	e.set_ground_points(pts, _rng)


# ---------------------------------------------------------------------------
# The old fishing hut on the lake
# ---------------------------------------------------------------------------

## A bank to build on near `from`: [the last dry ground, the way out over the
## water], or []. Open water before it, dry ground behind it, clear of the
## houses; the nearest, rather with its jetty toward the camera.
func _find_bank(from: Vector2) -> Array:
	var best := []
	var best_score := INF
	var cam := Vector2(sin(VIEW), cos(VIEW))
	for i in 60:
		var dir := Vector2.from_angle(TAU * i / 60.0)
		var was_wet := _gen.is_water(from)
		var d := 0.0
		while d < BANK_REACH:
			d += 0.5
			var p := from + dir * d
			var wet := _gen.is_water(p)
			if wet == was_wet:
				continue
			was_wet = wet
			var dry := p - dir * 0.5 if wet else p
			# Out: where most of the water round it lies.
			var out := Vector2.ZERO
			for k in 24:
				var o := Vector2.from_angle(TAU * k / 24.0)
				for far: float in [2.5, 5.0]:
					if _gen.is_water(dry + o * far):
						out += o
			if out.length() < 4.0:
				continue
			out = out.normalized()
			var score := dry.distance_to(from) - 7.0 * out.dot(cam)
			if score < best_score and _bank_fits(dry, out):
				best_score = score
				best = [dry, out]
	return best


func _bank_fits(p: Vector2, out: Vector2) -> bool:
	var side := out.orthogonal()
	for s: float in [-2.2, 0.0, 2.2]:
		if _gen.is_water(p - out * 2.0 + side * s) or _gen.is_water(p - out * 4.0 + side * s):
			return false
		for far: float in OPEN_WATER:
			if _gen.surface_at(p + out * far + side * s) > _gen.settings.water_level - Village.SHORE_DEPTH:
				return false
	for poly in _solid:
		for q in poly:
			if q.distance_to(p) < BANK_CLEAR:
				return false
	for l: Array in PLACE.drags:
		for i in range(0, (l[0] as Array).size() - 2, 2):
			var near := Geometry2D.get_closest_point_to_segment(p, at(l[0][i], l[0][i + 1]), at(l[0][i + 2], l[0][i + 3]))
			if near.distance_to(p) < BANK_CLEAR + 3.0:
				return false
	return true


## Run down but standing: the shed half out over the water with holes in its
## thatch, the jetty broken off, a torn net, an old boat left on the bank.
## Laid out from the bank in (x, z): metres along it and out over the water.
func _fishing_hut(from: Vector2) -> void:
	var found := _find_bank(at(from.x, from.y))
	if found.is_empty():
		push_warning("Neskon's village: no lake shore near it for the old fishing hut")
		return
	hut = found[0]
	hut_out = found[1]
	var yaw := atan2(hut_out.x, hut_out.y)
	var put := func(x: float, z: float) -> Vector2: return hut + Village._turned(Vector2(x, z), yaw)
	var sc := UNIT * Village._style_scale("fishers") * THINGS.HUT_SIZE
	var back: Vector2 = put.call(0.0, -1.5)
	var y := maxf(_gen.surface_at(back), _gen.settings.water_level + 0.35) - 0.05
	_shed = _mesh(THINGS.make("fishing_hut", 7), hut, Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), y)
	_shed.name = "FishingHut"
	var net := _mesh(THINGS.make("torn_net", 3), Vector2.ZERO, Basis.IDENTITY, 0.0, _shed)
	net.position = THINGS.NET_AT
	_cloths.append([net, 0.0, 1.3])
	_solid.append(Village._rect(back, Vector2(THINGS.SHED.x * sc, 3.4), yaw, 0.2))
	_clear.append([hut, 5.5])
	_marks.append(Vector3(hut.x, hut.y, 3.0)) # (the reeds back from it, or it drowns in them)
	for k: Vector3 in [Vector3(0.5, 2.6, 2.6), Vector3(1.2, 5.0, 1.6), Vector3(-2.4, 1.6, 1.6)]:
		var c: Vector2 = put.call(k.x, k.y)
		_marks.append(Vector3(c.x, c.y, k.z))
	_clear.append([hut + Vector2(sin(VIEW), cos(VIEW)) * 6.0, 4.5])
	# The old boat: its bow on the bank, its stern in the water.
	var by: Vector2 = put.call(-4.6, 0.3)
	var keel := Vector2.ZERO
	for s: float in [-1.0, 1.0]:
		keel[0 if s < 0.0 else 1] = maxf(_gen.surface_at(by + hut_out * 1.3 * s), _gen.settings.water_level - 0.22)
	var tilt := atan2(keel.x - keel.y, 2.6)
	var lie := Basis(Vector3.UP, yaw + 0.3) * Basis(Vector3.RIGHT, tilt) * Basis(Vector3.BACK, 0.22)
	_mesh(THINGS.make("old_boat", 5), by, lie.scaled(Vector3.ONE * UNIT), (keel.x + keel.y) * 0.5 + 0.06).name = "OldBoat"
	_solid.append(Village._rect(by, Vector2(1.5, 3.4), yaw + 0.3, 0.1))
	_clear.append([by, 3.0])
	_marks.append(Vector3(by.x, by.y, 1.9))
	for t: Array in [["net_rack", 3.6, -2.6, 25.0, 1.1, 0.4], ["net_heap", 2.9, -1.0, 0.0, 1.0, 0.0],
			["fish_trap", -2.6, -2.6, 40.0, 1.0, 0.0], ["barrel", 2.2, -3.6, 0.0, 1.0, 0.3]]:
		var p: Vector2 = put.call(t[1], t[2])
		if not _gen.is_water(p):
			_thing(t[0], p, yaw + deg_to_rad(t[3]), t[4], t[5])
	# A path nobody has walked for long.
	var door: Vector2 = put.call(0.0, -4.0)
	_gen.trodden.append(GREEN)
	_gen.trodden.append(door)
	_gen.trodden_yards.append(Vector3(door.x, door.y, 1.6))


# ---------------------------------------------------------------------------
# The place as it is: doors, washing, the quiet
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _gen == null:
		return
	if _level == null:
		_level = _find_level()
		if _level == null or _level.get("storage_visit") == null:
			_level = null
			return
		(_level.get("world_input") as MapControls).finds = self
	_t += delta
	var gust := 0.5 + 0.5 * sin(_t * 0.31) * sin(_t * 0.13 + 1.0)
	for d: Array in _doors:
		(d[0] as Node3D).rotation.y = float(d[1]) + sin(_t * 0.8 + float(d[2])) * DOOR_SWING * gust
	for c: Array in _cloths:
		(c[0] as Node3D).rotation.x = -0.1 - 0.35 * gust + sin(_t * 1.7 + float(c[2])) * 0.14
	_hush(delta)
	_finds_step(delta)
	_look_step()
	_fetch_step()
	_unpack_home()


func _find_level() -> Level:
	var n: Node = get_parent()
	while n and not n is Level:
		n = n.get_parent()
	return n as Level


## The meadow's and the night's sounds sink away as the view comes into the
## village, and a door knocks.
func _hush(delta: float) -> void:
	var audio := _level.audio as AudioManager
	if audio == null:
		return
	var view := Vector2(_level.rig.global_position.x, _level.rig.global_position.z)
	var d := view.distance_to(GREEN)
	var k := lerpf(HUSH, 1.0, smoothstep(HUSH_R.x, HUSH_R.y, d))
	for p: AudioStreamPlayer in [audio._meadow, audio._forest, audio._open_night]:
		if p:
			p.volume_linear *= k
	_knock_in -= delta
	if _knock_in <= 0.0:
		_knock_in = _rng.randf_range(KNOCK.x, KNOCK.y)
		if d < KNOCK_R and not _doors.is_empty():
			var n: Node3D = _doors[_rng.randi() % _doors.size()][0]
			audio._knock(Vector2(n.global_position.x, n.global_position.z), _rng.randf_range(0.5, 0.62), -13.0)


# ---------------------------------------------------------------------------
# The finds
# ---------------------------------------------------------------------------

## The find under screen point `pos` (window pixels), or null.
func find_at(pos: Vector2) -> Find:
	if _level == null or not _level.player.selected:
		return null
	return _find_under(pos)


func _find_under(pos: Vector2) -> Find:
	if _level == null:
		return null
	var sprites: Array = []
	var of: Array[Find] = []
	for f in finds:
		if is_instance_valid(f.sprite) and f.sprite.visible:
			sprites.append(f.sprite)
			of.append(f)
	var i := UnitPicking.nearest(pos, sprites, _level.rig.camera, PICK_SLACK)
	return of[i] if i >= 0 else null


## A right click there: he rides over and packs it. False if nothing lies
## there (what he was riding to is dropped either way).
func take_at(pos: Vector2) -> bool:
	_goal = find_at(pos)
	if _goal == null:
		return _ride_to_look(look_at_point(pos))
	_goal_t = 0.0
	(_level.get("storage_visit") as StorageVisit).end()
	var here := _level.player.map_position()
	_level.player.walk_to(_goal.pos + (here - _goal.pos).normalized() * 1.0)
	_level.controls.show_walk(_goal.sprite.global_position)
	return true


func _finds_step(delta: float) -> void:
	var storage := _level.get("storage") as Storage
	var night := land._night
	for f in finds:
		if f.sprite == null:
			f.sprite = storage.item_sprite(f.res)
			f.sprite.position = Vector3(f.pos.x, _gen.surface_at(f.pos), f.pos.y)
			_show_count(f)
			_night = -1.0
	if not is_equal_approx(night, _night):
		_night = night
		for f in finds:
			f.sprite.modulate = Storage.DAY_TINT.lerp(Storage.NIGHT_TINT, night)
	_prompt()
	if _goal == null:
		return
	_goal_t += delta
	var lord := _level.player
	var d := lord.map_position().distance_to(_goal.pos)
	var stopped := not lord.is_moving()
	if d >= NEAR and not (stopped and d < STOPPED_NEAR):
		if stopped and _goal_t > GIVE_UP:
			_goal = null
		return
	var f := _goal
	_goal = null
	var got := (_level.get("storage_visit") as StorageVisit).receive(f.res, f.n, f.sprite)
	f.n -= got
	if f.res == "food":
		_lord_food += got
	_left(f)


## Its stack as it is now: gone when empty (kept: soldiers called off bring
## theirs back).
func _left(f: Find) -> void:
	if f.n > 0:
		f.sprite.visible = true
		_show_count(f)
	else:
		f.sprite.visible = false


func _show_count(f: Find) -> void:
	f.sprite.texture = Storage._stack_texture(f.res, clampi(ceili(f.n / 2.0), 1, Storage.MAX_STACK))
	f.sprite.offset = Vector2(-f.sprite.texture.get_width() * 0.5, 0)


# ---------------------------------------------------------------------------
# What a story has him look at
# ---------------------------------------------------------------------------

## The story's spots to look at from now on (LOOKS' keys): each is outlined
## under the cursor and a right click rides there. [] ends it.
func look_spots(keys: Array) -> void:
	_looking = keys.duplicate()


## The spot to look at under screen point `pos` (its key), or "".
func look_at_point(pos: Vector2) -> String:
	if _level == null or not _level.player.selected:
		return ""
	var cam := _level.rig.camera
	for k: String in _looking:
		var pts := PackedVector2Array()
		for mi: MeshInstance3D in _look_meshes.get(k, []):
			var box := mi.get_aabb()
			for i in 8:
				pts.append(cam.unproject_position(mi.global_transform * box.get_endpoint(i)))
		if k == "drag" and not pts.is_empty(): # (flat and bent: its own points)
			pts.clear()
			for q in (_look_meshes[k][0] as MeshInstance3D).mesh.get_faces():
				pts.append(cam.unproject_position(q))
		if pts.size() < 3:
			continue
		for poly in Geometry2D.offset_polygon(Geometry2D.convex_hull(pts).slice(1), LOOK_SLACK):
			if Geometry2D.is_point_in_polygon(pos, poly):
				return k
	return ""


func _ride_to_look(k: String) -> bool:
	if k == "":
		return false
	var p := at(LOOKS[k].x, LOOKS[k].y)
	(_level.get("storage_visit") as StorageVisit).end()
	_level.player.walk_to(p)
	_level.controls.show_walk(Vector3(p.x, _gen.surface_at(p), p.y))
	return true


## The outline follows the cursor (a figure or a find under it goes first).
func _look_step() -> void:
	var ctl := _level.get("world_input") as MapControls
	var k := ""
	if not _looking.is_empty() and ctl.enabled and not ctl._mouse_over_ui and ctl.hover_unit.is_empty() \
			and find_at(ctl._mouse_pos) == null:
		k = look_at_point(ctl._mouse_pos)
	if k != _look:
		_look = k
		_level.pixel_view.set_look_outlines(_look_meshes.get(k, []))


# ---------------------------------------------------------------------------
# Soldiers fetching what was left
# ---------------------------------------------------------------------------

## Spearmen `men` (indices) under a right click at `pos`: on a find they go
## and carry it home, trip after trip. False if no find lies there.
func fetch_at(pos: Vector2, men: Array) -> bool:
	var f := _find_under(pos)
	if f == null or _home_store(f).is_empty():
		return false
	var sp := land.spearmen()
	if not sp.task_done.is_connected(_fetched_one):
		sp.task_done.connect(_fetched_one)
	for i: int in men:
		_send(i, f)
	return true


## Under the cursor (`pos`) a find the selected soldiers would fetch.
func fetch_under(pos: Vector2) -> bool:
	return _find_under(pos) != null


## The food brought home from here so far (of STORE_FOOD and the other finds).
func food_fetched() -> int:
	return _fetched


## The food not yet home: in the store, on the soldiers' heads, on his horse.
func food_left() -> int:
	return left("food")


## So much of `res` not yet home (other goods than food: off his horse too).
func left(res: String) -> int:
	var n := _lord_food if res == "food" else 0
	for f in finds:
		if f.res == res:
			n += f.n
	for job: Array in _fetchers.values():
		if (job[0] as Find).res == res:
			n += int(job[1])
	return n


## Where it goes: the home settlement (FETCH_HOME), else the nearest; [the
## Settlement, its storage for it (null: it has none, as the old tower),
## where it is put down], or [] if there is none.
func _home_store(f: Find) -> Array:
	var best: Array = []
	for t: Settlement in land.settlements:
		var b := t.storage.storage_for(f.pos, f.res)
		var at := Storage.door(b) if b else _drop_at(t)
		if t.title == FETCH_HOME:
			return [t, b, at]
		if best.is_empty() or at.distance_to(f.pos) < (best[2] as Vector2).distance_to(f.pos):
			best = [t, b, at]
	return best


## Without a store: by the place's fire, on the side toward the village.
func _drop_at(t: Settlement) -> Vector2:
	var p := t.fire_pos + (GREEN - t.fire_pos).normalized() * DROP_OFF
	return land.player_paths.walkable_position(p)


## The lord's pack comes off by itself at a place with no store for food:
## his food from here once he stops by its fire (or a store). Elsewhere a
## click on it in his pack sets it down where he is (StorageVisit).
func _unpack_home() -> void:
	var lord := _level.player
	var c := int(lord.cargo.get("food", 0)) - _handing
	if c <= 0 or lord.is_moving() or _lord_food - _handing <= 0:
		return
	var p := lord.map_position()
	for t: Settlement in land.settlements:
		if t.storage.storage_for(p, "food") != null or not _by_fire(t, p):
			continue
		var n := mini(c, _lord_food - _handing)
		if _drop == null:
			_drop = Node3D.new()
			_drop.name = "FetchDrop"
			add_child(_drop)
		var at := _drop_at(t)
		_drop.global_position = Vector3(at.x, _gen.surface_at(at), at.y)
		n = (_level.get("storage_visit") as StorageVisit).hand_over("food", n, _drop)
		_handing += n
		t.storage.deposit("food", n, at)
		return


## He is at place `t`'s fire: by it, its drop point or one of its stores.
func _by_fire(t: Settlement, p: Vector2) -> bool:
	if p.distance_to(_drop_at(t)) <= UNPACK_NEAR or p.distance_to(t.fire_pos) <= UNPACK_NEAR:
		return true
	for b in t.storage.storages():
		if p.distance_to(Storage.door(b)) <= UNPACK_NEAR:
			return true
	return false


func _send(i: int, f: Find) -> void:
	var sp := land.spearmen()
	var s := sp.man(i)
	var home := _home_store(f)
	if s == null or home.is_empty() or f.n <= 0:
		return
	var old: Array = _fetchers.get(s, [])
	if not old.is_empty() and int(old[1]) > 0: # (sent again with his load still on)
		(old[0] as Find).n += int(old[1])
		_left(old[0])
	var door: Vector2 = home[2]
	sp.work(i, Spearmen.gather_steps(f.pos, f.pos, door, FETCH_TIME, f.res), FETCH)
	_fetchers[s] = [f, 0]


## Each takes his load as he lifts it (none left: he is let go); one called
## off on the way puts his back.
func _fetch_step() -> void:
	if _level.player:
		var c := int(_level.player.cargo.get("food", 0))
		if c < _lord_seen: # (unpacked: at home, as a rule)
			var d := mini(_lord_seen - c, _lord_food)
			_fetched += d
			_lord_food -= d
			_handing = maxi(_handing - d, 0)
		_lord_seen = c
	var sp := land.spearmen()
	for s: Spearmen.Spearman in _fetchers.keys():
		var job: Array = _fetchers[s]
		var f: Find = job[0]
		if sp.index_of(s) < 0 or s.task_tag != FETCH or s.task.is_empty():
			_fetchers.erase(s)
			if int(job[1]) > 0:
				f.n += int(job[1])
				_left(f)
			continue
		if int(job[1]) == 0 and s.task_i >= 3: # (past "carry")
			var k := mini(FETCH_LOAD, f.n)
			if k <= 0:
				_fetchers.erase(s)
				sp.work(sp.index_of(s), [])
				continue
			f.n -= k
			job[1] = k
			_left(f)


## A load put down at home: into the store, and back for more.
func _fetched_one(i: int, tag: String) -> void:
	var sp := land.spearmen()
	var s := sp.man(i)
	if tag != FETCH or not _fetchers.has(s):
		return
	var job: Array = _fetchers[s]
	_fetchers.erase(s)
	var f: Find = job[0]
	var home := _home_store(f)
	if not home.is_empty() and int(job[1]) > 0:
		(home[0] as Settlement).storage.deposit(f.res, int(job[1]), home[2], home[1])
		if f.res == "food":
			_fetched += int(job[1])
	if f.n > 0:
		_send(i, f)


## "[RMB] Take food" over the find under the cursor, as over the fallen.
func _prompt() -> void:
	var ctl := _level.get("world_input") as MapControls
	var f: Find = find_at(ctl._mouse_pos) if ctl.enabled and not ctl._mouse_over_ui else null
	if f == null:
		if ctl.prompts:
			ctl.prompts.remove("find")
		return
	if ctl.prompts == null:
		ctl.prompts = WorldPrompts.new()
		ctl.prompts.setup(_level)
		_level.add_child(ctl.prompts)
	ctl.prompts.put("find", "[RMB] Take the %s" % f.res, f.sprite, 1.2)
