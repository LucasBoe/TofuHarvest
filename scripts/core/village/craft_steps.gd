extends Node3D
## The steps of a craft (the user, 2026-12-29: "you can follow every working
## npc and see them do each step of their craft"): what is made at a workplace
## goes through STEPS, each with its place in the yard, its motion
## (Villagers.WORK) and what it looks like by then. The steps share the time
## the piece takes - they make nothing faster or slower.
##
## The places are the building model's: mesh meta "craft", spot name -> {at,
## face, via, bank} (model units). Spots up on a deck have `bank` (where one
## steps up onto it) and `via` (the way along the deck from there); spots on
## the ground have neither. Villagers walks its people between them
## (_craft_tick); a yard without the meta is worked at from its door as ever.
##
## As a node (a child of Villagers) it shows the pieces themselves: the bow or
## shield on the bench and those lying ready, the hull growing on the stocks
## and sliding into the water.

const G := preload("res://scripts/core/village/building_gen.gd")
const M := G.Mat

## Good -> its steps: [done by this share of the work, spot, motion, what
## they are doing]. A boat of any kind: "boat".
const STEPS := {
	"bows": [
		[0.3, "saw", "saw", "Sawing a stave to length."],
		[0.72, "shave", "shave", "Shaving the stave down, a curl at a time."],
		[1.0, "join", "btie", "Bending the bow and stringing it."]],
	"shields": [
		[0.3, "saw", "saw", "Sawing boards for a shield."],
		[0.55, "shave", "shave", "Rounding off the shield's boards."],
		[1.0, "join", "bmallet", "Hammering the rim onto a shield."]],
	"rams": [
		[0.45, "trunk", "axe", "Trimming the trunk for a battering ram."],
		[0.8, "head", "shave", "Rounding off the ram's head."],
		[1.0, "pegs", "bmallet", "Driving in the pegs to carry the ram by."]],
	# (Its steps end where Trebuchets.DONE says.)
	"trebuchets": [
		[0.32, "frame", "axe", "Hewing the beams for a trebuchet."],
		[0.52, "wheels", "bmallet", "Driving the wheels onto a trebuchet."],
		[0.7, "posts", "bmallet", "Pegging the trebuchet's posts in."],
		[0.86, "arm", "shave", "Shaving the trebuchet's arm down."],
		[1.0, "weight", "bmallet", "Nailing up the box for the weight."]],
	"boat": [
		[0.14, "keel", "tie", "Binding the keel, the first bundle of reed."],
		[0.34, "ribs", "mallet", "Setting the ribs along the keel."],
		[0.62, "wall", "tie", "Binding reed to the ribs, row on row."],
		[0.8, "seal", "brush", "Brushing pitch over the hull."],
		[1.0, "push", "push", "Pushing the new boat into the water."]],
}
## An apprentice beside the master at it: spot and motion.
const MATE := {"bows": ["mate", "shave"], "shields": ["mate", "shave"], "rams": ["mate", "shave"], "trebuchets": ["mate", "shave"], "boat": ["mate", "tie"]}
## What becomes of a load brought in, before it is set down (the user,
## 2026-12-30: "all other details for the other jobs"): seconds at it - off
## the time spent gathering it (Villagers._gather_time) - and its steps:
## [done by this share, place in the yard (mesh meta "yard"), motion, what
## they are doing]. "brew": the healer's, while someone lies in the hut;
## "clamp...": the charburner's own (their seconds are Villagers.CLAMP_*).
const ROUNDS := {
	"wood": [3.85, [[1.0, "block", "split", "Splitting a log on the block."]]],
	"fish": [5.4, [[0.6, "board", "knife", "Gutting the catch."], [1.0, "rack", "fhang", "Hanging the fish up to dry."]]],
	"reed": [4.4, [[0.68, "heap", "tie", "Tying the reed into a bundle."], [1.0, "stand", "push", "Standing the bundle up to dry."]]],
	"grain": [4.6, [[1.0, "floor", "flail", "Threshing the grain."]]],
	"stone": [10.2, [[0.5, "crane", "haul", "Hauling a block up with the crane."], [1.0, "banker", "chisel", "Squaring a block with mallet and chisel."]]],
	"herbs": [4.0, [[1.0, "beam", "hang", "Hanging herbs up to dry."]]],
	"brew": [9.0, [[0.7, "cauldron", "stir", "Stirring a brew of herbs."], [1.0, "door", "bowl", "Bringing the hurt a bowl."]]],
}
## Pictures of what lies there that are drawn in Aseprite:
## res://sprites/crafts/<round>_<place>.png, a strip of so many stages side by
## side (README.md there). LYING names a stage by its number.
const STRIP := "res://sprites/crafts/%s.png"
const STAGES := {"wood_block": 4, "fish_board": 2, "fish_rack": 3, "reed_heap": 4, "reed_stand": 3, "grain_floor": 4, "stone_banker": 4}
const BUNDLE := "res://sprites/herbs/bundle_%s.png"
## Pixels from one hung up bundle to the next.
const BUNDLE_STEP := 5
## What lies there meanwhile: place -> its stages, [from this share on, drawn
## in PAINT] - or, hung up side by side, the pictures of what hangs there.
const LYING := {
	"wood": {"block": [[0.0, 0], [0.096, 1], [0.2, 2], [0.296, 3], [0.4, 0], [0.496, 1], [0.6, 2], [0.696, 3], [0.8, 0], [0.896, 1]]},
	"fish": {"board": [[0.0, 0], [0.3, 1], [0.6, []]], "rack": [[0.6, []], [0.72, 0], [0.85, 1], [0.97, 2]]},
	"reed": {"heap": [[0.0, 0], [0.25, 1], [0.4, 2], [0.55, 3], [0.68, []]]}, # (then the rack: show_rack)
	"grain": {"floor": [[0.0, 0], [0.35, 1], [0.7, 2], [0.88, 3]]},
	# (Each bundle a kind of Vegetation.HERB_KINDS, head down.)
	"herbs": {"beam": [[0.0, []], [0.3, [BUNDLE % "sage"]], [0.62, [BUNDLE % "sage", BUNDLE % "tansy"]],
		[0.95, [BUNDLE % "sage", BUNDLE % "tansy", BUNDLE % "yarrow"]]]},
	# (On the crane's hook, then on the bench: the same block.)
	"stone": {"hook": [[0.0, 0], [0.5, []]], "banker": [[0.0, []], [0.5, 0], [0.67, 1], [0.82, 2], [0.94, 3]]},
	# (The iron on the anvil, by the share of the tool done: hot, drawn out, bent
	# to shape.)
	"iron": {"anvil": [[0.0, ["YYYYY", "RYYYR"]], [0.3, ["YYYYYYY", "RRYYYRR"]], [0.6, ["RYYYYYYYR"]], [0.8, ["RYYR.....", "RYYYYYYYR"]], [2.0, []]],
		"tub": [[0.0, []]]},
}
## The last seconds of a tool's work: it is dipped in the tub (the way there in
## them).
const QUENCH := 2.6


