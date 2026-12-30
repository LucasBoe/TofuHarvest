extends RefCounted
## The little work places by a workplace where what was brought in is worked
## on (CraftSteps.ROUNDS): a chopping block, a table to gut fish at and a rack
## to dry them on, a threshing floor ... BuildingGen items "yard_<building>",
## set down near the door of each (Villagers._lay_yards). Mesh meta "yard":
## where the work meets it, spot name -> Vector3 (model units, over the
## ground). Heights are a worker's (CraftSteps.TOUCH): a table is waist-high.

const G := preload("res://scripts/core/village/building_gen.gd")
const M := G.Mat

const PALE := Color(1.0, 0.9, 0.7)
const LINE := 0.53 ## What hangs to dry hangs from here down.


## Buildings with one.
const OF := ["woodcamp", "fishers", "reedcamp", "farm", "gatherers", "digpit", "quarry"]


static func build(b: G._B, of: String) -> void:
	var yard := {}
	match of:
		"woodcamp":
			b.prism(Vector3.ZERO, 0.115, 0.15, 8, M.TIMBER)
			b.prism(Vector3(0, 0.15, 0), 0.11, 0.006, 8, M.LOG_END)
			G._log_pile(b, Vector3(0.42, 0, 0), Vector3.BACK, 0.26, 0.04, 3)
			yard = {"block": Vector3(0, 0.156, 0)}
			b.footprint = Vector2(1.1, 0.4)
		"fishers":
			_table(b, Vector3(-0.32, 0, 0), 0.4)
			_rack(b, Vector3(0.34, 0, 0), 0.42)
			yard = {"board": Vector3(-0.32, 0.23, 0), "rack": Vector3(0.34, LINE - 0.02, 0)}
			b.footprint = Vector2(1.25, 0.46)
		"reedcamp":
			for x: float in [-0.5, -0.14]:
				b.beam(Vector3(x, 0.02, -0.12), Vector3(x, 0.02, 0.12), 0.02, 4, M.TIMBER)
			_rack(b, Vector3(0.36, 0, 0), 0.36, 0.3)
			yard = {"heap": Vector3(-0.32, 0.04, 0), "stand": Vector3(0.36, 0, 0)}
			b.footprint = Vector2(1.2, 0.4)
		"farm":
			b.tint = PALE
			b.box(Vector3.ZERO, Vector3(0.7, 0.012, 0.56), M.PLANKS)
			b.tint = Color.WHITE
			yard = {"floor": Vector3(0, 0.012, 0)}
			b.footprint = Vector2(0.75, 0.6)
		"gatherers":
			G._basket(b, Vector3(-0.3, 0, 0), 0.1, 0.09, Color(1.0, 0.92, 0.78))
			G._basket(b, Vector3(-0.3, 0, -0.2), 0.08, 0.08, Color(0.7, 1.0, 0.55))
			_rack(b, Vector3(0.32, 0, 0), 0.42)
			yard = {"basket": Vector3(-0.3, 0.1, 0), "rack": Vector3(0.32, LINE - 0.02, 0)}
			b.footprint = Vector2(1.2, 0.46)
		"digpit":
			for z: float in [-0.1, 0.1]:
				b.box(Vector3(0, 0, z), Vector3(0.62, 0.03, 0.09), M.PLANKS)
			yard = {"row": Vector3(0, 0.03, 0)}
			b.footprint = Vector2(0.7, 0.35)
		"quarry":
			b.box(Vector3.ZERO, Vector3(0.36, 0.05, 0.26), M.STONE)
			b.box(Vector3(0, 0.05, 0), Vector3(0.26, 0.13, 0.2), M.LOGS_H)
			yard = {"banker": Vector3(0, 0.18, 0)}
			b.footprint = Vector2(0.45, 0.35)
	b.meta["yard"] = yard


## A table of planks, waist-high, `wide`.
static func _table(b: G._B, at: Vector3, wide: float) -> void:
	for x: float in [-wide * 0.42, wide * 0.42]:
		for z: float in [-0.08, 0.08]:
			b.beam(at + Vector3(x, 0, z), at + Vector3(x, 0.2, z), 0.018, 4, M.TIMBER)
	b.box(at + Vector3(0, 0.2, 0), Vector3(wide, 0.03, 0.22), M.PLANKS)


## Four posts and a pole along each side, `wide` square, `high`: whichever way
## one looks at it, what hangs in it hangs between poles. (Pale and a pixel
## thick: thinner they are lost against the grass, and things hang on air.)
static func _rack(b: G._B, at: Vector3, wide: float, high := LINE) -> void:
	var k := wide * 0.5
	var was := b.tint
	b.tint = Color(1.5, 1.35, 1.1)
	for x: float in [-k, k]:
		for z: float in [-k, k]:
			b.beam(at + Vector3(x * 1.08, 0, z * 1.08), at + Vector3(x, high + 0.03, z), 0.027, 4, M.TIMBER)
		b.beam(at + Vector3(x, high, -k - 0.05), at + Vector3(x, high, k + 0.05), 0.025, 4, M.TIMBER)
		b.beam(at + Vector3(-k - 0.05, high, x), at + Vector3(k + 0.05, high, x), 0.025, 4, M.TIMBER)
	b.beam(at + Vector3(-k, high, -k), at + Vector3(k, high, k), 0.022, 4, M.TIMBER)
	b.tint = was
