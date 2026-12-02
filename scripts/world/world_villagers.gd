class_name WorldVillagers
extends Node3D
## The settlement's workers: every production building gets its workers, who
## live in the houses, walk to work in the morning, run their job cycle all
## day - gather at a source, carry the goods (visible in their hands) to
## where they are delivered, which adds to the stock - and go home at dusk.
##
##   woodcutter  trees near the camp -> log    -> woodcamp        +2 wood
##   farmer      field cells         -> sheaf  -> clan hall       +2 grain
##   carpenter   wood at the camp (-2 wood) -> log -> workshop, works,
##               then planks -> clan hall                         +1 planks
##   water       well                -> bucket -> clan hall       +1 water
## (Carpenter and water carrier only work if their workshop / well exists;
## the starter buildings have neither.)
##
## Carried goods are drawn into copies of the NPC sprite sheet (pixel exact,
## at the arms of each walk frame). They walk A* paths (WorldPaths) around
## buildings and water, preferring roads, and carry a torch from dusk to
## morning (a flame + light at the stick's tip, and a lit circle in the
## night darkening, see torch_points).

signal chop(pos: Vector2)
signal delivered(resource: String, amount: int, pos: Vector2)

const SHEET := "res://sprites/characters/npc_spritesheet.png"
const FRAMES := 4
const FRAME_W := 10

enum Job { WOODCUTTER, FARMER, CARPENTER, WATER }
enum St { HOME, TO_SOURCE, GATHER, TO_WORKSHOP, CRAFT, TO_DROP, WAIT, TO_HOME }

## Workers per job and the building they work at.
const STAFF := [
	[Job.WOODCUTTER, "woodcamp", 2], [Job.FARMER, "farm", 2],
	[Job.CARPENTER, "carpenter", 1], [Job.WATER, "well", 1],
]
## Housing: building id -> beds.
const BEDS := {"hut": 2, "farm": 2, "clan_hall": 2, "woodcamp": 1, "gatherers": 1, "fishers": 1, "reedcamp": 1}
## Work hours (time of day): out in the morning, home at dusk.
const WORK_START := 0.27
const WORK_END := 0.74

@export var speed: float = 2.6
## Set every frame from the day / night cycle.
var time_of_day := 0.4
## Firelight / night amount (0..1): torches burn above TORCH_ON.
var night := 0.0
const TORCH_ON := 0.25
const TORCH_RADIUS := 4.5

var gen: WorldGenerator
var village: WorldVillage
var economy: WorldEconomy
var _workers: Array[Worker] = []
var _sheets: Dictionary = {} # carried item ("" = none) -> Texture2D
var _forest: PackedVector2Array
var _fields: PackedVector2Array
var _doors: Dictionary = {} # building id -> door (first building of that type)
var _rng := RandomNumberGenerator.new()
var _paths := WorldPaths.new()
var _overlay: WorldOverlay
var _bounds := Rect2()
## Torch stick tip per walk frame (texel in the frame, unflipped).
var _tips: Array[Vector2i] = []


class Worker:
	var sprite: Sprite3D
	var job: int
	var home := Vector2.ZERO
	var work := Vector2.ZERO
	var state: int = St.HOME
	var target := Vector2.ZERO
	var path := PackedVector2Array()
	var path_i := 0
	var flame: CPUParticles3D
	var light: OmniLight3D
	var timer := 0.0
	var carry := ""
	var anim := 0.0
	## Personal offset on the work hours, so they don't all move at once.
	var shift := 0.0
	var pos: Vector2:
		get: return Vector2(sprite.position.x, sprite.position.z)


func build(p_gen: WorldGenerator, p_village: WorldVillage, p_economy: WorldEconomy, overlay: WorldOverlay) -> void:
	gen = p_gen
	village = p_village
	economy = p_economy
	_overlay = overlay
	for c in get_children():
		c.queue_free()
	_workers.clear()
	_doors.clear()
	_rng.seed = gen.settings.world_seed + 99
	if _sheets.is_empty():
		_make_sheets()
	for b in village.buildings:
		if not _doors.has(b.def_id):
			_doors[b.def_id] = _door(b)
	_fields = _spots_in(village.field_ids, 24)
	_forest = _forest_spots(overlay)
	_build_paths()
	var beds := _beds()
	for st: Array in STAFF:
		if not _doors.has(st[1]):
			continue
		for i in int(st[2]):
			var w := Worker.new()
			w.job = st[0]
			w.work = _doors[st[1]]
			w.home = _take_bed(beds, w.work)
			w.shift = _rng.randf_range(-0.012, 0.012)
			w.sprite = _sprite()
			add_child(w.sprite)
			_add_torch(w)
			_workers.append(w)
			if _working_hours(w):
				_place(w, w.work + Vector2(_rng.randf_range(-0.5, 0.5), _rng.randf_range(-0.5, 0.5)))
				_next_cycle(w)
			else:
				_place(w, w.home)
				w.state = St.HOME
				w.sprite.visible = false


