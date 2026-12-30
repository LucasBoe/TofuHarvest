@tool
class_name Vegetation
extends Node3D
## Vegetation and rocks on the terrain, driven by the generator's biome masks,
## using the imported models (res://meshes/foliage): large and slim trees in
## the woods, bushes at forest edges and on meadows, rock outcrops and pebbles
## along the rivers. One MultiMesh per model; textures are drawn unfiltered
## (pixel look). Cells listed in `blocked_cells` (e.g. the village) stay clear
## of trees and rocks.
##
## Performance: the tree models are heavy (1k-17k triangles each), so props are
## split into spatial chunks. When zoomed in (view size below HI_ZOOM), chunks
## inside the view show the real tree models; everything else shows cheap
## low-poly stand-ins sized and colored to match each model. The camera is
## orthographic, so this is driven by zoom and view center (update_lod), not by
## camera distance.

const TREES_LARGE := [
	"res://meshes/foliage/trees/tree_1_large.glb", "res://meshes/foliage/trees/tree_2_large.glb",
	"res://meshes/foliage/trees/tree_3_large.glb", "res://meshes/foliage/trees/tree_4_large.glb",
]
const TREES_SLIM := [
	"res://meshes/foliage/trees/tree_1_slim.glb", "res://meshes/foliage/trees/tree_2_slim.glb",
	"res://meshes/foliage/trees/tree_3_slim.glb",
]
## Dead / bare trees for the swamps (always the real model).
const TREES_DEAD := ["res://meshes/foliage/trees/tree_1_strange.glb"]
## Procedural bare dead trees (TreeCards.dead_meshes), placed in swamps.
const DEAD_GEN := "gen://dead_tree"
## Procedural fallen logs and stumps (TreeCards.log_meshes).
const LOG_GEN := "gen://log"
const BUSHES := [
	"res://meshes/foliage/grass/bush_1_large.glb", "res://meshes/foliage/grass/bush_1_medium.glb",
	"res://meshes/foliage/grass/bush_2_large.glb", "res://meshes/foliage/grass/bush_2_medium.glb",
	"res://meshes/foliage/grass/bush_3_large.glb", "res://meshes/foliage/grass/bush_1_small.glb",
]
const ROCKS_LARGE := [
	"res://meshes/foliage/rocks/large_1_rock.glb", "res://meshes/foliage/rocks/large_2_rock.glb",
	"res://meshes/foliage/rocks/large_3_rock.glb",
]
const ROCKS_SMALL := ["res://meshes/foliage/rocks/1_rock.glb", "res://meshes/foliage/rocks/2_rock.glb"]
## How far these rocks' speckled texture is drawn toward its mean color
## (0 as painted .. 1 flat; the user's pick, 2026-12-19).
const ROCK_CALM := 0.75
const HIGHLAND_ROCKS := preload("res://scripts/core/land/highland_rocks.gd")
## Mushrooms on the forest floor: billboards of the sprite (one world texel
## per pixel), picked by the gatherers (pick_mushroom) and grown back after
## MUSHROOM_REGROW seconds.
const MUSHROOM := "sprite://mushroom"
const MUSHROOM_TEXTURE := "res://sprites/mushroom.png"
const MUSHROOM_REGROW := 240.0
## So many more patches of them than _scatter_row's own rolls give (a share;
## the user, 2026-12-30: "50% more mushrooms").
const MORE_MUSHROOMS := 0.5
## Beside the small rocks' own places, loose stones (STONE) lie at so many of
## the sample points on open ground and bog, where they are seen (the user,
## 2026-12-30: "loose stones are gone very fast, can we get more?"; half of
## them are left out again, _lay_stones).
const MORE_STONES := 0.09
## Herbs (LandSettings.wild_finds), likewise. (Loose stones don't come back.)
## Several kinds, each full and sparse (sprites/herbs/<kind>_1.png, _2.png): a
## patch is all of one kind.
const HERB := "sprite://herb/"
const HERB_TEXTURE := "res://sprites/herbs/%s.png"
const HERB_KINDS: Array[String] = ["sage", "yarrow", "tansy", "mint"]
const HERB_REGROW := 300.0
## Loose stones to gather (LandSettings.wild_finds): there the small rocks lie
## as fieldstones about as big as a stone good and in its colours, shaped like
## the bog's boulders (HIGHLAND_ROCKS.mesh), a little sunk in (m), the grass
## low round them (STONE_BARE, m: Grass.stones).
const STONE := "gen://loose_stone/"
const STONE_SHADER := preload("res://shaders/loose_stone.gdshader")
const STONE_KINDS := 3
const STONE_SUNK := 0.08
const STONE_BARE := 0.8

## Model scale relative to cell_size / 6 (models are authored ~1 unit per tile).
const SCALE_TREE_LARGE := 0.6
const SCALE_TREE_SLIM := 0.9
const SCALE_BUSH := 2.6
const SCALE_ROCK_LARGE := 0.55
const SCALE_ROCK_SMALL := 0.6
## Trees and bushes don't stand in front of a road: none within ROAD_VIEW (m)
## of it on the camera's side, ROAD_SIDE (m) to either side of its middle.
const ROAD_VIEW := 3.6
const ROAD_SIDE := 0.5

## Cell ids that get no trees / rocks (only a few bushes).
var blocked_cells: Dictionary = {}
## [[Vector2 center, radius], ...] kept free of props (e.g. around buildings).
var clear_spots: Array = []
## Ground kept open to the eye (Village.open_spots).
var open_spots: Array[Vector4] = []
## Where the loose stones lay when the map was built (STONE).
var stones := PackedVector2Array()
## Animates the props construction clears (set by Land).
var fader: InstanceFader
## Where felled trees go on (set by Land).
var timber: Timber

## Chunk edge length in world units; view size (ortho) below which real
## models are shown.
const CHUNK := 56.0
const HI_ZOOM := 75.0
## Debug toggle (V cycles):
##   CARDS    - leaf-cluster card trees (TreeCards): 3D, leafy silhouettes
##   STYLIZED - pixel-art stand-ins (lumpy variants, leaf texture, toon bands)
##   SIMPLE   - the plain low-poly stand-ins
##   MODELS   - the imported tree models with the normal zoom LOD
## The stand-in modes are scaled up by TEST_TREE_SCALE and thinned.
enum TreeMode { CARDS, STYLIZED, SIMPLE, MODELS }
var tree_mode: int = TreeMode.CARDS
## Dev (overpaint bases): keep only the tree standing at this point (with
## solo_fir: the fir nearest to it).
var solo := Vector2(INF, INF)
var solo_fir := false
var low_trees: bool:
	get: return tree_mode != TreeMode.MODELS
const TEST_TREE_SCALE := 1.0
## TEST: share of trees kept (thins the forests for the bigger stand-ins).
const TEST_TREE_KEEP := 1.0

## Per chunk: [center (Vector2), hi nodes, lo nodes].
var _chunks: Array = []
var _lod_state := {}
## The broadleaves carry their bare branches (TreeCards.bare): only while
## the leaves are off (SeasonLook), the rest of the year they cost nothing.
var bare_trees := false:
	set(on):
		if on == bare_trees:
			return
		bare_trees = on
		for ch: Array in _chunks:
			for n: Node in ch[2]:
				var mm := (n as MultiMeshInstance3D).multimesh
				mm.mesh = TreeCards.bare(mm.mesh) if on else TreeCards.leafy(mm.mesh)
var _rows: Array = []
var _gen: LandGenerator
var _overlay: VegetationMasks
var _origin := Vector2.ZERO
var _step := 1.0
var _side := 0

static var _mesh_cache: Dictionary = {}
static var _lo_cache: Dictionary = {} # tree path -> [lo mesh, lo scale (Vector3), crown color]
static var _overrides: Dictionary = {}

## Per-model surface materials (ported from the asset's source project, where
## they were set on wrapper scenes): {glb path: {surface index: material path}}.
const OVERRIDES_PATH := "res://meshes/material_overrides.json"

## A tree is gone from `pos` (felled, cleared away): the fog of war's
## forests thin.
signal tree_removed(pos: Vector2)
## All the props were built (anew).
signal built
## Where the trees stood when built (map positions; see tree_spots).
var _tree_spots := PackedVector2Array()
## The boulders walkers go round (WalkPaths).
var boulders := Boulders.new()
## The broadleaves among them still standing (leaf_spots).
var _leaf_spots := {}