## The share of a boat's work by which each stage of its hull stands
## (BoatGen.build_stage, 1 ...), and from when on it slides out.
const HULL := [0.05, 0.16, 0.26, 0.36, 0.44, 0.53, 0.6, 0.66, 0.74]
const SLIDE := 0.82
## What is made at the bench, as it stands by that share of its work: drawn
## like the finished one's icon (SIZE, PAINT), which it is in the end (LAST).
const PIECE := {
	"bows": [ # (lying on the bench, belly up)
		[0.0, ["ooooooooooooooo", "olllollllollloo", "lllllllllllllll"]],
		[0.3, ["ooooooooooooo", "lllllllllllll"]],
		[0.51, ["ooooooooooooo"]],
		[0.72, ["....ooooo....", "..ooolllooo..", ".oo.......oo.", "oo.........oo"]],
		[0.9, ["....ooooo....", "..ooolllooo..", ".oo.......oo.", "ossssssssssso"]],
	],
	"shields": [[0.0], [0.3], [0.42], [0.55], [0.68], [0.8]], # (drawn in ART)
}
## Good -> its stages drawn, to edit in Aseprite: a cell ART_PX square for each
## row of PIECE, from the left, without the outline (put round it here).
const ART := {"shields": "res://sprites/crafts/shield_stages.png"}
const ART_PX := 12
## From this share on it is the finished one, as it is carried off.
const LAST := {"shields": 0.92}
## The icons' own colours (wood, string, iron).
const PAINT := {"o": Color("d98a4a"), "l": Color("96582e"), "b": Color("422418"), "d": Color("422418"), "g": Color("5c5e6e"), "s": Color("ded6c4"),
	"f": Color(0.64, 0.74, 0.82), "w": Color(0.78, 0.77, 0.7), "r": Color(0.7, 0.72, 0.36), "t": Color(0.8, 0.7, 0.46),
	"y": Color("d9a066"), "n": Color("d9a066"), "m": Color(0.36, 0.26, 0.16), "k": Color(0.16, 0.14, 0.13), "e": Color(0.62, 0.32, 0.16),
	"R": Color(1.0, 0.45, 0.12), "Y": Color(1.0, 0.8, 0.35)}

static var _pieces := {}
static var _images := {}

## Building -> {node: MeshInstance3D, ready: [MeshInstance3D]}.
var _shown := {}


## The step of `good` at `share` of its work (0..1): index in STEPS.
static func step_at(good: String, share: float) -> int:
	var list: Array = STEPS[good]
	for i in list.size():
		if share < float(list[i][0]):
			return i
	return list.size() - 1


## Which bough or bar of a ram is worked at, at `share` of the work.
static func ram_part(share: float) -> int:
	if share < 0.45:
		return mini(int(share / 0.45 * Rams.BOUGHS.size()), Rams.BOUGHS.size() - 1)
	return clampi(int((share - 0.8) / 0.2 * Rams.ALONG.size()), 0, Rams.ALONG.size() - 1) if share >= 0.8 else 0


## Motions done low or at a height, whichever meets the hull.
const WAYS := {"tie": ["tie", "btie"], "mallet": ["mallet", "bmallet"]}


