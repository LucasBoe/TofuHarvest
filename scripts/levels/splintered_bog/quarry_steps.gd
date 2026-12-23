extends Node
## The freed Quarry's own steps on Splintered Bog (the user, 2026-12-22, word
## for word: "The freed quary should get it's own steps: 1. bring a carpenter
## from your hill village 2. provide housing for the new villagers at the
## quary (a small group should come over from your previous settlement and
## hide in the quary tunnels during the night) 3. build ox carrier 4.
## transport stone"). Its own goal in the HUD, beside the hill's:
##   1. A carpenter, HELPERS more people and the mason are asked along
##      (recruiting.gd: anyone, by dialogue; the user, 2026-12-22 - in place
##      of the group that walked over by itself). The mason lives at the
##      Refuge ("let's say the mason lives at the refuge ok?"); until they
##      are here no new stone is cut. If they died, the step goes.
##   2. Beds for all of them. The old hut is badly damaged (the beasts that
##      held the place): mended with reed, or a new hut. Who has no bed
##      sleeps in the tunnels behind the cut, out of sight: no beast finds
##      them there.
##   3. Ox carriers at the Quarry (OxCarts).
##   4. The ox told to haul stone to the hill: with that the goal is done,
##      whatever else is open (the user, 2026-12-22: "end the stone quarry
##      quest once you've sceduled the first delivery"). Then the hill's
##      last stage opens, the stone tower (rebuilt; opening.gd).
## A few words are said once, as the goal comes up (as opening.gd's NEXT), by
## day, never over the build ring or an alarm.
## Made by opening.gd; ticks by itself (the hill's goal may be done before).
## The people asked along in place of the six who used to be there (our
## reading of the user's words, the main session's): WALK_OVER false brings
## those six back and the first two steps are done at once.

const WALK_OVER := true
const KEY := "quarry_steps"
const TITLE := "Put the quarry to work"
## So many more people, at least: one drives the ox, one carries.
const HELPERS := 2
const TOLD_AFTER := 5.0
const TOLD_DAY := Vector2(0.28, 0.66)
## What is said once as the goal comes up, for all its steps (the user,
## 2026-12-22: talks come with a new group of steps, "not inbetween as you
## often build them in parallel").
const TELL := ["The quarry is ours!", "Ask some villagers to come over.", "First we need a carpenter!",
	"The swamp village has a mason, to cut the stone so the quarry can work again.",
	"An ox could haul the stone up to the village."]
const TO_TUNNEL := "Off to sleep in the tunnels."
const IN_TUNNEL := "Asleep in the tunnels."

var story: Node # (opening.gd)
var level: Chapter1
var map: Land
var _on := false
var _helped := false # (HELPERS were there)
## The goal is reached: the Quarry is rebuilt.
var _done := false
var _broke_hut := false
## The Quarry joined by its step (take): its people walk over from the hill.
var _walk := false
var _hid := {} # Worker of the Quarry -> in the tunnels (or on the way)
var _told := false
var _next_since := -1.0 # (the goal up since, s)
var _tick := 0.0


func setup(p_story: Node) -> void:
	story = p_story
	level = story.level
	map = story.map


## Place `pl` (the Quarry) joins by `take` (opening's _take): its people walk
## over from the hill instead of being there (WALK_OVER).
func take(pl: Dictionary, take_fn: Callable) -> void:
	if not WALK_OVER:
		take_fn.call(pl)
		return
	var was := [pl.get("people"), pl.get("crafts")]
	pl.people = 0
	pl.crafts = []
	take_fn.call(pl)
	pl.people = was[0]
	pl.crafts = was[1]
	if not pl.joined:
		return
	_on = true
	_walk = true
	_break_hut()


func _quarry() -> Settlement:
	return story._town("Quarry")


func _hill() -> Settlement:
	return story._town("Watchtower") # (opening.gd's TOWER)


## The old hut: badly damaged by the beasts that held the place (mended with
## reed by its people, BuildingDamage).
func _break_hut() -> void:
	var q := _quarry()
	if q == null or _broke_hut or map.damage == null:
		return
	_broke_hut = true
	for b: PlacedBuilding in q.buildings():
		if b.def_id == "hut" and map.damage.can_strike(b):
			var from := Vector2(b.node.global_position.x, b.node.global_position.z) + Vector2(3.0, 2.0)
			map.damage.strike(b, map.damage.stands(b) + 1.0, from)


func _process(delta: float) -> void:
	if story == null:
		return
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.25
	var q := _quarry()
	if q == null:
		return
	_on = true
	_tunnels(q)
	if not _done:
		_show(q)


# ---------------------------------------------------------------------------
# 1. The carpenter
# ---------------------------------------------------------------------------

func _carpenters(t: Settlement) -> int:
	return _crafters(t, "carpenter")


func _crafters(t: Settlement, craft: String) -> int:
	if t == null:
		return 0
	var c: Dictionary = t.villagers.craft_counts().get(craft, {})
	return int(c.get("masters", 0)) + int(c.get("apprentices", 0))


func _step1_done(q: Settlement) -> bool:
	return _carpenters(q) > 0


# ---------------------------------------------------------------------------
# 2. The people, their beds, the tunnels
# ---------------------------------------------------------------------------

func _has_mason(q: Settlement) -> bool:
	return _crafters(q, "mason") > 0


