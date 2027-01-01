class_name Guests
extends Node3D
## Guests at the fire (the user, 2026-12-25; the catalogue:
## docs/guests_drawing_board.md): someone comes down the road toward evening,
## sits down at the village's fire, has a word for the lord or none, looks
## round, stays or goes. Free play only (Sandbox.guests_on): no part of the
## campaign.
##
## This is the coming and going: who is on the map (Party, Figure), their
## walks, the fire by night, the talk (right click with the lord selected: he
## rides over and they talk), who comes when, a rival troop by night. Who they
## are and what comes of an answer: GuestDeeds. Every word: texts/guests.txt
## (GuestLines), read as the map starts.
##
## A guest comes every GAP evenings, never two of the same before most others
## were there. What follows from one (an apprentice's return, a debt paid) is
## a date in `later` and comes on top. Nobody appears out of nothing: they come
## in and leave where nobody sees it, and walk all the way.
##
## Dev: --guest=<id>[:<moment or answer>...]: that one comes at once; the
## console's `guest` (which also reads the text file anew), `guests`.

## Days from one guest to the next, and the first one's day (0: the start's).
const GAP := Vector2i(3, 4)
const FIRST_DAY := 1
## They set out for the village about now (time of day), so that they reach the
## fire as it gets dark.
const SET_OUT := Vector2(0.52, 0.58)
## The hour the day begins and ends for them; when they lie down and get up;
## when those who go set out.
const DAY_FROM := 0.30
const DAY_TO := 0.66
const LIE_FROM := 0.86
const LIE_TO := 0.24
const LEAVE_AT := 0.29
## How far from the fire they come onto the map and leave it (m).
const COME_FROM := Vector2(38.0, 75.0)
const SPEED := 1.35
const RUN := 2.7
const HEALTH := 24.0
const WALK_FPS := 8.0
## Their seats: this far from the fire, that far apart; those not let in sit
## further out.
const SEAT := 2.7
const SEAT_GAP := 0.85
const EDGE_SEAT := 5.6
## The lord this near talks.
const NEAR := 2.5
## Somebody in the village sees them come this far off.
const SEEN_AT := 28.0
## Their stops as they look round the village: how long at each (s).
const LOOK_TIME := 7.0
const EVERY := 0.25
const LORD_WORDS := "[RMB] Talk"

## Something was said by a guest or to one (for tests).
signal said(who: String, text: String)

enum Stage { COMING, HERE, LEAVING, GONE }


## One of them on foot.
class Figure:
	## Their name, and the one the text file knows them by.
	var name := ""
	var tag := ""
	var sprite: Sprite3D
	var load: Sprite3D
	var bar: Sprite3D
	var zz: Sprite3D
	var voice: RoadHome.Voice
	var sheet: Texture2D
	var lying: Texture2D
	var pos := Vector2.ZERO
	var path := PackedVector2Array()
	var path_i := 0
	var anim := 0.0
	var speed := SPEED
	var wait := 0.0
	var seat := Vector2.INF
	var health := HEALTH
	var alive := true
	var child := false
	var old := false
	## Already the village's, or off the map.
	var gone := false
	var craft := ""
	## Someone who knows them holds this (GuestDeeds): the kind of soldier.
	var arm := ""
	## ... and on how many nights he fought.
	var nights := 0
	## A soldier with his weapon on him (Spearmen.arm_look; {}: anyone else).
	var kit := {}


class Party:
	var id := ""
	## The [guest] of the text file they speak from.
	var section := ""
	var people: Array[Figure] = []
	var stage := Stage.COMING
	## What the first of them has to say ("": nothing just now).
	var word := ""
	## What the text's {braces} stand for.
	var data := {}
	var came := 0.0
	## When they go (days, `now`).
	var leave_at := INF
	## The way out.
	var exit := Vector2.INF
	## Out at the light's edge, not at the fire.
	var edge := false
	## Which side of the fire is theirs (its angle), chosen as they get there.
	var mid := INF
	var chosen := false
	## Looking round: what is left to see [want, where, whether it is good].
	var looks: Array = []
	var look_t := 0.0
	var looking := false
	## Villagers who go with them, and those asked over for the talk.
	var going: Array = []
	var called: Array = []
	var seen := false
	## What happened with them (GuestDeeds).
	var flags := {}
	## Done once the talk is over.
	var after: Array[Callable] = []

	func lead() -> Figure:
		for f in people:
			if f.alive and not f.gone:
				return f
		return null

	func living() -> Array[Figure]:
		return people.filter(func(f: Figure) -> bool: return f.alive and not f.gone)


var level: Chapter1
var map: Land
var lines: GuestLines
var deeds: GuestDeeds
var parties: Array[Party] = []
## Dates to keep: {at (days), id, data}.
var later: Array[Dictionary] = []
## Days since the map began (the time of day in it).
var now := 0.0
var rng := RandomNumberGenerator.new()
## The day the next one comes; how often each was here.
var next_day := FIRST_DAY
var been := {}
## Villagers with a word for the lord: worker -> {section, key, data, on}.
var words := {}
## Dev: answers to give by themselves, in order (tests).
var auto_answers: Array = []
var _day := 0
var _tod := -1.0
var _tick := 0.0
var _emotes: EmoteBubbles
var _prompts: WorldPrompts
var _voices := {}
var _talking := false
## Whom the lord rides to: a Party or a Worker, his walk's number, the wait
## until it is planned again.
var _meeting: Object
var _orders := 0
var _replan := 0.0
var _shouts: Array[Dictionary] = []
var _marks: Array[Dictionary] = []
var _child_sheets := {}
var _raids: Array[Dictionary] = []
## Soldiers who go again one morning: {at, man} (the deserter).
var soldier_dates: Array[Dictionary] = []


