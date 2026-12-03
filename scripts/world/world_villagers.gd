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
## The selected villager changed (index into the villagers, -1 = none).
signal selected_changed(index: int)
## A builder's hammer strike lands, at map position `at` (where the load lies).
signal hammered(at: Vector2)

## Rows of FRAMES frames: 0 walk, 1 put down (bending down to set a load on
## the ground; played forward with the load, back without it to stand up).
const SHEET := "res://sprites/characters/npc_spritesheet.png"
const ICON := "res://sprites/icons/icon_%s.png"
const FRAMES := 4
const ROW_PUT := 1
## Frame size in the source sheet.
const SRC_W := 10
const SRC_H := 10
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
## PUT: arrived with a load, bending down to set it on the ground (handed in
## at the bottom), then standing up again.
enum St { HOME, TO_SOURCE, GATHER, TO_WORKSHOP, CRAFT, TO_DROP, WAIT, TO_HOME, PUT }
## Seconds of the put-down: bending down, crouched (the load is handed in
## halfway), standing up again.
const PUT_DOWN := 0.45
const PUT_HOLD := 0.3
const PUT_UP := 0.35
## Builders then work the load in: the lower part of the put-down row played
## over a few times, a lift and a strike each (frames of ROW_PUT).
const HAMMER_STRIKES := 3
const HAMMER_STRIKE := 0.36
const HAMMER_FRAMES := [2, 1, 2, 3]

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
## Housing: only huts and the clan hall provide beds; workplaces house nobody.
const BEDS := {"hut": 6, "clan_hall": 8}
const STARTING_VILLAGERS := 4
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
## Rows in the built sheets (1 if the source sheet has no put-down row yet)
## and the height of one frame (source frame plus headroom for the icons).
var _rows := 1
var _frame_h := SRC_H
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
	## Their name, and (builders) the building they are working on, kept
	## for describing them after the load is in.
	var name := ""
	var about := ""
	## Where the worker faces while putting down / hammering (map position).
	var face := Vector2.ZERO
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
	_marker = null # freed with the other children
	if _selected >= 0:
		_selected = -1
		selected_changed.emit(-1)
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
			if _workers.size() < STARTING_VILLAGERS and not _free_beds.is_empty():
				_spawn(crew[0], crew[2], crew[3])
			else:
				_open_jobs.append([crew[0], crew[2], crew[3]])
	# Start with a fixed population; newcomers fill the remaining beds over time.
	while _workers.size() < STARTING_VILLAGERS and not _free_beds.is_empty():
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
	w.name = _new_name()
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
	_update_marker(cam)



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
	if not day and w.carry == "" and w.state != St.TO_DROP and w.state != St.PUT:
		_drop_task(w)
		_go(w, St.TO_HOME, w.home)
		return
	# Idle builders (waiting, or wandering by the hall) take up new work the
	# moment there is some, instead of finishing their idle round first.
	if w.job == Job.BUILDER and w.site == null and (w.state == St.WAIT or w.state == St.TO_SOURCE) \
			and construction and construction.has_task(economy):
		_next_cycle(w)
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
		St.PUT:
			w.timer += delta
			if w.carry != "" and w.timer >= PUT_DOWN + PUT_HOLD * 0.5:
				_set_down(w)
			# Each strike lands as the swing reaches the bottom frame.
			if w.job == Job.BUILDER:
				var land := HAMMER_STRIKE * (1.0 - 1.0 / HAMMER_FRAMES.size())
				for k in HAMMER_STRIKES:
					var t := PUT_DOWN + PUT_HOLD + k * HAMMER_STRIKE + land
					if w.timer >= t and w.timer - delta < t:
						var d := w.face - w.pos
						hammered.emit(w.pos + (d.normalized() * 0.3 if d.length() > 0.01 else Vector2.ZERO))
			if w.timer >= PUT_DOWN + PUT_HOLD + _hammer_time(w) + PUT_UP:
				if _working_hours(w):
					_next_cycle(w)
				else:
					_go(w, St.TO_HOME, w.home)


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
			_put(w)


## Arrived with a load: bend down and set it on the ground (PUT), facing
## `face` (map position) if given.
func _put(w: Worker, face: Variant = null) -> void:
	w.state = St.PUT
	w.timer = 0.0
	w.anim = 0.0
	w.face = face if face != null else w.pos
	var cam := get_viewport().get_camera_3d()
	if face != null and cam:
		var to: Vector2 = (face as Vector2) - w.pos
		var sx := to.x * cam.global_basis.x.x + to.y * cam.global_basis.x.z
		if absf(sx) > 0.05:
			w.sprite.flip_h = sx < 0.0 # the put-down row bends to the right


