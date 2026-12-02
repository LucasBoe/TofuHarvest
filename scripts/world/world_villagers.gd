class_name WorldVillagers
extends Node3D
## The settlement's workers: every production building (each one placed, so
## two woodcamps have two crews; huts only house) gets its workers, who live
## in the houses, walk to work in the morning, run their job cycle all day -
## gather at a source, carry the goods (visible on their heads) to where they
## are delivered, which adds to the stock - and go home at dusk.
##
##   woodcutter  trees near the camp     -> wood  -> woodcamp     +2 wood
##   farmer      field cells             -> grain -> clan hall    +2 food
##   gatherer    open land near the hut  -> food  -> clan hall    +1 food
##   fisher      water's edge near hut   -> food  -> clan hall    +2 food
##   reedcutter  water's edge near camp  -> reed  -> reedcamp     +2 reed
##   digger      the dig pit             -> mud   -> clan hall    +1 mud
##   carpenter   wood at the camp (-2 wood) -> wood -> workshop, works,
##               then planks -> clan hall                         +1 planks
##   water       well                    -> water -> clan hall    +1 water
## (Carpenter and water carrier only work if their workshop / well exists;
## no building has those yet.)
##
## Carried goods are the resource icons (sprites/icons/icon_<res>.png),
## stamped into copies of the NPC sprite sheet (pixel exact, carried on the
## head in each walk frame, on a widened canvas so they fit). They walk A* paths
## (WorldPaths) around buildings and water, preferring roads, and carry a
## torch from dusk to
## morning (a flame + light at the stick's tip, and a lit circle in the
## night darkening, see torch_points).

signal chop(pos: Vector2)
signal delivered(resource: String, amount: int, pos: Vector2)
## Villager count or beds changed (newcomer, new house).
signal population_changed

const SHEET := "res://sprites/characters/npc_spritesheet.png"
const ICON := "res://sprites/icons/icon_%s.png"
const FRAMES := 4
## Frame width in the source sheet.
const SRC_W := 10
## Frame width / extra top rows of the built sheets (room for the icons).
const FRAME_W := 16
const PAD_TOP := 9
## Resources workers carry (icon names).
const CARRIED := ["wood", "grain", "water", "planks", "food", "reed", "mud"]
## Carried goods drawn with another resource's icon.
const CARRY_ICON := {"reed": "grain"}

## BUILDER: a free villager (a bed but no job). Builders fetch building
## material from the stock (at the clan hall) and work it into construction
## sites (WorldConstruction); with nothing to build they idle by the hall. A
## finished production building takes its crew from the builders.
enum Job { WOODCUTTER, FARMER, CARPENTER, WATER, GATHERER, FISHER, REEDCUTTER, DIGGER, BUILDER }
enum St { HOME, TO_SOURCE, GATHER, TO_WORKSHOP, CRAFT, TO_DROP, WAIT, TO_HOME }