## Spot `spot` of building `b` in the world: {at, face: Vector3, via:
## Array of Vector3, bank: Vector3 (INF: on the ground)}; {} without one.
static func spot_of(b: PlacedBuilding, spot: String) -> Dictionary:
	if b == null or not is_instance_valid(b.node):
		return {}
	var mi := b.node as MeshInstance3D
	if mi == null or mi.mesh == null or not mi.mesh.has_meta("craft"):
		return {}
	var s: Dictionary = (mi.mesh.get_meta("craft") as Dictionary).get(spot, {})
	if s.is_empty():
		return {}
	var xf := mi.global_transform
	var via: Array[Vector3] = []
	for q: Vector3 in s.get("via", []):
		via.append(xf * q)
	return {"at": xf * (s.at as Vector3), "face": xf * (s.face as Vector3), "via": via,
		"bank": xf * (s.bank as Vector3) if s.has("bank") else Vector3.INF}


## The way from spot `from` ({}: from the ground) to spot `to` ({}: off the
## deck again): along the decks, never over the water between them.
static func way(from: Dictionary, to: Dictionary) -> PackedVector3Array:
	var out := PackedVector3Array()
	var near: bool = not from.is_empty() and not to.is_empty() and (from.via as Array) == (to.via as Array)
	if not near and not from.is_empty() and (from.bank as Vector3).is_finite():
		var back: Array = (from.via as Array).duplicate()
		back.reverse()
		out.append_array(PackedVector3Array(back))
		if to.is_empty():
			out.append(from.bank)
	if to.is_empty():
		return out
	if not near and (to.bank as Vector3).is_finite():
		if from.is_empty():
			out.append(to.bank)
		out.append_array(PackedVector3Array(to.via))
	out.append(to.at)
	return out


# ---------------------------------------------------------------------------
# What they make, as it stands
# ---------------------------------------------------------------------------

## Shows the hull on boatyard `b`'s stocks at `share` of its work (0: none
## yet). `boats`: whose hulls and water these are.
func show_hull(b: PlacedBuilding, kind: StringName, share: float, boats: Boats) -> void:
	var stage := HULL.filter(func(k: float) -> bool: return share >= k).size()
	var mi := b.node as MeshInstance3D if is_instance_valid(b.node) else null
	if stage == 0 or boats == null or mi == null or mi.mesh == null or not mi.mesh.has_meta("stocks"):
		clear(b)
		return
	var slide := clampf((share - SLIDE) / (1.0 - SLIDE), 0.0, 1.0)
	var e := _entry(b)
	var node: MeshInstance3D = e.node
	node.mesh = BoatGen.build(Boats.model_of(kind), 0) if slide > 0.0 else BoatGen.build_stage(Boats.model_of(kind), stage)
	node.global_transform = hull_at(b, kind, slide, boats)


## Where the hull of a boat of `kind` lies on `b`'s stocks, `slide` of the way
## out (1: afloat off the bay's mouth, bow outward).
static func hull_at(b: PlacedBuilding, kind: StringName, slide: float, boats: Boats) -> Transform3D:
	var mi := b.node as MeshInstance3D
	var xf := mi.global_transform
	var stocks: Dictionary = mi.mesh.get_meta("stocks")
	var inner := xf * (stocks.inner as Vector3)
	var mouth := xf * (stocks.mouth as Vector3)
	var full := BoatGen.build(Boats.model_of(kind), 0)
	var s := boats.model_scale()
	var half := float(full.get_meta("length")) * 0.5 * s
	var out := Vector3(mouth.x - inner.x, 0, mouth.z - inner.z).normalized()
	var from := inner + out * half
	from.y = inner.y + float(full.get_meta("draft")) * s
	var to := mouth + out * half * 0.7
	to.y = boats.water_y(Vector2(to.x, to.z))
	var at := from.lerp(to, slide * slide * (2.0 - slide))
	at.y = lerpf(from.y, to.y, smoothstep(0.15, 0.6, slide))
	var tip := sin(smoothstep(0.1, 0.65, slide) * PI) * 0.07 # (bow first down off the stocks)
	return Transform3D((Basis(Vector3.UP, atan2(out.x, out.z)) * Basis(Vector3.RIGHT, tip)).scaled(Vector3.ONE * s), at)