## Seconds a worker hammers after setting a load down (builders only).
static func _hammer_time(w: Worker) -> float:
	return HAMMER_STRIKES * HAMMER_STRIKE if w.job == Job.BUILDER else 0.0


## The load touches the ground: into the stock, or worked into the site.
func _set_down(w: Worker) -> void:
	if w.job == Job.BUILDER:
		if construction.alive(w.site):
			# The new pieces go up while the load is hammered in.
			construction.deliver(w.site, PUT_HOLD * 0.5 + _hammer_time(w))
		else:
			economy.add(w.carry, 1) # the plan was cancelled: back to the stock
		w.site = null
		w.res = ""
	else:
		var res: String = "planks" if w.job == Job.CARPENTER else YIELD[w.job][1]
		var n: int = 1 if w.job == Job.CARPENTER else YIELD[w.job][2]
		economy.add(res, n)
		delivered.emit(res, n, w.pos)
	w.carry = ""


## Builders: at the stock take the reserved unit (or give the task back if
## it ran out), at the site set it down (PUT: delivered as it touches the
## ground).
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
				w.about = w.site.building.display_name()
				# Each builder its own spot around the site (never inside it).
				_go(w, St.TO_DROP, _paths.walkable_position(construction.take_spot(w.site)))
			else:
				_drop_task(w)
				w.state = St.WAIT
				w.timer = 3.0
		St.TO_DROP:
			if construction.alive(w.site):
				var c := w.site.building.node.global_position
				_put(w, Vector2(c.x, c.z))
			else:
				economy.add(w.carry, 1) # the plan was cancelled: back to the stock
				w.carry = ""
				_drop_task(w)
				_next_cycle(w)


func _done_working(w: Worker) -> void:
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


## Refreshes the walk grid in a cell, e.g. after a site was laid out there.
func refresh_paths(cell_id: int) -> void:
	if gen and village:
		_build_paths(WorldMap.cell_rect(gen, cell_id))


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
	# Construction sites: builders walk there, and around them, not through.
	for fp in village.site_shapes():
		pts.append_array(fp)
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
	elif w.state == St.PUT and _rows > ROW_PUT:
		# Down through the row with the load, crouched, (builders: a few
		# strikes,) back up without it.
		var t := w.timer
		var hammer := _hammer_time(w)
		var f := FRAMES - 1
		if t < PUT_DOWN:
			f = int(t / PUT_DOWN * FRAMES)
		elif t >= PUT_DOWN + PUT_HOLD and t < PUT_DOWN + PUT_HOLD + hammer:
			var k := fmod(t - PUT_DOWN - PUT_HOLD, HAMMER_STRIKE) / HAMMER_STRIKE
			f = HAMMER_FRAMES[mini(int(k * HAMMER_FRAMES.size()), HAMMER_FRAMES.size() - 1)]
		elif t >= PUT_DOWN + PUT_HOLD + hammer:
			f = FRAMES - 1 - int((t - PUT_DOWN - PUT_HOLD - hammer) / PUT_UP * FRAMES)
		w.sprite.frame = ROW_PUT * FRAMES + clampi(f, 0, FRAMES - 1)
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
	var y := float(_frame_h - tip.y) - 0.5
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
	s.vframes = _rows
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


