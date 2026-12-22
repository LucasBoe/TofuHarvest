@tool
class_name Carpet
extends LevelProp
## Carpet runners on a floor, all in one mesh: each a rectangle (local x0,
## z0, x1, z1) of red cloth with a gilt border and the wall banner's crest
## repeated down its length. Not solid.

@export var runners: PackedVector4Array = []:
	set(v):
		runners = v
		queue_rebuild()
@export var color := Color(0.42, 0.06, 0.05):
	set(v):
		color = v
		queue_rebuild()
@export var border := Color(0.78, 0.52, 0.18):
	set(v):
		border = v
		queue_rebuild()
@export var motif_every := 2.6:
	set(v):
		motif_every = v
		queue_rebuild()

const PX := 0.09
const T := 0.02
const BANNER_ART := preload("res://sprites/level/banner.png")
# The crest and a plain cloth pixel in the 14 × 32 banner artwork.
const CREST_RECT := Rect2i(3, 8, 8, 12)
const CLOTH_SAMPLE := Vector2i(3, 7)


func _build(k: MeshKit) -> void:
	var C := MeshKit.MAT_CLOTH
	var banner := BANNER_ART.get_image()
	var crest := banner.get_region(CREST_RECT)
	var backing := banner.get_pixelv(CLOTH_SAMPLE)
	for r in runners:
		var x0 := minf(r.x, r.z)
		var x1 := maxf(r.x, r.z)
		var z0 := minf(r.y, r.w)
		var z1 := maxf(r.y, r.w)
		var c := Vector3((x0 + x1) * 0.5, 0, (z0 + z1) * 0.5)
		var w := x1 - x0
		var l := z1 - z0
		# Long along z, else along x: work in a frame where it runs along z.
		var turned := w > l
		k.xf = Transform3D(Basis(Vector3.UP, PI * 0.5 if turned else 0.0), c)
		if turned:
			var t := w
			w = l
			l = t
		k.tint = color
		k.box(Vector3(0, T * 0.5, 0), Vector3(w, T, l), C)
		k.tint = border
		for sx: float in [-1.0, 1.0]:
			k.box(Vector3(sx * (w * 0.5 - PX * 1.5), T + 0.004, 0), Vector3(PX, 0.008, l - PX * 2.0), C)
		for sz: float in [-1.0, 1.0]:
			k.box(Vector3(0, T + 0.004, sz * (l * 0.5 - PX * 1.5)), Vector3(w - PX * 2.0, 0.008, PX), C)
		if motif_every <= 0.0 or w < 1.0:
			continue
		var n := maxi(1, floori(l / motif_every))
		var crest_height := minf(w * 0.64, minf(1.8, l / n - PX * 4.0))
		if crest_height <= 0.0:
			continue
		for i in n:
			var z := -l * 0.5 + (i + 0.5) * l / n
			_crest(k, Vector3(0, T + 0.008, z), crest_height, crest, backing)
	k.xf = Transform3D.IDENTITY


## Lay each crest pixel into the carpet, leaving the banner's backing out.
func _crest(k: MeshKit, at: Vector3, height: float, art: Image, backing: Color) -> void:
	var size := art.get_size()
	var pixel := height / size.y
	var origin := at - Vector3(size.x, 0, size.y) * pixel * 0.5
	for y in size.y:
		for x in size.x:
			var ink := art.get_pixel(x, y)
			if ink.a < 0.5 or ink.is_equal_approx(backing):
				continue
			k.tint = ink
			var a := origin + Vector3(x, 0, y) * pixel
			var b := a + Vector3.RIGHT * pixel
			var d := a + Vector3.BACK * pixel
			var c := d + Vector3.RIGHT * pixel
			k.quad(a, b, c, d, Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z), Vector2(d.x, d.z),
				Vector3.UP, MeshKit.MAT_CLOTH)