func setup(p_level: Chapter1) -> void:
	level = p_level
	map = level.map
	lines = GuestLines.load_file()
	deeds = GuestDeeds.new()
	deeds.setup(self)
	_emotes = EmoteBubbles.add_to(level)
	_prompts = WorldPrompts.new()
	_prompts.setup(level)
	level.add_child(_prompts)
	level.world_input.talk_to = _talk_at
	var prey: Callable = map.monsters().prey
	map.monsters().prey = func() -> Dictionary:
		var p: Dictionary = prey.call()
		p.merge(people())
		return p
	map.monsters().stung.connect(hurt)
	map.generated.connect(func(_s: Dictionary) -> void: reset())
	reset()
	_commands()
	if level.args.has("guest"):
		var say: PackedStringArray = String(level.args.guest).split(":", false)
		auto_answers = Array(say.slice(1))
		(func() -> void: call_in(say[0])).call_deferred()


## A new map: nobody here, nothing promised.
func reset() -> void:
	for p in parties:
		for f in p.people:
			_drop(f)
	parties.clear()
	later.clear()
	words.clear()
	been.clear()
	_shouts.clear()
	_raids.clear()
	soldier_dates.clear()
	for m in _marks:
		_prompts.remove(m.key)
	_marks.clear()
	_meeting = null
	_day = 0
	_tod = -1.0
	next_day = FIRST_DAY
	rng.seed = map.settings.world_seed + 3105
	var vg := village()
	if not vg.died.is_connected(deeds.on_death):
		vg.died.connect(deeds.on_death)
	deeds.reset()


func village() -> Villagers:
	return map.villagers()


func fire() -> Vector2:
	var f := map.fire_position()
	return Vector2(f.x, f.z)


func tod() -> float:
	return level.day_night.time_of_day if level.day_night else 0.4


## The next morning they set out, `days` mornings on.
func morning(days := 0) -> float:
	var t := floorf(now) + LEAVE_AT
	return (t if t > now + 0.02 else t + 1.0) + days


## That evening's talking hour, `days` on (0: today's).
func evening(days := 0) -> float:
	return floorf(now) + DAY_TO + days


func by_night() -> bool:
	return tod() >= DAY_TO or tod() < DAY_FROM


# ---------------------------------------------------------------------------
# Who comes when
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if map == null or level.day_night == null:
		return
	_clock()
	var lost: bool = level.defeat != null and level.defeat.lost
	for p: Party in parties.duplicate():
		if lost and not (_talking and _meeting == p):
			leave(p) # (nobody lives here any more)
		_party(p, delta)
	_ride_over(delta)
	_tick += delta
	if _tick < EVERY:
		return
	_tick = 0.0
	if lost: # (none sets out for an empty village)
		return
	_calendar()
	deeds.tick()
	_raid_tick()
	_soldiers()
	_show_words()
	_say_shouts()
	for m: Dictionary in _marks.duplicate():
		if now > float(m.until):
			_prompts.remove(m.key)
			_marks.erase(m)


func _clock() -> void:
	var t := tod()
	if _tod >= 0.0 and t < _tod - 0.5:
		_day += 1
	_tod = t
	now = _day + t


func _calendar() -> void:
	for d: Dictionary in later.duplicate():
		if now >= float(d.at) and not _talking:
			later.erase(d)
			come(d.id, d.data)
	if _day < next_day or tod() < SET_OUT.x or tod() > SET_OUT.y:
		return
	next_day = _day + rng.randi_range(GAP.x, GAP.y)
	# (Someone who follows from an earlier one is on the way: that is this
	# evening's guest.)
	if parties.any(func(p: Party) -> bool: return p.stage == Stage.COMING):
		return
	var id := deeds.choose()
	if id != "":
		come(id)


## Someone comes in `days` (at the hour guests set out).
func come_later(days: int, id: String, data := {}) -> void:
	later.append({"at": floorf(now) + days + rng.randf_range(SET_OUT.x, SET_OUT.y), "id": id, "data": data})


## `id` sets out for the village now, from out of sight. Null if they can't.
func come(id: String, data := {}) -> Party:
	var from := _way_in()
	if not from.is_finite():
		return null
	var p := Party.new()
	p.id = id
	p.section = id
	p.exit = from
	p.data = data.duplicate()
	been[id] = int(been.get(id, 0)) + 1
	if not deeds.make(p):
		return null
	var paths := map.player_paths
	var to := (fire() - from).normalized()
	for k in p.people.size():
		var f := p.people[k]
		var back := -to * (0.75 * k) + to.orthogonal() * (0.35 if k % 2 else -0.35)
		f.pos = paths.walkable_position(from + back)
		_set_out(f, _seat(p, k))
		_place(f)
	parties.append(p)
	return p


## Dev: `id` comes at once, from close by if `near`.
func call_in(id: String, near := false) -> String:
	lines = GuestLines.load_file()
	if not deeds.knows(id):
		return "Nobody of that name. One of: " + ", ".join(deeds.ids())
	deeds.forced = true
	var p := come(id)
	deeds.forced = false
	if p == null:
		return "%s can't come: %s." % [id, deeds.why_not(id)]
	if near:
		for k in p.people.size():
			var f := p.people[k]
			f.pos = map.player_paths.walkable_position(fire() + (p.exit - fire()).limit_length(12.0 + k))
			_set_out(f, f.seat)
			_place(f)
	return "%s: on the way." % ", ".join(p.people.map(func(f: Figure) -> String: return f.name))


## Out of sight on a road that leads here, far enough: where they come from.
func _way_in() -> Vector2:
	var gen := map.generator
	var paths := map.player_paths
	var fog := map.fog_of_war()
	var c := fire()
	var good: Array[Vector2] = []
	var seen: Array[Vector2] = []
	for e: int in gen.roads:
		for p: Vector2 in [gen.road_nodes[gen.road_edge_a[e]], gen.road_nodes[gen.road_edge_b[e]]]:
			var d := p.distance_to(c)
			if d < COME_FROM.x or d > COME_FROM.y or paths.walkable_position(p).distance_to(p) > 1.5:
				continue
			(seen if fog != null and fog.seen(p) else good).append(p)
	for list: Array[Vector2] in [good, seen]:
		for k in 12:
			if list.is_empty():
				break
			var p: Vector2 = list[rng.randi() % list.size()]
			if _reaches(p, c):
				return p
			list.erase(p)
	# (No road out there: over open ground.)
	for r: float in [48.0, 40.0, 32.0, 24.0]:
		var turn := rng.randf() * TAU
		for k in 24:
			var p := paths.walkable_position(c + Vector2.from_angle(turn + k * TAU / 24.0) * r)
			if p.distance_to(c) > r * 0.7 and (fog == null or not fog.seen(p) or r < 30.0) and _reaches(p, c):
				return p
	return Vector2.INF


