extends Node
## The freed Quarry's own steps on Splintered Bog (the user, 2026-12-22, word
## for word: "The freed quary should get it's own steps: 1. bring a carpenter
## from your hill village 2. provide housing for the new villagers at the
## quary (a small group should come over from your previous settlement and
## hide in the quary tunnels during the night) 3. build ox carrier 4.
## transport stone"). Its own goal in the HUD, beside the hill's:
##   1. The lord selected, a right click on one of the hill's carpenters: they
##      follow him; at the Quarry they stay, its carpenter. Never the hill's
##      last one (they say why).
##   2. Then, by day, a small group of the hill's helpers walks over (never
##      more than the hill can spare), the first to arrive its mason. The old
##      hut is badly damaged (the beasts that held the place): mended with
##      reed, or a new hut, gives the beds. Who has no bed sleeps in the
##      tunnels behind the cut, out of sight: no beast finds them there.
##   3. Ox carriers at the Quarry (OxCarts).
##   4. Stone into the hill's store from then on, STONE of it.
## A few words are said once, as the goal comes up (as opening.gd's NEXT), by
## day, never over the build ring or an alarm.
## Made by opening.gd; ticks by itself (the hill's goal may be done before).
## The people walking over in place of the six who used to be there (our
## reading of the user's words, the main session's): WALK_OVER false brings
## those six back and the first two steps are done at once.

const WALK_OVER := true
const KEY := "quarry_steps"
const TITLE := "Put the quarry to work"
## The group: the carpenter and so many helpers (a hut's beds, BEDS.hut).
const HELPERS := 5
## The hill keeps at least so many helpers (who carry for its sites).
const HILL_KEEP := 2
const STONE := 20
## They set out between these hours only (well before dark: about a minute's walk).
const WALK_DAY := Vector2(0.3, 0.6)
const WALK_PACE := 1.15
## Following the lord: behind him so far, at this pace (he rides).
const FOLLOW_BEHIND := 2.2
const FOLLOW_PACE := 2.4
const FOLLOW_AGAIN := 1.2
## At the Quarry: within this of its fire (or its middle) they stay.
const ARRIVE := 9.0
const TOLD_AFTER := 5.0
const TOLD_DAY := Vector2(0.28, 0.66)
const LESSON := "lead_carpenter"
## What is said once as the goal comes up, for all its steps (the user,
## 2026-12-22: talks come with a new group of steps, "not inbetween as you
## often build them in parallel").
const TELL := ["The quarry is ours!", "Take a carpenter there from the hill.",
	"Others will follow. They need beds.",
	"There's reed in the bog beside it.", "An ox could haul the stone up."]
const LAST_ONE := ["I'm the hill's only carpenter.", "Who'd build here then?"]
const COMING := "Right behind you, my lord."
const TO_QUARRY := "Off to the quarry."
const TO_TUNNEL := "Off to sleep in the tunnels."
const IN_TUNNEL := "Asleep in the tunnels."
const BARK_HOLD := 2.2
const BARK_PER_CHAR := 0.05

var story: Node # (opening.gd)
var level: Chapter1
var map: Land
var _on := false
var _done := false
var _broke_hut := false
## The Quarry joined by its step (take): its people walk over from the hill.
var _walk := false
var _pointed: Villagers.Worker
var _follower: Villagers.Worker
var _sent_to := Vector2.INF
var _walkers := {} # Worker -> true (on their way over)
var _arrived := 0
var _lost := 0
var _hid := {} # Worker of the Quarry -> in the tunnels (or on the way)
var _stone_got := 0
var _stone_last := -1
var _told := false
var _next_since := -1.0 # (the goal up since, s)
var _teaching := false
var _tick := 0.0


func setup(p_story: Node) -> void:
	story = p_story
	level = story.level
	map = story.map
	var controls := level.world_input as MapControls
	if controls:
		controls.story_lead = lead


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
	if story == null or _done:
		return
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.25
	var q := _quarry()
	if q == null:
		return
	_on = true
	_follow()
	_walk_over(q)
	_tunnels(q)
	_show(q)


# ---------------------------------------------------------------------------
# 1. The carpenter
# ---------------------------------------------------------------------------

func _carpenters(t: Settlement) -> int:
	var c: Dictionary = t.villagers.craft_counts().get("carpenter", {})
	return int(c.get("masters", 0)) + int(c.get("apprentices", 0))


func _step1_done(q: Settlement) -> bool:
	return _carpenters(q) > 0