func build(gen: LandGenerator, overlay: VegetationMasks) -> void:
	_gen = gen
	_overlay = overlay
	var s := gen.settings
	var r := gen.terrain_radius() * 0.92
	_step = 1.0 / sqrt(maxf(s.tree_density, 0.05)) * s.cell_size / 6.0
	_side = int(ceil(r * 2.0 / _step))
	_origin = Vector2(-r, -r)
	_rows.clear()
	_rows.resize(_side)
	_tree_spots = PackedVector2Array()
	_leaf_spots.clear()
	boulders.clear()
	boulders.fader = fader
	if not tree_removed.is_connected(_leaf_gone):
		tree_removed.connect(_leaf_gone)
	if laid.is_empty():
		var task := WorkerThreadPool.add_group_task(_scatter_row, _side)
		WorkerThreadPool.wait_for_group_task_completion(task)
	else:
		_rows = [laid]
	_regrowing.clear()
	_scattered = _rows

	# Bucket instances by chunk, then by model.
	# Cheap models (bushes, rocks) go into one MultiMesh per model; only the
	# heavy trees are chunked for LOD.
	var chunks: Dictionary = {}
	var cheap: Dictionary = {}
	stones.clear()
	var fir_d := INF
	var fir := []
	for row: Dictionary in _rows:
		for path: String in row:
			var xforms: Array = row[path]
			if not gen.cliff_footprints.is_empty():
				xforms = xforms.filter(func(xf: Transform3D) -> bool:
					var p := Vector2(xf.origin.x, xf.origin.z)
					return not gen.cliff_at(p, gen.cell_at(p)) and not Land.HUGE_ROCKS.hides(gen, p))
			if solo.x < INF:
				for sxf: Transform3D in xforms:
					var d := Vector2(sxf.origin.x, sxf.origin.z).distance_to(solo)
					if solo_fir:
						if TREES_SLIM.has(path) and d < fir_d:
							fir_d = d
							fir = [path, sxf]
					elif TREES_LARGE.has(path) and d < 1.0:
						var key0 := Vector2i(floori(sxf.origin.x / CHUNK), floori(sxf.origin.z / CHUNK))
						chunks.get_or_add(key0, {}).get_or_add(path, []).append(sxf)
				continue
			if s.wild_finds and ROCKS_SMALL.has(path):
				_lay_stones(cheap, xforms)
				continue
			if path.begins_with(STONE):
				for xf: Transform3D in xforms:
					stones.append(Vector2(xf.origin.x, xf.origin.z))
			if not (TREES_LARGE.has(path) or TREES_SLIM.has(path)):
				cheap.get_or_add(path, []).append_array(xforms)
				continue
			for xf: Transform3D in xforms:
				if low_trees and _keep_hash(xf.origin) > TEST_TREE_KEEP:
					continue
				var key := Vector2i(floori(xf.origin.x / CHUNK), floori(xf.origin.z / CHUNK))
				var chunk: Dictionary = chunks.get_or_add(key, {})
				chunk.get_or_add(path, []).append(xf)
				_tree_spots.append(Vector2(xf.origin.x, xf.origin.z))
				if TREES_LARGE.has(path):
					_leaf_spots[_leaf_key(_tree_spots[-1])] = _tree_spots[-1]
	if not fir.is_empty():
		var fxf: Transform3D = fir[1]
		chunks.get_or_add(Vector2i(floori(fxf.origin.x / CHUNK), floori(fxf.origin.z / CHUNK)), {}).get_or_add(fir[0], []).append(fxf)
		print("SOLO_FIR %.2f,%.2f scale %.2f" % [fxf.origin.x, fxf.origin.z, fxf.basis.get_scale().x])
	_rows = []
	laid = {}
	for c in get_children():
		c.queue_free()
	_chunks.clear()
	_lod_state.clear()
	var highland := s.map_type == LandSettings.MapType.ROCKY_HIGHLANDS
	for path: String in cheap:
		if highland and (ROCKS_LARGE.has(path) or ROCKS_SMALL.has(path)):
			_build_highland_rocks(path, cheap[path])
			continue
		if path == DEAD_GEN or path == LOG_GEN:
			# Procedural dead trees / logs: one MultiMesh per variant.
			var dead := path == DEAD_GEN
			var variants := TreeCards.dead_meshes() if dead else TreeCards.log_meshes()
			var buckets := []
			for v in variants:
				buckets.append([])
			for xf: Transform3D in cheap[path]:
				buckets[int(_keep_hash(xf.origin) * variants.size()) % variants.size()].append(xf)
			for i in variants.size():
				if buckets[i].is_empty():
					continue
				var dm := _mmi(variants[i], buckets[i], [])
				dm.material_override = TreeCards.dead_material() if dead else TreeCards.log_material()
				dm.name = ("DeadTrees_%d" if dead else "Logs_%d") % i
				add_child(dm)
			continue
		if path == MUSHROOM:
			var mu := _mmi(mushroom_mesh(), cheap[path], [])
			mu.multimesh.set_meta("kind", "mushroom") # gatherers pick them (find)
			mu.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mu.name = "Mushrooms"
			add_child(mu)
			continue
		if path.begins_with(HERB):
			var he := _mmi(herb_mesh(path.trim_prefix(HERB)), cheap[path], [])
			he.multimesh.set_meta("kind", "herb")
			he.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			he.name = "Herbs_" + path.trim_prefix(HERB)
			add_child(he)
			continue
		if path.begins_with(STONE):
			var lie := _mmi(HIGHLAND_ROCKS.mesh(int(path.trim_prefix(STONE))), cheap[path], [])
			lie.multimesh.set_meta("kind", "stone")
			lie.material_override = _stone_material()
			lie.name = "Stones_" + path.trim_prefix(STONE)
			add_child(lie)
			continue
		var mmi := _mmi(model_mesh(path), cheap[path], [])
		mmi.name = path.get_file().get_basename()
		add_child(mmi)
	for key: Vector2i in chunks:
		_build_chunk(key, chunks[key])
	# Trees and rocks cast no shadow from the fire light (Land.LAYER_PROPS).
	_set_layers(self, Land.LAYER_PROPS)
	built.emit()


## The open banks carry embedded slabs and boulders. Keep the cliff faces
## exposed and let the largest stones sit well back from the boardwalk.
func _build_highland_rocks(path: String, scattered: Array) -> void:
	var variant := ROCKS_LARGE.find(path)
	var large := variant >= 0
	if not large:
		variant = ROCKS_LARGE.size() + ROCKS_SMALL.find(path)
	var mesh := HIGHLAND_ROCKS.mesh(variant)
	# The construction clearing pass treats props above this height as trees.
	var max_y_scale := (InstanceFader.TALL - 0.02) / mesh.get_aabb().end.y
	var rocks: Array = []
	for xf: Transform3D in scattered:
		var p := Vector2(xf.origin.x, xf.origin.z)
		var slope := Vector2(_gen.surface_at(p + Vector2.RIGHT) - _gen.surface_at(p - Vector2.RIGHT),
			_gen.surface_at(p + Vector2.DOWN) - _gen.surface_at(p - Vector2.DOWN)) * 0.5
		var grade := slope.length()
		var roll := _keep_hash(xf.origin + Vector3(8.7, 0.0, 12.6))
		var talus := grade > 0.34 and xf.origin.y > _gen.settings.water_level + 1.8
		if grade > (0.82 if talus else 0.62) or (large and roll > 0.70 and not talus):
			continue
		var size := xf.basis.x.length() * (lerpf(1.8, 3.25, roll) if large else 0.72)
		if talus:
			size *= 0.75
		if not _gen.roads.is_empty() and _gen.road_distance(p) < _gen.settings.road_width * 0.5 + size * 0.55:
			continue
		var yaw := lerpf(-0.48, 0.44, roll) if large else xf.basis.get_euler().y
		var basis := Basis(Vector3.UP, yaw)
		if talus:
			var up := Vector3(-slope.x, 1.0, -slope.y).normalized()
			var across := Vector3(slope.y, 0.0, -slope.x).normalized()
			basis = Basis(across, up, across.cross(up)) * basis
		rocks.append(Transform3D(basis.scaled_local(Vector3(size, minf(size, max_y_scale), size)), xf.origin))
	if rocks.is_empty():
		return
	var mmi := _mmi(mesh, rocks, [])
	mmi.name = "HighlandRock_%d" % variant
	add_child(mmi)
	if large:
		boulders.add(mmi.multimesh, rocks)
		if fader != null:
			fader.watched[mmi.multimesh] = true


static func _set_layers(n: Node, layers: int) -> void:
	for c in n.get_children():
		if c is GeometryInstance3D:
			(c as GeometryInstance3D).layers = layers
		_set_layers(c, layers)


## A construction site was laid out (`area`: its cell's bounding box):
## finds what its ground has to be cleared of - in and right around its
## footprint, everything in the cell if it is village ground (blocked_cells)
## and in its clear spots, plus any tree whose crown would hang over it.
## Bushes and rocks are planned to sink away (InstanceFader: around the
## footprint at once, the rest from the site outward as the work goes on).
## Trees are returned instead (map positions): builders fell them before
## building starts (fell()).
func plan_site(b: PlacedBuilding, area: Rect2) -> Array[Vector2]:
	var trees: Array[Vector2] = []
	if _gen == null or fader == null:
		return trees
	var gen := _gen
	var id := b.cell_id
	var center := Vector2(b.node.global_position.x, b.node.global_position.z)
	var grown := Geometry2D.offset_polygon(b.footprint, SITE_MARGIN)
	var near: PackedVector2Array = grown[0] if not grown.is_empty() else PackedVector2Array()
	var whole := blocked_cells.has(id)
	var reach := InstanceFader.reach(gen.cells[id].outline, center)
	var spots: Array = clear_spots.filter(func(cs: Array) -> bool: return area.has_point(cs[0]))
	var items := []
	var seen := {}
	# The site as a circle, for crowns reaching over it.
	var site_r := 0.0
	for q in b.footprint:
		site_r = maxf(site_r, q.distance_to(center))
	for it: Array in fader.scan(self, area.grow(CROWN_REACH)):
		var p: Vector2 = it[2]
		var thr := -1.0
		var tall := InstanceFader.height_of(it[0], it[1]) > InstanceFader.TALL
		if tall and p.distance_to(center) < site_r + _crown(it[0], it[1]) * 0.8:
			thr = 0.0 # its crown would cover the building
		elif not area.has_point(p):
			continue
		elif not near.is_empty() and Geometry2D.is_point_in_polygon(p, near):
			thr = 0.0
		elif whole and gen.cell_at(p) == id:
			thr = InstanceFader.ring_threshold(p.distance_to(center) / reach, p)
		else:
			for cs: Array in spots:
				if p.distance_to(cs[0]) < cs[1]:
					thr = InstanceFader.ring_threshold(p.distance_to(cs[0]) / cs[1], p)
					break
		if thr < 0.0:
			continue
		if tall:
			# A tree (both of its LOD copies share the spot): felled by hand.
			var key := Vector2i(roundi(p.x * 20.0), roundi(p.y * 20.0))
			if not seen.has(key):
				seen[key] = true
				trees.append(p)
		else:
			items.append([it[0], it[1], p, thr])
	fader.plan(b, items, center)
	return trees


