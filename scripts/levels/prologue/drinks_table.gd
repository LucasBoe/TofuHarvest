@tool
class_name DrinksTable
extends Node3D
## A side table with a decanter and two cups (placeholder pixel art): the
## player pours (pour(): `poured`, the cups filled) and takes them (take():
## gone from the table - into his hands, cups_texture()).
## Clickable as a level figure (sprite(), map_position()).

## The two cups in the player's hands (one each side), filled.
const CUPS := [
	"#r#...#r#",
	".#.....#.",
	"###...###",
]

## The same cups dropped: one on its side, its wine running out; the
## other landed upright, empty.
const CUPS_FALLEN := [
	"#.##......#.#",
	"####rr.....#.",
	"#.##......###",
]

signal poured

var filled := false
var taken := false

var _sprite: Sprite3D

const ROWS := [
	"....##.......",
	"...#gg#......",
	"...#rr#......",
	"..#rrrr#.....",
	"..#rrrr#.#..#",
	"..#rrrr##c##c",
	"#############",
	"#wwwwwwwwwww#",
	"#############",
	".#.........#.",
	".#.........#.",
	".#.........#.",
	".##.......##.",
]


func _ready() -> void:
	_sprite = Sprite3D.new()
	_sprite.name = "Table"
	_sprite.pixel_size = CameraController.SPRITE_PIXEL
	_sprite.centered = false
	_sprite.offset = Vector2(-6, -1)
	_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_sprite.shaded = true
	_sprite.texture = ImageTexture.create_from_image(_image(false, false))
	Villagers.lit(_sprite)
	add_child(_sprite)


func sprite() -> Sprite3D:
	return _sprite


func map_position() -> Vector2:
	return Vector2(global_position.x, global_position.z)


## The player pours: the cups fill.
func pour() -> void:
	if filled:
		return
	filled = true
	_sprite.texture = ImageTexture.create_from_image(_image(true, false))
	poured.emit()


## The player takes the cups: they leave the table.
func take() -> void:
	taken = true
	_sprite.texture = ImageTexture.create_from_image(_image(filled, true))


## The cups as he carries them (CUPS) - or dropped (CUPS_FALLEN).
static func cups_texture(fallen := false) -> Texture2D:
	var rows: Array = CUPS_FALLEN if fallen else CUPS
	var img := Image.create_empty((rows[0] as String).length(), rows.size(), false, Image.FORMAT_RGBA8)
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			if row[x] == "#":
				img.set_pixel(x, y, Color(0.86, 0.66, 0.28))
			elif row[x] == "r":
				img.set_pixel(x, y, Color(0.55, 0.08, 0.12))
	return ImageTexture.create_from_image(Villagers.outlined(_padded(img), img.get_width() + 2, img.get_height() + 2))


static func _padded(img: Image) -> Image:
	var out := Image.create_empty(img.get_width() + 2, img.get_height() + 2, false, Image.FORMAT_RGBA8)
	out.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i.ONE)
	return out


## `full`: the cups filled; `gone`: the cups taken (the right end of the
## table top bare).
static func _image(full: bool, gone: bool) -> Image:
	var img := Image.create_empty(13, ROWS.size(), false, Image.FORMAT_RGBA8)
	var cols := {
		"#": Color(0.13, 0.1, 0.11),
		"r": Color(0.5, 0.1, 0.14),
		"g": Color(0.78, 0.6, 0.3),
		"c": Color(0.62, 0.12, 0.16) if full else Color(0.86, 0.66, 0.28),
		"w": Color(0.46, 0.29, 0.17),
	}
	for y in ROWS.size():
		var row: String = ROWS[y]
		for x in row.length():
			var c := row[x]
			if gone and x >= 8 and y in [4, 5]:
				continue
			if cols.has(c):
				img.set_pixel(x, y, cols[c])
	return img