## Building id -> [job, workers]: a crew per placed building (huts: none).
const STAFF := {
	"woodcamp": [Job.WOODCUTTER, 2], "farm": [Job.FARMER, 2],
	"gatherers": [Job.GATHERER, 2], "fishers": [Job.FISHER, 2],
	"reedcamp": [Job.REEDCUTTER, 2], "digpit": [Job.DIGGER, 2],
	"carpenter": [Job.CARPENTER, 1], "well": [Job.WATER, 1],
}
## Gathering jobs: [carried icon, resource, amount, delivered to] - "camp" is
## the worker's own building, "hall" the clan hall - and seconds at the source.
const YIELD := {
	Job.WOODCUTTER: ["wood", "wood", 2, "camp", 5.5],
	Job.FARMER: ["grain", "food", 2, "hall", 5.0],
	Job.GATHERER: ["food", "food", 1, "hall", 6.0],
	Job.FISHER: ["food", "food", 2, "hall", 7.0],
	Job.REEDCUTTER: ["reed", "reed", 2, "camp", 5.0],
	Job.DIGGER: ["mud", "mud", 1, "hall", 5.0],
	Job.WATER: ["water", "water", 1, "hall", 3.0],
}
## Housing: building id -> beds.
const BEDS := {"hut": 2, "farm": 2, "clan_hall": 2, "woodcamp": 1, "gatherers": 1, "fishers": 1, "reedcamp": 1}
## Work hours (time of day): out in the morning, home at dusk.
const WORK_START := 0.27
const WORK_END := 0.74
## Newcomers: while beds are free, one moves in every ARRIVAL_INTERVAL
## seconds of daytime (they step out of their new home).
const ARRIVAL_INTERVAL := 30.0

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
## Construction sites the builders work on (set by WorldMap).
var construction: WorldConstruction
var _workers: Array[Worker] = []
## Beds nobody sleeps in yet (door positions).
var _free_beds: Array = []
## Jobs of new buildings nobody took yet ([job, door, spots] per worker):
## newcomers fill them before becoming builders.
var _open_jobs: Array = []
var _arrival := 0.0
var _sheets: Dictionary = {} # carried item ("" = none) -> Texture2D
var _fields: PackedVector2Array
## Every crew's gathering spots (the walk grid must cover them).
var _work_spots: PackedVector2Array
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
	## Where this worker gathers (around their own building).
	var spots := PackedVector2Array()
	var state: int = St.HOME
	var target := Vector2.ZERO
	var path := PackedVector2Array()
	var path_i := 0
	var flame: CPUParticles3D
	var light: OmniLight3D
	var timer := 0.0
	var carry := ""
	## Builders: the site and the unit they are fetching / working in.
	var site: WorldConstruction.Site
	var res := ""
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
	_open_jobs.clear()
	_arrival = 0.0
	_rng.seed = gen.settings.world_seed + 99
	if _sheets.is_empty():
		_make_sheets()
	for b in village.buildings:
		if not _doors.has(b.def_id):
			_doors[b.def_id] = _door(b)
	_fields = _spots_in(village.field_ids, 24)
	# One crew per staffed building, gathering around that building.
	var crews: Array = [] # [job, workers, door, spots]
	_work_spots = PackedVector2Array()
	for b in village.buildings:
		if not STAFF.has(b.def_id):
			continue
		var job: int = STAFF[b.def_id][0]
		var door := _door(b)
		var spots := _job_spots(job, door, b)
		crews.append([job, int(STAFF[b.def_id][1]), door, spots])
		_work_spots.append_array(spots)
	_build_paths()
	_free_beds = _beds()
	for crew: Array in crews:
		for i in int(crew[1]):
			_spawn(crew[0], crew[2], crew[3])
	# Everyone else with a bed is a free villager: a builder.
	while not _free_beds.is_empty():
		_spawn(Job.BUILDER, _hall(), PackedVector2Array())


## A new villager with a job, a workplace and the nearest free bed (or the
## workplace if no bed is left). `at_home`: a newcomer, who steps out of
## their new home instead of starting at work.
func _spawn(job: int, work: Vector2, spots: PackedVector2Array, at_home := false) -> Worker:
	var w := Worker.new()
	w.job = job
	w.work = work
	w.spots = spots
	w.home = _take_bed(_free_beds, w.work)
	w.shift = _rng.randf_range(-0.012, 0.012)
	w.sprite = _sprite()
	add_child(w.sprite)
	_add_torch(w)
	_workers.append(w)
	if _working_hours(w):
		var at := w.home if at_home else w.work + Vector2(_rng.randf_range(-0.5, 0.5), _rng.randf_range(-0.5, 0.5))
		_place(w, at)
		_next_cycle(w)
	else:
		_place(w, w.home)
		w.state = St.HOME
		w.sprite.visible = false
	population_changed.emit()
	return w


## Newcomers move in over time while beds are free (daytime only): each takes
## an open job of a new building first, else becomes a builder.
func _arrivals(delta: float) -> void:
	if _free_beds.is_empty() or time_of_day < WORK_START or time_of_day > WORK_END:
		return
	_arrival += delta
	if _arrival < ARRIVAL_INTERVAL:
		return
	_arrival = 0.0
	if _open_jobs.is_empty():
		_spawn(Job.BUILDER, _hall(), PackedVector2Array(), true)
	else:
		var j: Array = _open_jobs.pop_front()
		_spawn(j[0], j[1], j[2], true)


func _hall() -> Vector2:
	return _doors.get("clan_hall", village.fire_pos)


## A construction site became a building: a production building takes its
## crew from the free villagers (as many as there are; newcomers fill the
## rest), a house adds beds that newcomers move into over time (_arrivals).
func add_building(b: WorldBuilding) -> void:
	if not _doors.has(b.def_id):
		_doors[b.def_id] = _door(b)
	if STAFF.has(b.def_id):
		var job: int = STAFF[b.def_id][0]
		var door := _door(b)
		var spots := _job_spots(job, door, b)
		_work_spots.append_array(spots)
		var need := int(STAFF[b.def_id][1])
		for w in _workers:
			if need == 0:
				break
			if w.job != Job.BUILDER or w.carry != "":
				continue
			_drop_task(w)
			w.job = job
			w.work = door
			w.spots = spots
			need -= 1
			if w.state != St.HOME and w.state != St.TO_HOME:
				_next_cycle(w)
		# Jobs no builder could take wait for newcomers.
		for i in need:
			_open_jobs.append([job, door, spots])
	# New beds: newcomers move in over time (_arrivals).
	for i in int(BEDS.get(b.def_id, 0)):
		_free_beds.append(_door(b))
	_build_paths(WorldMap.cell_rect(gen, b.cell_id))
	population_changed.emit()


