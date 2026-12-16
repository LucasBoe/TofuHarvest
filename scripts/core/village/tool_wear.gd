class_name ToolWear
extends RefCounted
## Tools (the stock's "tools", RES): work wears them out. The user's design
## (2026-12-14):
## - The metal-tool jobs wear tools (Villagers.TOOL_JOBS): woodcutters (axe),
##   farmers (hoe), reedcutters (sickle), diggers (spade), masons (pickaxe),
##   carpenters and boatwrights (hammer), and helpers felling a tree where a
##   site goes. Gatherers pick by hand and fishers use a rod; apprentices
##   only learn the motions. Only the strokes count (Villagers._tool_work),
##   not the walking and carrying.
## - The stock is all the tools the village has. A tool lasts WORK_LIFE
##   seconds of strokes (about six in-game days of one worker's steady
##   work); worn ones are replaced from the stock unseen, the way food and
##   torch wood are used up (Villagers._upkeep): whole units, out of the
##   storage or pile nearest the work.
## - None left: the tool jobs go at SLOW of their speed (twice the strokes
##   for a load, a unit, a tree), a red-ringed tools icon over each of them
##   while they work (mark), the count red in the resource bar.
## - Starting stock: Economy.START (8).
## - Wear by job (rates, Economy.wear_rates): the resource bar's tooltip
##   lists each job's share per day ("Woodcamp -0.8, Farm -0.4") - the whole
##   tools taken (as Economy.WORN) are too few a day to tell who wore them.
## Tools are an ordinary good otherwise: kept in the storages
## (Buildings.STORED), carried like the others, taken into the lord's
## saddlebags. Whatever brings some (a trade, the smithy) adds them with
## add(), or Storage.deposit / the lord putting them into a storage - not
## Economy.add alone, which leaves no tool lying anywhere to be taken.
##
## For a story: count(), is_low() / is_out(), and the signals running_low,
## ran_out, restocked (from Land: map.villagers().tools).

## The stock fell to LOW or below (from above): time to fetch more.
## (Whatever took them: wear, or the lord loading them.)
signal running_low(count: int)
## The last tool wore out (or was taken): tool work goes at SLOW.
signal ran_out
## Tools again after there were none: full speed.
signal restocked(count: int)

const RES := "tools"
## Seconds of strokes one tool lasts: six in-game days of an average
## worker's strokes (measured in the sandbox: a woodcutter strikes ~58 s a
## day, a farmer ~23 s - more walking; a carpenter ~2 s per unit hammered
## in). A woodcamp and a farm (four at work) wear about 0.6 tools a day
## (doubled from three days after the 2026-12-15 playtest).
const WORK_LIFE := 6.0 * 45.0
## The stock is low at this many or fewer.
const LOW := 2
## Work speed of the tool jobs while there are no tools.
const SLOW := 0.5
## Wear rates (rates) are averaged over this many in-game days, at least
## RATE_MIN_SPAN of them (a fresh start doesn't make a day of a minute), in
## slices of RATE_SLICE.
const RATE_WINDOW := 1.0
const RATE_MIN_SPAN := 0.25
const RATE_SLICE := 0.02
## The mark over a worker without a tool: the tools icon in a red ring.
const ICON := "res://sprites/icons/icon_%s.png" % RES
const MARK_RING := Color("d24a40")
const MARK_INK := Color(0.07, 0.05, 0.04)

var economy: Economy:
	set(e):
		if economy == e:
			return
		if economy and economy.changed.is_connected(_on_changed):
			economy.changed.disconnect(_on_changed)
			economy.wear_rates.erase(RES)
		economy = e
		if economy:
			economy.changed.connect(_on_changed)
			economy.wear_rates[RES] = rates
			_reset()
var storage: Storage
## Wear not taken out of the stock yet (tools; whole units go).
var _due := 0.0
## The rates' clock (in-game days, tick), the day they count from, past
## slices [day, {activity: tools worn}] and the one filling now.
var _day := 0.0
var _since := 0.0
var _log: Array = []
var _slice := {}
var _slice_day := 0.0
var _low := false
var _out := false
## Dev: tool seconds worked since the start, by activity (`tools` command).
var worked := {}

static var _mark_tex: Texture2D


func count() -> int:
	return economy.amount(RES) if economy else 0


func is_low() -> bool:
	return count() <= LOW


func is_out() -> bool:
	return count() <= 0


## Work speed of a tool job now (SLOW without tools).
func speed() -> float:
	return SLOW if is_out() else 1.0


## `secs` of strokes by `activity` (its share in rates) at map position
## `at`: once a whole tool is worn, one goes out of the store nearest `at`
## (as Economy.WORN). No tools left: nothing wears (the old ones are worn
## out).
func wear(secs: float, activity: String, at: Vector2) -> void:
	worked[activity] = float(worked.get(activity, 0.0)) + secs
	if is_out():
		_due = 0.0
		return
	var d := secs / WORK_LIFE
	_due = minf(_due + d, 2.0)
	_slice[activity] = float(_slice.get(activity, 0.0)) + d
	while _due >= 1.0 and _take_one(Economy.WORN, at):
		_due -= 1.0


