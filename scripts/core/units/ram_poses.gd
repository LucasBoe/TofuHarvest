class_name RamPoses
extends RefCounted
## The pictures of the men at a battering ram (Rams): both hands on the trunk,
## stooping for it, leaning back and throwing themselves forward with it.
##
## Each is put together from the man's own body (his sprite sheet: legs, back
## and head as drawn), his arms taken off and drawn anew in his own sleeve's
## and skin's colours - nothing here has a colour he does not wear. The sheet
## is a copy of his ordinary one, cell for cell, with the first rows
## overdrawn: so it can be put on and taken off his figure at any moment.

## Rows: hands down on the trunk before him (he is behind it, or beside), or
## up at it behind him (he is on the eye's side of it); for each four steps,
## and four of the work (Act).
const DOWN := 0
const UP := 2
enum Act { STOOP, RISE, BACK, THRUST }

const CELL := Spearmen.CELL
const N := Spearmen.FRAMES
## Room on either side of the body for arms and lean.
const PAD := 3
const HAND_BACK := Color("de946a")

static var _made := {}


## The sheet for one whose ordinary one is `plain` (`fw` x `fh` cells, `feet`
## pixel rows below the feet), his body drawn in `body`.
static func sheet(plain: Texture2D, body: String, fw: int, fh: int, feet: int, shield: bool, rival: bool) -> Texture2D:
	var key := [plain, shield]
	if _made.has(key):
		return _made[key]
	var npc := Villagers.rgba(load(body))
	if rival:
		npc = Spearmen._recoloured(npc)
	var slung := Spearmen._slung_image(rival) if shield else null
	var fresh := Image.create_empty(fw * N, fh * 4, false, Image.FORMAT_RGBA8)
	var at := Vector2i(fw / 2 - CELL.x / 2 - PAD, fh - feet - CELL.y)
	for up: bool in [false, true]:
		for f in N:
			for act: bool in [false, true]:
				var fig := _act(npc, f, up, slung) if act else _step(npc, f, up, slung)
				var row := (UP if up else DOWN) + int(act)
				fresh.blend_rect(fig, Rect2i(Vector2i.ZERO, fig.get_size()), Vector2i(f * fw, row * fh) + at)
	fresh = Villagers.outlined(fresh, fw, fh)
	var img := plain.get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.blit_rect(fresh, Rect2i(Vector2i.ZERO, fresh.get_size()), Vector2i.ZERO)
	_made[key] = ImageTexture.create_from_image(img)
	return _made[key]


## Walk frame `f`, his hands on the trunk.
static func _step(npc: Image, f: int, up: bool, slung: Image) -> Image:
	var bob := f % 2
	var out := _blank()
	_sling(out, slung, Vector2i(0, bob))
	_body(out, npc, Spearmen.ROW_WALK, f, bob)
	_arms(out, npc, Vector2i(0, bob), up)
	return out


static func _act(npc: Image, act: int, up: bool, slung: Image) -> Image:
	var out := _blank()
	match act:
		Act.STOOP, Act.RISE:
			# (The body's own bend, a second hand beside the first.)
			var f := 3 if act == Act.STOOP else 2
			_sling(out, slung, Vector2i(1, 3 if act == Act.STOOP else 1))
			out.blend_rect(npc, _cell(Villagers.ROW_PUT, f), Vector2i(PAD, 0))
			var hand := Vector2i(10, 11) if act == Act.STOOP else Vector2i(9, 11)
			_dot(out, hand + Vector2i(-2, 0), HAND_BACK)
			_dot(out, hand + Vector2i(-2, -1), npc.get_pixel(9, 7))
		Act.BACK:
			# Legs braced wide, all his weight hanging back.
			_sling(out, slung, Vector2i(-2, 1))
			_legs(out, npc, 0)
			_top(out, npc, 9, -1, 1)
			_arms(out, npc, Vector2i(-1, 1), up, 1)
		Act.THRUST:
			_sling(out, slung, Vector2i(1, 1))
			_legs(out, npc, 0)
			_top(out, npc, 9, 1, 1)
			_arms(out, npc, Vector2i(1, 1), up, 1)
	return out


static func _blank() -> Image:
	return Image.create_empty(CELL.x + PAD * 2, CELL.y, false, Image.FORMAT_RGBA8)


static func _cell(row: int, f: int) -> Rect2i:
	return Rect2i(f * CELL.x, row * CELL.y, CELL.x, CELL.y)


static func _sling(out: Image, slung: Image, by: Vector2i) -> void:
	if slung:
		out.blend_rect(slung, Rect2i(Vector2i.ZERO, slung.get_size()), Spearmen.SLUNG_AT + by + Vector2i(PAD, 0))


## A walk frame without its arms (they swing beside the body: `bob` rows lower
## on every other step).
static func _body(out: Image, npc: Image, row: int, f: int, bob: int) -> void:
	for y in CELL.y:
		for x in CELL.x:
			if y >= 6 + bob and y <= 8 + bob and (x >= 9 or x <= 3):
				continue
			_dot(out, Vector2i(x, y), npc.get_pixel(f * CELL.x + x, row * CELL.y + y))


## The wide stance's legs (the thrust's own), and the standing body down to
## row `to` set over them: leaning by `lean` pixels at the head, half of it at
## the chest, `low` rows lower.
static func _legs(out: Image, npc: Image, by: int) -> void:
	for y in range(9, CELL.y):
		for x in CELL.x:
			_dot(out, Vector2i(x + by, y), npc.get_pixel((N - 1) * CELL.x + x, Spearmen.ROW_STAB * CELL.y + y))


static func _top(out: Image, npc: Image, to: int, lean: int, low: int) -> void:
	for y in to:
		for x in CELL.x:
			if y >= 6 and (x >= 9 or x <= 3):
				continue
			var by := lean * 2 if y < 6 else lean
			_dot(out, Vector2i(x + by, y + low), npc.get_pixel(x, y))


## Both arms from a shoulder moved `by` from where it is standing: down before
## him, or up; `far`: stretched so much farther.
static func _arms(out: Image, npc: Image, by: Vector2i, up: bool, far := 0) -> void:
	var sleeve := npc.get_pixel(9, 7)
	var skin := npc.get_pixel(9, 8)
	var back := npc.get_pixel(6, 7)
	if up:
		_dot(out, by + Vector2i(9, 6), sleeve)
		_dot(out, by + Vector2i(10 + far, 5), skin)
		if far > 0:
			_dot(out, by + Vector2i(10, 5), sleeve)
		_dot(out, by + Vector2i(3, 7), back)
		_dot(out, by + Vector2i(3, 6), back)
		_dot(out, by + Vector2i(2, 5), HAND_BACK)
		return
	_dot(out, by + Vector2i(9, 7), sleeve)
	if far > 0:
		_dot(out, by + Vector2i(10, 7), sleeve)
	_dot(out, by + Vector2i(10 + far, 8), skin)
	_dot(out, by + Vector2i(6, 7), sleeve)
	_dot(out, by + Vector2i(7, 8), sleeve)
	_dot(out, by + Vector2i(8, 8), HAND_BACK)


static func _dot(out: Image, at: Vector2i, c: Color) -> void:
	at.x += PAD
	if c.a > 0.5 and at.x >= 0 and at.x < out.get_width() and at.y >= 0 and at.y < out.get_height():
		out.set_pixelv(at, c)
