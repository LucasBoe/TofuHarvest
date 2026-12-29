class_name BridgeSite
extends Node3D
## A burned bridge going up again over its river (Chapter I: Smiths), from
## both banks (the user's pick from three rendered looks, 2026-12-27; before,
## only a plank pile on the village's bank was ever built, whatever flags
## stood on the other). The site itself (Construction, "bridge") keeps its
## ground on the village's bank; what is seen of it is here:
##   ordered   a pair of tall posts at each end (the story's flags beside
##             them until the first load: `begun`)
##   wood      every second load is hauled over the water to the far bank
##             (_land): it lies on both
##   built     quarter by quarter, one bank and the other in turn: a
##             trestle with two beams out to it, then its three long boards;
##             they meet in the middle
## Once it stands the roads' own bridge takes its place (Land.rebuild_bridge).
## The site's node is moved to the river's middle, unseen: its name, a click
## on it and the workers' eyes go there. The burned remains come down with
## the first wood worked in (Land.burned_down).

## The first load came (or the site was called off): the story's flags come
## down.
signal begun

## The new wood's tint, lighter than the old roads' boards; its frame's.
const FRESH := Color(1.55, 1.5, 1.35)
const FRAME_SHADE := 0.78
## Half the bridge's width at its posts (m), the posts' thickness, how far
## the ends' posts and the trestles' stand over the boards.
const HALF := 0.72
const POST := 0.14
const END_POST := 0.95
const TRESTLE_POST := 0.35
## Quarters of the span, each a frame and its boards.
const STEPS := 8
## The name's height over the boards (SiteLabels.LIFT over the node).
const NAME_UP := 1.2
## The loads: this far from the bridge's end (m), row behind row, to both
## sides of the road; hauled over the water in HAUL seconds, HOP high.
const PILE_BACK := 0.5
const PILE_ROW := 0.55
const PILE_SIDE := 1.35
const HAUL := 1.4
const HOP := 0.5

var _map: Land
var _work: Construction
var _building: PlacedBuilding
var _site: Construction.Site
## The ends of the boards: near (the village's bank) and far.
var _near := Vector3.ZERO
var _far := Vector3.ZERO
var _shown := -1
var _mesh: MeshInstance3D
## Which bank each load lies on (Construction.Pile -> true: the far one).
var _over := {}


## Shows the bridge at `at` going up as `b`'s site (just started) is built.
static func raise(map: Land, work: Construction, b: PlacedBuilding, at: Vector2) -> BridgeSite:
	var span := map.burned_span(at)
	var site := work._site_of(b)
	if span.is_empty() or site == null:
		return null
	var s := BridgeSite.new()
	s.name = "BridgeSite"
	s._map = map
	s._work = work
	s._building = b
	s._site = site
	s._near = span[0]
	s._far = span[1]
	var yard := Vector2(b.node.global_position.x, b.node.global_position.z)
	if yard.distance_to(_flat(s._near)) > yard.distance_to(_flat(s._far)):
		s._near = span[1]
		s._far = span[0]
	map.add_child(s)
	return s


func _ready() -> void:
	_mesh = MeshInstance3D.new()
	_mesh.name = "Wood"
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF # (as RoadBoards)
	add_child(_mesh)
	_take_over()
	_work.site_finished.connect(_on_done)
	_work.site_cancelled.connect(_on_cancelled)
	_show(0)


## The site's node over the river's middle, unseen, its box round the
## bridge; its flag gone, its spots and loads by the bridge's ends.
func _take_over() -> void:
	var node := _building.node
	var k := node.scale.x
	var down := SiteLabels.LIFT - NAME_UP
	var d := _way()
	node.visible = false
	node.global_position = _at(0.5) - Vector3.UP * down
	node.rotation = Vector3(0.0, atan2(-d.y, d.x), 0.0)
	var l := _near.distance_to(_far)
	_building.local_box = AABB(Vector3(-l * 0.5, down - 0.2, -HALF) / k, Vector3(l, 1.0, HALF * 2.0) / k)
	_work.drop_flag(_site)
	var spots := PackedVector2Array()
	for i in 4:
		spots.append(_flat(_near) + _pile_off(i, -d) * 0.8)
	_site.spots = spots
	_site.landed = _land
	_site.pick = _pick


func _process(_delta: float) -> void:
	# (Each piece once its hammering is done: Site.shown runs up with it.)
	var n := clampi(floori(_site.shown * STEPS + 0.01), 0, STEPS)
	if n != _shown:
		_show(n)


## Load `p`, just set down: to its place, every second one over the water.
func _land(p: Construction.Pile) -> void:
	var i := _site.delivered - 1
	if i == 0:
		begun.emit()
	var far := i % 2 == 1
	if far:
		_over[p] = true
	var d := _way()
	var at := _flat(_far if far else _near) + _pile_off(i / 2, d if far else -d)
	p.at = at
	if p.icon == null:
		return
	var from := p.icon.global_position
	var to := Vector3(at.x, _map.generator.surface_at(at) + 0.02, at.y)
	var icon := p.icon
	icon.create_tween().tween_method(func(t: float) -> void:
		icon.global_position = from.lerp(to, t) + Vector3.UP * sin(t * PI) * HOP,
		0.0, 1.0, HAUL if far else HAUL * 0.3).set_trans(Tween.TRANS_SINE)