## The tree standing at `pos` is felled (a builder clearing a site, a
## woodcutter): it falls away from `from` and stays lying there, every LOD
## copy of it - Timber takes it on from there (cut into logs, carried
## off). Returns the felled tree, null if none stood there.
func fell(pos: Vector2, from: Vector2) -> Timber.Felled:
	if fader == null or timber == null:
		return null
	var lying := []
	var height := 0.0
	var bark := Color(0, 0, 0, 0)
	var dir := Vector2.RIGHT
	for it: Array in fader.scan(self, Rect2(pos - Vector2(0.3, 0.3), Vector2(0.6, 0.6))):
		var mm: MultiMesh = it[0]
		var i: int = it[1]
		if (it[2] as Vector2).distance_to(pos) >= 0.1 or InstanceFader.height_of(mm, i) <= InstanceFader.TALL:
			continue
		if lying.is_empty():
			height = InstanceFader.height_of(mm, i)
			dir = InstanceFader.fall_dir(mm, i, from)
			if mm.use_custom_data:
				bark = mm.get_instance_custom_data(i)
		lying.append([mm, i])
		fader.fade(mm, i, 0.0, InstanceFader.LIE, from)
	if lying.is_empty():
		return null
	tree_removed.emit(pos)
	return timber.add(pos, dir, height, bark, lying)


## Work targets for the villagers within `radius` of `center` (map
## positions, one per prop - not each of its LOD copies), not yet taken
## away: "tree" anything tall enough to fell, "mushroom" the mushrooms, "herb"
## and "stone" (loose ones) where there are wild finds.
func find(kind: String, center: Vector2, radius: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	if fader == null:
		return out
	var seen := {}
	for it: Array in fader.scan(self, Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)):
		var p: Vector2 = it[2]
		if p.distance_to(center) > radius:
			continue
		var mm: MultiMesh = it[0]
		var tall := InstanceFader.height_of(mm, it[1]) > InstanceFader.TALL
		if (kind == "tree" and not tall) or (kind != "tree" and mm.get_meta("kind", "") != kind):
			continue
		var key := Vector2i(roundi(p.x * 20.0), roundi(p.y * 20.0))
		if not seen.has(key):
			seen[key] = true
			out.append(p)
	return out


## A gatherer picked the mushroom (herb, stone) at `pos`: it shrinks away, and
## a new one comes up in its place REGROW (game) seconds later - no new stone.
const REGROW := {"mushroom": MUSHROOM_REGROW, "herb": HERB_REGROW}
func pick_mushroom(pos: Vector2, kind := "mushroom") -> void:
	if fader == null:
		return
	for it: Array in fader.scan(self, Rect2(pos - Vector2(0.2, 0.2), Vector2(0.4, 0.4))):
		var mm: MultiMesh = it[0]
		if mm.get_meta("kind", "") != kind or (it[2] as Vector2).distance_to(pos) > 0.05:
			continue
		var i: int = it[1]
		var xf := mm.get_instance_transform(i)
		fader.fade(mm, i, 0.0, InstanceFader.SINK)
		if not REGROW.has(kind):
			return
		_regrow_in(REGROW[kind], mm, i, xf)
		return


func _regrow_in(secs: float, mm: MultiMesh, i: int, xf: Transform3D) -> void:
	var t := get_tree().create_timer(secs, false)
	var it := [t, xf]
	_regrowing.append(it)
	t.timeout.connect(func() -> void:
		_regrowing.erase(it)
		fader.restore(mm, i, xf))


# --- for a saved game (SaveLand) ---

## Set before build(): lays exactly these (standing()'s) instead of scattering
## anew; used up by it.
var laid := {}
## What the last build scattered (rows of model path -> transforms), and what
## was picked and comes up again: [SceneTreeTimer, its transform].
var _scattered: Array = []
var _regrowing: Array = []


## Everything that still stands or lies, as laid: model path -> transforms.
## (What is picked and grows again is in it: regrowing().)
func standing() -> Dictionary:
	var gone := {}
	var out := {}
	var again := {}
	for it: Array in _regrowing:
		again[_spot(it[1])] = true
	for f in timber._felled:
		if not f.cut:
			again[_spot(Transform3D(Basis(), Vector3(f.base.x, 0.0, f.base.y)))] = true
	for node in find_children("*", "MultiMeshInstance3D", true, false):
		var mm := (node as MultiMeshInstance3D).multimesh
		if mm == null:
			continue
		var taken: Dictionary = fader._taken.get(mm, {}) if fader else {}
		var loose: bool = mm.get_meta("kind", "") == "stone"
		var kept: Array[Transform3D] = []
		for i in mm.instance_count:
			var xf := mm.get_instance_transform(i)
			if taken.has(i) or xf.basis == InstanceFader.FLAT:
				gone[_spot(xf)] = true
			elif loose:
				kept.append(xf)
		if loose:
			out[STONE + String(node.name).get_slice("_", 1)] = kept
	for row: Dictionary in _scattered:
		for path: String in row:
			if _gen.settings.wild_finds and ROCKS_SMALL.has(path) or path.begins_with(STONE):
				continue
			var into: Array = out.get_or_add(path, [])
			for xf: Transform3D in row[path]:
				var at := _spot(xf)
				if again.has(at) or not gone.has(at):
					into.append(xf)
	return out


func _spot(xf: Transform3D) -> Vector2i:
	return Vector2i(roundi(xf.origin.x * 200.0), roundi(xf.origin.z * 200.0))


## [seconds left, transform] of each mushroom and herb coming up again.
func regrowing() -> Array:
	return _regrowing.map(func(it: Array) -> Array: return [(it[0] as SceneTreeTimer).time_left, it[1]])


## Those are picked, to come up again (regrowing()'s).
func regrow(list: Array) -> void:
	for it: Array in list:
		var at := Vector2((it[1] as Transform3D).origin.x, (it[1] as Transform3D).origin.z)
		for found: Array in fader.scan(self, Rect2(at - Vector2.ONE * 0.05, Vector2.ONE * 0.1)):
			var mm: MultiMesh = found[0]
			if REGROW.has(mm.get_meta("kind", "")):
				var xf := mm.get_instance_transform(found[1])
				(fader._taken.get_or_add(mm, {}) as Dictionary)[found[1]] = true
				mm.set_instance_transform(found[1], Transform3D(InstanceFader.FLAT, xf.origin))
				_regrow_in(it[0], mm, found[1], xf)
				break


## Props this close around a new site's footprint are cleared at once.
const SITE_MARGIN := 0.8
## How far beyond a site's cell trees are checked for crowns over it.
const CROWN_REACH := 4.0


## Crown radius of instance `i` of `mm` (world units, from its mesh bounds).
static func _crown(mm: MultiMesh, i: int) -> float:
	if mm.mesh == null:
		return 0.0
	var box := TreeCards.leafy(mm.mesh).get_aabb() # (the season changes nothing here)
	return maxf(box.size.x, box.size.z) * 0.5 * mm.get_instance_transform(i).basis.x.length()


## A building went up in cell `id` (`area`: its bounding box): clears what
## is left of the props a full build would no longer place there -
## everything in the cell if it is now village ground (blocked_cells), and
## everything in clear_spots (normally the site's plan took it all already) -
## without re-scattering the whole map.
func clear_cell(id: int, area: Rect2) -> void:
	if _gen == null:
		return
	var gen := _gen
	var whole := blocked_cells.has(id)
	var spots: Array = clear_spots.filter(func(cs: Array) -> bool: return area.has_point(cs[0]))
	var drop := func(p: Vector2) -> bool:
		if whole and gen.cell_at(p) == id:
			return true
		for cs: Array in spots:
			if p.distance_to(cs[0]) < cs[1]:
				return true
		return false
	if fader == null:
		hide_instances(self, area, drop)
		return
	# Sinking only: nothing falls onto the finished building (its trees
	# were felled before it went up).
	var center := gen.cells[id].centroid
	var gone := {}
	for it: Array in fader.scan(self, area):
		if drop.call(it[2]):
			fader.fade(it[0], it[1], InstanceFader._hash01(it[0], it[1]) * InstanceFader.STAGGER, InstanceFader.SINK, center)
			var p: Vector2 = it[2]
			if InstanceFader.height_of(it[0], it[1]) > InstanceFader.TALL:
				gone[Vector2i(roundi(p.x * 20.0), roundi(p.y * 20.0))] = p
	for p: Vector2 in gone.values():
		tree_removed.emit(p) # (each tree once, not each LOD copy)


## Props in `area` for which `drop(Vector2)` holds sink into the ground,
## staggered (a farm's field spreading over them, see Land); without a fader
## they go at once.
func clear_where(area: Rect2, drop: Callable, from: Vector2) -> void:
	if fader == null:
		hide_instances(self, area, drop)
		return
	var gone := {}
	for it: Array in fader.scan(self, area):
		if drop.call(it[2]):
			fader.fade(it[0], it[1], InstanceFader._hash01(it[0], it[1]) * InstanceFader.STAGGER, InstanceFader.SINK, from)
			var p: Vector2 = it[2]
			if InstanceFader.height_of(it[0], it[1]) > InstanceFader.TALL:
				gone[Vector2i(roundi(p.x * 20.0), roundi(p.y * 20.0))] = p
	for p: Vector2 in gone.values():
		tree_removed.emit(p)


## Where the trees (the large and slim models, not bushes or swamp snags)
## stood when the props were built: one per tree, not per LOD copy.
func tree_spots() -> PackedVector2Array:
	return _tree_spots


## Where the broadleaves stand now (felled ones gone): what sheds leaves in
## the autumn wind (weather_ground.gd).
func leaf_spots() -> Array:
	return _leaf_spots.values()


func _leaf_gone(p: Vector2) -> void:
	_leaf_spots.erase(_leaf_key(p))


static func _leaf_key(p: Vector2) -> Vector2i:
	return Vector2i(roundi(p.x * 20.0), roundi(p.y * 20.0))


## Hides (zero scale) every MultiMesh instance under `root` whose position
## lies in `area` and satisfies `drop(Vector2)`; MultiMeshes whose bounds miss
## the area are skipped. Returns how many were hidden.
static func hide_instances(root: Node, area: Rect2, drop: Callable, below := INF) -> int:
	var n := 0
	var flat := Basis.from_scale(Vector3.ZERO)
	for node in root.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi := node as MultiMeshInstance3D
		var mm := mmi.multimesh
		if mm == null:
			continue
		var box := mmi.global_transform * mm.get_aabb()
		if not Rect2(box.position.x, box.position.z, box.size.x, box.size.z).intersects(area):
			continue
		for i in mm.instance_count:
			var xf := mm.get_instance_transform(i)
			var p := Vector2(xf.origin.x, xf.origin.z)
			if area.has_point(p) and xf.basis != flat and drop.call(p) and (below == INF or InstanceFader.height_of(mm, i) < below):
				mm.set_instance_transform(i, Transform3D(flat, xf.origin))
				n += 1
	return n