# ---------------------------------------------------------------------------
# Behaviour
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if gen == null:
		return
	var cam := get_viewport().get_camera_3d()
	for w in _workers:
		_think(w, delta)
		_animate(w, delta, cam)
		_update_torch(w, cam)


func _working_hours(w: Worker) -> bool:
	return time_of_day > WORK_START + w.shift and time_of_day < WORK_END + w.shift


func _think(w: Worker, delta: float) -> void:
	var day := _working_hours(w)
	match w.state:
		St.HOME:
			if day:
				w.sprite.visible = true
				_place(w, w.home)
				_next_cycle(w)
			return
		St.TO_HOME:
			if _walk(w, delta):
				w.state = St.HOME
				w.sprite.visible = false
			return
	# Evening: finish the delivery in hand, then go home.
	if not day and w.carry == "" and w.state != St.TO_DROP:
		_go(w, St.TO_HOME, w.home)
		return
	match w.state:
		St.TO_SOURCE, St.TO_WORKSHOP, St.TO_DROP:
			if _walk(w, delta):
				_arrive(w)
		St.GATHER, St.CRAFT, St.WAIT:
			w.timer -= delta
			if w.job == Job.WOODCUTTER and w.state == St.GATHER and fmod(w.timer, 1.1) < delta:
				chop.emit(w.pos)
			if w.timer <= 0.0:
				_done_working(w)


## Start of a work cycle: head for the source of the job.
func _next_cycle(w: Worker) -> void:
	w.carry = ""
	match w.job:
		Job.WOODCUTTER:
			_go(w, St.TO_SOURCE, _pick(_forest, w.work))
		Job.FARMER:
			_go(w, St.TO_SOURCE, _pick(_fields, w.work))
		Job.CARPENTER:
			_go(w, St.TO_SOURCE, _doors.get("woodcamp", w.work))
		Job.WATER:
			_go(w, St.TO_SOURCE, _doors.get("well", w.work))


func _arrive(w: Worker) -> void:
	match w.state:
		St.TO_SOURCE:
			if w.job == Job.CARPENTER:
				# Fetch wood from the woodcutter's pile, or wait for some.
				if economy.take("wood", 2):
					w.carry = "log"
					_go(w, St.TO_WORKSHOP, w.work)
				else:
					w.state = St.WAIT
					w.timer = 4.0
				return
			w.state = St.GATHER
			w.timer = {Job.WOODCUTTER: 5.5, Job.FARMER: 5.0, Job.WATER: 3.0}[w.job] * _rng.randf_range(0.8, 1.2)
		St.TO_WORKSHOP:
			w.carry = ""
			w.state = St.CRAFT
			w.timer = 6.0
		St.TO_DROP:
			var res: String = {Job.WOODCUTTER: "wood", Job.FARMER: "grain", Job.CARPENTER: "planks", Job.WATER: "water"}[w.job]
			var n: int = {Job.WOODCUTTER: 2, Job.FARMER: 2, Job.CARPENTER: 1, Job.WATER: 1}[w.job]
			economy.add(res, n)
			delivered.emit(res, n, w.pos)
			w.carry = ""
			if _working_hours(w):
				_next_cycle(w)
			else:
				_go(w, St.TO_HOME, w.home)


func _done_working(w: Worker) -> void:
	match w.state:
		St.WAIT:
			_next_cycle(w)
		St.GATHER:
			match w.job:
				Job.WOODCUTTER:
					w.carry = "log"
					_go(w, St.TO_DROP, _doors["woodcamp"])
				Job.FARMER:
					w.carry = "sheaf"
					_go(w, St.TO_DROP, _doors.get("clan_hall", w.work))
				Job.WATER:
					w.carry = "bucket"
					_go(w, St.TO_DROP, _doors.get("clan_hall", w.work))
		St.CRAFT:
			w.carry = "planks"
			_go(w, St.TO_DROP, _doors.get("clan_hall", w.work))