## The NPC sheet plus one copy per carried resource: its icon carried on the
## head (placed from the arms, the widest row of pixels) in every walk frame;
## in the put-down row lowered with the head, then on the ground in front of
## the hands (behind the figure).
func _make_sheets() -> void:
	var src := _rgba(load(SHEET))
	_rows = maxi(1, src.get_height() / SRC_H)
	_frame_h = SRC_H + PAD_TOP
	# Widen every frame (figure centered) and add headroom, so a whole icon fits.
	var base := Image.create_empty(FRAMES * FRAME_W, _rows * _frame_h, false, Image.FORMAT_RGBA8)
	for r in _rows:
		for f in FRAMES:
			base.blit_rect(src, Rect2i(f * SRC_W, r * SRC_H, SRC_W, SRC_H),
				Vector2i(f * FRAME_W + (FRAME_W - SRC_W) / 2, r * _frame_h + PAD_TOP))
	var keys: Array = [""]
	keys.append_array(CARRIED)
	for key: String in keys:
		var img := base.duplicate() as Image
		if key != "":
			var icon := _rgba(load(ICON % CARRY_ICON.get(key, key)))
			icon = icon.get_region(icon.get_used_rect())
			var sz := icon.get_size()
			for f in FRAMES:
				var arms := _arms(base, f, 0)
				# Carried on the head (resting on its top pixel), bobbing with the walk.
				var at := Vector2i(f * FRAME_W + arms.x - sz.x / 2, arms.y - 3 - sz.y)
				at.x = clampi(at.x, f * FRAME_W + 1, (f + 1) * FRAME_W - 1 - sz.x)
				at.y = maxi(at.y, 0)
				img.blend_rect(icon, Rect2i(Vector2i.ZERO, sz), at)
			if _rows > ROW_PUT:
				var top := ROW_PUT * _frame_h
				for f in FRAMES:
					var head := _head(base, f, ROW_PUT)
					var last := f == FRAMES - 1
					# Lowered with the head; at the bottom set on the ground in front.
					var at := Vector2i(f * FRAME_W + head.x - sz.x / 2 + (2 if last else 1),
						top + _frame_h - sz.y if last else head.y + 1 - sz.y)
					at.x = clampi(at.x, f * FRAME_W + 1, (f + 1) * FRAME_W - 1 - sz.x)
					at.y = maxi(at.y, top)
					if last:
						_blend_behind(img, icon, at)
					else:
						img.blend_rect(icon, Rect2i(Vector2i.ZERO, sz), at)
		_sheets[key] = ImageTexture.create_from_image(_outlined(img, _frame_h))
		# Torch variant: a stick held up in the other hand.
		var ti := img.duplicate() as Image
		_tips.clear()
		for i in FRAMES * _rows:
			var f := i % FRAMES
			var r := i / FRAMES
			var arms := _arms(base, f, r)
			var x := f * FRAME_W + clampi(arms.x - 2, 0, FRAME_W - 1)
			for dy in 4:
				var y := arms.y - dy
				if y >= r * _frame_h:
					ti.set_pixel(x, y, Color(0.28, 0.19, 0.12))
			_tips.append(Vector2i(x - f * FRAME_W, maxi(arms.y - 4 - r * _frame_h, 0)))
		_sheets[key + "+t"] = ImageTexture.create_from_image(_outlined(ti, _frame_h))


## Icon pixels where the image is still empty (the icon behind the figure).
static func _blend_behind(img: Image, icon: Image, at: Vector2i) -> void:
	for y in icon.get_height():
		for x in icon.get_width():
			var c := icon.get_pixel(x, y)
			var q := at + Vector2i(x, y)
			if c.a > 0.5 and q.x < img.get_width() and q.y < img.get_height() and img.get_pixel(q.x, q.y).a < 0.5:
				img.set_pixel(q.x, q.y, c)


static func _rgba(tex: Texture2D) -> Image:
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	return img


## A dark 1 px outline around the figure (within each frame of `frame_h`
## rows), so workers read against any ground. Part of the sprite, so whatever
## stands in front of a worker covers the outline too.
static func _outlined(src: Image, frame_h: int) -> Image:
	var img := src.duplicate() as Image
	var dark := Color(0.07, 0.05, 0.04)
	for y in src.get_height():
		for x in src.get_width():
			if src.get_pixel(x, y).a > 0.5:
				continue
			var f := x / FRAME_W
			var r := y / frame_h
			for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q := Vector2i(x, y) + o
				if q.x < 0 or q.y < 0 or q.x >= src.get_width() or q.y >= src.get_height() \
						or q.x / FRAME_W != f or q.y / frame_h != r:
					continue
				if src.get_pixel(q.x, q.y).a > 0.5:
					img.set_pixel(x, y, dark)
					break
	return img


## (center x within the frame, image y) of the widest opaque row of frame
## `frame` in sheet row `row` - the arms.
func _arms(img: Image, frame: int, row: int) -> Vector2i:
	var best := Vector2i(FRAME_W >> 1, row * _frame_h + 6)
	var best_n := 0
	for y in range(row * _frame_h, (row + 1) * _frame_h):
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


## (center x within the frame, image y) of the topmost opaque row of frame
## `frame` in sheet row `row` - the top of the head.
func _head(img: Image, frame: int, row: int) -> Vector2i:
	for y in range(row * _frame_h, (row + 1) * _frame_h):
		var n := 0
		var sx := 0
		for x in FRAME_W:
			if img.get_pixel(frame * FRAME_W + x, y).a > 0.5:
				n += 1
				sx += x
		if n > 0:
			return Vector2i(roundi(float(sx) / n - 0.5), y)
	return Vector2i(FRAME_W >> 1, row * _frame_h + PAD_TOP)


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