## Shows what is on workshop `b`'s bench: `good` at `share` of its work
## (`begun`: its wood is in), and `ready` finished ones by the shop. `tint`:
## the light on loose goods (Storage). A ram: its
## trunk on the ground, `lies`: [place, which way its head points].
func show_bench(b: PlacedBuilding, good: String, begun: bool, share: float, ready: int, tint: Color, gen: LandGenerator, lies: Array) -> void:
	var mi := b.node as MeshInstance3D if is_instance_valid(b.node) else null
	if mi == null or mi.mesh == null or not mi.mesh.has_meta("bench") or (not begun and ready <= 0):
		clear(b)
		return
	if not _shown.has(b) or _shown[b].good != good:
		clear(b)
		_shown[b] = {"good": good, "node": Rams.in_making() if good == "rams" else Trebuchets.build(true) if good == "trebuchets" else _sprite(), "ready": []}
		add_child(_shown[b].node)
	var e: Dictionary = _shown[b]
	var node: Node3D = e.node
	node.visible = begun and (good not in ["rams", "trebuchets"] or not lies.is_empty())
	if good == "trebuchets":
		if node.visible:
			node.transform = Trebuchets.stand_on(gen, lies[0], lies[1])
			Trebuchets.show_making(node, share)
		return
	if good == "rams":
		if node.visible:
			var c: Vector2 = lies[0]
			var d: Vector2 = lies[1] * Rams.LENGTH * 0.35
			var ys := Rams.rest(gen, c, lies[1])
			var head := Vector3(c.x + d.x, ys.x, c.y + d.y)
			var tail := Vector3(c.x - d.x, ys.y, c.y - d.y)
			node.look_at_from_position((head + tail) * 0.5, head + (head - tail), Vector3.UP, true)
			Rams.show_making(node, share)
		return
	var xf := mi.global_transform
	if begun:
		_stand(node as Sprite3D, _piece(good, share), xf * (mi.mesh.get_meta("bench") as Vector3), tint)
	var there: Array = e.ready
	while there.size() < ready:
		var r := _sprite()
		add_child(r)
		there.append(r)
	for i in there.size():
		(there[i] as Sprite3D).visible = i < ready
		if i < ready:
			_stand(there[i], _piece(good, 1.0, true), xf * ((mi.mesh.get_meta("ready") as Vector3) + Vector3(i * 0.05, 0, i * 0.05)), tint)


# ---------------------------------------------------------------------------
# Where to stand: so that the stroke meets the piece
# ---------------------------------------------------------------------------

## A stroke is drawn to the side, whichever way the camera looks: only from
## one place does its tip lie on a given point as seen. Kind of work -> the
## tip as the stroke lands: [pixels out from the worker's middle to its
## leading edge, pixels over the floor to its middle] (Villagers.WORK).
const TOUCH := {
	"axe": [8.0, 6.0], "saw": [9.0, 5.5], "shave": [6.0, 5.0], "bmallet": [9.0, 5.5], "btie": [7.0, 5.5],
	"mallet": [8.0, 3.5], "tie": [7.0, 1.5], "brush": [7.0, 5.0], "push": [5.0, 6.5],
	"split": [7.0, 4.5], "chisel": [10.0, 5.5], "stir": [7.0, 4.5], "hang": [5.0, 7.5], "fhang": [5.0, 7.5], "knife": [6.0, 4.5],
	"flail": [8.0, 1.5], "rake": [8.0, 1.5], "pat": [9.0, 3.5], "lay": [6.0, 2.5], "dip": [6.0, 2.5],
	"light": [7.0, 3.5], "bowl": [6.0, 6.5], "pick": [5.0, 2.5], "pickaxe": [8.0, 5.5], "spade": [5.0, 1.0],
	"spear": [10.0, 6.5], "heft": [6.0, 2.5], "prop": [6.0, 6.5], "clad": [9.0, 8.5], "haul": [4.0, 5.5],
}
## How far the tip goes into the piece's edge (pixels).
const BITE := {"saw": 3.0, "shave": 2.0, "bmallet": 1.0, "btie": 1.0}
const PX := 0.09 # (CameraController.TEXEL)


## Where one stands (on the floor at `floor_y`) for the tip of `kind`'s stroke
## to lie on `hit`, `side` 1: to the right of them (they look right), -1: left.
static func stand(hit: Vector3, kind: String, side: float, floor_y: float, cam: Basis) -> Vector3:
	var out := Vector3(-cam.z.x, 0, -cam.z.z).normalized() # (away from the camera)
	var touch: Array = TOUCH[kind]
	var k := (float(touch[1]) * PX - (hit.y - floor_y) * cam.y.y) / maxf(out.dot(cam.y), 0.1)
	var p := hit - cam.x * side * float(touch[0]) * PX - out * k
	return Vector3(p.x, floor_y, p.z)


## The same on uneven ground: on it where they stand, not where the piece is.
static func stand_on(hit: Vector3, kind: String, side: float, gen: LandGenerator, cam: Basis) -> Vector3:
	var at := Vector3(hit.x, gen.walk_at(Vector2(hit.x, hit.z)), hit.z)
	for i in 3:
		at = stand(hit, kind, side, at.y, cam)
		at.y = gen.walk_at(Vector2(at.x, at.z))
	return stand(hit, kind, side, at.y, cam)


## A spot as spot_of's, for a stroke at `hit` from `at`. `lift`: moved so far
## toward the camera (the same on screen) the tool shows before the piece.
static func _spot(at: Vector3, hit: Vector3, side: float, kind: String, cam: Basis) -> Dictionary:
	var deep := (hit - at).dot(-cam.z)
	return {"at": at, "hit": hit, "side": side, "kind": kind, "face": hit, "via": [] as Array[Vector3], "bank": Vector3.INF,
		"lift": cam.z * clampf(0.3 - deep, 0.0, 0.9)}


