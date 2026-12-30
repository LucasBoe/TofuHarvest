@tool
class_name TerrainBuilder
extends RefCounted
## Meshes for the world: the terrain itself, the frozen rivers on it and the
## road tool's preview ribbons (built roads are painted into the ground from
## build_road_mask). Everything is draped on LandGenerator.surface_at, which
## matches the terrain triangles exactly.

var gen: LandGenerator


func _init(p_gen: LandGenerator) -> void:
	gen = p_gen


## One indexed grid mesh over the terrain raster. Bench normals use only
## nearby ground on their side of the escarpment.
func build_terrain() -> ArrayMesh:
	var side := gen.terrain_side
	var rows := []
	rows.resize(side)
	var task := WorkerThreadPool.add_group_task(_terrain_row.bind(rows), side)
	WorkerThreadPool.wait_for_group_task_completion(task)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	for row: Array in rows:
		verts.append_array(row[0])
		norms.append_array(row[1])
	# How far below the rim of a wall each point lies (y: 1 on a wall).
	var drops := PackedVector2Array()
	if not gen.cell_lift.is_empty():
		drops.resize(verts.size())
		LandGenerator.HIGHLAND_CLIFFS.smooth_walls(gen, verts, drops)
	var idx := PackedInt32Array()
	var parts: Array[PackedInt32Array] = []
	parts.resize(side - 1)
	task = WorkerThreadPool.add_group_task(_terrain_faces.bind(verts, parts), side - 1)
	WorkerThreadPool.wait_for_group_task_completion(task)
	for part in parts:
		idx.append_array(part)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	if not drops.is_empty():
		arrays[Mesh.ARRAY_TEX_UV2] = drops
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## The points of terrain mesh `mesh` within `area` at the raster's heights as
## they are now, without building it all anew.
func refresh_terrain(mesh: ArrayMesh, area: Rect2) -> void:
	var side := gen.terrain_side
	var step := gen.terrain_step
	var c0 := Vector2i(((area.position - gen.terrain_origin) / step).floor()).clampi(1, side - 2)
	var c1 := Vector2i(((area.end - gen.terrain_origin) / step).ceil()).clampi(1, side - 2)
	var n := side * side
	var format := mesh.surface_get_format(0)
	var stride := RenderingServer.mesh_surface_get_format_vertex_stride(format, n)
	var n_stride := RenderingServer.mesh_surface_get_format_normal_tangent_stride(format, n)
	var n_at := RenderingServer.mesh_surface_get_format_offset(format, n, RenderingServer.ARRAY_NORMAL)
	var wide := c1.x - c0.x + 1
	for z in range(c0.y, c1.y + 1):
		var rows := []
		rows.resize(z + 1)
		_terrain_row(z, rows)
		var points := (rows[z][0] as PackedVector3Array).slice(c0.x, c1.x + 1)
		var normals := (rows[z][1] as PackedVector3Array).slice(c0.x, c1.x + 1)
		var packed := PackedByteArray()
		packed.resize(wide * n_stride)
		for i in wide:
			var o := normals[i].octahedron_encode()
			packed.encode_u16(i * n_stride, clampi(int(o.x * 65535.0), 0, 65535))
			packed.encode_u16(i * n_stride + 2, clampi(int(o.y * 65535.0), 0, 65535))
		var first := z * side + c0.x
		mesh.surface_update_vertex_region(0, first * stride, points.to_byte_array())
		mesh.surface_update_vertex_region(0, n_at + first * n_stride, packed)


## Row zi of the terrain mesh: rows[zi] = [points, normals].
func _terrain_row(zi: int, rows: Array) -> void:
	var side := gen.terrain_side
	var step := gen.terrain_step
	var origin := gen.terrain_origin
	var h := gen.terrain_heights
	var crease := step * LandGenerator.TERRACE_WALL_SLOPE if gen.settings.map_type == LandSettings.MapType.ROCKY_HIGHLANDS else INF
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	verts.resize(side)
	norms.resize(side)
	var here := zi * side
	var before := maxi(zi - 1, 0) * side
	var after := mini(zi + 1, side - 1) * side
	for xi in side:
		var p := origin + Vector2(xi, zi) * step
		var center := h[here + xi]
		verts[xi] = Vector3(p.x, center, p.y)
		var hl := h[here + maxi(xi - 1, 0)]
		var hr := h[here + mini(xi + 1, side - 1)]
		var hd := h[before + xi]
		var hu := h[after + xi]
		var dx := (center - hl if absf(center - hl) <= crease else 0.0) \
			+ (hr - center if absf(hr - center) <= crease else 0.0)
		var dz := (center - hd if absf(center - hd) <= crease else 0.0) \
			+ (hu - center if absf(hu - center) <= crease else 0.0)
		norms[xi] = Vector3(-dx, 2.0 * step, -dz).normalized()
	rows[zi] = [verts, norms]