## Stable 0..1 value per position (deterministic thinning).
static func _keep_hash(p: Vector3) -> float:
	var h := hash(Vector2i(roundi(p.x * 16.0), roundi(p.z * 16.0)))
	return float(h & 0xFFFF) / 65535.0


func _build_chunk(key: Vector2i, models: Dictionary) -> void:
	var node := Node3D.new()
	node.name = "Chunk_%d_%d" % [key.x, key.y]
	add_child(node)
	var lo_items := {} # lo mesh -> [[Transform3D, Color]]
	var hi_nodes := []
	var lo_nodes := []
	var highland := _gen.settings.map_type == LandSettings.MapType.ROCKY_HIGHLANDS
	for path: String in models:
		var xforms: Array = models[path]
		var is_tree := TREES_LARGE.has(path) or TREES_SLIM.has(path)
		if not (is_tree and low_trees):
			var mmi := _mmi(model_mesh(path), xforms, [])
			node.add_child(mmi)
			if not is_tree:
				continue
			mmi.visible = false
			hi_nodes.append(mmi)
		var cards := tree_mode == TreeMode.CARDS
		var stylized := tree_mode == TreeMode.STYLIZED or cards
		var lo: Array = stylized_tree(path) if stylized else lo_tree(path)
		var lo_scale: Vector3 = lo[1] * (TEST_TREE_SCALE if low_trees else 1.0)
		var variants: Array = lo[0] if stylized else [lo[0]]
		if cards:
			# Uniform scale (leaves never stretched); cards sized so one atlas
			# pixel is about one world texel on an average tree of this model.
			var conifer := TREES_SLIM.has(path)
			var w: float = (lo[1] as Vector3).x
			var avg := (SCALE_TREE_SLIM if conifer else SCALE_TREE_LARGE) * _gen.settings.cell_size / 6.0 * TEST_TREE_SCALE
			var card := TreeCards.TILE * CameraController.TEXEL / (w * avg)
			variants = TreeCards.meshes(conifer, (lo[1] as Vector3).y / w, card)
			lo_scale = Vector3.ONE * w * TEST_TREE_SCALE
		for xf: Transform3D in xforms:
			var h := _keep_hash(xf.origin + Vector3(7.3, 0, 1.9))
			var vi := int(h * variants.size()) % variants.size()
			var conifer := TREES_SLIM.has(path)
			if cards and not conifer:
				# Inside dense dark forest trees grow tall and slim toward the
				# light; on open ground and at the edges they spread wide. In a
				# stand, half the trees are its dominant kind.
				var q := Vector2(xf.origin.x, xf.origin.z)
				var dense := _overlay.sample_biome(q).r > 0.8 and _overlay.sample_biome2(q).r < 0.3
				var h2 := _keep_hash(xf.origin + Vector3(1.7, 0, 9.1))
				var pool: Array = TreeCards.TALL_VARIANTS if dense and h2 < 0.75 else TreeCards.OPEN_VARIANTS
				var pick := int(h * pool.size()) % pool.size()
				if _keep_hash(xf.origin + Vector3(4.4, 0, 6.6)) < STAND_SHARE:
					pick = int(_stand(xf.origin) * pool.size()) % pool.size()
				vi = pool[pick]
				if highland:
					vi = TreeCards.VARIANTS.find("young" if h < 0.65 else "oval")
			var mesh: Mesh = variants[vi]
			var col: Color = lo[2]
			var bark := Color(0, 0, 0, 0)
			if cards:
				var species := "birch" if highland and not conifer else _species(
					conifer, TreeCards.VARIANTS[vi] if not conifer else "", xf.origin)
				var sp := _species_colors(species, xf.origin)
				col = sp[0]
				bark = sp[1]
				if highland and not conifer:
					col = col.lerp(Color(0.54, 0.39, 0.16), 0.55 + h * 0.35)
			elif stylized:
				col = _tree_tint(lo[2], xf.origin, conifer)
			if stylized:
				# Lush forest: lighter, fresher greens (each tree keeps its own hue).
				var lush := _overlay.sample_biome2(Vector2(xf.origin.x, xf.origin.z)).r
				col = col.lerp(col * Color(1.32, 1.67, 1.31), 0.25 * lush if highland else 0.55 * lush)
			lo_items.get_or_add(mesh, []).append([xf * Transform3D(Basis.from_scale(lo_scale), Vector3.ZERO), col, bark])
	for mesh: Mesh in lo_items:
		var items: Array = lo_items[mesh]
		var xfs := []
		var cols := []
		var barks := []
		for it: Array in items:
			xfs.append(it[0])
			cols.append(it[1])
			barks.append(it[2])
		var lo_mmi := _mmi(TreeCards.bare(mesh) if bare_trees else mesh, xfs, cols, barks if tree_mode == TreeMode.CARDS else [])
		match tree_mode:
			TreeMode.CARDS: lo_mmi.material_override = TreeCards.material()
			TreeMode.STYLIZED: lo_mmi.material_override = _stylized_material()
			_: lo_mmi.material_override = _lo_material()
		node.add_child(lo_mmi)
		lo_nodes.append(lo_mmi)
	_chunks.append([(Vector2(key) + Vector2(0.5, 0.5)) * CHUNK, hi_nodes, lo_nodes])


## Show real trees in chunks within `radius` of `center` when `zoom` (view
## size) is small enough; stand-ins everywhere else. Cheap: only toggles nodes
## whose state changed.
func update_lod(center: Vector2, radius: float, zoom: float) -> void:
	var allow := zoom < HI_ZOOM and not low_trees
	var r := radius + CHUNK * 0.75
	for i in _chunks.size():
		var ch: Array = _chunks[i]
		var hi: bool = allow and (ch[0] as Vector2).distance_to(center) < r
		if _lod_state.get(i, false) == hi and _lod_state.has(i):
			continue
		_lod_state[i] = hi
		for n: Node3D in ch[1]:
			n.visible = hi
		for n: Node3D in ch[2]:
			n.visible = not hi