## At workshop `b`'s bench: at the piece's end, to the left of it as seen
## (`left`) or to the right - the other way round if the shop stands there.
static func bench_spot(b: PlacedBuilding, good: String, share: float, kind: String, left: bool, floor_y: float, cam: Basis) -> Dictionary:
	var mi := b.node as MeshInstance3D if is_instance_valid(b.node) else null
	if mi == null or mi.mesh == null or not mi.mesh.has_meta("bench"):
		return {}
	var on := mi.global_transform * (mi.mesh.get_meta("bench") as Vector3)
	_piece(good, share)
	var img: Image = _images[_key(good, share)]
	var row := 0 if good == "bows" else 3
	var out := {}
	for side: float in ([1.0, -1.0] if left else [-1.0, 1.0]):
		var edge := _edge(img, row + 1, -side) # (+ 1: the outline under it)
		var hit := on + cam.y * (row + 1.5) * PX - cam.x * side * (edge - float(BITE.get(kind, 1.0))) * PX
		var at := stand(hit, kind, side, floor_y, cam)
		var spot := _spot(at, hit, side, kind, cam)
		spot["round"] = mi.global_transform * ((mi.mesh.get_meta("bench") as Vector3) * Vector3(1, 0, 1) + Vector3(0, 0, 0.42))
		if out.is_empty():
			out = spot
		var m := mi.global_transform.affine_inverse() * at
		var shop: Vector2 = mi.mesh.get_meta("shop")
		if absf(m.x) > shop.x or m.z > shop.y:
			return spot
	return out


## How far row `up` (from the bottom) of `img` reaches to `side`, pixels from
## its middle.
static func _edge(img: Image, up: int, side: float) -> float:
	var y := img.get_height() - 1 - up
	var w := img.get_width()
	for i in w:
		var x := w - 1 - i if side > 0.0 else i
		if img.get_pixel(x, y).a > 0.5:
			return w * 0.5 - i
	return 0.0


## An apprentice at the boards stacked by the workshop.
static func mate_spot(b: PlacedBuilding, kind: String, floor_y: float, cam: Basis) -> Dictionary:
	var mi := b.node as MeshInstance3D if is_instance_valid(b.node) else null
	if mi == null or mi.mesh == null or not mi.mesh.has_meta("stack"):
		return {}
	var on := mi.global_transform * (mi.mesh.get_meta("stack") as Vector3)
	# (From the side away from the bench.)
	var side := -1.0 if mi.global_basis.x.dot(cam.x) > 0.0 else 1.0
	return _spot(stand(on, kind, side, floor_y, cam), on, side, kind, cam)


## At a ram being made (its trunk at `at`, the head to `along`): bough or bar
## number `n`, or its head.
static func ram_spot(step: String, n: int, at: Vector2, along: Vector2, kind: String, gen: LandGenerator, cam: Basis) -> Dictionary:
	var end := Rams.LENGTH * 0.5
	var z: float = end - 0.12
	if step == "trunk":
		z = Rams.BOUGHS[n][0]
	elif step != "head":
		z = Rams.ALONG[n]
	# Tried: either side, a little up or down the trunk, bent to it or upright,
	# on its flanks and its back - and only where they stand clear of the wood.
	var ys := Rams.rest(gen, at, along)
	var best := {}
	var least := INF
	for off: float in ([0.0, -0.1, -0.2] if step == "head" else [0.0, 0.15, -0.15, 0.3, -0.3, 0.45, -0.45]):
		var p := at + along * (z + off)
		var line := lerpf(ys.y, ys.x, (z + off) / (Rams.LENGTH * 0.7) + 0.5)
		for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0]: # (round the trunk from its top)
			var flank := along.orthogonal() * sin(turn) * Rams.RADIUS
			var hit := Vector3(p.x + flank.x, line + cos(turn) * Rams.RADIUS, p.y + flank.y)
			for work: String in RAM_WAYS.get(kind, [kind]):
				for side: float in [1.0, -1.0]:
					var s := stand_on(hit, work, side, gen, cam)
					var feet := Vector2(s.x, s.z) - at
					var beyond := maxf(absf(feet.dot(along)) - end, 0.0)
					var clear := Vector2(beyond, feet.dot(along.orthogonal())).length()
					# (Behind it the trunk hides their feet, before it nothing.)
					var cost := absf(off) * 0.6 + maxf(RAM_CLEAR - clear, 0.0) * 20.0 + maxf(clear - 0.9, 0.0) \
						+ (0.15 if (s - hit).dot(cam.z) < 0.0 else 0.0) + absf(turn) * 0.05 + (0.0 if work == kind else 0.1)
					if cost < least:
						least = cost
						best = _spot(s, hit, side, work, cam)
	best["trunk"] = [at, along]
	return best