## Details for the building panel: {job, workers, max_workers, residents, beds}
## (job "" when the building has no crew).
func building_info(b: WorldBuilding) -> Dictionary:
	var door := _door(b)
	var info := {"job": "", "workers": 0, "max_workers": 0,
		"residents": 0, "beds": int(BEDS.get(b.def_id, 0))}
	var job := -1
	if STAFF.has(b.def_id):
		job = int(STAFF[b.def_id][0])
		info.job = String(Job.keys()[job]).capitalize()
		info.max_workers = int(STAFF[b.def_id][1])
	for w in _workers:
		if job >= 0 and w.job == job and w.work.is_equal_approx(door):
			info.workers += 1
		if w.home.is_equal_approx(door):
			info.residents += 1
	return info


# ---------------------------------------------------------------------------
# Selection: pick a villager, a marker over their head, what they are up to
# ---------------------------------------------------------------------------

const NAMES := ["Maren", "Tobin", "Edda", "Rurik", "Silke", "Harl", "Ysolde", "Bram", "Wenna", "Odo",
	"Fenna", "Garrick", "Ilse", "Jory", "Kesta", "Lom", "Mira", "Nils", "Ora", "Per", "Runa",
	"Sigge", "Tilda", "Ulf", "Vesna", "Wido", "Yrsa", "Arn", "Brit", "Corin", "Dagny", "Eskel"]
const JOB_TITLES := {
	Job.WOODCUTTER: "Woodcutter", Job.FARMER: "Farmer", Job.CARPENTER: "Carpenter",
	Job.WATER: "Water Carrier", Job.GATHERER: "Gatherer", Job.FISHER: "Fisher",
	Job.REEDCUTTER: "Reed Cutter", Job.DIGGER: "Digger", Job.BUILDER: "Builder",
}
## What a load of each good is called in the descriptions.
const LOADS := {
	"wood": "an armful of wood", "reed": "a bundle of reed", "grain": "a sheaf of grain",
	"food": "a basket of food", "mud": "a load of mud", "water": "a bucket of water",
	"planks": "a stack of planks",
}
## Heading out to work / at work, per job (a villager keeps one variant).
const OUT_LINES := {
	Job.WOODCUTTER: ["Heading into the trees, axe on the shoulder.", "Off to find a good tree to fell."],
	Job.FARMER: ["Walking out to the fields.", "Off to tend the crops."],
	Job.GATHERER: ["Off to forage in the open land.", "Out looking for berries and roots."],
	Job.FISHER: ["Heading down to the water.", "Off to the shore with a line."],
	Job.REEDCUTTER: ["Off to cut reed by the water.", "Wading out toward the reed beds."],
	Job.DIGGER: ["Going down to the dig pit.", "Off to dig, spade in hand."],
	Job.WATER: ["Off to the well with a bucket."],
	Job.CARPENTER: ["Fetching wood from the woodcamp."],
}
const WORK_LINES := {
	Job.WOODCUTTER: ["Felling a tree, chips flying.", "Chopping wood with steady swings."],
	Job.FARMER: ["Working the furrows.", "Bent over the crops, pulling weeds."],
	Job.GATHERER: ["Picking berries and digging roots.", "Searching the undergrowth for anything edible."],
	Job.FISHER: ["Fishing at the water's edge.", "Waiting patiently for a bite."],
	Job.REEDCUTTER: ["Cutting reed in the shallows.", "Sickle in hand, gathering reed."],
	Job.DIGGER: ["Digging mud out of the pit.", "Knee-deep in the dig pit."],
	Job.WATER: ["Drawing water at the well."],
	Job.CARPENTER: ["Sawing planks at the workshop."],
}

var _selected := -1
var _marker: Sprite3D


func _new_name() -> String:
	var used := {}
	for w in _workers:
		used[w.name] = true
	var free: Array = NAMES.filter(func(n: String) -> bool: return not used.has(n))
	var pool: Array = free if not free.is_empty() else NAMES
	return pool[_rng.randi() % pool.size()]


