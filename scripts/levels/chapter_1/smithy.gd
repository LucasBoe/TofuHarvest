class_name Smithy
extends Node
## Chapter I: the bog-iron smiths' place across the eastern river (Smiths).
## Their smithy hamlet is laid round their site as the story starts
## (Land.add_outpost with Village.SMITHY: the forge behind the yard where
## the lord rides up, the charcoal clamp, their huts), and the two of them
## work there while nobody wants them (Travellers.work: within
## Travellers.WORK_PAUSE of the lord they stop and look at him):
##   - Ulf at the anvil, in bouts of strokes - each a clang and sparks off
##     the anvil - with a breath between;
##   - Wido at the bellows (the coals flare at each pump), now and then to
##     the charcoal for a few shovelfuls, onto the coals, and back.
## The forge's spots come from its model (BuildingGen._forge's meta).

## Ulf: strokes in a bout, and the breath between bouts (s).
const BOUT := Vector2i(4, 7)
const BREATH := Vector2(1.4, 2.6)
## Wido: pumping (s, at random between), shovelling, feeding the coals.
const PUMP_TIME := Vector2(7.0, 12.0)
const SHOVEL_TIME := 2.6
const STOKE_TIME := 1.4
## His walk about the yard (m/s).
const YARD_SPEED := 0.8
## The sparks spring off the anvil's face this far up.
const SPARK_LIFT := 0.06

enum Step { PUMP, TO_COAL, SHOVEL, TO_HEARTH, STOKE, BACK }

var smiths: Smiths
var forge: PlacedBuilding
var fire: ForgeFire
## The anvil's face (world space).
var anvil := Vector3.INF
## The forge's work spots (map space, BuildingGen._forge's meta).
var spots := {}
var _step := Step.PUMP
var _left := 0.0
var _bout := 0
var _rest := 0.0
var _rng := RandomNumberGenerator.new()


## Lays their place round Smiths.site and puts the two to work there
## (after Smiths.setup has placed them).
func setup(p_smiths: Smiths) -> void:
	smiths = p_smiths
	var map := smiths.story.map
	if smiths.group == null:
		return
	var op := map.add_outpost(smiths.site, Village.SMITHY, deg_to_rad(Chapter1.START_YAW))
	if op.is_empty():
		return
	for b: PlacedBuilding in op.buildings:
		if b.def_id == "forge":
			forge = b
	var fires: Array = op.fires
	if not fires.is_empty():
		fire = fires[0]
	if forge == null:
		return
	var m: Mesh = (forge.node as MeshInstance3D).mesh
	var xf := forge.node.transform
	anvil = xf * (m.get_meta("anvil") as Vector3)
	for k: String in ["smith", "blower", "bellows", "coal", "coaler", "stoker", "hearth"]:
		var p: Vector3 = xf * (m.get_meta(k) as Vector3)
		spots[k] = Vector2(p.x, p.z)
	_rng.seed = map.generator.settings.world_seed + 61
	var ulf := smiths.master()
	ulf.pos = spots.smith
	_work(ulf, "pickaxe", Vector2(anvil.x, anvil.z))
	_bout = _rng.randi_range(BOUT.x, BOUT.y)
	var wido := _apprentice()
	wido.pos = spots.blower
	_work(wido, "pump", spots.bellows)
	_left = _rng.randf_range(PUMP_TIME.x, PUMP_TIME.y)
	smiths.group.struck.connect(_on_struck)


func _apprentice() -> Travellers.Traveller:
	return smiths.group.people_list[1]


func _work(t: Travellers.Traveller, kind: String, face: Vector2) -> void:
	t.work = kind
	t.work_face = face
	t.work_t = 0.0
	t.work_beat = -1


## A stroke landed: Ulf's on the anvil (a clang, sparks; a breath after a
## bout), Wido's at the bellows or the coals (they flare).
func _on_struck(person: String, kind: String, _pos: Vector2) -> void:
	if forge == null:
		return
	if person == Smiths.MASTER.name and kind == "pickaxe":
		if fire:
			fire.strike(anvil + Vector3(0, SPARK_LIFT, 0))
		var audio := smiths.story.level.audio as AudioManager
		if audio:
			audio.clang(Vector2(anvil.x, anvil.z))
		_bout -= 1
		if _bout <= 0:
			_work(smiths.master(), "rest", Vector2(anvil.x, anvil.z))
			_rest = _rng.randf_range(BREATH.x, BREATH.y)
	elif person == Smiths.APPRENTICE.name and kind == "pump" and fire:
		fire.blow()


func _process(delta: float) -> void:
	if forge == null:
		return
	var lord := smiths.story.level.player.map_position()
	var ulf := smiths.master()
	if ulf.work == "rest" and ulf.pos.distance_to(lord) > Travellers.WORK_PAUSE:
		_rest -= delta
		if _rest <= 0.0:
			_work(ulf, "pickaxe", Vector2(anvil.x, anvil.z))
			_bout = _rng.randi_range(BOUT.x, BOUT.y)
	_round(delta, lord)


## Wido's round: the bellows, the charcoal, the coals, the bellows - while
## the lord is not by him (then he stands and looks).
func _round(delta: float, lord: Vector2) -> void:
	var wido := _apprentice()
	if wido.path_i < wido.path.size() or wido.pos.distance_to(lord) <= Travellers.WORK_PAUSE:
		return
	_left -= delta
	match _step:
		Step.PUMP:
			if _left <= 0.0:
				_walk(wido, spots.coaler, "spade", spots.coal, Step.TO_COAL)
		Step.TO_COAL:
			_step = Step.SHOVEL
			_left = SHOVEL_TIME
		Step.SHOVEL:
			if _left <= 0.0:
				_walk(wido, spots.stoker, "pump", spots.hearth, Step.TO_HEARTH)
		Step.TO_HEARTH:
			_step = Step.STOKE
			_left = STOKE_TIME
		Step.STOKE:
			if _left <= 0.0:
				_walk(wido, spots.blower, "pump", spots.bellows, Step.BACK)
		Step.BACK:
			_step = Step.PUMP
			_left = _rng.randf_range(PUMP_TIME.x, PUMP_TIME.y)


## Off across the yard to `to` (straight: the forge's spots are laid for
## it), to work there at `kind` facing `face` on arrival.
func _walk(t: Travellers.Traveller, to: Vector2, kind: String, face: Vector2, step: Step) -> void:
	t.path = PackedVector2Array([to])
	t.path_i = 0
	t.speed = YARD_SPEED
	_work(t, kind, face)
	_step = step
