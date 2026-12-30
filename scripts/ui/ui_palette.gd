class_name UIPalette
## Colours of the default UI theme (see tools/build_ui_theme.gd).
## Warm near-black plum panels, brown / tan frames with a cream highlight,
## small saturated accents for bars and currencies.

# Frames
const INK := Color("120c10")          # outermost outline, text shadow
const FRAME_DARK := Color("5c3f30")   # recessed rims, bar lips
const FRAME := Color("a9825a")        # main frame line
const FRAME_LIGHT := Color("e6cf9c")  # frame highlight, hover ring

# Fills
const BG := Color("261b20")           # panel fill
const BG_LIGHT := Color("33252a")     # panel inner highlight
const SLOT := Color("170f13")         # recessed slot fill
const SLOT_RIM := Color("2f2226")     # slot bottom / right rim
const BUTTON := Color("4a3329")       # raised button fill
const BUTTON_HI := Color("6b4a36")    # button top highlight
const BUTTON_HOVER := Color("5a3e30")
const BUTTON_HOVER_HI := Color("82603f")
const DISABLED := Color("3a3133")
const DISABLED_FRAME := Color("665a56")

# Text
const TEXT := Color("f0e2c2")
const TEXT_DIM := Color("9c8a74")
const TEXT_DISABLED := Color("6a5c56")
const TEXT_DARK := Color("1e1418")    # on light chips

# Accents
const GOLD := Color("eab53e")
const HP := Color("93cf4c")
const SP := Color("4aa6cf")
const XP := Color("d24a40")
const ENEMY := Color("b04fd0")         # enemies' health bars (never a friend's)
const THEIRS := SP                     # other players' health bars (a game with others)


## The icon at `path` on a square at least `side` pixels big, centred on whole
## pixels: a smaller or narrower one (the 10x7 fish) is padded, not
## stretched. Null if there is none. Show it unscaled (TextureRect
## STRETCH_KEEP), so it keeps the UI's pixel size.
static func icon(path: String, side := 12) -> Texture2D:
	if not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = load(path)
	if tex.get_width() == tex.get_height() and tex.get_width() >= side:
		return tex
	var src := tex.get_image()
	if src.is_compressed():
		src.decompress()
	src.convert(Image.FORMAT_RGBA8)
	var n := maxi(side, maxi(src.get_width(), src.get_height()))
	var img := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	img.blit_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), (Vector2i(n, n) - src.get_size()) / 2)
	return ImageTexture.create_from_image(img)