## At a trebuchet being made (standing at `at`, its front to `along`): by the
## part worked at, `share` of the work done, outside its frame.
static func trebuchet_spot(share: float, at: Vector2, along: Vector2, kind: String, gen: LandGenerator, cam: Basis) -> Dictionary:
	var xf := Trebuchets.stand_on(gen, at, along)
	var hit := xf * Trebuchets.work_point(Trebuchets.part_at(share), share)
	var best := {}
	var least := INF
	for work: String in RAM_WAYS.get(kind, [kind]):
		for side: float in [1.0, -1.0]:
			var s := stand_on(hit, work, side, gen, cam)
			var feet := Vector2(s.x, s.z) - at
			var in_ := minf(Trebuchets.WIDE * Trebuchets.SIZE + 0.4 - absf(feet.dot(along.orthogonal())), Trebuchets.LONG * Trebuchets.SIZE * 0.5 + 0.3 - absf(feet.dot(along)))
			var cost := maxf(in_, 0.0) * 5.0 + (0.3 if (s - hit).dot(cam.z) < 0.0 else 0.0) + (0.0 if work == kind else 0.1)
			if cost < least:
				least = cost
				best = _spot(s, hit, side, work, cam)
	best["trunk"] = [at, along]
	return best


## How far from the trunk's middle line a worker stands at least: its half
## width and theirs. And the motions that do for one another there.
const RAM_CLEAR := 0.5
const RAM_WAYS := {"axe": ["axe", "split"], "bmallet": ["bmallet", "mallet"], "shave": ["shave", "btie"]}


## Round the trunk `lies` ([at, along]) where the straight way from `a` to `b`
## would go through it: the points to walk by, round the nearer end.
static func round_trunk(lies: Array, a: Vector2, b: Vector2) -> PackedVector2Array:
	var at: Vector2 = lies[0]
	var half: Vector2 = lies[1] * (Rams.LENGTH * 0.5 + 0.3)
	var cut: Variant = Geometry2D.segment_intersects_segment(a, b, at - half, at + half)
	if cut == null:
		return PackedVector2Array()
	var tip := at + half * (1.2 if ((cut as Vector2) - at).dot(half) > 0.0 else -1.2)
	var out := (lies[1] as Vector2).orthogonal() * 0.5
	if out.dot(a - at) < 0.0:
		out = -out
	return PackedVector2Array([tip + out, tip - out])


## On boatyard `b`'s pier beside the hull of `kind` as it stands at `share`:
## near the step's place there, where one of `works`' strokes meets a point of
## the hull that is really there.
static func pier_spot(b: PlacedBuilding, step: String, works: Array, kind: StringName, share: float, boats: Boats, cam: Basis) -> Dictionary:
	var spot := spot_of(b, step)
	if spot.is_empty() or boats == null:
		return spot
	var slide := clampf((share - SLIDE) / (1.0 - SLIDE), 0.0, 1.0)
	var stage := maxi(HULL.filter(func(k: float) -> bool: return share >= k).size(), 1)
	var key := [b, step, kind, stage, roundi(atan2(cam.x.z, cam.x.x) * 60.0)]
	if step != "push" and _spots.has(b) and _spots[b][0] == key:
		return _spots[b][1]
	var model := Boats.model_of(kind)
	var hull := hull_at(b, kind, slide, boats)
	var out := hull.basis.z.normalized()
	var at: Vector3 = spot.at
	var to := Vector3(at.x - hull.origin.x, 0, at.z - hull.origin.z)
	to = (to - out * to.dot(out)).normalized() # (from the hull to the pier)
	var full := BoatGen.build(model, 0)
	if step == "push": # (after the boat, along the pier by its stern as it slides out)
		at += out * (hull.origin - out * float(full.get_meta("length")) * 0.36 * boats.model_scale() - at).dot(out)
	var mesh := full if slide > 0.0 else BoatGen.build_stage(model, stage)
	var tries := []
	var shape := "%s/%d" % [model, 0 if slide > 0.0 else stage]
	for q in _points(shape, mesh):
		var hit := hull * q
		var near := absf((hit - at).dot(out))
		if near > (1.1 if step == "push" else 1.4) or (hit - hull.origin).dot(to) < -0.05:
			continue
		for work: String in works:
			var touch: Array = TOUCH[work]
			for side: float in [1.0, -1.0]:
				# (A little along the pier, so that it lies to their side.)
				var a := 0.0
				var ax := out.dot(cam.x)
				if absf(ax) > 0.15:
					a = clampf(((hit - at).dot(cam.x) - side * float(touch[0] - 1.0) * PX) / ax, -1.0, 1.0)
				var gap := hit - at - out * a
				var off := Vector2(gap.dot(cam.x) - side * float(touch[0] - 1.0) * PX, gap.dot(cam.y) - float(touch[1]) * PX).length() / PX
				var cost := off * 1.5 + absf(a) * 0.8 - (hit - hull.origin).dot(to) * 0.6
				if cost < 6.0:
					tries.append([cost, at + out * a, hit, side, work, off])
	if tries.is_empty():
		return spot
	# The cheapest where no part of the hull (its high stem, a flaring side)
	# comes before their head, as the camera sees it.
	tries.sort_custom(func(p: Array, r: Array) -> bool: return p[0] < r[0])
	var best := {}
	var least := INF
	for i in mini(tries.size(), head_tries):
		var t: Array = tries[i]
		if t[0] >= least:
			break
		var s := _spot(t[1], t[2], t[3], t[4], cam)
		var cost: float = t[0] + head_hidden((s.at as Vector3) + (s.lift as Vector3), hull, shape, mesh, cam) * 0.6
		if cost < least:
			least = cost
			best = s
			best["off"] = t[5]
	if step == "push" and float(best.off) > 2.0:
		# (It is afloat, out of their hands: they watch it go.)
		best["kind"] = REST
	best["via"] = spot.via
	best["bank"] = spot.bank
	_spots[b] = [key, best]
	return best