## A right click on villager `w` with the lord selected (MapControls.story_lead):
## one of the hill's carpenters comes along (or says why not); the one
## following lets go. `do` false: only whether it would.
func lead(w: Villagers.Worker, do: bool) -> bool:
	var q := _quarry()
	var hill := _hill()
	if not _on or q == null or hill == null or w == null or w.folk != hill.villagers or w.craft != "carpenter" \
			or _step1_done(q):
		return false
	if not do:
		return true
	if w == _follower:
		_let_go()
		return true
	if _carpenters(hill) - (1 if _follower else 0) <= 1:
		_say_bark(w, LAST_ONE)
		return true
	if _follower:
		_let_go()
	_follower = w
	_sent_to = Vector2.INF
	w.story_line = "Coming along to the quarry."
	_say_bark(w, [COMING])
	ClickGuide.learn(LESSON)
	_release_lesson()
	return true


func _let_go() -> void:
	var w := _follower
	_follower = null
	if w and w.folk and w.folk.has_worker(w):
		w.folk.story_release(w.folk._workers.find(w))


## The follower walks after the lord; at the Quarry they stay.
func _follow() -> void:
	var w := _follower
	if w == null:
		_lesson()
		return
	var vg := w.folk
	if vg == null or not vg.has_worker(w):
		_follower = null
		return
	var q := _quarry()
	if w.pos.distance_to(_arrive_at(q)) < ARRIVE:
		_follower = null
		_move(w, "carpenter")
		return
	var me: Vector2 = story._me()
	var i := vg._workers.find(w)
	var behind := w.pos - me
	behind = behind.normalized() if behind.length() > 0.1 else Vector2.DOWN
	var to := map.player_paths.walkable_position(me + behind * FOLLOW_BEHIND)
	if w.pos.distance_to(me) < FOLLOW_BEHIND + 0.6 and w.state == Villagers.St.STORY:
		return
	if _sent_to.is_finite() and _sent_to.distance_to(to) < FOLLOW_AGAIN and w.state == Villagers.St.TO_STORY:
		return
	if vg.story_send(i, to, me, false, false):
		w.story_pace = FOLLOW_PACE
		w.story_line = "Coming along to the quarry."
		_sent_to = to


func _arrive_at(q: Settlement) -> Vector2:
	return q.fire_pos if q.fire_pos.is_finite() else q.center


## `w` leaves the hill and lives at the Quarry from now on (as `craft`: their
## own; a carpenter there its master).
func _move(w: Villagers.Worker, craft: String) -> void:
	var q := _quarry()
	var hill: Villagers = w.folk
	var person := w.name
	var at := w.pos
	hill._leave(w)
	q.villagers.join(person, craft, Villagers.RANK_MASTER, at)


func _lesson() -> void:
	var q := _quarry()
	var hill := _hill()
	if q == null or hill == null or _step1_done(q) or ClickGuide.learned(LESSON) or not level.player.selected:
		_release_lesson()
		return
	var best: Villagers.Worker = null
	var me: Vector2 = story._me()
	var vg := hill.villagers
	if _carpenters(hill) <= 1:
		_release_lesson()
		return
	for i in vg.villager_count():
		var w := vg.worker(i)
		if w.craft == "carpenter" and w.sprite.visible and w.pos.distance_to(me) < 30.0 \
				and (best == null or w.pos.distance_to(me) < best.pos.distance_to(me)):
			best = w
	if best == null:
		_release_lesson()
		return
	if not _teaching:
		if not story.guide.take(LESSON):
			return
		_teaching = true
	if best != _pointed:
		_pointed = best
		story.guide.point("[RMB] Come along to the quarry", best.sprite, 1.9)


func _release_lesson() -> void:
	if _teaching:
		_teaching = false
		_pointed = null
		story.guide.release(LESSON)


# ---------------------------------------------------------------------------
# 2. The people, their beds, the tunnels
# ---------------------------------------------------------------------------

## By day, once the carpenter is there: the hill's spare helpers set out,
## the group no bigger than HELPERS; each stays as they get there.
func _walk_over(q: Settlement) -> void:
	for w: Villagers.Worker in _walkers.keys():
		var vg: Villagers = w.folk
		if vg == null or not vg.has_worker(w):
			_walkers.erase(w)
			_lost += 1
			continue
		if w.pos.distance_to(_arrive_at(q)) < ARRIVE or w.state == Villagers.St.STORY:
			_walkers.erase(w)
			_arrived += 1
			_move(w, "mason" if not _has_mason(q) else "")
		elif w.state != Villagers.St.TO_STORY: # (called off: on again)
			_send(vg, w, q)
	if not _walk or not _step1_done(q) or _arrived + _walkers.size() + _lost >= HELPERS:
		return
	var day := level.day_night.time_of_day
	var hill := _hill()
	if hill == null or day < WALK_DAY.x or day > WALK_DAY.y or _alarm():
		return
	var vg := hill.villagers
	var spare := _spare(vg)
	while not spare.is_empty() and _arrived + _walkers.size() + _lost < HELPERS:
		var w: Villagers.Worker = spare.pop_front()
		if _send(vg, w, q):
			_walkers[w] = true