func _reaches(from: Vector2, to: Vector2) -> bool:
	var way := map.player_paths.path(from, map.player_paths.walkable_position(to + (from - to).normalized() * SEAT))
	if way.is_empty():
		return false
	if way.size() == 1 and from.distance_to(to) > 14.0:
		return false # (a straight line over everything: no way found)
	return way[way.size() - 1].distance_to(to) < SEAT + 2.0


# ---------------------------------------------------------------------------
# What they do
# ---------------------------------------------------------------------------

func _party(p: Party, delta: float) -> void:
	if p.living().is_empty():
		parties.erase(p)
		for f in p.people:
			_drop(f)
		p.stage = Stage.GONE
		deeds.over(p)
		return
	match p.stage:
		Stage.COMING:
			var far := INF
			for f in p.living():
				_walk(f, delta)
				far = minf(far, f.pos.distance_to(fire()))
			if not p.seen and far < SEEN_AT:
				p.seen = true
				deeds.in_sight(p)
			if not p.chosen and far < 9.0:
				p.chosen = true
				seat_all(p)
			var lead := p.lead()
			if lead != null and lead.path_i >= lead.path.size():
				p.stage = Stage.HERE
				p.came = now
				deeds.arrived(p)
		Stage.HERE:
			var talked := _talking and _meeting == p
			for k in p.people.size():
				var f := p.people[k]
				if p.flags.has("busy"):
					pass # (a deed moves them: the fist fight)
				elif f.alive and not f.gone and not talked:
					_stay(p, f, k, delta)
				elif f.alive and not f.gone:
					_wake(f)
					_stand(f)
			if not talked:
				if not p.looks.is_empty() and not by_night():
					_look_round(p, delta)
				deeds.party_tick(p)
				if now >= p.leave_at and p.stage == Stage.HERE:
					leave(p)
		Stage.LEAVING:
			for f in p.living():
				if _talking and _meeting == p:
					continue
				if not _walk(f, delta):
					_drop(f)
					f.gone = true
				elif p.flags.has("falls_at") and f.pos.distance_to(fire()) > float(p.flags.falls_at):
					fall(f)
	for f in p.living():
		_place(f)


## At the fire by night (sitting, then lying down), about it by day.
func _stay(p: Party, f: Figure, k: int, delta: float) -> void:
	if _walk(f, delta):
		_wake(f)
		return
	var t := tod()
	if by_night():
		if f.pos.distance_to(f.seat) > 0.6:
			_set_out(f, f.seat)
			return
		var asleep := (t >= LIE_FROM or t < LIE_TO) and not p.flags.has("awake")
		if asleep:
			_lie(f)
		else:
			_wake(f)
			_stand(f)
			if f.kit.is_empty() and village().sheet_rows() > Villagers.ROW_PUT:
				f.sprite.frame = Villagers.ROW_PUT * Villagers.FRAMES + 1
		_face(f, (f.pos - fire()) if asleep else (fire() - f.pos))
		return
	_wake(f)
	_stand(f)
	if p.looking and k == 0:
		return
	f.wait -= delta
	if f.wait <= 0.0:
		f.wait = rng.randf_range(4.0, 9.0) if f.child else rng.randf_range(9.0, 20.0)
		var c := fire()
		var r := rng.randf_range(2.2, 7.0 if f.child else 4.5)
		_set_out(f, map.player_paths.walkable_position(c + Vector2.from_angle(rng.randf() * TAU) * r))


## The skilled ones by day: from one thing they care about to the next, a word
## to themselves at each.
func _look_round(p: Party, delta: float) -> void:
	var f := p.lead()
	if f == null:
		return
	var l: Array = p.looks[0]
	if not p.looking:
		p.looking = true
		p.look_t = -1.0
		_set_out(f, map.player_paths.walkable_position(l[1]))
		return
	if f.path_i < f.path.size():
		return
	if p.look_t < 0.0:
		p.look_t = LOOK_TIME
		_face(f, (l[1] as Vector2) - f.pos)
		var key := ("good " if l[2] else "bad ") + String(l[0])
		bark(f.voice, deeds.section_for(p, key), key, p.data)
	p.look_t -= delta
	if p.look_t <= 0.0:
		p.looks.pop_front()
		p.looking = false


## Off they go, the way they came - with whoever goes along.
func leave(p: Party, run := false) -> void:
	if p.stage == Stage.LEAVING or p.stage == Stage.GONE:
		return
	deeds.leaving(p)
	for w: Object in p.going:
		if village().has_worker(w):
			p.people.append(walk_off(w))
	p.going.clear()
	p.stage = Stage.LEAVING
	p.looking = false
	for f in p.living():
		_wake(f)
		f.speed = RUN if run else SPEED
		_set_out(f, p.exit)


## A villager is no longer one: their figure, walking where they stood.
func walk_off(w: Villagers.Worker) -> Figure:
	var vg := village()
	var at := w.pos
	var f := figure(w.name, w.sheets.get("", null) if not w.sheets.is_empty() else null)
	f.craft = w.craft
	words.erase(w)
	vg.send_off(w)
	f.pos = map.player_paths.walkable_position(at)
	_place(f)
	return f


