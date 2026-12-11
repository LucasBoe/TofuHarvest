class_name FigureSheet
extends RefCounted
## A character's sheet of `cell`-sized frames in rows: row 0 the walk (its
## frame 0 also standing), the rows below poses (sitting, a strike, lying).
## A row's frames go from the left up to its first empty cell, so a row can
## be any length up to the sheet's width. The figure stands on each cell's
## bottom row.
## A sheet can also be one strip: every row's cells one after the other,
## each row the same number of slots (empty ones too) - build() with the
## number of rows lays it out in rows.
## Built for a Sprite3D (hframes = columns, vframes = rows): every cell
## widened so the figure (row 0's columns) sits in the middle - flipped, it
## mirrors in place - with a pixel of room for the dark outline.
## (Sheets and their layout: sprites/characters/placeholders/README.md.)

## The built sheet: outlined, (cell_size * columns, rows).
var image: Image
## A built cell's size, the outline's room included.
var cell_size := Vector2i.ZERO
var columns := 0
## Frames in each row.
var counts := PackedInt32Array()
## The figure as it stands (row 0): its width and its height from the
## cell's bottom, in pixels.
var figure := Vector2i.ZERO
## The art's own cell, and how far right each was moved to centre it.
var source_cell := Vector2i.ZERO
var shift := 0


static func build(art: Texture2D, cell: Vector2i, strip_rows := 0) -> FigureSheet:
	var src := _rows_of(Villagers.rgba(art), cell, strip_rows)
	var s := FigureSheet.new()
	s.columns = maxi(1, src.get_width() / cell.x)
	var rows := maxi(1, src.get_height() / cell.y)
	for r in rows:
		var n := 0
		while n < s.columns and not _empty(src, Rect2i(n * cell.x, r * cell.y, cell.x, cell.y)):
			n += 1
		s.counts.append(maxi(n, 1))
	# Row 0's columns (and top) over its frames: where the figure stands.
	var x0 := cell.x
	var x1 := -1
	var y0 := cell.y
	for f in s.counts[0]:
		for y in cell.y:
			for x in cell.x:
				if src.get_pixel(f * cell.x + x, y).a > 0.5:
					x0 = mini(x0, x)
					x1 = maxi(x1, x)
					y0 = mini(y0, y)
	if x1 < 0:
		x0 = 0
		x1 = cell.x - 1
		y0 = 0
	# Widened to centre it: `mid2` its middle doubled (in pixel edges), `w`
	# the width that has it in the middle; a figure left of the cell's
	# middle moves right by half the difference.
	var mid2 := x0 + x1 + 1
	var w := maxi(mid2, 2 * cell.x - mid2)
	var shift := (w - mid2) / 2
	s.source_cell = cell
	s.shift = shift
	s.figure = Vector2i(x1 - x0 + 1, cell.y - y0)
	s.cell_size = Vector2i(w + 2, cell.y + 2)
	var img := Image.create_empty(s.cell_size.x * s.columns, s.cell_size.y * rows, false, Image.FORMAT_RGBA8)
	for r in rows:
		for c in s.counts[r]:
			img.blit_rect(src, Rect2i(c * cell.x, r * cell.y, cell.x, cell.y),
				Vector2i(c * s.cell_size.x + 1 + shift, r * s.cell_size.y + 1))
	s.image = Villagers.outlined(img, s.cell_size.x, s.cell_size.y)
	return s


## Frame `i` of row `row` as the sprite counts frames.
func frame(row: int, i: int) -> int:
	return row * columns + clampi(i, 0, counts[row] - 1)


## Art drawn in this sheet's cells (the same size, cell for cell over the
## figure's frames - a swing's trail) laid out like the built sheet, with
## no outline: shown on a sprite over the figure's, it lines up.
func overlay(art: Texture2D) -> Image:
	var src := Villagers.rgba(art)
	var cols := maxi(1, src.get_width() / source_cell.x)
	var rows := maxi(1, src.get_height() / source_cell.y)
	var img := Image.create_empty(cell_size.x * cols, cell_size.y * rows, false, Image.FORMAT_RGBA8)
	for r in rows:
		for c in cols:
			img.blit_rect(src, Rect2i(c * source_cell.x, r * source_cell.y, source_cell.x, source_cell.y),
				Vector2i(c * cell_size.x + 1 + shift, r * cell_size.y + 1))
	return img


## More rows from another sheet in this one's cells (a scene's own poses
## for the figure), laid out below its rows - outlined, each figure where
## this sheet's stand - each row's frames up to its first empty cell.
func add_rows(art: Texture2D) -> void:
	var src := Villagers.rgba(art)
	var cw := source_cell.x
	var ch := source_cell.y
	var src_cols := src.get_width() / cw
	var more := src.get_height() / ch
	if more <= 0 or src_cols <= 0:
		return
	var cols := maxi(columns, src_cols)
	var add := Image.create_empty(cell_size.x * cols, cell_size.y * more, false, Image.FORMAT_RGBA8)
	for r in more:
		var n := 0
		while n < src_cols and not _empty(src, Rect2i(n * cw, r * ch, cw, ch)):
			add.blit_rect(src, Rect2i(n * cw, r * ch, cw, ch),
				Vector2i(n * cell_size.x + 1 + shift, r * cell_size.y + 1))
			n += 1
		counts.append(maxi(n, 1))
	add = Villagers.outlined(add, cell_size.x, cell_size.y)
	var img := Image.create_empty(cell_size.x * cols, image.get_height() + add.get_height(), false, Image.FORMAT_RGBA8)
	img.blit_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), Vector2i.ZERO)
	img.blit_rect(add, Rect2i(Vector2i.ZERO, add.get_size()), Vector2i(0, image.get_height()))
	image = img
	columns = cols


## One cell of the built sheet (outlined), e.g. to turn it on its side.
func cell_image(row: int, i: int) -> Image:
	return image.get_region(Rect2i(i * cell_size.x, row * cell_size.y, cell_size.x, cell_size.y))


## A one-row strip of `rows` animations, each as many cells as the others,
## laid out a row each (any other sheet as it is).
static func _rows_of(src: Image, cell: Vector2i, rows: int) -> Image:
	var cols := src.get_width() / cell.x
	if rows <= 1 or src.get_height() / cell.y != 1 or cols < rows or cols % rows != 0:
		return src
	var per := cols / rows
	var img := Image.create_empty(per * cell.x, rows * cell.y, false, Image.FORMAT_RGBA8)
	for r in rows:
		img.blit_rect(src, Rect2i(r * per * cell.x, 0, per * cell.x, cell.y), Vector2i(0, r * cell.y))
	return img


static func _empty(img: Image, r: Rect2i) -> bool:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if img.get_pixel(x, y).a > 0.5:
				return false
	return true