## The triangles between rows zi and zi + 1.
func _terrain_faces(zi: int, verts: PackedVector3Array, parts: Array[PackedInt32Array]) -> void:
	var side := gen.terrain_side
	var r2 := gen.terrain_radius() * gen.terrain_radius()
	var idx := PackedInt32Array()
	for xi in side - 1:
		var i0 := zi * side + xi
		if Vector2(verts[i0].x, verts[i0].z).length_squared() > r2:
			continue
		# Clockwise from above (Godot front face); diagonal (x+1,z)-(x,z+1).
		idx.append(i0)
		idx.append(i0 + 1)
		idx.append(i0 + side)
		idx.append(i0 + 1)
		idx.append(i0 + side + 1)
		idx.append(i0 + side)
	parts[zi] = idx


## One water surface for rivers and ponds: a grid where the water level
## (pond water level, or the river surface) lies above the terrain. Vertex
## alpha = water depth, so shores fade out and rivers flow seamlessly into
## the ponds.
func build_water() -> ArrayMesh:
	var s := gen.settings
	_w_step = 0.7 * s.cell_size / 6.0
	var r := gen.terrain_radius()
	_w_cnt = int(ceil(r / _w_step))
	var side := _w_cnt * 2 + 1
	_w_rows.clear()
	_w_rows.resize(side)
	var task := WorkerThreadPool.add_group_task(_water_row, side)
	WorkerThreadPool.wait_for_group_task_completion(task)
	# rows: [heights (water), depths]
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var index := {}
	for zi in side - 1:
		var w0: PackedFloat32Array = _w_rows[zi][0]
		var d0: PackedFloat32Array = _w_rows[zi][1]
		var w1: PackedFloat32Array = _w_rows[zi + 1][0]
		var d1: PackedFloat32Array = _w_rows[zi + 1][1]
		for xi in side - 1:
			if d0[xi] <= 0.0 and d0[xi + 1] <= 0.0 and d1[xi] <= 0.0 and d1[xi + 1] <= 0.0:
				continue
			var ids: Array[int] = []
			for corner in [Vector2i(xi, zi), Vector2i(xi + 1, zi), Vector2i(xi, zi + 1), Vector2i(xi + 1, zi + 1)]:
				var key: Vector2i = corner
				if not index.has(key):
					var ws: PackedFloat32Array = _w_rows[key.y][0]
					var ds: PackedFloat32Array = _w_rows[key.y][1]
					var p := Vector2(key.x - _w_cnt, key.y - _w_cnt) * _w_step
					index[key] = verts.size()
					verts.append(Vector3(p.x, ws[key.x], p.y))
					cols.append(Color(1, 1, 1, clampf(ds[key.x] / 0.8, 0.0, 1.0)))
				ids.append(index[key])
			# Clockwise from above (Godot front face).
			idx.append_array([ids[0], ids[1], ids[2], ids[1], ids[3], ids[2]])
	_w_rows.clear()
	var mesh := ArrayMesh.new()
	if verts.is_empty():
		return mesh
	var norms := PackedVector3Array()
	norms.resize(verts.size())
	norms.fill(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_TEX_UV2] = _river_flow(verts.size(), index)
	arrays[Mesh.ARRAY_INDEX] = idx
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Per water vertex the way its river runs (map space, length = how surely),
## for the current drawn on it (water.gdshader); 0 on lakes and ponds.
func _river_flow(count: int, index: Dictionary) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(count)
	var near := PackedFloat32Array()
	near.resize(count)
	near.fill(FLOW_REACH)
	var n := ceili(FLOW_REACH / _w_step)
	for path in gen.river_paths:
		var last := path.size() - 1
		for k in range(0, last, 2):
			var p := path[k]
			var t := (path[mini(k + 3, last)] - path[maxi(k - 3, 0)]).normalized()
			t *= clampf((last - k) / 16.0, 0.0, 1.0) # (it dies away in the pond or lake)
			var g := Vector2i((p / _w_step).round()) + Vector2i(_w_cnt, _w_cnt)
			for z in range(-n, n + 1):
				for x in range(-n, n + 1):
					var i: int = index.get(g + Vector2i(x, z), -1)
					if i < 0:
						continue
					var d := (Vector2(g.x + x - _w_cnt, g.y + z - _w_cnt) * _w_step).distance_to(p)
					if d < near[i]:
						near[i] = d
						out[i] = t * smoothstep(FLOW_REACH, FLOW_REACH * 0.6, d)
	return out


const FLOW_REACH := 4.0
var _w_step := 1.0
var _w_cnt := 0
var _w_rows: Array = []