func _go(w: Worker, state: int, to: Vector2) -> void:
	w.state = state
	w.target = to + Vector2(_rng.randf_range(-0.25, 0.25), _rng.randf_range(-0.25, 0.25))
	w.path = _paths.path(w.pos, w.target)
	w.path_i = 0


## Follows the path; true on arrival.
func _walk(w: Worker, delta: float) -> bool:
	var here := w.pos
	var step := speed * delta * (_overlay.walk_factor(here) if _overlay else 1.0)
	while w.path_i < w.path.size():
		var to := w.path[w.path_i] - here
		var d := to.length()
		if d > step:
			_place(w, here + to / d * step)
			return false
		here = w.path[w.path_i]
		step -= d
		w.path_i += 1
	_place(w, here)
	return true


## (Re)builds the walk grid, e.g. after a road was built.
func rebuild_paths() -> void:
	if gen and village:
		_build_paths()


func _build_paths() -> void:
	var pts := PackedVector2Array(_doors.values())
	pts.append_array(_forest)
	pts.append_array(_fields)
	for b in village.buildings:
		pts.append(Vector2(b.node.position.x, b.node.position.z))
	if pts.is_empty():
		return
	_bounds = Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		_bounds = _bounds.expand(p)
	_bounds = _bounds.grow(6.0)
	_paths.build(gen, village, _bounds, WorldPaths.STEP, _overlay)


func _place(w: Worker, p: Vector2) -> void:
	w.sprite.position = Vector3(p.x, gen.surface_at(p) + 0.03, p.y)


func _animate(w: Worker, delta: float, cam: Camera3D) -> void:
	if not w.sprite.visible:
		return
	var key := w.carry + ("+t" if night > TORCH_ON else "")
	w.sprite.texture = _sheets.get(key, _sheets[""])
	var walking := w.state in [St.TO_SOURCE, St.TO_WORKSHOP, St.TO_DROP, St.TO_HOME]
	if walking:
		w.anim += delta * 8.0
		w.sprite.frame = int(w.anim) % FRAMES
		var to := (w.path[w.path_i] if w.path_i < w.path.size() else w.target) - w.pos
		if cam and to.length() > 0.05:
			var sx := to.x * cam.global_basis.x.x + to.y * cam.global_basis.x.z
			if absf(sx) > 0.05:
				w.sprite.flip_h = sx < 0.0
	elif w.state in [St.GATHER, St.CRAFT]:
		# Working: a steady two-frame swing (chopping, hoeing, drawing water).
		w.anim += delta * 3.2
		w.sprite.frame = (int(w.anim) % 2) * 2 + 1
	else:
		w.sprite.frame = 0


# ---------------------------------------------------------------------------
# Torches
# ---------------------------------------------------------------------------

func _add_torch(w: Worker) -> void:
	var p := CPUParticles3D.new()
	p.amount = 8
	p.lifetime = 0.3
	p.local_coords = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE * CameraController.SPRITE_PIXEL * 1.6
	q.material = WorldFire._particle_mat(false)
	p.mesh = q
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.04
	p.direction = Vector3.UP
	p.spread = 15.0
	p.gravity = Vector3(0, 1.2, 0)
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 0.5
	p.color_ramp = WorldFire._ramp([[0.0, Color(1.0, 0.88, 0.45, 1.0)], [0.4, Color(1.0, 0.55, 0.12, 1.0)],
		[1.0, Color(0.6, 0.12, 0.03, 0.0)]])
	add_child(p)
	w.flame = p
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.62, 0.28)
	l.omni_range = 5.0
	l.omni_attenuation = 0.6
	l.shadow_enabled = false
	add_child(l)
	w.light = l


## Flame + light at the stick's tip (billboard space, so it follows the
## sprite's pixels from any camera angle); only while lit and outdoors.
func _update_torch(w: Worker, cam: Camera3D) -> void:
	var lit := night > TORCH_ON and w.sprite.visible
	w.flame.emitting = lit
	w.flame.visible = lit
	w.light.visible = lit
	if not lit or cam == null or _tips.is_empty():
		return
	var tip: Vector2i = _tips[w.sprite.frame % _tips.size()]
	var px := CameraController.SPRITE_PIXEL
	var x := float(tip.x) + 0.5 - FRAME_W * 0.5
	if w.sprite.flip_h:
		x = -x
	var y := float(_sheet_h() - tip.y) - 0.5
	var b := cam.global_basis
	var p := w.sprite.position + b.x * x * px + b.y * y * px + b.z * 0.08
	w.flame.position = p
	w.light.position = p + Vector3(0, 0.2, 0)
	w.light.light_energy = lerpf(0.6, 1.6, clampf((night - TORCH_ON) / 0.5, 0.0, 1.0))