## A soldier leaves the lord's men: his figure, standing where he stood.
func soldier_figure(man: Spearmen.Spearman) -> Figure:
	var f := armed_figure(man.name, man.arm)
	f.nights = man.nights
	f.health = maxf(HEALTH * man.health / man.max_health, 1.0)
	f.pos = man.pos
	map.spearmen().send_off(man)
	_place(f)
	return f


## Some of the lord's men are their own again, and by the fire with a word for
## him (GuestDeeds: the band's pay). Null: no way for them to leave by.
func muster(men: Array, id: String, word_: String, data := {}) -> Party:
	var out := _way_in()
	if not out.is_finite():
		return null
	var p := Party.new()
	p.id = id
	p.section = id
	p.exit = out
	p.stage = Stage.HERE
	p.came = now
	p.word = word_
	p.data = data.duplicate()
	for man: Spearmen.Spearman in men:
		p.people.append(soldier_figure(man))
	p.data["name"] = p.people[0].name
	parties.append(p)
	seat_all(p)
	return p


## The deserter's morning: he goes, and says so if the lord catches up.
func _soldiers() -> void:
	for d: Dictionary in soldier_dates.duplicate():
		if now < float(d.at) or _talking:
			continue
		soldier_dates.erase(d)
		var man: Spearmen.Spearman = d.man
		if map.spearmen().index_of(man) < 0 or man.down:
			continue
		var p := Party.new()
		p.id = "gone"
		p.section = "deserter"
		p.exit = _way_in()
		if not p.exit.is_finite():
			continue
		p.stage = Stage.HERE
		p.people.append(soldier_figure(man))
		parties.append(p)
		leave(p)
		p.word = "tired"


## Somebody of the village says it that day at `at` (time of day), or the next.
func dates_shout(at: float, key: String, section := "village", data := {}) -> void:
	deeds.dates.append({"at": floorf(now) + at + (0.0 if tod() < at else 1.0), "what": "shout", "w": null,
		"data": {"key": key, "data": data, "section": section}})


## They are the village's from now on, where they stand: `f` as a helper, a
## master of `craft`, a child or an elder. The Worker.
func join(f: Figure, craft := "") -> Villagers.Worker:
	var vg := village()
	var i := vg.join_idler(f.name, f.pos, f.old, f.sheet) if f.child or f.old \
		else vg.join(f.name, craft, Villagers.RANK_MASTER if craft != "" else "", f.pos)
	var w := vg.worker(i)
	if w == null:
		return null
	_drop(f)
	f.gone = true
	level.audio.play("plop_high")
	return w


## `n` of `res` for the village, set down by the fire where `at` stands.
func give(res: String, n: int, at := Vector2.INF) -> void:
	var p := at if at.is_finite() else fire() + Vector2(1.6, 1.2)
	level.storage.deposit(res, n, map.player_paths.walkable_position(p), null, false, "Guests")


func take(res: String, n: int) -> int:
	var k := mini(n, level.storage.available(res))
	village().pay({res: k}, fire(), "Guests")
	return k


func has(res: String, n: int) -> bool:
	return level.storage.available(res) >= n


## A tag over a spot somebody told of, for `days`.
func mark(at: Vector2, key: String, data: Dictionary, days := 2.0) -> void:
	var v := lines.pick("village", key)
	if v.lines.is_empty():
		return
	var name_of := "guest spot %d" % _marks.size()
	_prompts.put(name_of, String(v.lines[0][1]).format(data), Vector3(at.x, map.generator.walk_at(at), at.y), 1.6)
	_marks.append({"key": name_of, "until": now + days, "at": at})


# ---------------------------------------------------------------------------
# Their figures
# ---------------------------------------------------------------------------

## A figure in `sheet` (null: plain villager's clothes).
func figure(person: String, sheet: Texture2D = null) -> Figure:
	var vg := village()
	var f := Figure.new()
	f.name = person
	f.tag = person
	f.sheet = sheet if sheet != null else vg.folk_sheet(Color("8a7e68"), Color("4a3426"))
	f.sprite = _sprite(f.sheet, vg.sheet_rows())
	add_child(f.sprite)
	f.zz = Villagers.sleep_mark()
	f.zz.visible = false
	f.sprite.add_child(f.zz)
	f.bar = Villagers.health_bar()
	f.bar.visible = false
	add_child(f.bar)
	f.voice = RoadHome.Voice.new()
	f.voice.name = "Guest" + person.validate_node_name()
	f.voice.process_priority = -10
	f.voice.figure = f.sprite
	f.voice.set_meta("voice", 0.85 + float(absi(person.hash()) % 40) / 100.0)
	level.add_child(f.voice)
	return f


## A soldier who is nobody's yet, his weapon of `arm` on him.
func armed_figure(person: String, arm: String) -> Figure:
	var f := figure(person)
	f.arm = arm
	f.kit = map.spearmen().arm_look(arm)
	f.sheet = f.kit.sheet
	f.sprite.texture = f.sheet
	f.sprite.vframes = f.kit.rows
	f.sprite.offset = f.kit.offset
	f.sprite.modulate = Villagers.SPEC_LIGHT
	_stand(f)
	return f


## He is one of the lord's men from now on, as any other, where he stands.
func enlist(f: Figure) -> Spearmen.Spearman:
	var sp := map.spearmen()
	sp.enlist(f.name, f.pos, level.player, f.arm if f.arm != "" else "spear")
	var man := sp.man(sp.count() - 1)
	man.came_armed = true
	man.nights = f.nights
	man.health = man.max_health * clampf(f.health / HEALTH, 0.05, 1.0)
	_drop(f)
	f.gone = true
	level.audio.play("plop_high")
	return man


func _sprite(tex: Texture2D, rows: int) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = tex
	s.hframes = Villagers.FRAMES
	s.vframes = rows
	s.pixel_size = CameraController.SPRITE_PIXEL
	s.centered = false
	s.offset = Vector2(-tex.get_width() / float(Villagers.FRAMES) * 0.5, 0)
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = true
	s.double_sided = true
	Villagers.lit(s)
	s.add_child(Villagers.blob_shadow(0.7))
	return s