## `days` in-game days passed (Villagers, every frame): the rates' clock.
func tick(days: float) -> void:
	_day += days
	if _day - _slice_day >= RATE_SLICE:
		if not _slice.is_empty():
			_log.append([_slice_day, _slice])
			_slice = {}
		_slice_day = _day
	while not _log.is_empty() and float(_log[0][0]) < _day - RATE_WINDOW:
		_log.pop_front()


## Tools worn per in-game day by activity, over the last RATE_WINDOW
## (Economy.wear_rates: the resource bar's tooltip).
func rates() -> Dictionary:
	var sum := _slice.duplicate()
	for e: Array in _log:
		var worn: Dictionary = e[1]
		for a: String in worn:
			sum[a] = float(sum.get(a, 0.0)) + float(worn[a])
	var span := clampf(_day - _since, RATE_MIN_SPAN, RATE_WINDOW)
	for a: String in sum:
		sum[a] = float(sum[a]) / span
	return sum


## `n` tools come in at map position `at`: into the storage with room
## nearest it, the rest set down loose there (a trade, the smithy).
func add(n: int, at: Vector2, activity := "") -> void:
	if n <= 0:
		return
	if storage:
		storage.deposit(RES, n, at, storage.storage_with_room(at, RES), false, activity)
	elif economy:
		economy.add(RES, n, false, activity)


## Takes `n` tools away (from the stores nearest `at`); returns how many it
## could.
func remove(n: int, at: Vector2, activity := "") -> int:
	var k := 0
	while k < n and _take_one(activity, at):
		k += 1
	return k


## Dev (`tools [n]`): sets the stock to `n` (added at / taken from near
## `at`); returns a line about the stock and its wear.
func dev_set(n: int, at: Vector2) -> String:
	var have := count()
	if n > have:
		add(n - have, at, "Dev")
	elif n < have:
		remove(have - n, at, "Dev")
	return describe()


func describe() -> String:
	var parts := PackedStringArray()
	for a: String in worked:
		parts.append("%s %.0f s" % [a, float(worked[a])])
	return "Tools: %d (low at %d%s), wearing %.2f of the next; strokes so far: %s" % [
		count(), LOW, ", OUT: tool work at half speed" if is_out() else "", _due,
		", ".join(parts) if not parts.is_empty() else "none"]


## The mark over a worker without a tool: a billboard (unshaded, hidden),
## anchored at its bottom middle.
static func mark() -> Sprite3D:
	if _mark_tex == null:
		_mark_tex = ImageTexture.create_from_image(_ringed(_ringed(_icon_image(), MARK_RING), MARK_INK))
	var s := Sprite3D.new()
	s.texture = _mark_tex
	s.pixel_size = CameraController.SPRITE_PIXEL
	s.centered = false
	s.offset = Vector2(-floorf(_mark_tex.get_width() * 0.5), 0)
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = false
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.visible = false
	return s


func _reset() -> void:
	_due = 0.0
	_log.clear()
	_slice = {}
	_slice_day = _day
	_since = _day
	_low = is_low()
	_out = is_out()


func _on_changed(resource: String, amount: int, delta: int) -> void:
	if resource != RES:
		return
	if delta == 0:
		_reset() # (set anew: Economy.reset)
		return
	var low := amount <= LOW
	var out := amount <= 0
	if low and not _low:
		_low = true
		running_low.emit(amount)
	elif not low:
		_low = false
	if out and not _out:
		_out = true
		_due = 0.0
		ran_out.emit()
	elif not out and _out:
		_out = false
		restocked.emit(amount)


## One tool out of the store nearest `at` (with no Storage: the stock). None
## lying anywhere to be taken (on a hauler's head just now): false, and the
## wear waits for it.
func _take_one(activity: String, at: Vector2) -> bool:
	if storage:
		var src := storage.source(RES, at, at)
		return not src.is_empty() and storage.withdraw(src[1], RES, 1, false, activity)
	return economy != null and economy.take(RES, 1, false, activity)


static func _icon_image() -> Image:
	var img: Image
	if ResourceLoader.exists(ICON):
		img = Villagers.rgba(load(ICON))
		var used := img.get_used_rect()
		if used.size.x > 0:
			img = img.get_region(used)
	else:
		img = Image.create(8, 8, false, Image.FORMAT_RGBA8)
		img.fill(Color(0.6, 0.6, 0.62))
	return img


## `src` with a 1 px ring of `col` around its picture (one pixel bigger on
## every side).
static func _ringed(src: Image, col: Color) -> Image:
	var img := Image.create(src.get_width() + 2, src.get_height() + 2, false, Image.FORMAT_RGBA8)
	img.blit_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), Vector2i.ONE)
	var out := img.duplicate() as Image
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.5:
				continue
			for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q := Vector2i(x, y) + o
				if q.x >= 0 and q.y >= 0 and q.x < img.get_width() and q.y < img.get_height() \
						and img.get_pixel(q.x, q.y).a > 0.5:
					out.set_pixel(x, y, col)
					break
	return out
