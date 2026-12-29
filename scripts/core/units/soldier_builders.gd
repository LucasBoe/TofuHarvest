class_name SoldierBuilders
extends Node
## The player's soldiers put up what they were told to (the user, 2026-12-27:
## "extra campfires everywhere by everyone, even soldiers", "soldiers can
## build their own training camps"): a building of Buildings.SOLDIERS_BUILD
## placed while soldiers are selected (MapControls._place_click) is theirs.
##   campfire       theirs alone (Construction.keep): they fell what stands
##                  in the way, gather its wood off the trees round it - the
##                  stock is not touched - and build it in
##   training camp  the village's helpers bring the goods as to any site, the
##                  soldiers (and a carpenter, if there is one) build it in
## A man sent elsewhere, knocked down or dead leaves the crew, what he was at
## stays for the others; a fight only interrupts him (Spearmen.work). With
## nobody left the village takes the site over (Construction.let_go). Done,
## each goes back to what he guarded.

const TAG := "crew"
const GATHER_TIME := 1.8
const FELL_TIME := 2.6
const HAMMER_TIME := 2.4
const PUFF_EVERY := 0.6
## How near a tree he stands, and how far off the site trees are looked for
## (none: deadwood off the ground, DEADWOOD m round it).
const AT_TREE := 0.8
const TREE_SEARCH := 16.0
const DEADWOOD := Vector2(4.0, 8.0)
## With nothing to do yet he looks again after this long (s).
const LOOK_AGAIN := 0.5


class Hand:
	var man: Spearmen.Spearman
	## Whom he guarded as he was told to build (another: he was sent away).
	var charge: Object
	## What he is at: "" (looking round), "way", "fell", "fetch", "pile",
	## "hammer".
	var doing := ""
	var res := ""
	var stand := Vector2.ZERO
	var tree := Vector2.INF
	var pile: Construction.Pile
	var wait := 0.0
	var puff := 0.0


class Crew:
	var site: Construction.Site
	var builders: Construction
	var at := Vector2.ZERO
	var hands: Array[Hand] = []
	## The trees round the site, nearest first, and the next to go to.
	var trees: Array[Vector2] = []
	var next_tree := 0


var map: Land
var _crews: Array[Crew] = []
var _rng := RandomNumberGenerator.new()


func setup(p_map: Land) -> void:
	map = p_map
	_rng.randomize()
	map.spearmen().task_done.connect(_on_task_done)
	map.generated.connect(func(_s: Dictionary) -> void: _crews.clear())


## Lays a building out with `plan` (it starts a site of `builders`) and sets
## `men` (Spearmen.Spearman) to build it.
func order(men: Array, builders: Construction, plan: Callable) -> void:
	var laid: Array[PlacedBuilding] = []
	var note := func(b: PlacedBuilding) -> void: laid.append(b)
	builders.site_started.connect(note)
	plan.call()
	builders.site_started.disconnect(note)
	if laid.is_empty():
		return
	var site := builders._site_of(laid[0])
	if site == null: # (a story's own crew has it: kept)
		return
	var c := Crew.new()
	c.builders = builders
	c.site = site
	c.at = Vector2(laid[0].node.global_position.x, laid[0].node.global_position.z)
	if Buildings.builder_of(laid[0].def_id) == Buildings.ANYONE:
		var fell := site.fell.duplicate()
		builders.keep(laid[0])
		site.fell.assign(fell)
		c.trees = map.find_props("tree", c.at, TREE_SEARCH)
		c.trees = c.trees.filter(func(t: Vector2) -> bool: return not fell.has(t))
		c.trees.sort_custom(func(a: Vector2, b: Vector2) -> bool:
			return a.distance_squared_to(c.at) < b.distance_squared_to(c.at))
	for m: Spearmen.Spearman in men:
		if m.down or m.ride.is_valid() or m.perch != null:
			continue
		_quit(m)
		var h := Hand.new()
		h.man = m
		h.charge = m.charge
		m.firm = false # (told again from here on: _away)
		c.hands.append(h)
	if c.hands.is_empty():
		if site.kept:
			builders.let_go(site)
		return
	_crews.append(c)
	for h in c.hands:
		_next(c, h)


## Is this man building?
func busy(m: Spearmen.Spearman) -> bool:
	return _crews.any(func(c: Crew) -> bool: return c.hands.any(func(h: Hand) -> bool: return h.man == m))