## Something carried on the head: it tells who they are.
func load_up(f: Figure, res: String) -> void:
	if f.load != null:
		f.load.queue_free()
		f.load = null
	if res == "":
		return
	f.load = level.storage.item_sprite(res)
	if f.load.get_parent():
		f.load.reparent(f.sprite, false)
	else:
		f.sprite.add_child(f.load)


## `sheet` two pixels shorter: a child's.
func child_sheet(sheet: Texture2D) -> Texture2D:
	if _child_sheets.has(sheet):
		return _child_sheets[sheet]
	var src := sheet.get_image()
	var img := src.duplicate() as Image
	var rows := village().sheet_rows()
	var h := src.get_height() / rows
	for r in rows - 1: # (the last: lying)
		for cut: int in [h - 4, h - 6]: # (a row of the legs, one of the tunic)
			var part := img.get_region(Rect2i(0, r * h, src.get_width(), cut))
			img.fill_rect(Rect2i(0, r * h, src.get_width(), 1), Color(0, 0, 0, 0))
			img.blit_rect(part, Rect2i(Vector2i.ZERO, part.get_size()), Vector2i(0, r * h + 1))
	var out := ImageTexture.create_from_image(img)
	_child_sheets[sheet] = out
	return out


## Where the k-th of them sits.
func _seat(p: Party, k: int) -> Vector2:
	if p.mid == INF:
		p.mid = _free_side(p)
	var at := map.player_paths.walkable_position(_seat_at(p, k, p.mid))
	p.people[k].seat = at
	return at


func _seat_at(p: Party, k: int, mid: float) -> Vector2:
	var r := EDGE_SEAT if p.edge else SEAT + 0.8 * float(k / 6)
	var i := k % 6
	var row := mini(p.people.size() - k + i, 6)
	return fire() + Vector2.from_angle(mid + (i - (row - 1) * 0.5) * SEAT_GAP / r) * r


## The side of the fire (its angle) with room for all of them: clear of the
## people and goods there, in front of the fire as the eye sees it rather than
## behind it.
func _free_side(p: Party) -> float:
	var c := fire()
	var taken := PackedVector2Array([level.player.map_position()])
	var men := map.spearmen()
	for i in men.count():
		taken.append(men.man(i).pos)
	var vg := village()
	for i in vg.villager_count():
		if vg.worker(i).sprite.visible:
			taken.append(vg.worker(i).pos)
	for o in parties:
		if o != p:
			for f in o.living():
				taken.append(f.seat if f.seat.is_finite() else f.pos)
	for pile in level.storage.pile_spots():
		taken.append(pile)
	var eye := Vector2(level.rig.camera.global_basis.z.x, level.rig.camera.global_basis.z.z).normalized()
	var best := 0.0
	var best_cost := INF
	for a in 32:
		var mid := a * TAU / 32.0
		var cost := -0.8 * Vector2.from_angle(mid).dot(eye)
		for k in p.people.size():
			var at := _seat_at(p, k, mid)
			cost += minf(map.player_paths.walkable_position(at).distance_to(at), 2.0) * 3.0
			# (Behind trees nobody finds them.)
			for deep: float in [0.5, 2.5, 4.5]:
				var id := map.generator.cell_at(at + eye * deep)
				if id >= 0 and map.generator.cells[id].terrain in [Cell.Terrain.FOREST, Cell.Terrain.LUSH_FOREST]:
					cost += 0.3
			for x in taken:
				# (One before or behind the other hides him: nearer that way.)
				var off := x - at
				var deep := off.dot(eye) * 0.55
				cost += maxf(1.5 - Vector2(deep, off.dot(eye.orthogonal())).length(), 0.0) * 2.0
		if p.edge: # (the way they came)
			cost += 2.0 * (1.0 - Vector2.from_angle(mid).dot((p.exit - c).normalized()))
		if cost < best_cost:
			best_cost = cost
			best = mid
	return best


## Everyone to their seats anew (`edge` changed).
func seat_all(p: Party) -> void:
	p.mid = INF
	for k in p.people.size():
		var f := p.people[k]
		if f.alive and not f.gone:
			_set_out(f, _seat(p, k))


func _set_out(f: Figure, to: Vector2) -> void:
	var way := map.player_paths.path(f.pos, map.player_paths.walkable_position(to))
	f.path = way
	f.path_i = 1 if way.size() > 1 and way[0].distance_to(f.pos) < 0.5 else 0


## False once there.
func _walk(f: Figure, delta: float) -> bool:
	if f.path_i >= f.path.size():
		return false
	var step := f.speed * delta * map.overlay.walk_factor(f.pos)
	while f.path_i < f.path.size():
		var to := f.path[f.path_i] - f.pos
		if to.length() > step:
			f.pos += to.normalized() * step
			_face(f, to)
			break
		f.pos = f.path[f.path_i]
		step -= to.length()
		f.path_i += 1
	f.anim += delta * WALK_FPS * minf(f.speed / 1.1, 1.75)
	f.sprite.frame = int(f.kit.get("walk", 0)) * Villagers.FRAMES + int(f.anim) % Villagers.FRAMES
	return true


func _stand(f: Figure) -> void:
	f.sprite.frame = int(f.kit.get("walk", 0)) * Villagers.FRAMES


func _is_lying(f: Figure) -> bool:
	if not f.kit.is_empty():
		return f.sprite.frame / Villagers.FRAMES == int(f.kit.lie)
	return f.sprite.texture == f.lying and f.lying != null


func _lie(f: Figure) -> void:
	if not f.kit.is_empty():
		f.sprite.frame = int(f.kit.lie) * Villagers.FRAMES
		return
	if f.lying == null:
		f.lying = _lying(f.sheet)
	if f.sprite.texture == f.lying:
		return
	f.sprite.frame = 0
	f.sprite.hframes = 1
	f.sprite.vframes = 1
	f.sprite.texture = f.lying
	f.sprite.offset = Vector2(-f.lying.get_width() * 0.5, 0)