## Where load `k` of a bank lies from the bridge's end there, `out` away
## from the river.
func _pile_off(k: int, out: Vector2) -> Vector2:
	return out * (PILE_BACK + (k / 2) * PILE_ROW) + out.orthogonal() * (PILE_SIDE if k % 2 == 0 else -PILE_SIDE)


## The load to work in next (its index in the site's piles): of the bank
## whose turn it is, else any.
func _pick() -> int:
	var far := (_site.built + _site.taken.size()) % 2 == 1
	for i in _site.piles.size():
		if _over.has(_site.piles[i]) == far:
			return i
	return 0


func _on_done(b: PlacedBuilding) -> void:
	if b == _building:
		queue_free()


func _on_cancelled(b: PlacedBuilding) -> void:
	if b == _building:
		_map.burned_down(true)
		begun.emit()
		queue_free()


# --- the wood -----------------------------------------------------------

## The bridge with its first `n` pieces of STEPS.
func _show(n: int) -> void:
	if n > 0 and _shown <= 0:
		_map.burned_down(false)
	_shown = n
	var b := BuildingGen._B.new()
	b.rng.seed = 7
	_posts(b, 0.0, END_POST)
	_posts(b, 1.0, END_POST)
	for k in n:
		var far := k % 2 == 1
		var out := 0.25 * (k / 4) # (its bank's end of the quarter, and the river's)
		var tip := out + 0.25
		if far:
			out = 1.0 - out
			tip = 1.0 - tip
		if k % 4 < 2:
			_rest(b, out)
			_rest(b, tip)
			if k < 4:
				_posts(b, tip, TRESTLE_POST)
			for s: float in [-0.6, 0.6]:
				_beam(b, minf(out, tip), maxf(out, tip), s * HALF)
		else:
			for c in RoadBoards.BRIDGE_BOARDS:
				_board(b, minf(out, tip), maxf(out, tip), c)
	_mesh.mesh = b.commit(RoadBoards._material())


## The boards' underside at share f of the way over.
func _at(f: float) -> Vector3:
	return _near.lerp(_far, f)


static func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


## The way over (map plane), from the near bank.
func _way() -> Vector2:
	return (_flat(_far) - _flat(_near)).normalized()


static func _tint(b: BuildingGen._B, shade: float) -> void:
	b.tint = FRESH * shade
	b.tint.a = 1.0


## A post in the ground (or the river's bed) on both sides, `up` over the
## boards.
func _posts(b: BuildingGen._B, f: float, up: float) -> void:
	_tint(b, FRAME_SHADE)
	var side := _way().orthogonal()
	var c := _at(f)
	for s: float in [-1.0, 1.0]:
		var q := _flat(c) + side * (HALF + 0.08) * s
		var foot := _map.generator.surface_at(q) - 0.25
		RoadBoards._block(b, Vector3(q.x, foot, q.y), side, Vector3(POST, c.y + up - foot, POST))


## A log across the way, under the boards' ends.
func _rest(b: BuildingGen._B, f: float) -> void:
	_tint(b, FRAME_SHADE)
	RoadBoards._block(b, _at(f) - Vector3.UP * POST, _way().orthogonal(), Vector3(POST, POST, HALF * 2.0 + 0.2))


## A beam along the way, `off` from its middle, under the boards.
func _beam(b: BuildingGen._B, f0: float, f1: float, off: float) -> void:
	_tint(b, FRAME_SHADE)
	var side := _way().orthogonal() * off
	RoadBoards._block(b, _at((f0 + f1) * 0.5) + Vector3(side.x, -0.12, side.y), _way(),
		Vector3(POST, 0.12, _near.distance_to(_far) * (f1 - f0)))


## Board c of those lying side by side.
func _board(b: BuildingGen._B, f0: float, f1: float, c: int) -> void:
	var off := _way().orthogonal() * (c - (RoadBoards.BRIDGE_BOARDS - 1) * 0.5) * (RoadBoards.BRIDGE_W.y + RoadBoards.GAP)
	var l := _flat(_near).distance_to(_flat(_far))
	_tint(b, b.rng.randf_range(0.8, 1.0))
	RoadBoards._plank(b, _at((f0 + f1) * 0.5) + Vector3(off.x, 0.0, off.y), _way().rotated(b.rng.randf_range(-0.03, 0.03)),
		(_far.y - _near.y) / l, Vector3(b.rng.randf_range(RoadBoards.BRIDGE_W.x, RoadBoards.BRIDGE_W.y),
		RoadBoards.BRIDGE_T, l * (f1 - f0) + 0.12), 0.0)