## Lit circles for the night darkening: [Vector4(x, z, radius, strength)].
func torch_points() -> Array:
	var out := []
	if night <= TORCH_ON:
		return out
	var s := clampf((night - TORCH_ON) / 0.5, 0.0, 1.0) * 0.75
	for w in _workers:
		if w.sprite.visible:
			out.append(Vector4(w.pos.x, w.pos.y, TORCH_RADIUS, s))
	return out


func _sheet_h() -> int:
	var t: Texture2D = _sheets[""]
	return t.get_height()


## Dev: map position of the first visible worker with this job name.
func worker_position(job_name: String) -> Variant:
	for w in _workers:
		if Job.keys()[w.job] == job_name and w.sprite.visible:
			return w.pos
	return null


## Dev: "job:state:carry" per worker.
func debug_states() -> PackedStringArray:
	var out := PackedStringArray()
	for w in _workers:
		out.append("%s:%s:%s" % [Job.keys()[w.job], St.keys()[w.state], w.carry])
	return out


# ---------------------------------------------------------------------------
# Places
# ---------------------------------------------------------------------------

## A point just in front of a building's entrance (+Z side).
static func _door(b: WorldBuilding) -> Vector2:
	var mi := b.node as MeshInstance3D
	var depth := 1.0
	if mi and mi.mesh:
		depth = (mi.mesh.get_meta("footprint", Vector2(1, mi.mesh.get_aabb().size.z)) as Vector2).y
	if b.def_id == "fire":
		depth = 2.0
	var p := b.node.transform * Vector3(0, 0, depth * 0.5 + 0.35)
	return Vector2(p.x, p.z)


## Beds: one entry (door position) per bed in every housing building.
func _beds() -> Array:
	var out := []
	for b in village.buildings:
		for i in int(BEDS.get(b.def_id, 0)):
			out.append(_door(b))
	return out


## Nearest free bed to the workplace (or the workplace itself if none left).
func _take_bed(beds: Array, work: Vector2) -> Vector2:
	if beds.is_empty():
		return work
	var best := 0
	for i in beds.size():
		if (beds[i] as Vector2).distance_to(work) < (beds[best] as Vector2).distance_to(work):
			best = i
	var p: Vector2 = beds[best]
	beds.remove_at(best)
	return p


func _pick(spots: PackedVector2Array, fallback: Vector2) -> Vector2:
	return spots[_rng.randi() % spots.size()] if not spots.is_empty() else fallback