## `customs`: optional per-instance custom data (card trees: bark color).
static func _mmi(mesh: Mesh, xforms: Array, colors: Array, customs: Array = []) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not colors.is_empty()
	mm.use_custom_data = not customs.is_empty()
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		if mm.use_colors:
			mm.set_instance_color(i, colors[i])
		if mm.use_custom_data:
			mm.set_instance_custom_data(i, customs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	return mmi


static var _lo_mat: ShaderMaterial
static var _loose_mat: ShaderMaterial


static func _lo_material() -> ShaderMaterial:
	if _lo_mat == null:
		_lo_mat = ShaderMaterial.new()
		_lo_mat.shader = preload("res://shaders/props.gdshader")
	return _lo_mat


static var _stylized_mat: ShaderMaterial
static var _stylized_cache: Dictionary = {}


static func _stylized_material() -> ShaderMaterial:
	if _stylized_mat == null:
		_stylized_mat = ShaderMaterial.new()
		_stylized_mat.shader = preload("res://shaders/tree_stylized.gdshader")
		_stylized_mat.set_shader_parameter("leaf_tex", leaf_texture(64, 6.4, 3.3, 7))
		_stylized_mat.set_shader_parameter("needle_tex", leaf_texture(64, 7.6, 1.8, 11))
	return _stylized_mat


## Tileable pixel-art foliage tile (grayscale tone, 1 texel = 1 world texel):
## overlapping small leaves, each with a lit upper edge, a darker underside
## and a one-texel drop shadow; dark gaps between them. Long thin "leaves"
## make a needle tile for the firs. Tones are stored / 1.25 (shader scales).
static func leaf_texture(size: int, length: float, width: float, seed: int) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var tone := PackedFloat32Array()
	tone.resize(size * size)
	tone.fill(0.42) # gaps
	var count := int(size * size / (length * width) * 1.6)
	for _i in count:
		var c := Vector2(rng.randf() * size, rng.randf() * size)
		var a := rng.randf() * TAU
		var hl := rng.randf_range(0.8, 1.2) * length * 0.5
		var hw := rng.randf_range(0.8, 1.2) * width * 0.5
		var leaf := rng.randf_range(0.76, 0.88)
		var ax := Vector2(cos(a), sin(a))
		var ay := Vector2(-ax.y, ax.x)
		# The "upper" side is the one facing up-left (light from the top).
		if ay.dot(Vector2(-0.6, -0.8)) < 0.0:
			ay = -ay
		var r := int(ceil(hl)) + 2
		for pass_i in 2: # 0 = drop shadow, 1 = leaf
			var off := Vector2(1, 1) if pass_i == 0 else Vector2.ZERO
			for dy in range(-r, r + 1):
				for dx in range(-r, r + 1):
					var q := Vector2(dx + 0.5, dy + 0.5) - (c - c.floor()) - off
					var u := q.dot(ax) / hl
					var v := q.dot(ay) / hw
					if u * u + v * v > 1.0:
						continue
					var x := posmod(int(floor(c.x)) + dx, size)
					var y := posmod(int(floor(c.y)) + dy, size)
					var t := 0.5
					if pass_i == 1:
						t = leaf
						if v > 0.35:
							t = leaf + 0.18 # lit upper edge
						elif v < -0.45:
							t = leaf - 0.12 # underside
					tone[y * size + x] = t
	var bytes := PackedByteArray()
	bytes.resize(size * size)
	for i in size * size:
		bytes[i] = clampi(int(tone[i] / 1.25 * 255.0), 0, 255)
	return ImageTexture.create_from_image(Image.create_from_data(size, size, false, Image.FORMAT_L8, bytes))


## Stylized stand-ins for a tree model: [variant meshes, scale, base color].
static func stylized_tree(path: String) -> Array:
	if _stylized_cache.has(path):
		return _stylized_cache[path]
	var lo := lo_tree(path)
	var conifer := TREES_SLIM.has(path)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(path)
	var meshes := []
	for i in (3 if conifer else 5):
		meshes.append(_stylized_conifer(rng) if conifer else _stylized_broadleaf(rng))
	var base: Color = lo[2]
	if conifer:
		base = Color(base.r * 0.75, base.g * 0.85, base.b * 0.95) # darker, cooler
	var out := [meshes, lo[1], base]
	_stylized_cache[path] = out
	return out


## Card trees (TreeMode.CARDS) as species: [leaf tint, bark color]. Broadleaf
## species follow the crown shape (TreeCards.VARIANTS); firs are spruce or
## pine. Tints average out near the old shared olive (0.27, 0.28, 0.14).
const SPECIES := {
	"oak": [Color(0.262, 0.248, 0.098), Color(0.25, 0.2, 0.16)],       # round: deep olive-brown
	"beech": [Color(0.318, 0.342, 0.108), Color(0.4, 0.39, 0.35)],     # oval: bright yellow-green, smooth grey bark
	"birch": [Color(0.345, 0.36, 0.158), Color(0.82, 0.8, 0.74)],      # oval / young: light green, white bark
	"chestnut": [Color(0.33, 0.28, 0.09), Color(0.3, 0.21, 0.15)],     # spread: warm ochre-green
	"sapling": [Color(0.285, 0.35, 0.125), Color(0.32, 0.25, 0.19)],   # young: fresh green
	"hornbeam": [Color(0.238, 0.282, 0.155), Color(0.34, 0.32, 0.28)], # tall forest tree: cool dark green
	"spruce": [Color(0.19, 0.252, 0.178), Color(0.27, 0.21, 0.17)],    # dark blue-green
	"pine": [Color(0.29, 0.29, 0.175), Color(0.5, 0.28, 0.16)],        # light grey-olive, reddish bark
}
## Broadleaves turning early: golden, orange, rust.
const AUTUMN := [Color(0.46, 0.39, 0.12), Color(0.54, 0.31, 0.11), Color(0.47, 0.21, 0.1)]
const AUTUMN_SHARE := 0.03
## Share of trees in a stand that are its dominant kind; stand size (world units).
const STAND_SHARE := 0.5
const STAND_SIZE := 16.0


## The species of a card tree.
static func _species(conifer: bool, shape: String, p: Vector3) -> String:
	var h := _keep_hash(p + Vector3(8.2, 0, 3.3))
	if conifer:
		# Pine stands among the spruce.
		return "pine" if h < (0.7 if _stand(p + Vector3(31.0, 0, 17.0)) < 0.3 else 0.12) else "spruce"
	match shape:
		"round": return "oak"
		"oval": return "birch" if h < 0.4 else "beech"
		"spread": return "chestnut"
		"young": return "birch" if h < 0.3 else "sapling"
	return "hornbeam"


## [leaf tint, bark color] of one tree: its species' colors, varied per
## individual (brightness, a warmer or cooler cast, saturation), and the odd
## broadleaf turning early.
static func _species_colors(species: String, p: Vector3) -> Array:
	var sp: Array = SPECIES[species]
	var c: Color = sp[0]
	var h1 := _keep_hash(p + Vector3(3.1, 0, 0))
	var h2 := _keep_hash(p + Vector3(0, 0, 5.7))
	var h3 := _keep_hash(p + Vector3(9.4, 0, 2.2))
	var h4 := _keep_hash(p + Vector3(5.5, 0, 8.8))
	c *= 0.82 + h1 * 0.36
	var warm := h2 * 2.0 - 1.0
	c = Color(c.r * (1.0 + warm * 0.1), c.g, c.b * (1.0 - warm * 0.2))
	var l := c.get_luminance()
	c = Color(l, l, l).lerp(c, 0.7 + h3 * 0.6)
	if species != "spruce" and species != "pine" and h4 < AUTUMN_SHARE:
		c = c.lerp(AUTUMN[int(h4 / AUTUMN_SHARE * AUTUMN.size()) % AUTUMN.size()], 0.8)
	c.a = 1.0
	var bark: Color = sp[1] * (0.9 + h3 * 0.2)
	bark.a = 0.75 if species == "spruce" or species == "pine" else 1.0 # (0.75: keeps its needles)
	return [c, bark]


## Stable 0..1 value per stand: cells of a jittered grid (STAND_SIZE), each
## point belonging to the nearest cell center.
static func _stand(p: Vector3) -> float:
	var g := Vector2(p.x, p.z) / STAND_SIZE
	var best := INF
	var id := Vector2i.ZERO
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var cell := Vector2i(floori(g.x) + dx, floori(g.y) + dz)
			var hh := hash(cell)
			var ctr := Vector2(cell) + Vector2(float(hh & 0xFF) / 255.0, float((hh >> 8) & 0xFF) / 255.0)
			var d := g.distance_squared_to(ctr)
			if d < best:
				best = d
				id = cell
	return float(hash(id + Vector2i(977, 131)) & 0xFFFF) / 65535.0


## Per-tree color: brightness / hue jitter, large-scale patches, and the odd
## autumn-colored broadleaf.
static func _tree_tint(base: Color, p: Vector3, conifer: bool) -> Color:
	var h1 := _keep_hash(p + Vector3(3.1, 0, 0))
	var h2 := _keep_hash(p + Vector3(0, 0, 5.7))
	var patch := sin(p.x * 0.07 + 1.3) * sin(p.z * 0.06 + 0.4) # -1..1, large scale
	# Olive green rather than the averaged texture's brown.
	var c := base.lerp(Color(0.24, 0.29, 0.13), 0.55) * (0.85 + h1 * 0.3)
	c = c.lerp(Color(c.r * 1.1, c.g * 0.95, c.b * 0.8), clampf(patch * 0.5 + 0.5, 0.0, 1.0) * 0.5)
	if not conifer and h2 > 0.965:
		c = c.lerp(Color(0.62, 0.34, 0.12), 0.65) # autumn
	c.a = 1.0
	return c


## Lumpy broadleaf: trunk + 6-9 jittered blobs, surface displaced. Unit size.
static func _stylized_broadleaf(rng: RandomNumberGenerator) -> Mesh:
	var st := SurfaceTool.new()
	var lean := Vector3(rng.randf_range(-0.06, 0.06), 0, rng.randf_range(-0.06, 0.06))
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.035
	trunk.bottom_radius = 0.06
	trunk.height = 0.5
	trunk.radial_segments = 5
	trunk.rings = 1
	st.append_from(_crown_part(trunk, Color(0.62, 0.5, 0.42, 0.0), rng, 0.0), 0,
		Transform3D(Basis(), Vector3(0, 0.25, 0) + lean * 0.5))
	var center := Vector3(0, 0.66, 0) + lean
	for i in rng.randi_range(6, 9):
		var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.5, 0.8), rng.randf_range(-1, 1)).normalized()
		var r := rng.randf_range(0.13, 0.24) if i > 0 else 0.27
		var pos := center + Vector3(dir.x * 0.24, dir.y * 0.16, dir.z * 0.24) * (0.0 if i == 0 else rng.randf_range(0.6, 1.1))
		var sp := SphereMesh.new()
		sp.radius = r
		sp.height = r * 1.7
		sp.radial_segments = 8
		sp.rings = 5
		st.append_from(_crown_part(sp, Color(1, 1, 1, 1), rng, r * 0.18), 0, Transform3D(Basis(), pos))
	return st.commit()


## Fir: trunk + 4-6 jagged, slightly offset tiers. Unit size.
static func _stylized_conifer(rng: RandomNumberGenerator) -> Mesh:
	var st := SurfaceTool.new()
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.03
	trunk.bottom_radius = 0.05
	trunk.height = 0.22
	trunk.radial_segments = 5
	trunk.rings = 1
	st.append_from(_crown_part(trunk, Color(0.62, 0.5, 0.42, 0.0), rng, 0.0), 0, Transform3D(Basis(), Vector3(0, 0.11, 0)))
	var tiers := rng.randi_range(4, 6)
	var y := 0.12
	for i in tiers:
		var f := float(i) / tiers
		var rad := lerpf(0.5, 0.14, f) * rng.randf_range(0.88, 1.08)
		var hgt := lerpf(0.34, 0.24, f)
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = rad
		cone.height = hgt
		cone.radial_segments = 9
		cone.rings = 1
		var off := Vector3(rng.randf_range(-0.03, 0.03), 0, rng.randf_range(-0.03, 0.03))
		var b := Basis(Vector3.UP, rng.randf() * TAU)
		st.append_from(_crown_part(cone, Color(1, 1, 1, 0.75), rng, rad * 0.16, true), 0,
			Transform3D(b, Vector3(0, y + hgt * 0.5, 0) + off))
		y += hgt * 0.62
	return st.commit()


## Primitive -> ArrayMesh with vertex color, its surface jittered for an
## irregular outline (`jagged`: only the cone's rim spikes in and out).
static func _crown_part(m: PrimitiveMesh, col: Color, rng: RandomNumberGenerator, amount: float, jagged := false) -> ArrayMesh:
	var arrays := m.get_mesh_arrays()
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var nrm: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	# Same offset for coincident vertices (UV seams), so no cracks.
	var offsets := {}
	for i in v.size():
		var key := Vector3i((v[i] * 1000.0).round())
		if not offsets.has(key):
			if jagged:
				var rim := v[i].y < -0.001 and Vector2(v[i].x, v[i].z).length() > 0.01
				offsets[key] = Vector3(v[i].x, 0, v[i].z).normalized() * rng.randf_range(-amount, amount) if rim else Vector3.ZERO
			else:
				offsets[key] = nrm[i] * rng.randf_range(-amount, amount)
		v[i] += offsets[key]
	arrays[Mesh.ARRAY_VERTEX] = v
	var cols := PackedColorArray()
	cols.resize(v.size())
	cols.fill(col)
	arrays[Mesh.ARRAY_COLOR] = cols
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


## Low-poly stand-in for a tree model: [mesh (unit size), scale to match the
## model's bounds, average crown color of its textures].
static func lo_tree(path: String) -> Array:
	if _lo_cache.has(path):
		return _lo_cache[path]
	var hi := model_mesh(path)
	var bb := hi.get_aabb()
	var conical := TREES_SLIM.has(path)
	var mesh := _unit_conifer() if conical else _unit_broadleaf()
	var scale := Vector3(maxf(bb.size.x, bb.size.z), bb.size.y, maxf(bb.size.x, bb.size.z))
	var out := [mesh, scale, _crown_color(hi)]
	_lo_cache[path] = out
	return out