## A builder gives back the unit they reserved but did not pick up yet.
func _drop_task(w: Worker) -> void:
	if w.site != null and w.carry == "" and construction:
		construction.release(w.site, w.res)
	w.site = null
	w.res = ""


# ---------------------------------------------------------------------------
# Behaviour
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if gen == null:
		return
	_arrivals(delta)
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
		_drop_task(w)
		_go(w, St.TO_HOME, w.home)
		return
	match w.state:
		St.TO_SOURCE, St.TO_WORKSHOP, St.TO_DROP:
			if _walk(w, delta):
				_arrive(w)
		St.GATHER, St.CRAFT, St.WAIT:
			w.timer -= delta
			if (w.job == Job.WOODCUTTER or w.job == Job.BUILDER) and w.state == St.GATHER \
					and fmod(w.timer, 1.1) < delta:
				chop.emit(w.pos)
			if w.timer <= 0.0:
				_done_working(w)


## Start of a work cycle: head for the source of the job.
func _next_cycle(w: Worker) -> void:
	w.carry = ""
	match w.job:
		Job.BUILDER:
			# Reserve the next unit a site needs and fetch it from the stock;
			# with nothing to build, loiter by the hall.
			var task: Array = construction.take_task(economy) if construction else []
			if task.is_empty():
				w.site = null
				var a := _rng.randf() * TAU
				_go(w, St.TO_SOURCE, w.work + Vector2(cos(a), sin(a)) * _rng.randf_range(0.8, 2.5))
			else:
				w.site = task[0]
				w.res = task[1]
				_go(w, St.TO_SOURCE, _hall())
		Job.FARMER:
			_go(w, St.TO_SOURCE, _pick(_fields, w.work))
		Job.CARPENTER:
			_go(w, St.TO_SOURCE, _doors.get("woodcamp", w.work))
		_:
			_go(w, St.TO_SOURCE, _pick(w.spots, w.work))


func _arrive(w: Worker) -> void:
	if w.job == Job.BUILDER:
		_builder_arrive(w)
		return
	match w.state:
		St.TO_SOURCE:
			if w.job == Job.CARPENTER:
				# Fetch wood from the woodcutter's pile, or wait for some.
				if economy.take("wood", 2):
					w.carry = "wood"
					_go(w, St.TO_WORKSHOP, w.work)
				else:
					w.state = St.WAIT
					w.timer = 4.0
				return
			w.state = St.GATHER
			w.timer = float(YIELD[w.job][4]) * _rng.randf_range(0.8, 1.2)
		St.TO_WORKSHOP:
			w.carry = ""
			w.state = St.CRAFT
			w.timer = 6.0
		St.TO_DROP:
			var res: String = "planks" if w.job == Job.CARPENTER else YIELD[w.job][1]
			var n: int = 1 if w.job == Job.CARPENTER else YIELD[w.job][2]
			economy.add(res, n)
			delivered.emit(res, n, w.pos)
			w.carry = ""
			if _working_hours(w):
				_next_cycle(w)
			else:
				_go(w, St.TO_HOME, w.home)


## Builders: at the stock take the reserved unit (or give the task back if
## it ran out), at the site start working it in.
func _builder_arrive(w: Worker) -> void:
	match w.state:
		St.TO_SOURCE:
			if w.site == null:
				w.state = St.WAIT
				w.timer = _rng.randf_range(2.5, 5.0)
			elif not construction.alive(w.site):
				_drop_task(w)
				_next_cycle(w)
			elif economy.take(w.res, 1):
				w.carry = w.res
				_go(w, St.TO_DROP, w.site.door)
			else:
				_drop_task(w)
				w.state = St.WAIT
				w.timer = 3.0
		St.TO_DROP:
			if construction.alive(w.site):
				w.state = St.GATHER
				w.timer = 3.0 * _rng.randf_range(0.8, 1.2)
			else:
				economy.add(w.carry, 1) # the plan was cancelled: back to the stock
				w.carry = ""
				_drop_task(w)
				_next_cycle(w)


func _done_working(w: Worker) -> void:
	if w.job == Job.BUILDER and w.state == St.GATHER:
		construction.deliver(w.site)
		w.carry = ""
		w.site = null
		w.res = ""
		if _working_hours(w):
			_next_cycle(w)
		else:
			_go(w, St.TO_HOME, w.home)
		return
	match w.state:
		St.WAIT:
			_next_cycle(w)
		St.GATHER:
			var y: Array = YIELD[w.job]
			w.carry = y[0]
			_go(w, St.TO_DROP, w.work if y[3] == "camp" else _doors.get("clan_hall", w.work))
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