func _spots_in(cell_ids: PackedInt32Array, n: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	if cell_ids.is_empty():
		return out
	for i in n:
		var c := gen.cells[cell_ids[i % cell_ids.size()]]
		var area := WorldOverlay._inset(c.outline, gen.settings.cell_size * 0.15)
		var p: Variant = WorldVillage._random_point(area, _rng)
		out.append(p if p != null else c.centroid)
	return out


## Forest ground around the woodcamp (where the trees are).
func _forest_spots(overlay: WorldOverlay) -> PackedVector2Array:
	var out := PackedVector2Array()
	if not _doors.has("woodcamp"):
		return out
	var hut: Vector2 = _doors["woodcamp"]
	var cs := gen.settings.cell_size
	for _t in 400:
		var a := _rng.randf() * TAU
		var p := hut + Vector2(cos(a), sin(a)) * _rng.randf_range(cs * 0.3, cs * 1.1)
		if overlay.sample_biome(p).r > 0.45 and gen.surface_at(p) > gen.settings.water_level + 0.2:
			out.append(p)
			if out.size() >= 14:
				break
	return out


# ---------------------------------------------------------------------------
# Sprites
# ---------------------------------------------------------------------------

func _sprite() -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = _sheets[""]
	s.hframes = FRAMES
	s.pixel_size = CameraController.SPRITE_PIXEL
	s.centered = false
	s.offset = Vector2(-FRAME_W * 0.5, 0)
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = true
	s.double_sided = true
	s.add_child(blob_shadow(0.7))
	return s


## The NPC sheet plus one copy per carried item, drawn at the arms (the row
## with the widest run of pixels) of every frame.
func _make_sheets() -> void:
	var tex: Texture2D = load(SHEET)
	var base := tex.get_image()
	if base.is_compressed():
		base.decompress()
	base.convert(Image.FORMAT_RGBA8)
	var items := {
		# [dx from arms center, dy from arms row, rows of pixels ("." empty)]
		"log": [-3, -1, ["eLLLLLe", "dLLLLLd"]],
		"sheaf": [1, -4, [".s.s", "ssss", ".SS.", ".SS.", ".S.."]],
		"bucket": [2, 0, ["|..", "BwB", "BBB"]],
		"planks": [-4, -2, ["pppppppp", "PPPPPPPP"]],
	}
	var pal := {
		"L": Color(0.47, 0.32, 0.2), "e": Color(0.78, 0.62, 0.4), "d": Color(0.34, 0.22, 0.14),
		"s": Color(0.9, 0.78, 0.42), "S": Color(0.74, 0.6, 0.3),
		"B": Color(0.42, 0.33, 0.25), "w": Color(0.45, 0.62, 0.8), "|": Color(0.3, 0.25, 0.2),
		"p": Color(0.82, 0.66, 0.46), "P": Color(0.6, 0.45, 0.3),
	}
	items[""] = [0, 0, []]
	for key: String in items:
		var img := base.duplicate() as Image
		var it: Array = items[key]
		for f in FRAMES:
			var arms := _arms(base, f)
			for ry in (it[2] as Array).size():
				var row: String = it[2][ry]
				for rx in row.length():
					var ch := row[rx]
					if ch == ".":
						continue
					var x := f * FRAME_W + arms.x + int(it[0]) + rx
					var y := arms.y + int(it[1]) + ry
					if x >= f * FRAME_W and x < (f + 1) * FRAME_W and y >= 0 and y < img.get_height():
						img.set_pixel(x, y, pal[ch])
		_sheets[key] = ImageTexture.create_from_image(_outlined(img))
		# Torch variant: a stick held up in the other hand.
		var ti := img.duplicate() as Image
		_tips.clear()
		for f in FRAMES:
			var arms := _arms(base, f)
			var x := f * FRAME_W + clampi(arms.x - 2, 0, FRAME_W - 1)
			for dy in 4:
				var y := arms.y - dy
				if y >= 0:
					ti.set_pixel(x, y, Color(0.28, 0.19, 0.12))
			_tips.append(Vector2i(x - f * FRAME_W, maxi(arms.y - 4, 0)))
		_sheets[key + "+t"] = ImageTexture.create_from_image(_outlined(ti))


## A dark 1 px outline around the figure (within each frame), so workers read
## against any ground. Part of the sprite, so whatever stands in front of a
## worker covers the outline too.
static func _outlined(src: Image) -> Image:
	var img := src.duplicate() as Image
	var dark := Color(0.07, 0.05, 0.04)
	for y in src.get_height():
		for x in src.get_width():
			if src.get_pixel(x, y).a > 0.5:
				continue
			var f := x / FRAME_W
			for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q := Vector2i(x, y) + o
				if q.x / FRAME_W != f or q.x < 0 or q.y < 0 or q.x >= src.get_width() or q.y >= src.get_height():
					continue
				if src.get_pixel(q.x, q.y).a > 0.5:
					img.set_pixel(x, y, dark)
					break
	return img


## (center x within the frame, y) of the widest opaque row - the arms.
static func _arms(img: Image, frame: int) -> Vector2i:
	var best := Vector2i(FRAME_W >> 1, 6)
	var best_n := 0
	for y in img.get_height():
		var n := 0
		var sx := 0
		for x in FRAME_W:
			if img.get_pixel(frame * FRAME_W + x, y).a > 0.5:
				n += 1
				sx += x
		if n > best_n:
			best_n = n
			best = Vector2i(roundi(float(sx) / n - 0.5), y)
	return best


## Small dark blob under a sprite, so tiny pixel figures read against the ground.
static func blob_shadow(width: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Shadow"
	var q := QuadMesh.new()
	q.size = Vector2(width, width * 0.45)
	q.orientation = PlaneMesh.FACE_Y
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.05, 0.03, 0.02, 0.5)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.7, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 16
	tex.height = 16
	m.albedo_texture = tex
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	q.material = m
	mi.mesh = q
	mi.position.y = 0.04
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
