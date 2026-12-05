@tool
class_name WorldFog
extends Node3D
## Ground fog: a container for plain particle systems (FogEmitter children,
## set up in the main scene under WorldMap/GroundFog). It finds the spawn
## points for each ground type on the generated map (water, swamp, forest;
## kept clear of the village) and hands them to the emitters. Each emitter's
## amount_curve sets how much fog it shows at each time of day (fed in by
## DayNightCycle), along with the light level and fog color.
##
## The wisps are billboards from the mist atlas (sprites/fx/mist_animation.png),
## drawn per texel with clean opacity bands (no dithering) by fog_particle.gdshader.

const ATLAS := preload("res://sprites/fx/mist_animation_simplified.png")

## Sample spacing for the spawn points (fraction of cell_size).
const SAMPLE_STEP := 0.32
## Spawn points kept per ground type.
const MAX_POINTS := 600

## Time of day last set (the editor shows dawn fog).
var _time := 0.25


func emitters() -> Array[FogEmitter]:
	var out: Array[FogEmitter] = []
	for c in get_children():
		if c is FogEmitter:
			out.append(c)
	return out


## `blocked`: cell id -> true for the settlement cells (kept clear of fog).
func build(gen: WorldGenerator, overlay: WorldOverlay, settings: WorldGenSettings, blocked: Dictionary = {}) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = settings.world_seed + 4242
	var reach := settings.map_radius * settings.cell_size * 1.05
	var step := settings.cell_size * SAMPLE_STEP
	var points := {}
	for g in FogEmitter.Ground.values():
		points[g] = PackedVector3Array()
	var n := int(ceil(reach / step))
	for zi in range(-n, n + 1):
		for xi in range(-n, n + 1):
			var p := Vector2(xi, zi) * step + Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5)) * step
			if p.length() > reach or _near_blocked(gen, p, settings.cell_size * 0.45, blocked):
				continue
			var ground := gen.surface_at(p)
			var g := -1
			if gen.is_water(p, 0.0):
				g = FogEmitter.Ground.WATER
				ground = maxf(maxf(ground, settings.water_level), gen.water_at(p))
			elif overlay.sample_biome2(p).g > 0.5:
				g = FogEmitter.Ground.SWAMP
			elif overlay.sample_biome(p).r > 0.45:
				g = FogEmitter.Ground.FOREST
			else:
				continue
			points[g].append(Vector3(p.x, ground, p.y))
	for g in points:
		var pts: PackedVector3Array = points[g]
		while pts.size() > MAX_POINTS:
			pts.remove_at(rng.randi() % pts.size())
		points[g] = pts
	for e in emitters():
		e.set_ground_points(points[e.ground], rng)
	set_time_of_day(_time)


## Time of day (0..1) from the day/night cycle: each emitter shows the fog
## amount its curve gives for that time (hidden while it is 0).
func set_time_of_day(t: float) -> void:
	_time = t
	for e in emitters():
		var a := e.amount_at(t)
		var m := e.fog_material()
		if m:
			m.set_shader_parameter("amount", a)
		e.visible = e.shown and a > 0.005


## Debug toggle: show / hide one emitter (by node name, e.g. "SwampFog").
func set_emitter_shown(emitter_name: String, on: bool) -> void:
	for e in emitters():
		if e.name == emitter_name:
			e.shown = on
	set_time_of_day(_time)


## Light level (the fog is unshaded) and fog color from the day/night cycle.
func set_light(level: float, tint: Color) -> void:
	for e in emitters():
		var m := e.fog_material()
		if m:
			m.set_shader_parameter("light", level)
			m.set_shader_parameter("tint", tint)


## True if p or a point around it lies in one of the blocked cells.
static func _near_blocked(gen: WorldGenerator, p: Vector2, r: float, blocked: Dictionary) -> bool:
	if blocked.is_empty():
		return false
	for o: Vector2 in [Vector2.ZERO, Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
		if blocked.has(gen.cell_at(p + o)):
			return true
	return false