## Rebuilds the walk grid; with `changed` (map space) only that area is
## recomputed, as long as the grid still covers everything.
func _build_paths(changed := Rect2()) -> void:
	var pts := PackedVector2Array(_doors.values())
	pts.append_array(_work_spots)
	pts.append_array(_fields)
	for b in village.buildings:
		pts.append(Vector2(b.node.position.x, b.node.position.z))
	if pts.is_empty():
		return
	_bounds = Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		_bounds = _bounds.expand(p)
	_bounds = _bounds.grow(6.0)
	if changed.has_area() and _paths.bounds().encloses(_bounds):
		_paths.refresh(changed)
		return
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


## Where a job gathers around its building (door `at`): forest for the
## woodcutter, open dry land for the gatherer, the water's edge for fisher and
## reedcutter, the pit's rim for the digger. Farmers use the field cells and
## the carpenter / water carrier their own building, so they get none.
func _job_spots(job: int, at: Vector2, b: WorldBuilding) -> PackedVector2Array:
	var cs := gen.settings.cell_size
	match job:
		Job.WOODCUTTER:
			return _spots_around(at, cs * 0.3, cs * 1.1, 14, func(p: Vector2) -> bool:
				return _overlay.sample_biome(p).r > 0.45 and _dry(p))
		Job.GATHERER:
			return _spots_around(at, cs * 0.25, cs * 0.9, 12, _dry)
		Job.FISHER, Job.REEDCUTTER:
			var shore := _spots_around(at, 0.6, cs * 0.9, 10, _at_water)
			return shore if not shore.is_empty() else PackedVector2Array([at])
		Job.DIGGER:
			# Around the pit (the building's middle), at about its rim.
			var mid := Vector2(b.node.position.x, b.node.position.z)
			var r := maxf(mid.distance_to(at) - 0.3, 0.6)
			var rim := PackedVector2Array()
			for k in 6:
				var a := TAU * k / 6.0
				var p := mid + Vector2(cos(a), sin(a)) * r
				if _dry(p):
					rim.append(p)
			return rim if not rim.is_empty() else PackedVector2Array([at])
		Job.WATER:
			return PackedVector2Array([at])
	return PackedVector2Array()


## Up to n random points between r0 and r1 from c that pass `ok`.
func _spots_around(c: Vector2, r0: float, r1: float, n: int, ok: Callable) -> PackedVector2Array:
	var out := PackedVector2Array()
	for _t in 400:
		var a := _rng.randf() * TAU
		var p := c + Vector2(cos(a), sin(a)) * _rng.randf_range(r0, r1)
		if ok.call(p):
			out.append(p)
			if out.size() >= n:
				break
	return out


func _dry(p: Vector2) -> bool:
	return gen.surface_at(p) > gen.settings.water_level + 0.2 and not gen.is_water(p, 0.05)


## Dry ground with water right beside it.
func _at_water(p: Vector2) -> bool:
	if not _dry(p):
		return false
	for k in 6:
		var a := TAU * k / 6.0
		if gen.is_water(p + Vector2(cos(a), sin(a)) * 1.2, 0.05):
			return true
	return false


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


## The NPC sheet plus one copy per carried resource, its icon carried on the
## head (placed from the arms, the widest row of pixels) in every frame.
func _make_sheets() -> void:
	var src := _rgba(load(SHEET))
	# Widen every frame (figure centered) and add headroom, so a whole icon fits.
	var base := Image.create_empty(FRAMES * FRAME_W, src.get_height() + PAD_TOP, false, Image.FORMAT_RGBA8)
	for f in FRAMES:
		base.blit_rect(src, Rect2i(f * SRC_W, 0, SRC_W, src.get_height()),
			Vector2i(f * FRAME_W + (FRAME_W - SRC_W) / 2, PAD_TOP))
	var keys: Array = [""]
	keys.append_array(CARRIED)
	for key: String in keys:
		var img := base.duplicate() as Image
		if key != "":
			var icon := _rgba(load(ICON % CARRY_ICON.get(key, key)))
			icon = icon.get_region(icon.get_used_rect())
			var sz := icon.get_size()
			for f in FRAMES:
				var arms := _arms(base, f)
				# Carried on the head (resting on its top pixel), bobbing with the walk.
				var at := Vector2i(f * FRAME_W + arms.x - sz.x / 2, arms.y - 3 - sz.y)
				at.x = clampi(at.x, f * FRAME_W + 1, (f + 1) * FRAME_W - 1 - sz.x)
				at.y = maxi(at.y, 0)
				img.blend_rect(icon, Rect2i(Vector2i.ZERO, sz), at)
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


static func _rgba(tex: Texture2D) -> Image:
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	return img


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


## Number of villagers (workers) living in the settlement.
func population() -> int:
	return _workers.size()


## Total beds in all housing buildings.
func housing() -> int:
	return _beds().size() if village else 0