func _process(delta: float) -> void:
	for c: Crew in _crews.duplicate():
		if not c.builders.alive(c.site):
			for h in c.hands:
				# (The last blow falls yet; everyone else stops.)
				if h.doing != "" and h.doing != "hammer":
					_stop(h)
			_crews.erase(c)
			continue
		for h: Hand in c.hands.duplicate():
			if _away(h):
				_leave(c, h)
			elif h.doing == "":
				h.wait -= delta
				if h.wait <= 0.0:
					_next(c, h)
			elif h.doing == "hammer" and h.man.state == Spearmen.St.TASK:
				h.puff -= delta
				if h.puff <= 0.0:
					h.puff += PUFF_EVERY
					c.builders.hammer_puff(h.pile.at)
		if c.hands.is_empty():
			_crews.erase(c)
			if c.site.kept:
				c.builders.let_go(c.site)


## Gone, down, sent elsewhere, or taken off his work (aboard a boat).
func _away(h: Hand) -> bool:
	var m := h.man
	return map.spearmen().index_of(m) < 0 or m.down or m.firm or m.charge != h.charge \
		or m.ride.is_valid() or m.haul != null or (h.doing != "" and m.task.is_empty())


## Off any other crew of his (told to build something else).
func _quit(m: Spearmen.Spearman) -> void:
	for c in _crews:
		for h: Hand in c.hands.duplicate():
			if h.man == m:
				_leave(c, h)


func _leave(c: Crew, h: Hand) -> void:
	c.hands.erase(h)
	match h.doing:
		"fell":
			c.builders.release(c.site, "fell", h.tree)
		"fetch":
			c.builders.release(c.site, h.res)
		"pile":
			c.builders.release_build(c.site, h.pile)
	_stop(h)


func _stop(h: Hand) -> void:
	h.doing = ""
	var i := map.spearmen().index_of(h.man)
	if i >= 0 and h.man.task_tag == TAG and not h.man.task.is_empty():
		map.spearmen().work(i, [])


func _work(h: Hand, doing: String, steps: Array) -> void:
	h.doing = doing
	map.spearmen().work(map.spearmen().index_of(h.man), steps, TAG)


## The man's next piece of work: a tree to fell, a unit lying there to build
## in, one more to gather (a crew's own site) - else he waits by the site.
func _next(c: Crew, h: Hand) -> void:
	h.doing = ""
	h.wait = LOOK_AGAIN
	var s := c.site
	if not c.builders.alive(s):
		return
	var from := h.man.pos
	if s.kept and not s.fell.is_empty():
		var best := 0
		for i in s.fell.size():
			if s.fell[i].distance_to(from) < s.fell[best].distance_to(from):
				best = i
		h.tree = s.fell[best]
		s.fell.remove_at(best)
		s.felling += 1
		_work(h, "fell", Spearmen.build_steps(_beside(h.tree, c.at), h.tree, FELL_TIME))
		return
	if s.kept and s.felling == 0:
		h.res = c.builders.take_unit(s)
		if h.res != "":
			_fetch(c, h)
			return
	var job := c.builders.take_build(from, s)
	if not job.is_empty():
		h.pile = job[1]
		_work(h, "pile", [["walk", h.pile.stand]])
	elif from.distance_to(s.door) > 4.0:
		_work(h, "way", [["walk", s.door]])


## A branch off the next tree round the site, to the site's next spot.
func _fetch(c: Crew, h: Hand) -> void:
	var face := c.at + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(DEADWOOD.x, DEADWOOD.y)
	var at := map.player_paths.walkable_position(face)
	if not c.trees.is_empty():
		face = c.trees[c.next_tree % c.trees.size()]
		c.next_tree += 1
		at = _beside(face, c.at)
	h.stand = map.player_paths.walkable_position(c.builders.take_spot(c.site))
	_work(h, "fetch", Spearmen.gather_steps(at, face, h.stand, GATHER_TIME, h.res, c.at))


func _beside(tree: Vector2, site: Vector2) -> Vector2:
	return map.player_paths.walkable_position(tree + (site - tree).normalized() * AT_TREE)


func _on_task_done(index: int, tag: String) -> void:
	if tag != TAG:
		return
	var m := map.spearmen().man(index)
	for c in _crews:
		for h in c.hands:
			if h.man == m:
				_done(c, h)
				return


func _done(c: Crew, h: Hand) -> void:
	var was := h.doing
	h.doing = ""
	if not c.builders.alive(c.site):
		return
	match was:
		"fell":
			c.builders.fell_done(c.site, h.tree)
		"fetch":
			var d := c.at - h.stand
			c.builders.deliver(c.site, h.res, h.stand, h.stand + (d.normalized() * 0.3 if d.length() > 0.01 else Vector2.ZERO))
		"pile":
			# (It goes in as the hammering starts: the site rises over it.)
			c.builders.built(c.site, h.pile, HAMMER_TIME)
			h.puff = PUFF_EVERY * 0.5
			_work(h, "hammer", [["act", HAMMER_TIME, Spearmen.BUILD_FRAMES, Spearmen.BUILD_FPS, h.pile.at, "hammer"]])
			return
	_next(c, h)