func _water_row(zi: int) -> void:
	var side := _w_cnt * 2 + 1
	var ws := PackedFloat32Array()
	var ds := PackedFloat32Array()
	ws.resize(side)
	ds.resize(side)
	var wl := gen.settings.water_level
	for xi in side:
		var p := Vector2(xi - _w_cnt, zi - _w_cnt) * _w_step
		var t := gen.ground_at(p) # (the lake runs on under the decks)
		var w := maxf(wl, gen.water_at(p))
		ws[xi] = w
		ds[xi] = w - t
	_w_rows[zi] = [ws, ds]


## Road ribbons for a set of edges, draped on the terrain (bridges over water).
## Edges are joined into chains between junctions and each chain is smoothed
## as a whole, so every bend is rounded; junctions and ends get round caps.
func build_roads(edges: Array, width: float, lift := 0.1) -> ArrayMesh:
	var st := _Strip.new()
	var half := width * 0.5
	for line in road_lines(edges):
		var ys := PackedFloat32Array()
		for p in line:
			ys.append(_road_y(p) + lift)
		st.ribbon(line, ys, half)
	for nd: int in _caps(edges):
		var p := gen.road_nodes[nd]
		st.disc(p, _road_y(p) + lift, half)
	return st.commit()


## The smooth center lines of a set of road edges, one per chain.
func road_lines(edges: Array) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for chain in _chains(edges):
		# Coarse resample first, so the smoothing rounds corners at the scale of
		# the grid's rounded corners instead of only shaving tiny segments.
		var coarse := LandGenerator._resample(chain[0], 1.3)
		out.append(LandGenerator._chaikin(coarse, 3))
	return out


## How far (world units) the road mask's distances reach; beyond is "no road".
const ROAD_RANGE := 1.25
## Half width of the worn track drawn for a road: a slim single footpath
## (the walkable band, settings.road_width, is wider). Grass and undergrowth
## grow right up to it.
const ROAD_TRACK_HALF := 0.18
const ROAD_MASK_RES := 1024


## The built roads painted into the ground (terrain_color.gdshaderinc): per
## texel the distance to the nearest road center line / ROAD_RANGE (L8,
## 1 = no road near), over the square origin .. origin + size (the biome
## masks' area). Linear filtering keeps the distances smooth between texels.
## VegetationMasks reads the same bytes for the walking speed on roads.
func build_road_mask(edges: Array, origin: Vector2, size: float) -> Image:
	var res := ROAD_MASK_RES
	var data := PackedByteArray()
	data.resize(res * res)
	data.fill(255)
	var texel := size / res
	var reach := Vector2.ONE * ROAD_RANGE
	for line: PackedVector2Array in road_lines(edges) + gen.road_tails:
		for k in line.size() - 1:
			var a := line[k]
			var b := line[k + 1]
			var lo := (a.min(b) - reach - origin) / texel
			var hi := (a.max(b) + reach - origin) / texel
			for y in range(maxi(0, floori(lo.y)), mini(res, ceili(hi.y))):
				var row := y * res
				for x in range(maxi(0, floori(lo.x)), mini(res, ceili(hi.x))):
					var p := origin + Vector2(x + 0.5, y + 0.5) * texel
					var v := int(Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) / ROAD_RANGE * 255.0)
					if v < data[row + x]:
						data[row + x] = v
	return Image.create_from_data(res, res, false, Image.FORMAT_L8, data)


## A short apron of exposed stone around the ledges, baked in biome space.
func build_cliff_apron(origin: Vector2, size: float) -> Image:
	var res := 512
	var data := PackedByteArray()
	data.resize(res * res)
	var texel := size / res
	var reach := 1.7 * gen.settings.cell_size / 9.8
	for shape in gen.cliff_solids:
		if shape in gen.huge_rocks:
			continue # (those stand in the grass, not on bare stone)
		for i in shape.size():
			var a := shape[i]
			var b := shape[(i + 1) % shape.size()]
			var lo := (a.min(b) - Vector2.ONE * reach - origin) / texel
			var hi := (a.max(b) + Vector2.ONE * reach - origin) / texel
			for y in range(maxi(0, floori(lo.y)), mini(res, ceili(hi.y))):
				for x in range(maxi(0, floori(lo.x)), mini(res, ceili(hi.x))):
					var p := origin + Vector2(x + 0.5, y + 0.5) * texel
					var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))
					var at := y * res + x
					data[at] = maxi(data[at], roundi(maxf(1.0 - d / reach, 0.0) * 255.0))
	return Image.create_from_data(res, res, false, Image.FORMAT_L8, data)