func _wake(f: Figure) -> void:
	if not f.kit.is_empty():
		if _is_lying(f):
			_stand(f)
		return
	if f.sprite.texture == f.sheet:
		return
	f.sprite.texture = f.sheet
	f.sprite.hframes = Villagers.FRAMES
	f.sprite.vframes = village().sheet_rows()
	f.sprite.frame = 0
	f.sprite.offset = Vector2(-f.sheet.get_width() / float(Villagers.FRAMES) * 0.5, 0)


## Their standing figure on its side.
func _lying(sheet: Texture2D) -> Texture2D:
	var img := sheet.get_image().get_region(Rect2i(0, 0, sheet.get_width() / Villagers.FRAMES,
		sheet.get_height() / village().sheet_rows()))
	img = img.get_region(img.get_used_rect())
	img.rotate_90(COUNTERCLOCKWISE)
	return ImageTexture.create_from_image(img)


func _face(f: Figure, dir: Vector2) -> void:
	var cam := level.rig.camera
	if cam == null or dir.length() < 0.05:
		return
	var b := cam.global_basis
	var sx := dir.x * b.x.x + dir.y * b.x.z
	if absf(sx) > 0.05:
		f.sprite.flip_h = sx < 0.0


func _place(f: Figure) -> void:
	f.sprite.position = Vector3(f.pos.x, map.generator.walk_at(f.pos) + 0.03, f.pos.y)
	var fog := map.fog_of_war()
	f.sprite.visible = fog == null or fog.seen(f.pos)
	var cam := level.rig.camera
	var lying := _is_lying(f)
	if f.load != null:
		f.load.visible = not lying
		if cam:
			f.load.position = CameraController.upright(cam) * (LevelTalk.head_height(f.sprite) - 0.16) + cam.global_basis.z * 0.05
	Villagers.place_sleep_mark(f.zz, lying, Vector2(4.0, f.kit.get("lie_h", 5.0)), f.sprite.flip_h, float(absi(f.name.hash()) % 100) * 0.01, cam)
	f.bar.visible = cam != null and f.health < HEALTH and f.sprite.visible
	if f.bar.visible:
		f.bar.texture = Villagers.health_bar_texture(f.health, HEALTH)
		f.bar.position = f.sprite.position + CameraController.upright(cam) * LevelTalk.head_height(f.sprite)


func _drop(f: Figure) -> void:
	if f.voice and is_instance_valid(f.voice):
		_emotes.hold(f.voice, false)
		_prompts.remove("guest " + f.name)
		f.voice.figure = null
		f.voice.queue_free()
	f.voice = null
	if f.sprite:
		f.sprite.queue_free()
		f.bar.queue_free()
	f.sprite = null
	f.bar = null
	f.load = null
	f.zz = null


# ---------------------------------------------------------------------------
# Beasts
# ---------------------------------------------------------------------------

## Out there for the beasts as everyone is (Monsters.prey).
func people() -> Dictionary:
	var out := {}
	for p in parties:
		for f in p.living():
			out[f] = f.pos
	return out


func hurt(target: Object, damage: float) -> void:
	if not target is Figure or not (target as Figure).alive or (target as Figure).gone:
		return
	var f := target as Figure
	f.health -= damage
	village().damaged.emit(f.pos)
	if f.health <= 0.0:
		fall(f)


## Dead where they are; the body stays, as everyone's.
func fall(f: Figure) -> void:
	f.alive = false
	_wake(f)
	_lie(f)
	_place(f)
	f.zz.visible = false
	f.sprite.set_meta("who", f.name)
	map.spearmen().fx.lay(f.sprite)
	f.sprite.visible = false
	f.bar.visible = false
	for p in parties:
		if p.people.has(f):
			deeds.fell(p, f)


# ---------------------------------------------------------------------------
# Talk
# ---------------------------------------------------------------------------

func talk() -> LevelTalk:
	return (level.get_node("RecruitComplaints") as RecruitComplaints)._talk()


## A villager has something to say to the lord: `key` of the text's `section`.
func word(w: Villagers.Worker, section: String, key: String, data := {}) -> void:
	words[w] = {"section": section, "key": key, "data": data}


## Right click (`do`) or the cursor over somebody with a word for him.
func _talk_at(pos: Vector2, do: bool) -> bool:
	var who: Array = []
	var figs: Array[Sprite3D] = []
	for p in parties:
		if p.word == "" or p.stage == Stage.COMING:
			continue
		for f in p.living():
			if f.sprite.visible:
				who.append(p)
				figs.append(f.sprite)
	for w: Villagers.Worker in words:
		if village().has_worker(w) and w.sprite.visible:
			who.append(w)
			figs.append(w.sprite)
	var i := UnitPicking.nearest(pos, figs, level.rig.camera, MapControls.PICK_SLACK)
	if i < 0:
		return false
	if do and not _talking:
		_meeting = who[i]
		_go_to_them()
	return true


func _where(o: Object) -> Vector2:
	if o is Party:
		var f := (o as Party).lead()
		return f.pos if f else Vector2.INF
	return (o as Villagers.Worker).pos


func _go_to_them() -> void:
	var at := _where(_meeting)
	var me := level.player.map_position()
	var side := (me - at).normalized() if me.distance_to(at) > 0.2 else Vector2(0, 1)
	if me.distance_to(at) > NEAR:
		level.player.walk_to(map.player_paths.walkable_position(at + side * (NEAR - 0.9)))
	_orders = level.player.walk_orders
	_replan = 0.6


## On his way to them: there, they talk; sent elsewhere, he does not.
func _ride_over(delta: float) -> void:
	if _meeting == null or _talking:
		return
	var there := (_meeting is Party and parties.has(_meeting) and (_meeting as Party).word != "") \
		or (_meeting is Villagers.Worker and words.has(_meeting) and village().has_worker(_meeting))
	if not there or level.player.walk_orders != _orders:
		_meeting = null
		return
	if level.player.map_position().distance_to(_where(_meeting)) <= NEAR + 0.4:
		converse(_meeting)
		return
	_replan -= delta
	if _replan <= 0.0:
		_go_to_them()