## The visible villager under a ray (world space; `up`: the camera's up, the
## direction the sprites stand in), nearest to the camera, or -1.
func pick_worker(origin: Vector3, dir: Vector3, up: Vector3) -> int:
	var px := CameraController.SPRITE_PIXEL
	var best := -1
	var best_t := INF
	for i in _workers.size():
		var w := _workers[i]
		if not w.sprite.visible:
			continue
		# The figure: the bottom SRC_H pixels of the frame, a little wider.
		var c := w.sprite.position + up * (SRC_H * 0.5 * px)
		var t := (c - origin).dot(dir)
		var off := (c - origin) - dir * t
		if absf(off.dot(up)) < SRC_H * 0.6 * px and (off - up * off.dot(up)).length() < SRC_W * 0.5 * px \
				and t < best_t:
			best = i
			best_t = t
	return best


func select_worker(index: int) -> void:
	if index == _selected:
		return
	_selected = index if index < _workers.size() else -1
	selected_changed.emit(_selected)


func selected_worker() -> int:
	return _selected


## A gold pixel arrow bobbing over the selected villager's head.
func _update_marker(cam: Camera3D) -> void:
	var w: Worker = _workers[_selected] if _selected >= 0 and _selected < _workers.size() else null
	if w == null or not w.sprite.visible or cam == null:
		if _marker:
			_marker.visible = false
		return
	if _marker == null:
		_marker = _make_marker()
		add_child(_marker)
	_marker.visible = true
	var bob := roundf(sin(Time.get_ticks_msec() * 0.006) * 1.0)
	var px := CameraController.SPRITE_PIXEL
	_marker.position = w.sprite.position + cam.global_basis.y * (SRC_H + 4.0 + bob) * px


static func _make_marker() -> Sprite3D:
	var rows := ["DDDDDDD", "DGGGGGD", ".DGGGD.", "..DGD..", "...D..."]
	var img := Image.create_empty(7, rows.size(), false, Image.FORMAT_RGBA8)
	for y in rows.size():
		for x in 7:
			var ch: String = rows[y][x]
			if ch != ".":
				img.set_pixel(x, y, UIPalette.INK if ch == "D" else UIPalette.GOLD)
	var s := Sprite3D.new()
	s.name = "SelectMarker"
	s.texture = ImageTexture.create_from_image(img)
	s.pixel_size = CameraController.SPRITE_PIXEL
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = false
	return s


## Name, job and a line of what the villager is up to, for the HUD.
func describe(index: int) -> Dictionary:
	if index < 0 or index >= _workers.size():
		return {}
	var w := _workers[index]
	return {"name": w.name, "job": JOB_TITLES.get(w.job, "Villager"), "text": _story(w, index)}


func _story(w: Worker, v: int) -> String:
	var load: String = LOADS.get(w.carry if w.carry != "" else w.res, "a load")
	var site := "the new " + w.about if w.about != "" else "the building site"
	var builder := w.job == Job.BUILDER
	var line := ""
	match w.state:
		St.HOME:
			line = _variant(["Asleep at home.", "Resting at home until morning.", "Dozing by the hearth."], v)
		St.TO_HOME:
			line = _variant(["Heading home for the night.", "Walking home as the light fades.", "Done for the day, going home."], v)
		St.TO_SOURCE:
			if builder and w.site:
				line = "Off to the stock at the clan hall to fetch %s for %s." % [load, "the new " + w.site.building.display_name()]
			elif builder:
				line = _variant(["Wandering by the clan hall, looking for something to do.", "Idling near the clan hall."], v)
			else:
				line = _variant(OUT_LINES.get(w.job, ["Heading out to work."]), v)
		St.GATHER, St.CRAFT:
			line = _variant(WORK_LINES.get(w.job, ["Hard at work."]), v)
		St.TO_WORKSHOP:
			line = "Carrying wood to the workshop."
		St.TO_DROP:
			line = "Carrying %s to %s." % [load, site if builder else _drop_place(w)]
		St.PUT:
			if builder:
				line = "Setting %s down at %s." % [load, site] if w.carry != "" \
					else "Working the material into %s." % site
			else:
				line = "Dropping off %s at %s." % [load, _drop_place(w)]
		St.WAIT:
			line = "Waiting for wood." if w.job == Job.CARPENTER \
				else _variant(["Waiting by the clan hall for work.", "Taking a breather by the clan hall."], v)
	if night > TORCH_ON and w.state != St.HOME:
		line += " A torch lights the way."
	return line


func _drop_place(w: Worker) -> String:
	if w.job != Job.CARPENTER and YIELD.has(w.job) and YIELD[w.job][3] == "camp":
		return "the reedcamp" if w.job == Job.REEDCUTTER else "the woodcamp"
	return "the clan hall"


static func _variant(lines: Array, v: int) -> String:
	return lines[v % lines.size()]
