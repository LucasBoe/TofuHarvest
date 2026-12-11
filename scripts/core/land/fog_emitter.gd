@tool
class_name FogEmitter
extends CPUParticles3D
## A plain ground-fog particle system (child of GroundFog / GroundFog). Every
## particle setting, the mesh and its fog material are set up in the scene and
## can be tweaked freely in the inspector. The only thing filled in by code is
## where the wisps spawn (emission points over this emitter's ground type,
## which depends on the generated map), plus the day/night fade of the
## material (uniforms amount / light / tint).

enum Ground { WATER, SWAMP, FOREST }

## Which ground the wisps spawn over.
@export var ground: Ground = Ground.WATER
## Spawn height above the ground / water surface (world units, min..max).
@export var height := Vector2(0.4, 0.8)

## How much fog over the day: x = time of day (0 midnight, 0.25 sunrise,
## 0.5 noon, 0.75 sunset, 1 midnight), y = fog amount (0 none .. 1 full).
## Empty: thick at night, dawn and dusk, gone in the main hours of the day.
@export var amount_curve: Curve

## Debug toggle (HUD): false hides this fog regardless of the time of day.
var shown := true


## Fog amount (0..1) at this time of day (0..1).
func amount_at(time_of_day: float) -> float:
	if amount_curve:
		return clampf(amount_curve.sample(fposmod(time_of_day, 1.0)), 0.0, 1.0)
	var h := -cos(time_of_day * TAU) # sun height: -1 midnight .. 1 noon
	return 1.0 - smoothstep(0.3, 0.72, h)


## Spawn over these ground points (Vector3(x, ground height, z)).
func set_ground_points(points: PackedVector3Array, rng: RandomNumberGenerator) -> void:
	var pts := PackedVector3Array()
	pts.resize(points.size())
	for i in points.size():
		pts[i] = points[i] + Vector3(0.0, rng.randf_range(height.x, height.y), 0.0)
	emission_shape = EMISSION_SHAPE_POINTS
	emission_points = pts
	emitting = not pts.is_empty()
	restart()


## The fog material on the mesh (for the day/night uniforms).
func fog_material() -> ShaderMaterial:
	var pm := mesh as PrimitiveMesh
	if pm and pm.material is ShaderMaterial:
		return pm.material
	if mesh and mesh.get_surface_count() > 0:
		return mesh.surface_get_material(0) as ShaderMaterial
	return null