## The talk with a party or a villager, from their word to its end.
func converse(o: Object) -> void:
	if _talking:
		return
	_talking = true
	_meeting = o
	var t := talk()
	await t.take_floor()
	var p := o as Party
	if p == null:
		# (A villager's word, as a party of nobody.)
		var w := o as Villagers.Worker
		if not words.has(w):
			t.end()
			_talking = false
			_meeting = null
			return
		var said: Dictionary = words[w]
		p = Party.new()
		p.id = said.section
		p.section = said.section
		p.word = said.key
		p.data = said.data
		p.flags["worker"] = w
		words.erase(w)
		_emotes.hold(_voice(w), false)
		_hold_still(w, level.player.map_position())
	await _call_over(p)
	var key := deeds.opening(p, p.word)
	p.word = ""
	while key != "":
		var next := await _moment(p, key)
		key = deeds.answer(p, next) if next != "" else deeds.follow(p, key)
	t.end()
	for w: Object in p.called:
		var i := village().index_of_worker(w)
		if i >= 0:
			village().story_release(i)
	p.called.clear()
	_talking = false
	_meeting = null
	if p.flags.has("worker"):
		var i := village().index_of_worker(p.flags.worker)
		if i >= 0:
			village().story_release(i)
	var todo := p.after.duplicate()
	p.after.clear()
	for c: Callable in todo:
		c.call()


func _hold_still(w: Villagers.Worker, face: Vector2) -> void:
	village().story_send(village().index_of_worker(w), w.pos, face, true, false)


## The villagers it is about (p.called) come and stand with them first.
func _call_over(p: Party) -> void:
	var f := p.lead()
	if p.called.is_empty() or f == null:
		return
	var vg := village()
	for k in p.called.size():
		var i := vg.index_of_worker(p.called[k])
		var at := map.player_paths.walkable_position(f.pos + Vector2.from_angle(0.7 + k) * 1.3)
		if i >= 0:
			vg.story_send(i, at, f.pos, false, false)
	var t := 0.0
	while t < 9.0:
		await get_tree().create_timer(0.1, false).timeout
		t += 0.1
		if p.called.all(func(w: Object) -> bool:
				var i := vg.index_of_worker(w)
				return i < 0 or vg.story_state(i) == 2):
			break


## One moment of the text said to its end; the answer's moment ("": none).
func _moment(p: Party, key: String) -> String:
	var t := talk()
	var all := lines.versions(deeds.section_for(p, key), key)
	if all.is_empty():
		return ""
	p.flags["version"] = rng.randi() % all.size()
	var v: Dictionary = all[p.flags.version]
	var answers := deeds.answers(p, v.answers)
	var can := answers.filter(func(a: Array) -> bool: return deeds.can(p, a[1]))
	for k in v.lines.size():
		var l: Array = v.lines[k]
		var who := _speaker(p, l[0])
		if who == null:
			continue
		var text := String(l[1]).format(p.data)
		if k == v.lines.size() - 1 and can.size() > 1:
			var i := await t.ask(who, text, PackedStringArray(can.map(func(a: Array) -> String: return String(a[0]).format(p.data))))
			if not auto_answers.is_empty():
				i = maxi(can.map(func(a: Array) -> String: return a[1]).find(auto_answers.pop_front()), 0)
			said.emit(String(who.name), text + "  > " + String(can[i][0]).format(p.data))
			deeds.picked(p, can[i])
			return can[i][1]
		said.emit(String(who.name), text)
		await t.say(who, text)
	return can[0][1] if can.size() == 1 else ""


## Who says it: "" the first of them, one of them by the text's name, a
## villager by what the text's {word} stands for.
func _speaker(p: Party, who: String) -> Node3D:
	if who == "" and p.flags.has("worker"):
		return _voice(p.flags.worker)
	for f in p.living():
		if f.tag == who or f.name == String(p.data.get(who, "")):
			return f.voice
	var name_of := String(p.data.get(who, who))
	var vg := village()
	for i in vg.villager_count():
		var w := vg.worker(i)
		if w.name == name_of and w.sprite.visible:
			return _voice(w)
	var lead := p.lead()
	return lead.voice if lead else null


## A villager's speaker.
func _voice(w: Villagers.Worker) -> RoadHome.Voice:
	for x: Object in _voices.keys():
		if not is_instance_valid(_voices[x]) or not village().has_worker(x):
			if is_instance_valid(_voices[x]):
				_voices[x].queue_free()
			_voices.erase(x)
	if not _voices.has(w):
		var v := RoadHome.Voice.new()
		v.name = "Folk" + w.name.validate_node_name()
		v.process_priority = -10
		v.figure = w.sprite
		v.set_meta("voice", 0.95 + float(absi(w.name.hash()) % 20) / 100.0)
		level.add_child(v)
		v.global_position = w.sprite.global_position
		_voices[w] = v
	return _voices[w]


## "!" over those with a word, "[RMB] Talk" under the cursor.
func _show_words() -> void:
	for p in parties:
		var lead := p.lead()
		if lead == null:
			continue
		var on := p.word != "" and p.stage != Stage.COMING and not (_talking and _meeting == p)
		_emotes.hold(lead.voice, on and lead.sprite.visible)
		if on:
			_prompts.put("guest " + lead.name, LORD_WORDS, lead.voice, 1.7, true)
		else:
			_prompts.remove("guest " + lead.name)
	for w: Villagers.Worker in words.keys():
		if not village().has_worker(w):
			words.erase(w)
			continue
		var out: bool = w.sprite.visible and w.state != Villagers.St.DOWN
		_emotes.hold(_voice(w), out)
		_prompts.put("guest " + w.name, LORD_WORDS, _voice(w), 1.7, true)
	for w: Object in _voices:
		if not words.has(w) and is_instance_valid(_voices[w]):
			_emotes.hold(_voices[w], false)
			_prompts.remove("guest " + (w as Villagers.Worker).name)