## Splits a set of edges into polylines running between nodes of degree != 2.
## Returns [[polyline, start_node, end_node], ...].
func _chains(edges: Array) -> Array:
	var deg := {}
	var node_edges := {}
	for e: int in edges:
		for nd in [gen.road_edge_a[e], gen.road_edge_b[e]]:
			deg[nd] = deg.get(nd, 0) + 1
			node_edges.get_or_add(nd, []).append(e)
	var used := {}
	var out := []
	# Open chains first (from ends / junctions), then remaining loops.
	var starts: Array = []
	for nd in deg:
		if deg[nd] != 2:
			starts.append(nd)
	for e: int in edges:
		starts.append(gen.road_edge_a[e]) # loop fallback
	for start: int in starts:
		for e0: int in node_edges.get(start, []):
			if used.has(e0):
				continue
			var line := PackedVector2Array()
			var cur := start
			var e := e0
			while e >= 0 and not used.has(e):
				used[e] = true
				var seg := gen.road_edge_line[e]
				var forward := gen.road_edge_a[e] == cur
				var nxt: int = gen.road_edge_b[e] if forward else gen.road_edge_a[e]
				for q in seg.size():
					var p := seg[q] if forward else seg[seg.size() - 1 - q]
					if line.is_empty() or line[line.size() - 1].distance_squared_to(p) > 1e-6:
						line.append(p)
				cur = nxt
				e = -1
				if deg.get(cur, 0) == 2:
					for e2: int in node_edges[cur]:
						if not used.has(e2):
							e = e2
			out.append([line, start, cur])
	return out


## Nodes that need a round cap: junctions (degree >= 3) and dead ends.
func _caps(edges: Array) -> Array:
	var deg := {}
	for e: int in edges:
		deg[gen.road_edge_a[e]] = deg.get(gen.road_edge_a[e], 0) + 1
		deg[gen.road_edge_b[e]] = deg.get(gen.road_edge_b[e], 0) + 1
	var out := []
	for nd in deg:
		if deg[nd] != 2:
			out.append(nd)
	return out


## Small ring marking a road node under the cursor.
func build_marker(p: Vector2, radius: float) -> ArrayMesh:
	var st := _Strip.new()
	st.ring(p, gen.surface_at(p) + 0.12, radius, radius * 0.6)
	return st.commit()


func _road_y(p: Vector2) -> float:
	# On land: the ground. Over a river: a bridge above the water.
	return maxf(gen.surface_at(p), gen.water_at(p) + 0.35)


class _Strip:
	var v := PackedVector3Array()
	var n := PackedVector3Array()

	func ribbon(line: PackedVector2Array, ys: PackedFloat32Array, half: float) -> void:
		var m := line.size()
		if m < 2:
			return
		var left := PackedVector3Array()
		var right := PackedVector3Array()
		for k in m:
			var t0 := (line[k] - line[maxi(k - 1, 0)]).normalized()
			var t1 := (line[mini(k + 1, m - 1)] - line[k]).normalized()
			var t := (t0 + t1).normalized() if (t0 + t1).length_squared() > 1e-6 else t1
			var side := Vector2(-t.y, t.x)
			var miter := half / maxf(side.dot(Vector2(-t1.y, t1.x)), 0.5)
			var pl := line[k] + side * miter
			var pr := line[k] - side * miter
			left.append(Vector3(pl.x, ys[k], pl.y))
			right.append(Vector3(pr.x, ys[k], pr.y))
		for k in m - 1:
			tri(left[k], left[k + 1], right[k + 1])
			tri(left[k], right[k + 1], right[k])

	func disc(c: Vector2, y: float, r: float) -> void:
		var seg := 16
		var cp := Vector3(c.x, y, c.y)
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			tri(cp, Vector3(c.x + cos(a0) * r, y, c.y + sin(a0) * r),
				Vector3(c.x + cos(a1) * r, y, c.y + sin(a1) * r))

	func ring(c: Vector2, y: float, r_out: float, r_in: float) -> void:
		var seg := 24
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			var o0 := Vector3(c.x + cos(a0) * r_out, y, c.y + sin(a0) * r_out)
			var o1 := Vector3(c.x + cos(a1) * r_out, y, c.y + sin(a1) * r_out)
			var i0 := Vector3(c.x + cos(a0) * r_in, y, c.y + sin(a0) * r_in)
			var i1 := Vector3(c.x + cos(a1) * r_in, y, c.y + sin(a1) * r_in)
			tri(o0, o1, i1)
			tri(o0, i1, i0)

	## Upward-facing triangle (clockwise from above = Godot front face).
	func tri(a: Vector3, b: Vector3, c: Vector3) -> void:
		if (b - a).cross(c - a).y > 0.0:
			v.append_array([a, c, b])
		else:
			v.append_array([a, b, c])
		n.append_array([Vector3.UP, Vector3.UP, Vector3.UP])

	func commit() -> ArrayMesh:
		var mesh := ArrayMesh.new()
		if v.is_empty():
			return mesh
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_NORMAL] = n
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return mesh