func _send(vg: Villagers, w: Villagers.Worker, q: Settlement) -> bool:
	var to := map.player_paths.walkable_position(_arrive_at(q) + Vector2(randf_range(-2.0, 2.0), randf_range(-2.0, 2.0)))
	if not vg.story_send(vg._workers.find(w), to, _arrive_at(q), false, false):
		return false
	w.story_pace = WALK_PACE
	w.story_line = TO_QUARRY
	return true


## The hill's helpers who can go: well, out, not on an errand; all but HILL_KEEP.
func _spare(vg: Villagers) -> Array:
	var all: Array = []
	var helpers := 0
	for i in vg.villager_count():
		var w := vg.worker(i)
		if w.job != Villagers.Job.HELPER or w.craft != "":
			continue
		helpers += 1
		if w.sprite.visible and w.health >= Villagers.MAX_HEALTH * 0.7 and w.cart == null \
				and w.state not in [Villagers.St.DOWN, Villagers.St.CARRIED, Villagers.St.TO_STORY, Villagers.St.STORY] \
				and not _walkers.has(w):
			all.append(w)
	var me := _arrive_at(_quarry())
	all.sort_custom(func(a: Villagers.Worker, b: Villagers.Worker) -> bool: return a.pos.distance_to(me) < b.pos.distance_to(me))
	return all.slice(0, maxi(mini(all.size(), helpers - HILL_KEEP - _walkers.size()), 0))


func _has_mason(q: Settlement) -> bool:
	var c: Dictionary = q.villagers.craft_counts().get("mason", {})
	return int(c.get("masters", 0)) + int(c.get("apprentices", 0)) > 0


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
	return _step1_done(q) and _walkers.is_empty() and _arrived + _lost >= HELPERS and q.villagers.housing() >= n


# ---------------------------------------------------------------------------
# 3, 4. The ox, the stone
# ---------------------------------------------------------------------------

func _step3_done(q: Settlement) -> bool:
	return q.buildings().any(func(b: PlacedBuilding) -> bool: return b.def_id == "ox_station")


## Stone that comes into the hill's store once the ox carriers stand (what
## is spent there does not count against it).
func _count_stone() -> void:
	var hill := _hill()
	if hill == null or hill.storage == null:
		return
	var now := hill.storage.available("stone")
	if _stone_last >= 0 and now > _stone_last:
		_stone_got += now - _stone_last
	_stone_last = now


# ---------------------------------------------------------------------------
# The goal
# ---------------------------------------------------------------------------

func _show(q: Settlement) -> void:
	var s1 := _step1_done(q)
	var s2 := s1 and _step2_done(q)
	var s3 := _step3_done(q)
	if s3:
		_count_stone()
	var s4 := s3 and _stone_got >= STONE
	# (All who live there and are still to come: the carpenter and the group.)
	var n := q.villagers.villager_count() + _walkers.size() + maxi(HELPERS - _arrived - _walkers.size() - _lost, 0) \
		+ (0 if s1 else 1) if _walk else q.villagers.villager_count()
	var beds := mini(q.villagers.housing(), maxi(n, 1))
	var lines: Array = [
		["Bring a carpenter from the hill", s1],
		["Beds at the quarry %d/%d" % [beds if not s2 else maxi(n, 1), maxi(n, 1)], s2],
		["Build ox carriers", s3],
		["Bring stone to the hill %d/%d" % [mini(_stone_got, STONE), STONE], s4]]
	story.hud.goal(KEY, TITLE, lines)
	var next := ""
	for k: Array in [["carpenter", s1], ["beds", s2], ["ox", s3], ["stone", s4]]:
		if not k[1]:
			next = k[0]
			break
	if next == "":
		_done = true
		_release_lesson()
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


## `w` says `lines` in a bark, one after the other.
func _say_bark(w: Villagers.Worker, lines: Array) -> void:
	var talk: LevelTalk = story.talk
	if talk.busy():
		return
	var who: RoadHome.Voice = story._voice(w.name, 1.05, Color("4a3a24"))
	who.figure = w.sprite
	for line: String in lines:
		talk.bark(who, line, BARK_HOLD + BARK_PER_CHAR * line.length())
		await get_tree().create_timer(BARK_HOLD + BARK_PER_CHAR * line.length()).timeout
	if is_instance_valid(who):
		who.queue_free()