## Average opaque texel color of the model's foliage, weighted by triangles.
static func _crown_color(mesh: Mesh) -> Color:
	var acc := Color(0, 0, 0, 0)
	var weight := 0.0
	for si in mesh.get_surface_count():
		var mat := mesh.surface_get_material(si)
		var tex: Texture2D
		var tint := Color.WHITE
		if mat is ShaderMaterial:
			tex = (mat as ShaderMaterial).get_shader_parameter("texture_albedo")
			var a: Variant = (mat as ShaderMaterial).get_shader_parameter("albedo")
			if a is Color:
				tint = a
		elif mat is BaseMaterial3D:
			tex = (mat as BaseMaterial3D).albedo_texture
			tint = (mat as BaseMaterial3D).albedo_color
		var c := tint
		if tex:
			var img := tex.get_image()
			if img.is_compressed():
				img.decompress()
			img.resize(16, 16, Image.INTERPOLATE_NEAREST)
			var sum := Color(0, 0, 0, 0)
			var n := 0
			for y in 16:
				for x in 16:
					var px := img.get_pixel(x, y)
					if px.a > 0.5:
						sum += px
						n += 1
			if n > 0:
				c = Color(sum.r / n * tint.r, sum.g / n * tint.g, sum.b / n * tint.b)
		var a2 := mesh.surface_get_arrays(si)
		var idx: PackedInt32Array = a2[Mesh.ARRAY_INDEX]
		var w := float(idx.size()) if idx.size() > 0 else float((a2[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
		acc += c * w
		weight += w
	if weight <= 0.0:
		return Color(0.3, 0.35, 0.2)
	# Texels are sRGB; the props shader expects linear instance colors.
	# The averaged texels read washed-out and pinkish on the flat stand-ins;
	# pull them toward the olive-brown the real crowns show on screen.
	var avg := Color(acc.r / weight, acc.g / weight, acc.b / weight)
	return avg.lerp(Color(0.30, 0.28, 0.15), 0.65)


## Unit-size (1 x 1 x 1, base at y=0) stand-ins.
static func _unit_conifer() -> Mesh:
	var st := SurfaceTool.new()
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.04
	trunk.bottom_radius = 0.06
	trunk.height = 0.2
	trunk.radial_segments = 5
	trunk.rings = 1
	st.append_from(_tinted(trunk, Color(0.45, 0.35, 0.28)), 0, Transform3D(Basis(), Vector3(0, 0.1, 0)))
	var tiers := [[0.5, 0.45, 0.12], [0.38, 0.4, 0.38], [0.25, 0.35, 0.62]]
	for t in tiers:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = t[0]
		cone.height = t[1]
		cone.radial_segments = 7
		cone.rings = 1
		st.append_from(_tinted(cone, Color.WHITE), 0, Transform3D(Basis(), Vector3(0, t[2] + t[1] * 0.5, 0)))
	return st.commit()


static func _unit_broadleaf() -> Mesh:
	var st := SurfaceTool.new()
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.03
	trunk.bottom_radius = 0.05
	trunk.height = 0.45
	trunk.radial_segments = 5
	trunk.rings = 1
	st.append_from(_tinted(trunk, Color(0.45, 0.35, 0.28)), 0, Transform3D(Basis(), Vector3(0, 0.22, 0)))
	var blobs := [[Vector3(0, 0.62, 0), 0.3], [Vector3(0.18, 0.55, 0.06), 0.22], [Vector3(-0.17, 0.57, -0.08), 0.22], [Vector3(0.02, 0.8, 0.04), 0.19]]
	for bl in blobs:
		var sp := SphereMesh.new()
		sp.radius = bl[1]
		sp.height = bl[1] * 2.0
		sp.radial_segments = 7
		sp.rings = 4
		st.append_from(_tinted(sp, Color.WHITE), 0, Transform3D(Basis(), bl[0]))
	return st.commit()


## Copies a primitive with a constant vertex color (multiplied by the
## per-instance color in the material).
static func _tinted(m: PrimitiveMesh, col: Color) -> ArrayMesh:
	var arrays := m.get_mesh_arrays()
	var n: int = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var cols := PackedColorArray()
	cols.resize(n)
	cols.fill(col)
	arrays[Mesh.ARRAY_COLOR] = cols
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


## One raster row of jittered sample points -> {model path: [Transform3D]}.
func _scatter_row(zi: int) -> void:
	var gen := _gen
	var s := gen.settings
	var sc := s.cell_size / 6.0
	var highland := s.map_type == LandSettings.MapType.ROCKY_HIGHLANDS
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(s.world_seed, zi))
	# (Their own dice: everything else stands where it stood without them.)
	var more := RandomNumberGenerator.new()
	more.seed = hash(Vector3i(s.world_seed, zi, 7))
	var out := {}
	# Roads: nothing on the slim track itself; big trees stand well back (their
	# crowns would hide it from the camera), slim trees and bushes line it.
	var road_clear := TerrainBuilder.ROAD_TRACK_HALF + 0.45
	var big_clear := 1.8 * sc
	var r2 := pow(_side * _step * 0.5, 2.0)
	# (Looked up once, as in Grass. Past big_clear a road's distance is all one.)
	var strip := gen.roads_by_strip(_origin.y + zi * _step, _origin.y + (zi + 1) * _step, big_clear + 0.01)
	var road_boxes: Array[Rect2] = strip[0]
	var road_lines: Array[PackedVector2Array] = strip[1]
	var decked := not gen.deck_cells.is_empty()
	var lake := s.map_type == LandSettings.MapType.LAKE_TOWN
	for xi in _side:
		var p := _origin + (Vector2(xi, zi) + Vector2(rng.randf(), rng.randf())) * _step
		if p.length_squared() > r2:
			continue
		var b := _overlay.sample_biome(p)
		if decked and gen.near_deck(p, 1.2):
			continue # the lake town's planks (LandGenerator decks)
		var y := gen.surface_at(p)
		if y < s.water_level + 0.05:
			if lake and y > s.water_level - 0.35 and gen.rock_noise_at(p) > 0.12 and rng.randf() < 0.16:
				# Stones and driftwood in the lake's shallows.
				if rng.randf() < 0.8:
					_add(out, _pick(ROCKS_SMALL, rng), Basis(Vector3.UP, rng.randf() * TAU), Vector3(p.x, y - 0.05, p.y), SCALE_ROCK_SMALL * sc * rng.randf_range(0.9, 1.9))
				else:
					_add(out, LOG_GEN, Basis(Vector3.UP, rng.randf() * TAU), Vector3(p.x, s.water_level - 0.05, p.y), sc * rng.randf_range(1.2, 2.2))
			continue
		if y < s.water_level + 0.3 and rng.randf() < 0.05 and gen.water_at(p) == -INF:
			# Stones lining the banks.
			_add(out, _pick(ROCKS_SMALL, rng), Basis(Vector3.UP, rng.randf() * TAU), Vector3(p.x, y - 0.05, p.y), SCALE_ROCK_SMALL * sc * rng.randf_range(0.6, 1.3))
			continue
		# Steep ground stays bare.
		var slope := absf(gen.surface_at(p + Vector2(0.6, 0)) - y) + absf(gen.surface_at(p + Vector2(0, 0.6)) - y)
		var roll := rng.randf()
		var road_d := INF
		for k in road_boxes.size():
			if road_boxes[k].has_point(p):
				var line := road_lines[k]
				for j in line.size() - 1:
					road_d = minf(road_d, Geometry2D.get_closest_point_to_segment(p, line[j], line[j + 1]).distance_to(p))
		if road_d < road_clear:
			continue
		var blocked := false
		var cleared := false
		for cs: Array in clear_spots:
			var wide: float = cs[1] # (typed for the worker threads, see Grass._scatter_row)
			if p.distance_to(cs[0]) < wide:
				cleared = true
				break
		if cleared:
			continue
		if not blocked_cells.is_empty():
			var id := gen.cell_at(p)
			blocked = id >= 0 and blocked_cells.has(id)
		var pos := Vector3(p.x, y - 0.05, p.y)
		var yaw := Basis(Vector3.UP, rng.randf() * TAU)
		if blocked:
			# Village ground: just the odd bush.
			if roll < 0.03:
				_add(out, _pick(BUSHES, rng), yaw, pos, SCALE_BUSH * sc * rng.randf_range(0.8, 1.3))
			continue
		if lake and y < s.water_level + 0.95 and slope < 1.0 and gen.lake_mask(p / s.cell_size) > 0.03:
			# The great lake's banks: thickets, young trees leaning over the
			# water, dead wood - in clumps, open shore between them.
			var thick := smoothstep(-0.25, 0.3, gen.rock_noise_at(p * 0.45 + Vector2(90.0, 0.0)))
			var pick := rng.randf()
			if pick < 0.34 * thick:
				_add(out, _pick(BUSHES, rng), yaw, pos, SCALE_BUSH * sc * rng.randf_range(0.8, 1.6))
				continue
			elif pick < 0.45 * thick and road_d >= big_clear:
				_add(out, _pick(TREES_SLIM, rng), yaw, pos, SCALE_TREE_SLIM * sc * rng.randf_range(0.7, 1.15))
				continue
			elif pick < 0.50 * thick and road_d >= big_clear:
				_add(out, _pick(TREES_LARGE, rng), yaw, pos, SCALE_TREE_LARGE * sc * rng.randf_range(0.7, 1.0))
				continue
			elif pick < 0.53 * thick:
				_add(out, LOG_GEN, yaw, pos - Vector3(0, 0.05, 0), sc * rng.randf_range(1.2, 2.2))
				continue
			elif pick < 0.60 * thick:
				_add(out, _pick(ROCKS_SMALL, rng), yaw, pos, SCALE_ROCK_SMALL * sc * rng.randf_range(0.7, 1.7))
				continue
		if more.randf() < _mushrooms_at(b, _overlay.sample_biome2(p), slope) * MORE_MUSHROOMS:
			_add_mushrooms(out, pos, more)
		# (By the place, not the dice: nothing else is scattered otherwise.)
		if s.wild_finds and b.r < 0.35 and b.a < 0.4 and slope < 0.8 \
				and _keep_hash(Vector3(p.y, 0.0, p.x)) < MORE_STONES:
			_add(out, ROCKS_SMALL[0], Basis(), pos, 1.0)
		if b.a > 0.4:
			# Rock outcrop / river bank pebbles.
			if gen.water_at(p) > -INF:
				if roll < 0.35:
					_add(out, _pick(ROCKS_SMALL, rng), yaw, pos, SCALE_ROCK_SMALL * sc * rng.randf_range(0.5, 1.0))
			elif roll < (0.28 if highland else 0.18) * b.a:
				var k := SCALE_ROCK_LARGE * sc * rng.randf_range(0.6, 1.1)
				if highland:
					k *= 1.35
				_add(out, _pick(ROCKS_LARGE, rng), yaw, pos - Vector3(0, 0.2, 0), k)
			elif roll < 0.5 * b.a:
				_add(out, _pick(ROCKS_SMALL, rng), yaw, pos, SCALE_ROCK_SMALL * sc * rng.randf_range(0.8, 1.6))
		elif _overlay.sample_biome2(p).g > 0.35:
			# Swampland: reeds come from the grass; dead trees, the odd bush.
			var core := _overlay.sample_biome2(p).g
			if highland and roll < 0.065 * core and slope < 0.8 and road_d > big_clear:
				_add(out, _pick(TREES_LARGE, rng), yaw, pos, SCALE_TREE_LARGE * sc * rng.randf_range(0.58, 0.86))
			elif roll < 0.1 * core:
				# Bare dead trees standing in the bog (unit mesh: scale = size).
				_add(out, DEAD_GEN, yaw, pos - Vector3(0, 0.15, 0), sc * rng.randf_range(2.2, 3.4))
			elif roll < 0.11 * core:
				_add(out, _pick(TREES_DEAD, rng), yaw, pos - Vector3(0, 0.1, 0), SCALE_TREE_SLIM * sc * rng.randf_range(0.7, 1.1))
			elif roll < 0.11 * core + 0.025:
				_add(out, LOG_GEN, yaw, pos - Vector3(0, 0.05, 0), sc * rng.randf_range(1.2, 2.0))
			elif roll < 0.15:
				_add(out, _pick(BUSHES, rng), yaw, pos, SCALE_BUSH * sc * rng.randf_range(0.7, 1.1))
			elif roll < 0.18:
				_add_mushrooms(out, pos, rng)
			elif s.wild_finds and roll < 0.2:
				_add_herbs(out, pos, rng)
		elif _overlay.sample_biome2(p).r > 0.35 and slope < 1.2:
			# Lush forest: a looser broadleaf canopy over thick undergrowth.
			if roll < (0.09 if highland else 0.14):
				if road_d >= big_clear:
					_add(out, _pick(TREES_LARGE, rng), yaw, pos, SCALE_TREE_LARGE * sc * rng.randf_range(0.85, 1.2))
			elif roll < 0.5:
				_add(out, _pick(BUSHES, rng), yaw, pos, SCALE_BUSH * sc * rng.randf_range(0.9, 1.5))
			elif roll < 0.55:
				_add_mushrooms(out, pos, rng)
			elif s.wild_finds and roll < 0.6:
				_add_herbs(out, pos, rng)
		elif b.r > 0.35 and slope < 1.2:
			# Woodland: big crowns with slim trees in between, a little undergrowth.
			if roll < (0.20 if highland else 0.24) * b.r:
				if road_d >= big_clear:
					_add(out, _pick(TREES_LARGE, rng), yaw, pos, SCALE_TREE_LARGE * sc * rng.randf_range(0.8, 1.15))
			elif roll < (0.37 if highland else 0.64) * b.r:
				_add(out, _pick(TREES_SLIM, rng), yaw, pos, SCALE_TREE_SLIM * sc * rng.randf_range(0.8, 1.25))
			elif roll < 0.8:
				_add(out, _pick(BUSHES, rng), yaw, pos, SCALE_BUSH * sc * rng.randf_range(0.8, 1.4))
			elif roll < 0.82:
				_add(out, LOG_GEN, yaw, pos - Vector3(0, 0.05, 0), sc * rng.randf_range(1.3, 2.2))
			elif roll < 0.86:
				_add_mushrooms(out, pos, rng)
		elif b.r > 0.12 and slope < 1.0:
			# Forest edge: bushes and young slim trees.
			if roll < 0.3:
				_add(out, _pick(BUSHES, rng), yaw, pos, SCALE_BUSH * sc * rng.randf_range(0.8, 1.4))
			elif roll < 0.42:
				_add(out, _pick(TREES_SLIM, rng), yaw, pos, SCALE_TREE_SLIM * sc * rng.randf_range(0.6, 0.95))
			elif roll < 0.45:
				_add(out, LOG_GEN, yaw, pos - Vector3(0, 0.05, 0), sc * rng.randf_range(1.0, 1.8))
			elif roll < 0.49:
				_add_mushrooms(out, pos, rng)
			elif s.wild_finds and roll < 0.58:
				_add_herbs(out, pos, rng)
		elif b.g < 0.2 and roll > 0.996 and _overlay.sample_biome2(p).b < 0.3:
			# Small groups of stones in the meadows.
			for j in rng.randi_range(2, 4):
				var off := Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6)) * sc
				_add(out, _pick(ROCKS_SMALL, rng), Basis(Vector3.UP, rng.randf() * TAU), pos + off, SCALE_ROCK_SMALL * sc * rng.randf_range(0.5, 1.1))
		elif b.g < 0.2 and slope < 0.8 and roll < 0.006:
			# Lone trees on the open meadows (parkland).
			if road_d >= big_clear:
				_add(out, _pick(TREES_LARGE, rng), yaw, pos, SCALE_TREE_LARGE * sc * rng.randf_range(0.85, 1.2))
		elif b.g < 0.2 and slope < 0.8 and roll < 0.055:
			# Grass tufts and bushes on the meadows.
			for j in rng.randi_range(1, 3):
				var off := Vector3(rng.randf_range(-0.8, 0.8), 0, rng.randf_range(-0.8, 0.8)) * sc
				_add(out, _pick(BUSHES, rng), yaw, pos + off, SCALE_BUSH * sc * rng.randf_range(0.7, 1.2))
		elif b.g < 0.2 and slope < 0.8 and roll < 0.075:
			# The odd cluster of field mushrooms in the meadow grass.
			_add_mushrooms(out, pos, rng)
		elif s.wild_finds and b.g < 0.2 and slope < 0.8 and roll < 0.15:
			_add_herbs(out, pos, rng)
	_rows[zi] = _in_view(out, _origin.y + zi * _step)