## The Refuge, once it is his (null before).
func _refuge() -> Settlement:
	return story._town("Swamp Village")


## No mason to bring any more: the Refuge is his and has none (they died).
func _mason_gone(q: Settlement) -> bool:
	return _refuge() != null and not _has_mason(q) and _crafters(_refuge(), "mason") == 0


## Whom the hint of recruiting.gd points at first: a carpenter, the mason.
func wanted(w: Villagers.Worker) -> bool:
	var q := _quarry()
	if not _on or _done or q == null or w.folk == q.villagers:
		return false
	return w.craft == "carpenter" and not _step1_done(q) or w.craft == "mason" and not _has_mason(q)


## People there without a craft.
func _helpers(q: Settlement) -> int:
	var n := 0
	for i in q.villagers.villager_count():
		if q.villagers.worker(i).craft == "":
			n += 1
	return n


func _alarm() -> bool:
	var shelter := level.find_child("RaidShelter", true, false)
	return shelter != null and bool(shelter.get("alarm"))


## Those of the Quarry without a bed: into the tunnels out of working hours,
## out of sight (no beast finds them there); out again at work time.
func _tunnels(q: Settlement) -> void:
	var places: Node = story._places
	var mouth: Vector2 = places.tunnel_mouth() if places else Vector2.INF
	if not mouth.is_finite():
		return
	mouth = map.player_paths.walkable_position(mouth)
	var vg := q.villagers
	for i in vg.villager_count():
		var w := vg.worker(i)
		if _hid.has(w):
			if w.state not in [Villagers.St.TO_STORY, Villagers.St.STORY]:
				_hid.erase(w) # (called off)
			elif vg._working_hours(w):
				_hid.erase(w)
				w.sprite.visible = true
				vg.story_release(i)
			elif w.state == Villagers.St.STORY:
				w.sprite.visible = false
				w.story_line = IN_TUNNEL
			continue
		if w.house != null or vg._working_hours(w) or w.cart != null \
				or w.state not in [Villagers.St.HOME, Villagers.St.TO_HOME]:
			continue
		if vg.story_send(i, mouth, mouth + (mouth - w.pos).normalized(), false, false):
			w.story_line = TO_TUNNEL
			_hid[w] = true
	for w: Villagers.Worker in _hid.keys():
		if not vg.has_worker(w):
			_hid.erase(w)


func _step2_done(q: Settlement) -> bool:
	var n := q.villagers.villager_count()
	if not _walk:
		return q.villagers.housing() >= n
	return _step1_done(q) and _helped and q.villagers.housing() >= n


# ---------------------------------------------------------------------------
# 3, 4. The ox, the stone
# ---------------------------------------------------------------------------

func _step3_done(q: Settlement) -> bool:
	return q.buildings().any(func(b: PlacedBuilding) -> bool: return b.def_id == "ox_station")


## An ox of the Quarry is told to haul stone to the hill (its trips).
func _scheduled(q: Settlement) -> bool:
	var hill := _hill()
	if hill == null or map.ox_carts == null:
		return false
	for b: PlacedBuilding in q.buildings():
		if b.def_id == "ox_station":
			var c: Variant = map.ox_carts.cart_at(b)
			if c != null and map.ox_carts.serves(c, hill.id, "stone"):
				return true
	return false


# ---------------------------------------------------------------------------
# The goal
# ---------------------------------------------------------------------------

func _show(q: Settlement) -> void:
	var s1 := _step1_done(q)
	_helped = _helped or _helpers(q) >= HELPERS
	var s2 := s1 and _step2_done(q)
	var s3 := _step3_done(q)
	var s4 := _scheduled(q)
	var n := q.villagers.villager_count()
	var beds := mini(q.villagers.housing(), maxi(n, 1))
	var lines: Array = [
		["Bring a carpenter to the quarry", s1],
		["Bring more people %d/%d" % [HELPERS if _helped else _helpers(q), HELPERS], _helped],
		["Beds at the quarry %d/%d" % [beds if not s2 else maxi(n, 1), maxi(n, 1)], s2],
		["Build ox carriers", s3],
		["Send the ox to the hill with stone", s4]]
	var sm := _has_mason(q)
	if _mason_gone(q):
		sm = true
	else:
		lines.insert(1, ["Bring the mason from the swamp village", sm])
	story.hud.goal(KEY, TITLE, lines)
	if s4:
		_done = true
		story.hud.goal_done(KEY)
		return
	_tell(q)


## Says what the goal is about (TELL), once.
func _tell(q: Settlement) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if _next_since < 0.0:
		_next_since = now
	if _told or now - _next_since < TOLD_AFTER:
		return
	var day := level.day_night.time_of_day
	var talk: LevelTalk = story.talk
	if day < TOLD_DAY.x or day > TOLD_DAY.y or talk.busy() or level.in_cutscene or _alarm():
		return
	var controls := level.world_input as MapControls
	if controls and (controls.map == null or controls.map.road_tool or (controls.zone_ring and controls.zone_ring.is_open())):
		return
	var who: RoadHome.Voice = story._soldier_near()
	var folk := who == null
	if folk:
		who = story._villager_near(q)
	if folk and who == null and _hill():
		who = story._villager_near(_hill())
	if who == null:
		return
	_told = true
	for line: String in TELL:
		if story._there(who):
			await talk.say(who, line)
	talk.end()
	if folk:
		who.queue_free()