## Said in passing by a guest, if they are in view and nothing else is said.
func bark(who: Node3D, section: String, key: String, data := {}) -> bool:
	var v := lines.pick(section, key, rng)
	var t := talk()
	var fig: Sprite3D = who.sprite() if who and who.has_method("sprite") else null
	if v.lines.is_empty() or fig == null or not fig.visible or t.busy() or t.shouting() \
			or not (level.get_node("RecruitComplaints") as RecruitComplaints)._in_view(fig):
		return false
	var line := String(v.lines[0][1]).format(data)
	said.emit(String(who.name), "(%s) " % key + line)
	t.bark(who, line, RoadHome.BARK_HOLD + RoadHome.BARK_PER_CHAR * line.length())
	return true


## One of the village says it, as soon as one of them is in view (for `secs`).
func shout(key: String, data := {}, secs := 25.0, section := "village") -> void:
	_shouts.append({"key": key, "data": data, "section": section, "until": PauseMenu.play_time() + secs})


func _say_shouts() -> void:
	if _shouts.is_empty():
		return
	var s := _shouts[0]
	if PauseMenu.play_time() > float(s.until):
		_shouts.pop_front()
		return
	var vg := village()
	var n := vg.villager_count()
	var from := rng.randi() % maxi(n, 1)
	for k in n:
		var w := vg.worker((from + k) % n)
		if w.sprite.visible and w.state not in [Villagers.St.DOWN, Villagers.St.CARRIED] and not words.has(w):
			if bark(_voice(w), s.section, s.key, s.data):
				_shouts.pop_front()
				return


# ---------------------------------------------------------------------------
# A rival troop by night (the scout's)
# ---------------------------------------------------------------------------

## They come tonight (or `days` on): `n` soldiers, or men with `names` and
## `arms` of their own, for `loot` (good -> how many) they hold to be theirs.
func raid_later(n: int, days := 1, arms := [], names := [], loot := {}) -> void:
	_raids.append({"at": floorf(now) + days + 0.76, "n": n, "band": null, "from": Vector2.INF, "home": 0.0,
		"arms": arms, "names": names, "loot": loot, "came": false})


func raiding() -> bool:
	return _raids.any(func(r: Dictionary) -> bool: return r.band != null)


## They come down the road, go for the village, and are gone by morning.
func _raid_tick() -> void:
	var ol := level.outlaws
	for r: Dictionary in _raids.duplicate():
		if r.band == null:
			if now < float(r.at):
				continue
			var from := _way_in()
			if not from.is_finite():
				_raids.erase(r)
				continue
			r.from = from
			r.home = morning() - 0.06
			var ahead := (fire() - from).normalized()
			r.band = ol.spawn_troop(int(r.n) if (r.arms as Array).is_empty() else 0, 0, from, ahead)
			for k in (r.arms as Array).size():
				var o := ol.reinforce(r.band, r.arms[k], from + ahead.orthogonal() * (k - 1.0) * 1.3, ahead)
				o.name = r.names[k]
			for o: Outlaws.Outlaw in (r.band as Outlaws.Band).men:
				o.home = map.player_paths.walkable_position(fire() + (from - fire()).normalized() * 9.0)
			shout("war", {}, 40.0)
			continue
		var band: Outlaws.Band = r.band
		var up: Array = band.men.filter(func(o: Outlaws.Outlaw) -> bool:
			return o.state not in [Outlaws.St.DOWN, Outlaws.St.GONE])
		if up.is_empty():
			_raids.erase(r)
			deeds.raid_beaten(r)
			continue
		if now < float(r.home):
			if not band.alarm and up.any(func(o: Outlaws.Outlaw) -> bool: return o.pos.distance_to(fire()) < 26.0):
				ol.alarm(band)
				r.came = true
			continue
		# Morning: off the way they came, with what they came for.
		if r.came and not (r.loot as Dictionary).is_empty():
			var got := 0
			for res: String in r.loot:
				got += take(res, int(r.loot[res]))
			r.loot = {}
			if got > 0:
				dates_shout(0.30, "robbed")
		band.alarm = false
		for o: Outlaws.Outlaw in up:
			if o.home != r.from:
				o.home = r.from
				o.let_be.assign(map.village().buildings)
				o.target = null
				o.state = Outlaws.St.GUARD
				o.goal = Vector2.INF
			elif o.pos.distance_to(r.from) < 1.5:
				ol.remove(o)


# ---------------------------------------------------------------------------
# Dev
# ---------------------------------------------------------------------------

func _commands() -> void:
	var con := get_node_or_null("/root/Console") as DevConsole
	if con == null:
		return
	con.add_command("guest", func(a: PackedStringArray) -> String:
		if a.is_empty():
			return "One of: " + ", ".join(deeds.ids())
		return call_in(a[0].to_lower(), true),
		"A guest comes to the fire at once (the text file is read anew first).", "guest <who>",
		func(i: int, _a: PackedStringArray) -> PackedStringArray:
			return deeds.ids() if i == 0 else PackedStringArray(), self)
	con.add_command("guests", func(_a: PackedStringArray) -> String: return describe(),
		"Who is here, who is still to come, and when.", "guests", Callable(), self)


func describe() -> String:
	var out := PackedStringArray(["Day %d, %.2f. The next one: day %d." % [_day, tod(), next_day]])
	for p in parties:
		out.append("%s (%s): %s%s, leaves %.2f" % [", ".join(p.people.map(func(f: Figure) -> String: return f.name)), p.id,
			Stage.keys()[p.stage].to_lower(), ", word: " + p.word if p.word != "" else "", p.leave_at])
	for d in later:
		out.append("later: %s, day %.1f" % [d.id, d.at])
	for r in _raids:
		out.append("a troop of %d, day %.1f" % [r.n, r.at])
	return "\n".join(out)