## The row's props (path -> transforms; it starts at `z`) without the trees
## and bushes that would hide a road or open ground from the camera.
func _in_view(row: Dictionary, z: float) -> Dictionary:
	var back := LandGenerator.HIGHLAND_CLIFFS.TO_CAMERA * -ROAD_VIEW
	# (Bushes stand up to a couple of metres off their row.)
	var strip := _gen.roads_by_strip(z - 3.0, z + _step + 3.0, ROAD_VIEW + ROAD_SIDE)
	var boxes: Array[Rect2] = strip[0]
	var lines: Array[PackedVector2Array] = strip[1]
	for path: String in row:
		if not _tall(path):
			continue
		var all: Array = row[path]
		var kept := []
		for i in all.size():
			var xf: Transform3D = all[i]
			var p := Vector2(xf.origin.x, xf.origin.z)
			var hides := _on_open(p)
			for k in boxes.size():
				if hides:
					break
				if not boxes[k].has_point(p):
					continue
				var line := lines[k]
				for j in line.size() - 1:
					var near := Geometry2D.get_closest_points_between_segments(p, p + back, line[j], line[j + 1])
					if near[0].distance_to(near[1]) < ROAD_SIDE:
						hides = true
						break
			if not hides:
				kept.append(xf)
		row[path] = kept
	return row


## Trees, dead ones too, and bushes.
static func _tall(path: String) -> bool:
	return path == DEAD_GEN or TREES_LARGE.has(path) or TREES_SLIM.has(path) or TREES_DEAD.has(path) or BUSHES.has(path)


## p lies on open ground (open_spots) - not in forest nobody walks through
## (Land._forest_wall): that stays, or it would stop men and sight unseen.
func _on_open(p: Vector2) -> bool:
	for o: Vector4 in open_spots:
		if p.distance_to(Vector2(o.x, o.y)) < o.z:
			return _overlay.sample_biome(p).r <= 0.45 or _overlay.sample_biome2(p).r >= 0.3
	return false


## Trees and bushes on the open ground laid round `at` go.
func clear_open(at: Vector2) -> void:
	var area := Rect2(at, Vector2.ZERO)
	for o: Vector4 in open_spots:
		if at.distance_to(Vector2(o.x, o.y)) <= o.z:
			area = area.merge(Rect2(o.x - o.z, o.y - o.z, o.z * 2.0, o.z * 2.0))
	clear_where(area, _on_open, at)


## The share of sample points that get mushrooms on such ground (the rolls
## in _scatter_row).
static func _mushrooms_at(b: Color, b2: Color, slope: float) -> float:
	if b.a > 0.4:
		return 0.0
	if b2.g > 0.35:
		return 0.03
	if b2.r > 0.35 and slope < 1.2:
		return 0.05
	if b.r > 0.35 and slope < 1.2:
		return 0.04
	if b.r > 0.12 and slope < 1.0:
		return 0.04
	return 0.02 if b.g < 0.2 and slope < 0.8 else 0.0


## One to three mushrooms close together on the forest floor around `pos`.
func _add_mushrooms(out: Dictionary, pos: Vector3, rng: RandomNumberGenerator) -> void:
	for j in rng.randi_range(1, 3):
		var p := Vector2(pos.x, pos.z) + Vector2(rng.randf_range(-0.45, 0.45), rng.randf_range(-0.45, 0.45))
		if _gen.surface_at(p) > _gen.settings.water_level + 0.05 and not _gen.on_deck(p):
			_add(out, MUSHROOM, Basis(), Vector3(p.x, _gen.surface_at(p) - 0.02, p.y), 1.0)