static var head_tries := 240
static var _shapes := {}


## How many of nine points of the head of someone standing at `at` lie behind
## the hull `mesh` (`shape`: its name in _shapes) at `hull`.
static func head_hidden(at: Vector3, hull: Transform3D, shape: String, mesh: Mesh, cam: Basis) -> int:
	if not _shapes.has(shape):
		_shapes[shape] = mesh.generate_triangle_mesh()
	var tris: TriangleMesh = _shapes[shape]
	var into := hull.affine_inverse()
	var look := (into.basis * cam.z).normalized()
	var n := 0
	for x: float in [-3.0, 0.0, 3.0]:
		for y: float in [8.0, 11.0, 14.0]:
			if not tris.intersect_ray(into * (at + (cam.x * x + cam.y * y) * PX), look).is_empty():
				n += 1
	return n


## Hands off: standing there looking on.
const REST := "rest"

static var _spots := {}
static var _hull_points := {}


## Points all over `mesh` (`key`): some of its corners, spread evenly.
static func _points(key: String, mesh: Mesh) -> PackedVector3Array:
	if not _hull_points.has(key):
		var cells := {}
		var all: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for v in all:
			cells[Vector3i((v / 0.09).round())] = v
		_hull_points[key] = PackedVector3Array(cells.values())
	return _hull_points[key]


# ---------------------------------------------------------------------------
# What lies about in the yards (ROUNDS)
# ---------------------------------------------------------------------------

## Building -> place in its yard -> Sprite3D.
var _lying := {}


## The step of round `round` at `share` of it: its row in ROUNDS.
static func round_step(round: String, share: float) -> Array:
	var list: Array = ROUNDS[round][1]
	for s: Array in list:
		if share < float(s[0]):
			return s
	return list[list.size() - 1]


## Shows what lies in `b`'s yard at `share` of `round` (a row of LYING).
## `at`: place there -> where that is (world).
func show_lying(b: PlacedBuilding, round: String, share: float, at: Callable, tint: Color) -> void:
	if not _lying.has(b):
		_lying[b] = {}
	var there: Dictionary = _lying[b]
	for place: String in LYING.get(round, {}):
		var on: Vector3 = at.call(place)
		if not on.is_finite():
			continue
		if not there.has(place):
			there[place] = _sprite()
			add_child(there[place])
		var s: Sprite3D = there[place]
		var stages: Array = LYING[round][place]
		var n := stages.filter(func(p: Array) -> bool: return share >= float(p[0])).size() - 1
		s.visible = n >= 0 and (stages[n][1] is int or not (stages[n][1] as Array).is_empty())
		if s.visible:
			var tex := _strip("%s_%s" % [round, "banker" if place == "hook" else place], stages[n][1]) if stages[n][1] is int else _drawn("%s/%s/%d" % [round, place, n], stages[n][1])
			var hangs := place == "rack" or place == "beam"
			_stand(s, tex, on, tint if round != "iron" else Color.WHITE)
			s.offset.y = -tex.get_height() if hangs else 0


## Off `b`'s yard with it: carried on (what hangs up stays, till the next).
func clear_lying(b: PlacedBuilding, all := false) -> void:
	for place: String in _lying.get(b, {}):
		if all or (place not in ["rack", "beam"] and not place.begins_with("stand")):
			(_lying[b][place] as Sprite3D).visible = false
	if all:
		for s: Node in _lying.get(b, {}).values():
			s.queue_free()
		_lying.erase(b)


## The reed bundles standing on `b`'s rack: per place the stage of
## reed_stand.png (-1: none there), `at`: place -> where (world).
func show_rack(b: PlacedBuilding, cells: Array, at: Callable, tint: Color) -> void:
	if not _lying.has(b):
		_lying[b] = {}
	var there: Dictionary = _lying[b]
	for i in cells.size():
		var key := "stand%d" % i
		var on: Vector3 = at.call(i)
		if not there.has(key):
			there[key] = _sprite()
			add_child(there[key])
		var s: Sprite3D = there[key]
		s.visible = int(cells[i]) >= 0 and on.is_finite()
		if s.visible:
			_stand(s, _strip("reed_stand", cells[i]), on, tint)


## Stage `n` of the strip `name` (STAGES), outlined.
static func _strip(name: String, n: int) -> Texture2D:
	var key := "%s#%d" % [name, n]
	if not _pieces.has(key):
		var img := Villagers.rgba(load(STRIP % name))
		var wide := img.get_width() / int(STAGES[name])
		_pieces[key] = ImageTexture.create_from_image(Storage.outlined(img.get_region(Rect2i(n * wide, 0, wide, img.get_height()))))
	return _pieces[key]