## Two to four herbs of one kind in a loose patch around `pos`. (The kind goes
## by the place, not by `rng`: that would shift everything scattered after it.)
func _add_herbs(out: Dictionary, pos: Vector3, rng: RandomNumberGenerator) -> void:
	var kind: String = HERB_KINDS[mini(int(_keep_hash(pos) * HERB_KINDS.size()), HERB_KINDS.size() - 1)]
	for j in rng.randi_range(2, 4):
		var p := Vector2(pos.x, pos.z) + Vector2(rng.randf_range(-0.8, 0.8), rng.randf_range(-0.8, 0.8))
		if _gen.surface_at(p) > _gen.settings.water_level + 0.05 and not _gen.is_water(p) and not _gen.on_deck(p):
			var at := Vector3(p.x, _gen.surface_at(p) - 0.02, p.y)
			_add(out, HERB + kind + ("_1" if _keep_hash(at) < 0.6 else "_2"), Basis(), at, 1.0)


## The mushroom billboard: the sprite on a camera-facing quad standing on
## its base, one world texel per pixel. Unshaded (lit facing the camera it
## would go dark against the sun), tinted like the loose goods instead (set_night).
static func mushroom_mesh() -> Mesh:
	return _sprite_mesh(MUSHROOM, MUSHROOM_TEXTURE)


## `which`: a kind and its size, "sage_1".
static func herb_mesh(which: String) -> Mesh:
	return _sprite_mesh(HERB + which, HERB_TEXTURE % which)


## Loose stones where the small rocks `xforms` would lie: at half of the
## places, up to three together (those off dry ground are left out), so there
## are about as many, but in groups.
func _lay_stones(out: Dictionary, xforms: Array) -> void:
	for xf: Transform3D in xforms:
		var h := _keep_hash(xf.origin)
		if h > 0.5:
			continue
		for i in 3:
			var p := Vector2(xf.origin.x, xf.origin.z)
			if i > 0:
				p += Vector2.from_angle(h * 26.0 + i * 2.3) * (0.7 + 0.12 * i)
				if _gen.is_water(p) or _gen.on_deck(p) or _gen.surface_at(p) < _gen.settings.water_level + 0.05:
					continue
			var k := lerpf(0.82, 1.0, _keep_hash(Vector3(p.x, 0.0, p.y)))
			var lies := Basis(Vector3.UP, h * 50.0 + i * 1.9).scaled_local(Vector3(k, k * 1.15, k))
			out.get_or_add(STONE + str((int(h * 600.0) + i) % STONE_KINDS), []).append(
				Transform3D(lies, Vector3(p.x, _gen.surface_at(p) - STONE_SUNK, p.y)))
			stones.append(p)


static func _stone_material() -> ShaderMaterial:
	if _loose_mat == null:
		_loose_mat = ShaderMaterial.new()
		_loose_mat.shader = STONE_SHADER
		_loose_mat.set_shader_parameter("fbm_tex", FbmTexture.texture())
		_loose_mat.set_shader_parameter("sunk", STONE_SUNK)
	return _loose_mat


static func _sprite_mesh(key: String, texture: String) -> Mesh:
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var tex: Texture2D = load(texture)
	var size := Vector2(tex.get_width(), tex.get_height()) * CameraController.SPRITE_PIXEL
	var q := QuadMesh.new()
	q.size = size
	q.center_offset = Vector3(0.0, size.y * 0.5, 0.0)
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Storage.DAY_TINT
	q.material = m
	_mesh_cache[key] = q
	return q


## The mushrooms' tint: Storage's day tint, dimmed blue at night
## (`night` 0..1, set by Main every frame).
static func set_night(night: float) -> void:
	var t := Storage.DAY_TINT.lerp(Storage.NIGHT_TINT, night)
	var meshes: Array[Mesh] = [mushroom_mesh()]
	for kind in HERB_KINDS:
		meshes.append(herb_mesh(kind + "_1"))
		meshes.append(herb_mesh(kind + "_2"))
	for mesh in meshes:
		var m := (mesh as QuadMesh).material as StandardMaterial3D
		if not t.is_equal_approx(m.albedo_color):
			m.albedo_color = t


static func _pick(list: Array, rng: RandomNumberGenerator) -> String:
	return list[rng.randi() % list.size()]


static func _add(out: Dictionary, path: String, yaw: Basis, pos: Vector3, k: float) -> void:
	if not out.has(path):
		out[path] = []
	out[path].append(Transform3D(yaw.scaled(Vector3(k, k, k)), pos))


## The model's mesh (transform of the imported node baked in) with its
## materials switched to unfiltered textures for the pixel look.
static func model_mesh(path: String) -> Mesh:
	if _mesh_cache.has(path):
		return _mesh_cache[path]
	if path.begins_with("gen://"):
		# Procedural building (BuildingGen), e.g. "gen://cottage/2".
		var gm := BuildingGen.mesh(path.trim_prefix("gen://"))
		_mesh_cache[path] = gm
		return gm
	var res: Resource = load(path)
	var root: Node = null
	var src: Mesh
	var xf := Transform3D()
	if res is Mesh:
		# Plain mesh files (OBJ): centered on their footprint, base at y = 0,
		# like the glTF models placement and collision assume.
		src = res
		var bb := src.get_aabb()
		xf.origin = -Vector3(bb.position.x + bb.size.x * 0.5, bb.position.y, bb.position.z + bb.size.z * 0.5)
	else:
		root = (res as PackedScene).instantiate()
		var mi: MeshInstance3D = root if root is MeshInstance3D \
			else root.find_children("*", "MeshInstance3D", true, false)[0]
		src = mi.mesh
		xf = Transform3D() if mi == root else mi.transform
	var st := SurfaceTool.new()
	var mesh := ArrayMesh.new()
	var ov: Dictionary = _material_overrides().get(path, {})
	for si in src.get_surface_count():
		st.clear()
		st.append_from(src, si, xf)
		if root == null:
			# OBJ exports (PixelPoly3D) carry no normals and mixed winding:
			# rebuild as flat triangles, each oriented away from the building's
			# core, with Godot's clockwise front face and a matching normal.
			var arr := _outward_flat(st.commit_to_arrays())
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		else:
			st.commit(mesh)
		var mat := src.surface_get_material(si)
		if ov.has(str(si)):
			mat = load(ov[str(si)])
		mat = pixelate_material(mat)
		if path.contains("/rocks/") and mat is BaseMaterial3D:
			# The stone texture is near-black (albedo > 1 is clamped, so the
			# texture itself is brightened, once).
			var bm := mat as BaseMaterial3D
			if bm.albedo_texture:
				bm.albedo_texture = _brightened(bm.albedo_texture, 2.2, 0.13, ROCK_CALM)
		if root == null and mat is BaseMaterial3D:
			# Their winding is mixed: draw both sides (back faces are lit
			# with the flipped normal, so walls read correctly from outside).
			(mat as BaseMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
		mesh.surface_set_material(si, mat)
	if root:
		root.free()
	_mesh_cache[path] = mesh
	return mesh


static var _bright_cache: Dictionary = {}


## Copy of a texture with its colors lifted: lift + c * k, then drawn toward
## their mean by calm (cached).
static func _brightened(tex: Texture2D, k: float, lift := 0.0, calm := 0.0) -> Texture2D:
	var key := "%s|%.2f|%.2f|%.2f" % [tex.resource_path, k, lift, calm]
	if _bright_cache.has(key):
		return _bright_cache[key]
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var sum := Color(0, 0, 0, 0)
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			c = Color(minf(lift + c.r * k, 1.0), minf(lift + c.g * k, 1.0), minf(lift * 0.97 + c.b * k, 1.0), c.a)
			sum += c
			img.set_pixel(x, y, c)
	if calm > 0.0:
		var mean := sum / float(img.get_width() * img.get_height())
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				img.set_pixel(x, y, Color(c.lerp(mean, calm), c.a))
	var out := ImageTexture.create_from_image(img)
	_bright_cache[key] = out
	return out


static func _material_overrides() -> Dictionary:
	if _overrides.is_empty() and FileAccess.file_exists(OVERRIDES_PATH):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(OVERRIDES_PATH))
		if data is Dictionary:
			_overrides = data
	return _overrides


## Flat-shaded copy of a triangle mesh with every face turned outward
## (away from a core axis at 40% height), front faces clockwise.
static func _outward_flat(src: Array) -> Array:
	var sv: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
	var suv: PackedVector2Array = src[Mesh.ARRAY_TEX_UV] if src[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	var idx: PackedInt32Array = src[Mesh.ARRAY_INDEX] if src[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	if idx.is_empty():
		idx.resize(sv.size())
		for i in idx.size():
			idx[i] = i
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for q in sv:
		lo = lo.min(q)
		hi = hi.max(q)
	var core := (lo + hi) * 0.5
	core.y = lerpf(lo.y, hi.y, 0.4)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	for t in range(0, idx.size() - 2, 3):
		var ia := idx[t]
		var ib := idx[t + 1]
		var ic := idx[t + 2]
		var a := sv[ia]
		var b := sv[ib]
		var c := sv[ic]
		var nn := (c - a).cross(b - a)
		if nn.length_squared() < 1e-12:
			continue
		nn = nn.normalized()
		var out := (a + b + c) / 3.0 - core
		out.y *= 2.0 # roofs and floors lean on the vertical
		if nn.dot(out) < 0.0:
			var tmp := ib
			ib = ic
			ic = tmp
			nn = -nn
		for k: int in [ia, ib, ic]:
			v.append(sv[k])
			n.append(nn)
			if not suv.is_empty():
				uv.append(suv[k])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	if not uv.is_empty():
		arr[Mesh.ARRAY_TEX_UV] = uv
	return arr


## Copy of a material with nearest (unfiltered, no mipmap) texture sampling.
static func pixelate_material(mat: Material) -> Material:
	if mat is BaseMaterial3D:
		var m := (mat as BaseMaterial3D).duplicate() as BaseMaterial3D
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		return m
	return mat