static func _drawn(key: String, rows: Array) -> Texture2D:
	if not _pieces.has(key) and not rows.is_empty() and String(rows[0]).begins_with("res://"):
		_pieces[key] = ImageTexture.create_from_image(_hung(rows))
	if not _pieces.has(key):
		var wide := 0
		for r: String in rows:
			wide = maxi(wide, r.length())
		var img := Image.create(wide, rows.size(), false, Image.FORMAT_RGBA8)
		for y in rows.size():
			for x in String(rows[y]).length():
				if PAINT.has(rows[y][x]):
					img.set_pixel(x, y, PAINT[rows[y][x]])
		_pieces[key] = ImageTexture.create_from_image(Storage.outlined(img))
	return _pieces[key]


## The pictures `paths` side by side, the room for a third kept free (so none
## moves when the next is hung up), each outlined.
static func _hung(paths: Array) -> Image:
	var img: Image = null
	for i in paths.size():
		var one := Storage.outlined(Villagers.rgba(load(paths[i])))
		if img == null:
			img = Image.create(one.get_width() + BUNDLE_STEP * 2, one.get_height(), false, Image.FORMAT_RGBA8)
		img.blend_rect(one, Rect2i(Vector2i.ZERO, one.get_size()), Vector2i(BUNDLE_STEP * i, 0))
	return img


## A place to stand for `kind`'s stroke at `hit`, on the floor at `floor_y`:
## the side `side` of it as seen, or the other one where that suits `cost`
## (place -> how bad, m) better. `bite`: this far into it (pixels).
static func at_work(hit: Vector3, kind: String, side: float, floor_y: float, cost: Callable, cam: Basis, bite := 1.0) -> Dictionary:
	var best := {}
	var least := INF
	for s: float in [side, -side]:
		var into := hit + cam.x * s * bite * PX
		var at := stand(into, kind, s, floor_y, cam)
		var bad: float = cost.call(at) + (0.0 if s == side else 0.35)
		if bad < least:
			least = bad
			best = _spot(at, into, s, kind, cam)
	return best


func _stand(s: Sprite3D, tex: Texture2D, at: Vector3, tint: Color) -> void:
	if s.texture != tex:
		s.texture = tex
		s.offset = Vector2(-tex.get_width() * 0.5, 0)
	s.position = at
	s.modulate = tint


## Nothing of `b`'s to show.
func clear(b: PlacedBuilding) -> void:
	if not _shown.has(b):
		return
	(_shown[b].node as Node).queue_free()
	for r: Node in _shown[b].ready:
		r.queue_free()
	_shown.erase(b)


## Those of buildings that are gone.
func sweep() -> void:
	for b: PlacedBuilding in _shown.keys():
		if not is_instance_valid(b.node):
			clear(b)
			_spots.erase(b)
	for b: PlacedBuilding in _lying.keys():
		if not is_instance_valid(b.node):
			clear_lying(b, true)


func _entry(b: PlacedBuilding) -> Dictionary:
	if not _shown.has(b):
		_shown[b] = {"good": "boat", "node": MeshInstance3D.new(), "ready": []}
		add_child(_shown[b].node)
	return _shown[b]


## As loose goods stand about (Storage._sprite).
func _sprite() -> Sprite3D:
	var s := Sprite3D.new()
	s.pixel_size = CameraController.SPRITE_PIXEL
	s.centered = false
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = false
	s.double_sided = true
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Villagers.flat(s)
	return s


## `good` at `share` of its making, outlined as the finished one. Shared.
static func _piece(good: String, share: float, done := false) -> Texture2D:
	var list: Array = PIECE[good]
	var key := _key(good, share, done)
	var stage := int(key.get_slice("/", 1))
	if not _pieces.has(key):
		var img: Image
		if stage == list.size():
			img = Storage._icon(good)
		else:
			img = _art(good, stage) if ART.has(good) else _rows(list[stage][1])
			img = Storage.outlined(img)
		_images[key] = img
		_pieces[key] = ImageTexture.create_from_image(img)
	return _pieces[key]


## Stage `stage` of `good` out of its sheet (ART), cropped to its picture.
static func _art(good: String, stage: int) -> Image:
	var cell := Villagers.rgba(load(ART[good])).get_region(Rect2i(stage * ART_PX, 0, ART_PX, ART_PX))
	return cell.get_region(cell.get_used_rect())


## `rows` drawn in PAINT.
static func _rows(rows: Array) -> Image:
	var img := Image.create(String(rows[0]).length(), rows.size(), false, Image.FORMAT_RGBA8)
	for y in rows.size():
		for x in String(rows[y]).length():
			if PAINT.has(rows[y][x]):
				img.set_pixel(x, y, PAINT[rows[y][x]])
	return img


## The stage of `good` at `share` (its list's size: the finished one's icon).
static func _key(good: String, share: float, done := false) -> String:
	var list: Array = PIECE[good]
	var stage := list.size()
	if not done and share < float(LAST.get(good, INF)):
		stage = list.filter(func(p: Array) -> bool: return share >= float(p[0])).size() - 1
	return "%s/%d" % [good, stage]
