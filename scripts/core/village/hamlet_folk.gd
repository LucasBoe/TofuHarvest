class_name HamletFolk
extends Node3D
## The neighbouring hamlet's folk (Village.hamlet_ids) - a town, Jon's
## village. Not the clan's people - they live there: most have work (their
## post: in the fields, at the woodcamp, the reedcamp, the carpenter's, the
## gatherer's), worked at as the villagers do (Villagers.work_frame_at, the
## strokes' bits and the axe's chop: Villagers.work_hit_at), a break in the
## town between bouts; at night they stay in the town. The rest potter about
## between the well and the huts. One of them stands by the well and wants a word: a "!" floats
## over their head (from afar too, once the hamlet has been seen). When the
## player walks up, a speech bubble opens over them (SpeechBubble) with what
## they say; once it is said, the player's answers pop up in a bubble of their
## own (tinted, under the lord's feet). The picked one is what the lord says
## there, then the talker answers. The camera frames the talk; walking off
## closes it. Sent to them again (a right click on them while he stands by),
## the lord talks again.
##
## The talker is the clan's first recruit: RECRUIT_NAME, a master mason
## (Buildings.CRAFTS). Asked to come, they name their price - want_n of
## want_res (WANT_N wood) brought on the lord's horse (his pack:
## StorageVisit) - and say it again while it is unmet; the "!" is gone
## meanwhile. Once he carries it the "!" is back, and in the talk he pays
## or not yet (his answer hands it over: StorageVisit.hand_over, the goods
## flying off the horse to them), and they come: they walk after the lord,
## his way, in his file, until he reaches home (home_reached; else the
## village's central fire, within HOME_NEAR);
## there they walk up to it, leave the hamlet and join the village
## (Villagers.join). If he
## gets more than WAIT_FAR ahead they stop and wait, a "!" over them, until
## he is back within WAIT_BACK.
## Dev: the console's `recruit` (_cmd_recruit) tells how far it got and
## walks it through.

const MARK := preload("res://sprites/ui/exclamation.png")
## Aremol's smoke and lights (a town of townhouses only).
const TOWN_LIFE := preload("res://scripts/core/village/town_life.gd")
## Aremol's open walks (the folk keep out from under the roofs; TownWalks).
const TOWN_WALKS := preload("res://scripts/core/village/town_walks.gd")
## Town spots to stand about at: in sight, this far apart, so many at most.
const TOWN_SPOT_GAP := 1.6
const TOWN_SPOTS := 90
## How far a townsman strolls to the next spot at most (m).
const TOWN_STROLL := 9.0
## The "!" - its red fill drawn in MARK_FILL - flashes MARK_FLASH and hops a
## pixel on every beat: MARK_SLOW times a second from MARK_FAR away or more,
## faster the closer the player gets, up to MARK_FAST at talking distance;
## lit for MARK_LIT of each beat.
const MARK_FAR := 14.0
const MARK_SLOW := 1.0
const MARK_FAST := 4.0
const MARK_LIT := 0.35
const MARK_FILL := UIPalette.GOLD
const MARK_FLASH := Color("fff6c8")
## How many live there: COUNT, and one more for each hut, up to COUNT_MAX;
## the first is the one by the well.
const COUNT := 3
const COUNT_MAX := 12
## The same in a town of townhouses (Aremol): out on its walks and squares
## - as many as TOWN_FOLK's pick (B in use, the recommendation 2026-12-23;
## --townlife=folk:A overrides), two for each home at most.
const TOWN_FOLK := {"A": 26, "B": 36, "C": 46}
## Of them (by day) this share carries goods about: from the piers (fish,
## reed, wood), the hall (food, bread) and the yard (planks) to the hall,
## the homes and the yard - a while at each end; a fisher back from the
## lake carries the catch to the hall.
const TOWN_HAULERS := 0.65
const HAUL_SPEED := 0.95
const PICK_UP := Vector2(0.8, 1.6)
const SET_DOWN := Vector2(0.8, 1.4)
const HAUL_REST := 0.25 # (now and then a longer stop between loads)
## Their looks, [tunic, hair]: brighter than the clan's browns. (The talker,
## RECRUIT_NAME, is drawn as the village's specialists are instead,
## _specialist; the first look is theirs only if that sheet is missing.)
const LOOKS := [
	[Color("4a90b0"), Color("d9823b")],
	[Color("c0573e"), Color("3a2a20")],
	[Color("d0a040"), Color("e8dcc0")],
	[Color("5e9a5a"), Color("5a3a24")],
	[Color("b06a9a"), Color("2c2018")],
	[Color("3f7f86"), Color("c9a35a")],
	[Color("c98a3a"), Color("7a4a2a")],
	[Color("7a6ab0"), Color("b8b0a0")],
	[Color("a8a04a"), Color("402c1c")],
	[Color("4f6fa8"), Color("8a5a30")],
]
## Work: what is done at each of the town's work places, and by how many
## (Villagers.WORK kinds; the farm's in its fields, each field its own).
const POSTS := {
	"farm": ["hoe", 2], "woodcamp": ["axe", 2], "reedcamp": ["sickle", 2],
	"carpenter": ["axe", 1], "gatherers": ["pick", 1],
}
## At their post this long (s, range), then a break: this many spots in the
## town (range), then back - by day; at night they stay in the town.
const WORK_TIME := Vector2(40.0, 90.0)
const BREAK_STOPS := Vector2i(1, 1)
## Where they stand round their work place (m, range from it).
const POST_OFF := Vector2(1.3, 1.9)
## The sheet's (Villagers.SHEET) skin, and its hair and tunic browns
## the new colours are matched to (darker browns get darker colours).
const SKIN := "f7be73"
const HAIR_BROWN := Color("8c714a")
const TUNIC_BROWN := Color("94754d")
const SRC_W := Villagers.SRC_W
const SRC_H := Villagers.SRC_H
const FRAMES := Villagers.FRAMES
## Built frames: a pixel of room around the figure (top, sides) for the outline.
const FRAME_W := SRC_W + 2
const FRAME_H := SRC_H + 1
## Pottering about: walking speed, and walk frames per second at it (faster
## walks step faster, up to WALK_FPS_MAX).
const SPEED := 1.1
const WALK_FPS := 8.0
const WALK_FPS_MAX := 14.0
## The player this close to the talker opens the bubble; this far closes it.
const TALK_NEAR := 2.4
const TALK_FAR := 3.6
## Spare room over the bubble while the camera frames a talk (screen px).
const FRAME_ROOM := 48.0
## The lord's bubble hangs this far under his feet (screen px).
const REPLY_GAP := 6.0
## How long the lord's line stays up (once typed) before the talker answers.
const REPLY_BEAT := 0.7
## The lord mumbles a little deeper than the hamlet folk (pitch).
const LORD_VOICE := 0.8
## Longest line in either bubble (UI pixels, about 40 letters).
const LINE_W := 320
## What the talker says: id -> [line, [[answer, next id], ...]] ("" ends;
## ~tildes~ make words wave, SpeechBubble; {want} is the price, "5 wood").
## A line without answers stays up END_BEAT once typed, then the talk ends.
## Where a talk starts: _entry(); "want" turns into "want_met" once the want
## is met. A story can put its own in place of any (`lines`).
const DIALOG := {
	"start": ["oh! someone came up the old road. that hasn't happened in ~ages~.",
		[["who are you?", "who"], ["just passing by", "bye"]]],
	"who": ["i'm sten. we're the ~reed folk~ - a few huts and a well, that's all of us.",
		[["nice well", "well"], ["see you around", "bye"]]],
	"well": ["~dug it and lined it myself!~ stone's my trade - i'm a mason.",
		[["come build with us", "ask"], ["thanks!", "bye"]]],
	"ask": ["leave the reed folk? hm. not for ~nothing~.",
		[["what would it take?", "want"]]],
	"want": ["bring me ~{want}~ on your horse. then i'll pack my chisels.",
		[["i'll see to it", ""]]],
	"want_met": ["~{want}~ on your horse? that's my price! well then...",
		[["here, take it", "go"], ["not now", "later"]]],
	"want_again": ["~{want}~ on your horse, my lord. not a splinter less.",
		[["working on it", ""]]],
	"ready": ["you brought ~{want}~? a deal's a deal - i'll come.",
		[["here, take it", "go"], ["not now", "later"]]],
	"later": ["ha. bring it when you can ~spare~ it.", []],
	"go": ["lead the way, my lord. i'm right ~behind~ you.", []],
	"bye": ["safe travels. mind the ~woods~ on your way back.", [["bye", ""]]],
	"again": ["back again? the well's still the ~best water~ around.",
		[["come build with us", "ask"], ["see you", ""]]],
}
## A line without answers (DIALOG) stays up this long once typed.
const END_BEAT := 1.6
## The recruit: their name and craft (Buildings.CRAFTS); they join as a
## master.
const RECRUIT_NAME := "Sten"
const RECRUIT_CRAFT := "mason"
## Their price: this much wood brought on the lord's horse (a full pack:
## PlayerRider.CARRY_MAX), handed over in the talk (want_res, want_n: a
## story may ask another).
const WANT_N := 5
const WANT_RES := "wood"
## Coming along: they walk the way to the lord, no closer than their place
## in his file (WalkPaths.file_room); standing, they set out once he rides
## off or is FOLLOW_LEAVE further, the walk
## planned again as he moves on (FOLLOW_REPLAN) - at FOLLOW_SPEED, a little
## faster than he rides (PlayerRider.speed), so they keep up on the way. More
## than WAIT_FAR behind (sent far ahead, or rough ground) they stop and wait
## until he is back within WAIT_BACK.
const FOLLOW_LEAVE := 1.2
const FOLLOW_REPLAN := 1.0
const FOLLOW_SPEED := 3.3
const WAIT_FAR := 12.0
const WAIT_BACK := 5.0
## The lord within HOME_NEAR of the home fire: the recruit walks up to it,
## to HOME_STAND from it on their side, and joins once within HOME_JOIN (or
## as close as the paths get). If the village can't take them yet, they try
## again after JOIN_RETRY s.
const HOME_NEAR := 4.0
const HOME_STAND := 2.2
const HOME_JOIN := 3.0
const JOIN_RETRY := 1.0
## How far the talker has come with the lord: not talked to yet, talked to,
## asked to come (their want named), coming along, waiting for him, joined.
enum Stage { NEW, MET, ASKED, FOLLOW, WAIT, JOINED }

## A fisher's day (Aremol's, Village.town_piers): ashore, walking to the
## hut's landing, down over its pier, rowing out, the line out, rowing home,
## back up onto the deck.
enum Trip { ASHORE, TO_PIER, DOWN, OUT, FISH, HOME, UP }
## Boats moored at each hut in turn, the mooring the first of them has; one
## a hut is rowed out, the rest stay moored.
const PIER_BOATS := [2, 1, 2, 1]
const PIER_FIRST := [0, 2, 1, 0]
## Seconds at a fishing place, how many places a trip, seconds ashore
## between trips; how far out they go from the hut.
const CAST_TIME := Vector2(20.0, 40.0)
const CASTS := Vector2i(1, 2)
const REST_TIME := Vector2(10.0, 30.0)
const FISH_REACH := Vector2(9.0, 24.0)
## The other boat at a hut is a carrier's (Folk.trader): out across the lake
## this far, a while there loading, back with TRADE_LOAD of a good on deck
## (Boats.refresh_deck); the town's carriers take it off at the pier. A
## fisher comes home with CATCH on deck.
const TRADE_REACH := Vector2(22.0, 40.0)
const TRADE_WAIT := Vector2(8.0, 16.0)
const TRADE_LOAD := Vector2i(4, 6)
const TRADE_GOODS := ["wood", "reed", "planks", "food"]
const CATCH := Vector2i(2, 4)
## Deck goods as carried (Boats' cargo -> the icon on the head).
const CARGO_ICON := {"food": "fish", "reed": "grain", "wood": "wood", "planks": "planks"}
## None sets out with less than this of the working day left (0..1).
const LATE := 0.12

class Folk:
	var sprite: Sprite3D
	var pos := Vector2.ZERO
	var path := PackedVector2Array()
	var path_i := 0
	var wait := 0.0
	var anim := 0.0
	## Their work: where (INF: none), what with (Villagers.WORK kinds),
	## where the strokes land; seconds of it left (> 0: at it), into it, the
	## frame of its row last shown.
	var post := Vector2.INF
	var tool := ""
	var face := Vector2.ZERO
	var work := 0.0
	var work_t := 0.0
	var beat := -1
	## On the way to the post; town spots left to see on a break.
	var to_post := false
	var stops := 0
	## Aremol's fishers: the boat they row (null: none), where they are with
	## it (Trip), seconds left of it, the way down to it (world points, the
	## landing first), how far along; where they stand while off the ground
	## (INF: on it).
	var boat: Boats.Boat
	var trip := Trip.ASHORE
	var trip_t := 0.0
	var gang := PackedVector3Array()
	var gang_i := 0
	var at := Vector3.INF
	var casts := 0
	## Aremol's carriers: hauling at all, the leg (0 to the goods, 1 with
	## them), where to, what they carry ("": nothing; its icon on the head).
	var hauler := false
	var leg := 0
	var load := ""
	## Their sheet with nothing carried; the boat's other trade (above).
	var plain: Texture2D
	var trader := false

var _map: Land
var _lord: PlayerRider
var _overlay: Node2D
var _render_cam: Camera3D
var _rig: CameraController
var _view_cam: Camera3D
var _folk: Array[Folk] = []
## The town's own boats (Village.town_boats: not the clan's).
var _boats: Boats
## Where Aremol's carriers go: [walkable spot, goods taken there] each.
var _sources: Array = []
var _hall: PackedVector2Array = []
var _homes: PackedVector2Array = []
var _yard: PackedVector2Array = []
var _life: Node3D
var _spots := PackedVector2Array()
var _walks = null # (TOWN_WALKS; null: not a town of townhouses)
## Carried loads stamped into a sheet: "sheet:what" -> Texture2D.
var _loaded := {}
var _rng := RandomNumberGenerator.new()
var _mark: Sprite2D
## The talker's bubble, and the lord's (his answers, then what he says).
var _bubble: SpeechBubble
var _reply: SpeechBubble
var _node := ""
var _answers := PackedStringArray()
## After the lord said his answer: where the talk goes next ("" ends) once
## _beat has run out. (A line without answers: the talk ends once _beat has.)
var _said := false
var _next := ""
var _beat := 0.0
var _mark_base: Texture2D
var _mark_lit: Texture2D
var _mark_beat := 0.0
## How far the talker has come with the lord (Stage).
var _stage := Stage.NEW
## The lord's walk orders (PlayerRider.walk_orders) as the last line was
## said: a new one, him standing by the talker, talks again.
var _talk_orders := 0
## Coming along: where the walk after the lord goes (INF: none).
var _goal := Vector2.INF
## The recruit walks after the lord (not standing).
var _trailing := false
## Time until joining is tried again (JOIN_RETRY).
var _join_wait := 0.0
## Dev (`recruit auto`): every talk takes its first answer, the lord rides
## home once the recruit comes along, and how it goes is printed.
var _auto := false
## A story's scene in the hamlet (Chapter I's errand): no "!" and no talk
## from the talker meanwhile (an open one closes).
var quiet := false
## false: the hamlet has no recruit (a story without one - Chapter I): the
## talker is plain folk like the rest, wandering about, no "!" and no talk.
var recruiting := true:
	set(v):
		if v != recruiting:
			recruiting = v
			if _map:
				build()
## The price (see WANT_N).
var want_res := WANT_RES
var want_n := WANT_N
## A story's hooks: `lines` (id -> [line, answers], as DIALOG) in place of
## DIALOG's; `can_talk` (-> bool, unset: always) - no talk opens while it
## says no (another talk is on); `home_reached` (-> bool, unset: the lord
## within HOME_NEAR of the fire) - where the recruit following him joins.
var lines := {}
var can_talk: Callable
var home_reached: Callable


## `overlay`: a 2D layer over the low-res image (the "!"), drawn with
## `render_cam`; `ui`: the UI layer the bubbles go on, placed with the
## `rig`'s camera (which frames the talk: the speaker low on screen, room
## for the bubbles).
func setup(map: Land, lord: PlayerRider, overlay: Node2D, render_cam: Camera3D,
		rig: CameraController, ui: CanvasLayer) -> void:
	_map = map
	_lord = lord
	_overlay = overlay
	_render_cam = render_cam
	_rig = rig
	_view_cam = rig.camera
	# After PixelView (100) has snapped its camera this frame: the "!" and the
	# bubbles' grid follow the low-res image without lagging a frame.
	process_priority = 101
	_mark = Sprite2D.new()
	_mark.name = "HamletMark"
	_mark.centered = false
	_mark.offset = Vector2(-floorf(MARK.get_width() * 0.5), -MARK.get_height())
	_mark.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_mark.visible = false
	_mark_base = _recolored(MARK, MARK_FILL)
	_mark_lit = _recolored(MARK, MARK_FLASH)
	_mark.texture = _mark_base
	_overlay.add_child(_mark)
	_bubble = SpeechBubble.new()
	_bubble.stops_in_pause = true
	_bubble.name = "HamletBubble"
	_bubble.visible = false
	ui.add_child(_bubble)
	_reply = SpeechBubble.new()
	_reply.stops_in_pause = true
	_reply.name = "HamletReply"
	_reply.tail_up = true
	_reply.fill = SpeechBubble.FILL_PLAYER
	_reply.voice = LORD_VOICE
	_reply.visible = false
	_reply.picked.connect(_on_picked)
	ui.add_child(_reply)
	# Interface, not world: in the UI's pixels, the text in Grape Soda.
	for b: SpeechBubble in [_bubble, _reply]:
		b.ui = true
		b.max_width = LINE_W
	map.generated.connect(func(_s: Dictionary) -> void: build())
	build()
	var con := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Console") as DevConsole
	if con:
		con.add_command("recruit", _cmd_recruit,
			"The hamlet's mason: how far it got. talk: the lord by them (a talk opens); pick <n>: answer n of the open talk; pack: their price onto the lord's horse; home: the lord rides to the home fire; auto: every talk takes its first answer, the lord rides home once they come along, and how it goes is printed.",
			"recruit [talk|pick <n>|pack|home|auto]",
			func(i: int, _a: PackedStringArray) -> PackedStringArray:
				return PackedStringArray(["talk", "pick", "pack", "home", "auto"]) if i == 0 else PackedStringArray(),
			self)


## `tex` with its red fill (not the black and white rims) in `fill`.
static func _recolored(tex: Texture2D, fill: Color) -> Texture2D:
	var img := tex.get_image()
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.0 and c.r > 0.5 and c.g < 0.3:
				img.set_pixel(x, y, fill)
	return ImageTexture.create_from_image(img)


## New map: the folk of its hamlet (none without one), the talker not yet
## talked to.
func build() -> void:
	for f in _folk:
		f.sprite.queue_free()
	_folk.clear()
	_spots = PackedVector2Array()
	_stage = Stage.NEW
	_goal = Vector2.INF
	_join_wait = 0.0
	_node = ""
	_close()
	var vl := _map.village()
	if is_instance_valid(_life):
		_life.queue_free()
	_life = null
	if is_instance_valid(_boats):
		_boats.queue_free()
	_boats = null
	vl.town_boats = null
	if vl.hamlet_ids.is_empty():
		return
	_rng.seed = _map.settings.world_seed + 77
	var paths := _map.player_paths
	_walks = null
	if vl.town_homes > 0:
		_walks = _town_walks(vl)
		_spots = _walks.spread(TOWN_SPOT_GAP, TOWN_SPOTS, _rng)
	# Spots to stand about: round the well and in the town's cells.
	var town: PackedInt32Array = vl.hamlet_walled if not vl.hamlet_walled.is_empty() else vl.hamlet_ids
	for i in (maxi(10, town.size() * (3 if vl.town_homes == 0 else 6)) if _spots.size() < 10 else 0):
		var c := _map.generator.cells[town[i % town.size()]].centroid
		var p := c + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(1.8, 4.5)
		# (Among townhouses: out on the open walks, not under a roof - nor on a
		# bit of deck a fishers hut cuts off.)
		for k in 24 if vl.town_homes > 0 else 0:
			if _map.generator.near_deck(p, 0.0) and not TownHouses.under(vl.town_houses, p) and _reachable(p, vl.hamlet_center):
				break
			p = c + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(1.8, 5.5)
		_spots.append(paths.walkable_position(p))
	var posts := _posts(vl)
	var huts := vl.town_homes # (Aremol's townhouses)
	for hb in vl.hamlet_buildings:
		if hb.def_id == "hut":
			huts += 1
	var town_max: int = TOWN_FOLK[TOWN_LIFE.choice("folk")]
	var count := clampi(COUNT + huts, COUNT, COUNT_MAX) if vl.town_homes == 0 else clampi(COUNT + huts * 2, COUNT, town_max)
	var src := Villagers.rgba(load(Villagers.SHEET))
	var recruit := Villagers.CRAFT_SHEET % RECRUIT_CRAFT
	if not ResourceLoader.exists(recruit):
		recruit = Villagers.SPECIALIST_SHEET
	var vg := _map.villagers()
	var night := _map.is_night()
	# (In town: each on a spot of their own, spread out from the first.)
	var free_spots := Array(_spots)
	for i in count:
		var f := Folk.new()
		var look: Array = LOOKS[i % LOOKS.size()]
		var talker := i == 0 and recruiting
		if talker and ResourceLoader.exists(recruit):
			# The talker, a master of their craft: a specialist to look at, in
			# the craft's hat - in undyed cloth, not of the clan (yet).
			f.sprite = _sprite(_specialist(Villagers.rgba(load(recruit)), Villagers.OUTSIDER_TUNIC))
			f.sprite.modulate = Villagers.SPEC_LIGHT # (as the village's specialists)
		elif talker or vg == null:
			f.sprite = _sprite(_dressed(src, look[0], look[1]))
		else:
			# The villagers' whole sheet in their colours: they work as they do.
			f.sprite = _sprite(vg.folk_sheet(look[0], look[1]), vg.sheet_rows())
		add_child(f.sprite)
		if not talker and vg != null and not posts.is_empty():
			var post: Array = posts.pop_front()
			f.post = post[0]
			f.face = post[1]
			f.tool = post[2]
		# The talker by the well, on the camera side; those with work at it
		# (by day, a while in already), the others somewhere about.
		if talker:
			f.pos = paths.walkable_position(vl.hamlet_center + Vector2(0.3, 1.5))
		elif f.post != Vector2.INF and not night:
			f.pos = f.post
			f.work = _rng.randf_range(WORK_TIME.x * 0.25, WORK_TIME.y)
			f.work_t = _rng.randf() * 2.0
		elif _walks and not free_spots.is_empty():
			f.pos = free_spots.pop_at(_rng.randi() % free_spots.size())
		else:
			f.pos = _spots[_rng.randi() % _spots.size()]
		f.plain = f.sprite.texture
		f.wait = _rng.randf_range(0.5, 4.0)
		_folk.append(f)
		_place(f)
	_moor_boats(vl)
	_plan_hauls(vl, night)
	if vl.town_homes > 0:
		_life = TOWN_LIFE.new()
		_life.name = "TownLife"
		add_child(_life)
		_life.setup(_map, _map._water.material_override as ShaderMaterial)


## The town joins the player's (Chapter1.join_place): its folk here go, the
## settlement's villagers take their places. Where they stood.
func hand_over() -> PackedVector2Array:
	var out := PackedVector2Array()
	for f in _folk:
		if f.sprite.visible and not f.at.is_finite():
			out.append(f.pos)
		f.sprite.queue_free()
	_folk.clear()
	_mark.visible = false
	_close()
	return out


## Whether one can walk to `p` from `from`.
func _reachable(p: Vector2, from: Vector2) -> bool:
	var paths := _map.player_paths
	var to := paths.walkable_position(p)
	var way := paths.path(from, to)
	return not way.is_empty() and way[way.size() - 1].distance_to(to) < 0.3


## The town's work places' posts (POSTS), shuffled: [where (walkable), where
## the strokes land, the tool] each.
func _posts(vl: Village) -> Array:
	var out: Array = []
	var paths := _map.player_paths
	var gen := _map.generator
	for hb in vl.hamlet_buildings:
		if not POSTS.has(hb.def_id):
			continue
		var at := Vector2(hb.node.position.x, hb.node.position.z)
		var tool: String = POSTS[hb.def_id][0]
		var n: int = POSTS[hb.def_id][1]
		if hb.def_id == "farm" and not vl.hamlet_fields.is_empty():
			# In the fields: hoeing along the rows.
			for id in vl.hamlet_fields:
				var c := gen.cells[id].centroid
				for k in n:
					var p := paths.walkable_position(c + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.6, 2.6))
					out.append([p, p + Vector2.from_angle(_rng.randf() * TAU) * 0.6, tool])
			continue
		# Round the work place: out from the town's middle (the woods, the
		# water), a little either way.
		var out_dir := (at - vl.hamlet_center).normalized() if at.distance_to(vl.hamlet_center) > 0.5 else Vector2.DOWN
		if hb.def_id == "reedcamp":
			var wd: Vector2 = vl._wet_dir(gen.cells[hb.cell_id])
			if wd != Vector2.ZERO:
				out_dir = wd
		for k in n:
			var d := out_dir.rotated(_rng.randf_range(-0.9, 0.9))
			var p := paths.walkable_position(at + d * _rng.randf_range(POST_OFF.x, POST_OFF.y))
			out.append([p, p + d * 0.6, tool])
	for i in range(out.size() - 1, 0, -1): # (shuffled, on the hamlet's dice)
		var j := _rng.randi_range(0, i)
		var t: Variant = out[i]
		out[i] = out[j]
		out[j] = t
	return out


## Aremol's boats at its fishers huts (Village.town_piers): small ones like
## the clan's, but in a Boats of their own - not in the clan's fleet, so not
## picked, steered, counted or taken out by its fishers. One of the folk (the
## last ones) rows one out from each hut; every other is out there already.
func _moor_boats(vl: Village) -> void:
	if vl.town_piers.is_empty():
		return
	_boats = Boats.new()
	_boats.name = "TownBoats"
	_boats.settled = true
	add_child(_boats)
	_boats.setup(_map.generator)
	_boats.buildings = func() -> Array: return vl.buildings + vl.hamlet_buildings
	_boats.standable = func(p: Vector2) -> bool: return not _map.generator.is_water(p, 0.0)
	vl.town_boats = _boats
	var crew := _folk.size() - 1
	var traders := 0
	for k in vl.town_piers.size():
		var pier := vl.town_piers[k]
		var hut: PlacedBuilding = pier.hut
		var moored: Array[Boats.Boat] = []
		for j in int(PIER_BOATS[k % PIER_BOATS.size()]):
			var b := _boats.launch_moored(hut, &"small", int(PIER_FIRST[k % PIER_FIRST.size()]) + j)
			if b:
				moored.append(b)
		var mi := hut.node as MeshInstance3D
		var o: Vector2 = pier.spot.out
		# (In at the hut's land end, behind it on the deck.)
		var back: Vector2 = (pier.spot.hut[0] as Vector2) - o * (float(pier.spot.hut[2]) * 0.5 + 0.3)
		var gang := PackedVector3Array([Vector3(back.x, float(pier.y) + 0.03, back.y)])
		for q: Vector3 in mi.mesh.get_meta("walk", PackedVector3Array()):
			gang.append(mi.global_transform * q + Vector3.UP * 0.03)
		for j in mini(moored.size(), 2):
			if crew < 1:
				break
			var b := moored[j]
			var f := _folk[crew]
			crew -= 1
			f.boat = b
			b.user = f
			f.trader = j == 1
			f.gang = gang
			f.trip_t = _rng.randf_range(2.0, REST_TIME.x)
			if not _fishing_hours():
				continue
			if f.trader:
				# One already on the way home, loaded, as the map opens.
				traders += 1
				if traders == 1:
					var far := _boats.open_water_spot(b.berth, TRADE_REACH.x * 0.6, TRADE_REACH.x)
					if far.is_finite():
						b.pos = far
						b.rest_dir = Vector2.ZERO
						_load_boat(f)
						if _boats.sail(b, b.berth):
							f.trip = Trip.HOME
						else:
							b.pos = b.berth
			elif k % 2 == 0:
				var to := _boats.open_water_spot(b.berth, FISH_REACH.x, FISH_REACH.y)
				if to.is_finite():
					b.pos = to
					b.dir = Vector2.from_angle(_rng.randf() * TAU)
					b.rest_dir = Vector2.ZERO
					_cast(f)


## Daylight, as the clan works, with `left` of the day (0..1) still to go.
func _fishing_hours(left := 0.0) -> bool:
	var vg := _map.villagers()
	if vg == null:
		return not _map.is_night()
	return vg.time_of_day > Villagers.WORK_START and vg.time_of_day < Villagers.WORK_END - left


## The line out, where the boat lies.
func _cast(f: Folk) -> void:
	f.trip = Trip.FISH
	f.trip_t = _rng.randf_range(CAST_TIME.x, CAST_TIME.y)
	f.work_t = 0.0
	_face(f, Vector2.from_angle(_rng.randf() * TAU))


## A fisher's trip; false while ashore between two (they wander then).
func _fish(f: Folk, delta: float) -> bool:
	var b := f.boat
	match f.trip:
		Trip.ASHORE:
			f.trip_t -= delta
			if f.trip_t > 0.0 or b.sailing or not _fishing_hours(LATE):
				return false
			var land := _map.player_paths.walkable_position(Vector2(f.gang[0].x, f.gang[0].z))
			f.path = _path(f.pos, land)
			f.path_i = 0
			f.trip = Trip.TO_PIER
		Trip.TO_PIER:
			if not _walk(f, SPEED, delta):
				if f.pos.distance_to(Vector2(f.gang[0].x, f.gang[0].z)) > 3.0:
					_ashore(f) # (no way there)
					return false
				if not _fishing_hours():
					_ashore(f)
					return false
				f.trip = Trip.DOWN
				f.gang_i = 0
				f.at = f.sprite.position
		Trip.DOWN:
			if _climb(f, 1, delta):
				return true
			var reach := TRADE_REACH if f.trader else FISH_REACH
			var to := _boats.open_water_spot(b.berth, reach.x, reach.y)
			b.arrived = false
			if not to.is_finite() or not _boats.sail(b, to):
				f.trip = Trip.UP
				f.gang_i = f.gang.size() - 1
				return true
			f.trip = Trip.OUT
			f.casts = _rng.randi_range(CASTS.x, CASTS.y)
		Trip.OUT:
			if b.arrived:
				b.arrived = false
				_cast(f)
				if f.trader:
					f.trip_t = _rng.randf_range(TRADE_WAIT.x, TRADE_WAIT.y)
					f.casts = 1
			elif not _fishing_hours() and _boats.sail(b, b.berth):
				f.trip = Trip.HOME # (the evening caught them on the way out)
		Trip.FISH:
			f.trip_t -= delta
			f.work_t += delta
			var vg := _map.villagers()
			var w: Array = vg.work_frame_at("rod", f.work_t) if vg and not f.trader else [-1, 0]
			f.sprite.frame = maxi(int(w[0]), 0)
			if f.trip_t <= 0.0 or not _fishing_hours():
				f.sprite.frame = 0
				f.casts -= 1
				b.arrived = false
				if f.casts > 0 and _fishing_hours():
					var on := _boats.open_water_spot(b.pos, 5.0, 12.0)
					if on.is_finite() and on.distance_to(b.berth) < FISH_REACH.y * 1.3 and _boats.sail(b, on):
						f.trip = Trip.OUT
						return true
				if _boats.sail(b, b.berth):
					f.trip = Trip.HOME
					_load_boat(f)
				else:
					f.trip_t = 5.0
		Trip.HOME:
			if b.arrived:
				b.arrived = false
				f.trip = Trip.UP
				f.gang_i = f.gang.size() - 1
		Trip.UP:
			if not _climb(f, -1, delta):
				_ashore(f)
				return false
	if f.trip in [Trip.OUT, Trip.FISH, Trip.HOME]:
		f.at = _boats.seat(b, 1)
		f.pos = Vector2(f.at.x, f.at.z)
		if f.trip != Trip.FISH:
			f.sprite.frame = 0
			_face(f, b.dir)
	return true


## Back on the deck, for a while - by day, the catch carried to the hall.
func _ashore(f: Folk) -> void:
	f.trip = Trip.ASHORE
	f.trip_t = _rng.randf_range(REST_TIME.x, REST_TIME.y)
	f.at = Vector3.INF
	f.path = PackedVector2Array()
	f.path_i = 0
	f.wait = _rng.randf_range(0.5, 2.0)
	if not _hall.is_empty() and not _map.is_night():
		var what := _unload(f.boat)
		if what != "":
			_carry(f, what)
			f.path = _path(f.pos, _hall[_rng.randi() % _hall.size()] if what == "fish" or _yard.is_empty() else _yard[0])


## Along the way down to the boat (`by` 1) or up from it (-1), off the
## ground; false once at its end.
func _climb(f: Folk, by: int, delta: float) -> bool:
	if f.gang_i < 0 or f.gang_i >= f.gang.size():
		return false
	var to := f.gang[f.gang_i] - f.at
	var step := SPEED * delta
	if to.length() <= step:
		f.at = f.gang[f.gang_i]
		f.gang_i += by
	else:
		f.at += to.normalized() * step
	f.pos = Vector2(f.at.x, f.at.z)
	f.anim += delta * WALK_FPS
	f.sprite.frame = int(f.anim) % FRAMES
	_face(f, Vector2(to.x, to.z))
	return f.gang_i >= 0 and f.gang_i < f.gang.size()


func _exit_tree() -> void:
	LevelTalk.hold_speed(self, false)


func _process(delta: float) -> void:
	if _folk.is_empty():
		return
	for i in range(1 if recruiting else 0, _folk.size()):
		_wander(_folk[i], delta)
	if _stage == Stage.FOLLOW or _stage == Stage.WAIT:
		_come_along(delta)
	for f in _folk:
		_place(f)
	if _stage != Stage.JOINED:
		if quiet or not recruiting:
			if _bubble.visible:
				_close()
			_mark.visible = false
		else:
			_talk(delta)


## Works a bout at their post (if they have one, by day), then a break in
## the town and back; else stands a while, then walks to another spot.
func _wander(f: Folk, delta: float) -> void:
	if f.boat and _fish(f, delta):
		return
	if f.hauler and _haul(f, delta):
		return
	if _walk(f, SPEED, delta):
		return
	if f.load != "":
		_carry(f, "") # (the catch set down at the hall)
	if f.to_post:
		f.to_post = false
		f.work = _rng.randf_range(WORK_TIME.x, WORK_TIME.y)
		f.work_t = 0.0
		f.beat = -1
	if f.work > 0.0:
		f.work -= delta
		if _map.is_night():
			f.work = minf(f.work, 0.5) # (home at nightfall)
		_work(f, delta)
		if f.work <= 0.0:
			f.sprite.frame = 0
			f.stops = _rng.randi_range(BREAK_STOPS.x, BREAK_STOPS.y)
			f.wait = _rng.randf_range(1.0, 3.0)
		return
	f.sprite.frame = 0
	f.wait -= delta
	if f.wait > 0.0:
		return
	f.wait = _rng.randf_range(3.0, 8.0)
	f.path_i = 0
	if f.post != Vector2.INF and f.stops <= 0 and not _map.is_night():
		f.path = _map.player_paths.path(f.pos, f.post)
		f.to_post = not f.path.is_empty() or f.pos.distance_to(f.post) < 0.5
		return
	f.stops -= 1
	f.path = _path(f.pos, _next_spot(f.pos))


## A bout of work at the post: the tool's strokes (as the villagers'),
## turned to where they land; each landing throws its bits.
func _work(f: Folk, delta: float) -> void:
	var vg := _map.villagers()
	f.work_t += delta
	var w: Array = vg.work_frame_at(f.tool, f.work_t)
	if int(w[0]) < 0:
		f.sprite.frame = 0
		return
	f.sprite.frame = int(w[0])
	_face(f, f.face - f.pos)
	if int(w[1]) != f.beat:
		f.beat = int(w[1])
		if f.beat == Villagers.work_hit_frame(f.tool):
			vg.work_hit_at(f.tool, f.pos, f.face)


## Walks f on along its path at `speed` (slower on rough ground; at most
## `limit` this frame), turned the way it goes, the walk frames playing;
## false once at its end.
func _walk(f: Folk, speed: float, delta: float, limit := INF) -> bool:
	if f.path_i >= f.path.size():
		return false
	var to := f.path[f.path_i] - f.pos
	var step := minf(speed * delta * _map.overlay.walk_factor(f.pos), limit)
	if to.length() <= step:
		f.pos = f.path[f.path_i]
		f.path_i += 1
	else:
		f.pos += to.normalized() * step
	f.anim += delta * minf(WALK_FPS * speed / SPEED, WALK_FPS_MAX)
	f.sprite.frame = int(f.anim) % FRAMES
	_face(f, to)
	return true


## The recruit comes along (Stage.FOLLOW): after the lord, his way (his
## road, his bridges), in his file, setting out once he has gone on; more than
## WAIT_FAR behind they stand and wait (Stage.WAIT) until he is back within
## WAIT_BACK. Once he is home (home_reached; else by the home fire), they
## walk up to the fire on their own and join the village there (_join).
func _come_along(delta: float) -> void:
	var f := _folk[0]
	var lord := _lord.map_position()
	var away := f.pos.distance_to(lord)
	var fp := _map.fire_position()
	var fire := Vector2(fp.x, fp.z)
	# Home (once there, the rest of the way is theirs: no waiting for him).
	var home: bool = home_reached.call() if home_reached.is_valid() else lord.distance_to(fire) < HOME_NEAR
	if _stage == Stage.FOLLOW and away > WAIT_FAR and not home:
		_set_stage(Stage.WAIT)
	elif _stage == Stage.WAIT and (away < WAIT_BACK or home):
		_set_stage(Stage.FOLLOW)
	if _stage == Stage.WAIT or _bubble.visible:
		# (Still saying their last line, or waiting for him.)
		f.path = PackedVector2Array()
		f.path_i = 0
		_goal = Vector2.INF
		f.sprite.frame = 0
		_face(f, lord - f.pos)
		return
	var walking := f.path_i < f.path.size()
	if home:
		# Home: up to the fire, and in.
		var stand := fire + (f.pos - fire).normalized() * HOME_STAND
		if f.pos.distance_to(fire) < HOME_JOIN or (not walking and _goal.distance_to(stand) < FOLLOW_REPLAN):
			_join_wait -= delta
			if _join_wait <= 0.0 and _join(f):
				return
		elif not walking or stand.distance_to(_goal) > FOLLOW_REPLAN:
			_set_out(f, stand, walking)
	else:
		if _goal == Vector2.INF or lord.distance_to(_goal) > FOLLOW_REPLAN:
			_set_out(f, lord, walking) # he moved on
		var room := WalkPaths.file_room(_lord, f, f.pos,
			WalkPaths.distance_along(f.pos, f.path, f.path_i, lord))
		var go := 0.0 if _trailing or _lord.is_moving() else FOLLOW_LEAVE
		_trailing = room > go and _walk(f, FOLLOW_SPEED, delta, room)
		if not _trailing:
			f.sprite.frame = 0
			_face(f, lord - f.pos)
		return
	if not _walk(f, FOLLOW_SPEED, delta):
		f.sprite.frame = 0
		_face(f, lord - f.pos)


## Plans f's walk to `to` (as close as the paths get). The paths start at
## the middle of f's grid cell (WalkPaths.strict); `onward` (planned again
## on the way): not back to it, straight on to the next waypoint.
func _set_out(f: Folk, to: Vector2, onward := false) -> void:
	_goal = to
	f.path = _map.player_paths.path(f.pos, _map.player_paths.walkable_position(to))
	f.path_i = 1 if onward and f.path.size() > 1 else 0


## The recruit leaves the hamlet and joins the village where they stand
## (Villagers.join): true if they did; else they try again after JOIN_RETRY.
func _join(f: Folk) -> bool:
	var i := _map.villagers().join(RECRUIT_NAME, RECRUIT_CRAFT, Villagers.RANK_MASTER, f.pos)
	if i < 0:
		_join_wait = JOIN_RETRY
		if _auto:
			print("RECRUIT join refused at %s, trying again" % f.pos)
		return false
	f.sprite.visible = false
	f.path = PackedVector2Array()
	f.path_i = 0
	_mark.visible = false
	_close()
	_set_stage(Stage.JOINED)
	if _auto:
		print("RECRUIT joined the village as villager %d" % i)
	return true


func _face(f: Folk, dir: Vector2) -> void:
	if _view_cam == null or dir.length() < 0.05:
		return
	var b := _view_cam.global_basis
	var sx := dir.x * b.x.x + dir.y * b.x.z
	if absf(sx) > 0.05:
		f.sprite.flip_h = sx < 0.0


# ---------------------------------------------------------------------------
# Aremol's carriers
# ---------------------------------------------------------------------------

## The town's stations for its carriers, and who carries (TOWN_HAULERS of
## those with no post and no boat); by day some start out loaded.
func _plan_hauls(vl: Village, night: bool) -> void:
	_sources.clear()
	_hall = PackedVector2Array()
	_homes = PackedVector2Array()
	_yard = PackedVector2Array()
	if vl.town_homes == 0:
		return
	var paths := _map.player_paths
	for pier in vl.town_piers:
		var p: Vector2 = (pier.spot.at as Vector2) - (pier.spot.out as Vector2) * 1.3
		_sources.append([paths.walkable_position(p), ["fish", "fish", "grain", "wood"], pier.hut])
	for hb in vl.hamlet_buildings:
		if hb.def_id == "boatyard":
			var at := Vector2(hb.node.position.x, hb.node.position.z)
			_yard.append(paths.walkable_position(at + (vl.hamlet_center - at).normalized() * 3.0))
			_sources.append([_yard[0], ["planks", "wood"], null])
	# Round the hall's square, spread out (figures stay apart), in sight.
	for r in [3.2, 4.4, 5.6]:
		for k in 11:
			var p := paths.walkable_position(vl.hamlet_center + Vector2.from_angle(TAU * k / 9.0 + 0.3 + r) * r)
			if _walks and not _walks.in_sight(p):
				continue
			if not TownHouses.under(vl.town_houses, p) and Array(_hall).all(func(q: Vector2) -> bool: return q.distance_to(p) > 1.8):
				_hall.append(p)
	if _hall.is_empty():
		_hall.append(paths.walkable_position(vl.hamlet_center + Vector2(0.4, 2.2)))
	_sources.append([_hall[0], ["food", "bread", "food"], null])
	_homes = _spots
	if _sources.size() < 2:
		return
	for i in range(1 if recruiting else 0, _folk.size()):
		var f := _folk[i]
		if f.boat or f.post != Vector2.INF or _rng.randf() > TOWN_HAULERS:
			continue
		f.hauler = true
		f.leg = 0
		if not night and _rng.randf() < 0.5:
			_carry(f, _pick_goods(_sources[_rng.randi() % _sources.size()]))
			f.leg = 1
		f.wait = _rng.randf_range(0.2, 2.0)


## Hauls a load (by day): to the goods, a moment there, with them to where
## they go, a moment there, and on. False when not at it (by night: they
## wander, nothing carried).
func _haul(f: Folk, delta: float) -> bool:
	if _map.is_night():
		if f.load != "":
			_carry(f, "")
		return false
	if _walk(f, HAUL_SPEED if f.load != "" else SPEED, delta):
		return true
	f.sprite.frame = 0
	f.wait -= delta
	if f.wait > 0.0:
		return true
	if f.path.size() > 0 and f.path_i >= f.path.size():
		# Arrived: take up the goods, or set them down.
		f.path = PackedVector2Array()
		f.path_i = 0
		if f.leg == 0:
			var src: Array = _nearest_source(f.pos)
			var off := _unload(_boat_with_cargo(src)) # (a boat in: off it first)
			_carry(f, off if off != "" else _pick_goods(src))
			f.leg = 1
			f.wait = _rng.randf_range(PICK_UP.x, PICK_UP.y)
		else:
			_carry(f, "")
			f.leg = 0
			f.wait = _rng.randf_range(SET_DOWN.x, SET_DOWN.y)
			if _rng.randf() < HAUL_REST:
				f.wait += _rng.randf_range(3.0, 7.0)
		return true
	var to := _haul_target(f)
	f.path = _path(f.pos, to)
	f.path_i = 0
	if f.path.is_empty():
		f.wait = 1.0
	return true


## Where to next: an empty carrier to some goods, a loaded one where they go
## (food and bread home, the catch and reed to the hall or home, wood and
## planks to the yard).
func _haul_target(f: Folk) -> Vector2:
	if f.leg == 0:
		var laden: Array = _sources.filter(func(s: Array) -> bool: return _boat_with_cargo(s) != null)
		if not laden.is_empty() and _rng.randf() < 0.7:
			return laden[_rng.randi() % laden.size()][0]
		var far: Array = _sources.filter(func(s: Array) -> bool: return (s[0] as Vector2).distance_to(f.pos) > 4.0)
		if far.is_empty():
			far = _sources
		return far[_rng.randi() % far.size()][0]
	match f.load:
		"food", "bread":
			return _homes[_rng.randi() % _homes.size()]
		"wood", "planks":
			if not _yard.is_empty() and _yard[0].distance_to(f.pos) > 4.0:
				return _yard[0]
	if _rng.randf() < 0.4 and _hall[0].distance_to(f.pos) > 4.0:
		return _hall[_rng.randi() % _hall.size()]
	return _homes[_rng.randi() % _homes.size()]


func _nearest_source(p: Vector2) -> Array:
	var best: Array = _sources[0]
	for s: Array in _sources:
		if (s[0] as Vector2).distance_to(p) < (best[0] as Vector2).distance_to(p):
			best = s
	return best


func _pick_goods(src: Array) -> String:
	var g: Array = src[1]
	return g[_rng.randi() % g.size()]


## `what` carried (its resource icon on the head, held up, stamped into
## f's sheet as the clan's villagers carry; "": nothing).
func _carry(f: Folk, what: String) -> void:
	f.load = what
	if f.plain == null:
		return
	f.sprite.texture = f.plain if what == "" else _loaded_sheet(f, what)


func _loaded_sheet(f: Folk, what: String) -> Texture2D:
	var key := "%d:%s" % [f.plain.get_rid().get_id(), what]
	if _loaded.has(key):
		return _loaded[key]
	var path := "res://sprites/icons/icon_%s.png" % Villagers.CARRY_ICON.get(what, what) if what == "planks" else "res://sprites/icons/icon_%s.png" % what
	if not ResourceLoader.exists(path):
		return f.plain
	var img := f.plain.get_image()
	img.convert(Image.FORMAT_RGBA8)
	var icon := (load(path) as Texture2D).get_image()
	icon.convert(Image.FORMAT_RGBA8)
	var fw := img.get_width() / FRAMES
	var fh := img.get_height() / maxi(f.sprite.vframes, 1)
	var sz := icon.get_size()
	for fr in FRAMES:
		var ox := fr * fw
		# The figure's top (its outline) and its middle there.
		var top := -1
		var sx := 0
		var n := 0
		for y in fh:
			for x in fw:
				if img.get_pixel(ox + x, y).a > 0.5:
					if top < 0:
						top = y
					sx += x
					n += 1
			if top >= 0 and y >= top + 2:
				break
		if top < 0:
			continue
		var at := Vector2i(ox + sx / n - sz.x / 2, top + 1 - sz.y)
		at.x = clampi(at.x, ox, ox + fw - sz.x)
		at.y = maxi(at.y, 0)
		img.blend_rect(icon, Rect2i(Vector2i.ZERO, sz), at)
	var tex := ImageTexture.create_from_image(img)
	_loaded[key] = tex
	return tex


## A boat at its mooring by `src`'s hut with goods on deck (null: none).
func _boat_with_cargo(src: Array) -> Boats.Boat:
	if _boats == null or src.size() < 3 or src[2] == null:
		return null
	for b in _boats.fleet:
		if b.yard == src[2] and not b.sailing and _boats.at_berth(b) and _boats.cargo_total(b) > 0:
			return b
	return null


## One unit off `b`'s deck: what is carried of it ("": nothing there).
func _unload(b: Boats.Boat) -> String:
	if b == null or _boats.cargo_total(b) <= 0:
		return ""
	for r: String in b.cargo:
		if int(b.cargo[r]) > 0:
			b.cargo[r] = int(b.cargo[r]) - 1
			if int(b.cargo[r]) <= 0:
				b.cargo.erase(r)
			_boats.refresh_deck(b)
			return CARGO_ICON.get(r, "grain")
	return ""


## Goods on deck for the way home: the catch, or a trader's load.
func _load_boat(f: Folk) -> void:
	var b := f.boat
	b.cargo.clear()
	b.food.clear()
	if f.trader:
		b.cargo[TRADE_GOODS[_rng.randi() % TRADE_GOODS.size()]] = _rng.randi_range(TRADE_LOAD.x, TRADE_LOAD.y)
	else:
		b.cargo["food"] = _rng.randi_range(CATCH.x, CATCH.y)
		b.food.resize(int(b.cargo["food"]))
		b.food.fill("fish")
	_boats.refresh_deck(b)


## Where to stand next: in town, one of the spots near (a short walk, kept
## in sight - long ones cross under the roofs), else any.
func _next_spot(from: Vector2) -> Vector2:
	if _walks:
		var near: Array = Array(_spots).filter(func(p: Vector2) -> bool: return p.distance_to(from) > 1.5 and p.distance_to(from) < TOWN_STROLL)
		if not near.is_empty():
			return near[_rng.randi() % near.size()]
	return _spots[_rng.randi() % _spots.size()]


## A way for f: over the town's open walks (TownWalks) where there are
## any, else the lord's walk grid.
func _path(a: Vector2, b: Vector2) -> PackedVector2Array:
	if _walks:
		var way: PackedVector2Array = _walks.path(a, b)
		if not way.is_empty():
			return way
	return _map.player_paths.path(a, b)


## The town's walks, from where the camera looks at it now.
func _town_walks(vl: Village) -> Variant:
	var gen := _map.generator
	var area := Rect2()
	var first := true
	for d in gen.decks:
		for q: Vector2 in d.poly:
			if first:
				area = Rect2(q, Vector2.ZERO)
				first = false
			else:
				area = area.expand(q)
	area = area.grow(3.0)
	var to_cam := Vector2.ZERO
	var cam := _view_cam if is_instance_valid(_view_cam) else get_viewport().get_camera_3d()
	if cam:
		var back := cam.global_basis.z
		to_cam = Vector2(back.x, back.z).normalized()
	var w := TOWN_WALKS.new()
	w.build(gen, vl.town_houses, _map.player_paths, to_cam, area)
	return w


func _place(f: Folk) -> void:
	f.sprite.position = f.at if f.at.is_finite() else Vector3(f.pos.x, _map.generator.walk_at(f.pos) + 0.03, f.pos.y)


## The one by the well who has a word to say (riding up to them talks),
## while they are out, there to talk to (not on their way with the lord)
## and their spot has been seen (as the "!"); else null.
func talker_sprite() -> Sprite3D:
	if _folk.is_empty() or not recruiting or not _folk[0].sprite.visible or _stage == Stage.FOLLOW:
		return null
	var fog := _map.fog_of_war()
	if fog != null and not fog.explored(_folk[0].pos):
		return null
	return _folk[0].sprite


## The want is met: the price on the lord's horse.
func _want_met() -> bool:
	return int(_lord.cargo.get(want_res, 0)) >= want_n


## What the talker wants brought while they wait for it (asked, not yet
## paid; nothing while a story keeps them quiet): {resource: units}, else
## {} - for a story's hints (Chapter I: PackLesson).
func price() -> Dictionary:
	return {want_res: want_n} if _stage == Stage.ASKED and not quiet and recruiting else {}


## The recruit is on the way with the lord (paid, not yet joined).
func coming() -> bool:
	return _stage == Stage.FOLLOW or _stage == Stage.WAIT


## The recruit joined the village.
func joined() -> bool:
	return _stage == Stage.JOINED


## A talk with the talker is open.
func talking() -> bool:
	return _bubble != null and _bubble.visible and not _bubble.closing()


## The price as said: "5 wood".
func _want_words() -> String:
	return "%d %s" % [want_n, want_res]


## What `id` says: the story's line, else DIALOG's.
func _line(id: String) -> Array:
	return lines.get(id, DIALOG[id])


## The price handed over, as the lord says his answer: the price off his
## horse to the talker (StorageVisit.hand_over: flying over to them;
## without one, just off the horse).
func _pay() -> void:
	var visit := _map.get_node_or_null("StorageVisit") as StorageVisit
	if visit and not _folk.is_empty():
		visit.hand_over(want_res, want_n, _folk[0].sprite)
		return
	for k in want_n:
		_lord.unpack(want_res)


## Where a talk with the talker starts now ("" while there is none to have).
func _entry() -> String:
	match _stage:
		Stage.NEW:
			return "start"
		Stage.MET:
			return "again"
		Stage.ASKED:
			return "ready" if _want_met() else "want_again"
	return ""


## The "!" over the talker: not talked to yet, their want met (they'd come
## now), or waiting for the lord on the way.
func _marked() -> bool:
	return _stage == Stage.NEW or _stage == Stage.WAIT or (_stage == Stage.ASKED and _want_met())


func _set_stage(s: Stage) -> void:
	if s == _stage:
		return
	_stage = s
	if _auto:
		print("RECRUIT %s (%s on the horse %d/%d, lord %.1f m away)" % [Stage.keys()[s], want_res,
			int(_lord.cargo.get(want_res, 0)), want_n, _lord.map_position().distance_to(_folk[0].pos)])


## The talker: the "!" over their head while _marked(), the bubble while the
## player stands close.
func _talk(delta: float) -> void:
	var t := _folk[0]
	var near := _lord.map_position().distance_to(t.pos)
	if _bubble.visible:
		if near > TALK_FAR:
			_close()
	elif _node != "" and (near > TALK_FAR or (_lord.walk_orders != _talk_orders and not _lord.is_moving())):
		_node = "" # walked off, or sent to them again: talks again
	elif near < TALK_NEAR and _node == "" and _entry() != "" and (not can_talk.is_valid() or can_talk.call()):
		_open(_entry())
	# Turned toward the player while talking.
	if _bubble.visible:
		_face(t, _lord.map_position() - t.pos)
	var head := t.sprite.position + _render_cam.global_basis.y * (_tall(t) + 1.0) * CameraController.SPRITE_PIXEL
	var fog := _map.fog_of_war()
	_mark.visible = _marked() and not _bubble.visible and (fog == null or fog.explored(t.pos)) \
		and not _render_cam.is_position_behind(head)
	if _mark.visible:
		# The beat quickens most over the last few steps.
		var k := clampf(inverse_lerp(MARK_FAR, TALK_NEAR, near), 0.0, 1.0)
		_mark_beat = fmod(_mark_beat + delta * lerpf(MARK_SLOW, MARK_FAST, k * k), 1.0)
		var lit := _mark_beat < MARK_LIT
		_mark.texture = _mark_lit if lit else _mark_base
		_mark.position = _render_cam.unproject_position(head).round() + Vector2(0, -1.0 if lit else 0.0)
	if not _bubble.visible or _bubble.closing():
		return # (closing: the talk is over, the camera let go)
	# Turns: the talker's line typed out, then the lord's answers; once he
	# said one (and a beat passed), the talker goes on (or the talk ends). A
	# line without answers ends the talk a beat after it is typed.
	# The beats count real seconds (at 8x the talk goes on as at 1x); paused,
	# the talk waits.
	var real := delta / Engine.time_scale if Engine.time_scale > 0.0 else 0.0
	if _said:
		if not _reply.typing():
			_beat -= real
			if _beat <= 0.0:
				_said = false
				if _next == "":
					_end_talk()
					return
				_open(_next)
	elif _answers.is_empty():
		if not _bubble.typing():
			_beat -= real
			if _beat <= 0.0:
				_end_talk()
				return
	elif not _reply.visible and not _bubble.typing():
		_reply.say("", _answers)
		_reply.visible = true
		if _auto:
			_on_picked(0)
	# Placed with the gameplay camera (this runs after PixelView snapped its
	# camera, so they follow the low-res image without lagging a frame).
	var top := t.sprite.position + _view_cam.global_basis.y * _tall(t) * CameraController.SPRITE_PIXEL
	_bubble.anchor = _view_cam.unproject_position(top).round()
	var lp := _lord.map_position()
	var lord_ground := Vector3(lp.x, _map.generator.surface_at(lp), lp.y)
	_reply.avoid = Rect2(_bubble.position, _bubble.size)
	_reply.anchor = (_view_cam.unproject_position(lord_ground) + Vector2(0.0, REPLY_GAP)).round()
	# The camera frames the talk: the talker in the middle of the screen, or
	# lower if their bubble needs the room above them (under the top bar) -
	# and high enough, if it can be, for the lord's under him.
	var feet := _view_cam.unproject_position(t.sprite.position)
	var lord_feet := _view_cam.unproject_position(lord_ground)
	var head_h := feet.y - _bubble.anchor.y
	var vh := _view_cam.get_viewport().get_visible_rect().size.y
	var y := maxf(vh * 0.5, SpeechBubble.TOP_MARGIN + FRAME_ROOM + _bubble.size.y + head_h)
	var y_max := vh - SpeechBubble.MARGIN - FRAME_ROOM * 0.5 - _reply.size.y - REPLY_GAP - (lord_feet.y - feet.y)
	if y > y_max:
		y = (y + y_max) * 0.5
	_rig.frame(t.pos, clampf(y / vh - 0.5, -0.3, 0.35))


## The talker says `id`'s line; the lord's answers wait (laid out already,
## so the camera makes room for them) until it is said. Saying the want
## counts as asked; "go" sets them on their way with the lord.
func _open(id: String) -> void:
	if id == "want" and _want_met():
		id = "want_met"
	_node = id
	_talk_orders = _lord.walk_orders
	if (id == "want" or id == "want_met") and _stage < Stage.ASKED:
		_set_stage(Stage.ASKED)
	elif id == "go":
		_set_stage(Stage.FOLLOW)
	if _auto:
		print("RECRUIT says \"%s\"" % id)
	var d: Array = _line(id)
	_answers = PackedStringArray()
	for a: Array in d[1]:
		_answers.append(a[0])
	_bubble.say((d[0] as String).format({"want": _want_words()}), PackedStringArray())
	_bubble.closes = _answers.is_empty()
	_bubble.visible = true
	if not _auto:
		LevelTalk.hold_speed(self, true) # (a talk: the game at 1x till it ends)
	if _reply.visible:
		_reply.close() # (laid out once it has closed)
	elif not _answers.is_empty():
		_reply.say("", _answers)
	_said = false
	_beat = END_BEAT


## A click anywhere (on no panel), as in the story's talks (LevelTalk): it
## fills the talker's line in; the last line - no answers, it goes by itself -
## the next click ends early.
func _input(event: InputEvent) -> void:
	if not talking() or _said or not LevelTalk.click_on_world(event, self, _bubble):
		return
	if not _bubble.press():
		return
	if _bubble.closing():
		_end_talk()
	get_viewport().set_input_as_handled()


## The talk's last line is said: it ends (talked to, at least). Dev (auto):
## the lord rides home once the recruit comes along.
func _end_talk() -> void:
	_talk_orders = _lord.walk_orders
	if _stage == Stage.NEW:
		_set_stage(Stage.MET)
	_close()
	if _auto and _stage == Stage.FOLLOW:
		var fp := _map.fire_position()
		_lord.walk_to(Vector2(fp.x, fp.z))


func _close() -> void:
	if _bubble:
		_bubble.close()
		_reply.close()
	LevelTalk.hold_speed(self, false)
	_said = false
	if _rig:
		_rig.unframe()


## The picked answer stays in the lord's bubble (the others go; not typed
## out again); the talker goes on after a beat.
func _on_picked(i: int) -> void:
	var a: Array = _line(_node)[1][i]
	if a[1] == "go" and _node in ["want_met", "ready"]:
		_pay() # ("here, take it")
	_reply.say(a[0], PackedStringArray(), false)
	_next = a[1]
	_said = true
	_beat = REPLY_BEAT


## Dev console `recruit` (see setup): how far the mason has come, after
## doing what the arguments say.
func _cmd_recruit(args: PackedStringArray) -> String:
	if _folk.is_empty():
		return "No hamlet on this map."
	var t := _folk[0]
	var fp := _map.fire_position()
	var what: String = args[0] if not args.is_empty() else ""
	match what:
		"talk":
			_lord.teleport(_map.player_paths.walkable_position(t.pos + Vector2(1.2, 1.0)))
			_node = ""
		"pick":
			if not _reply.visible or _said or _answers.is_empty():
				return "No answers to pick from."
			var i := int(args[1]) if args.size() > 1 else 0
			if i < 0 or i >= _answers.size():
				return "No answer %d (0 to %d)." % [i, _answers.size() - 1]
			_on_picked(i)
		"pack":
			_lord.carry(want_res, maxi(0, want_n - int(_lord.cargo.get(want_res, 0))))
		"home":
			_lord.walk_to(Vector2(fp.x, fp.z))
		"auto":
			_auto = true
		"":
			pass
		_:
			return "recruit [talk|pick <n>|pack|home|auto]"
	return "%s (%s): %s, %s on the horse %d of %d, the lord %.1f m away, the home fire %.1f m" % [RECRUIT_NAME,
		Buildings.craft_name(RECRUIT_CRAFT), Stage.keys()[_stage], want_res, int(_lord.cargo.get(want_res, 0)), want_n,
		_lord.map_position().distance_to(t.pos), t.pos.distance_to(Vector2(fp.x, fp.z))]


func _sprite(tex: Texture2D, rows := 1) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = tex
	s.hframes = FRAMES
	s.vframes = rows
	s.pixel_size = CameraController.SPRITE_PIXEL
	s.centered = false
	s.offset = Vector2(-tex.get_width() / float(FRAMES) * 0.5, 0)
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = true
	s.double_sided = true
	Villagers.lit(s)
	s.add_child(Villagers.blob_shadow(0.7))
	return s


## The sheet's walk frames re-dressed, then outlined like the clan's
## villagers (Villagers.outlined). The sheet's browns mean different
## things in different frames, so it goes by rows from each frame's top: the
## first three are the head (hair, skin kept), the next four the tunic and
## sleeves, the rest the legs (left brown). Light and dark are kept.
static func _dressed(src: Image, tunic: Color, hair: Color) -> ImageTexture:
	var img := Image.create_empty(FRAMES * FRAME_W, FRAME_H, false, Image.FORMAT_RGBA8)
	for f in FRAMES:
		var top := SRC_H
		for y in SRC_H:
			for x in SRC_W:
				if src.get_pixel(f * SRC_W + x, y).a > 0.5:
					top = mini(top, y)
		for y in SRC_H:
			for x in SRC_W:
				var c := src.get_pixel(f * SRC_W + x, y)
				if c.a < 0.5:
					continue
				var d := c
				if c.to_html(false) != SKIN and y < top + 3:
					d = hair * (c.get_luminance() / HAIR_BROWN.get_luminance())
				elif c.to_html(false) != SKIN and y < top + 7:
					d = tunic * (c.get_luminance() / TUNIC_BROWN.get_luminance())
				d = d.clamp()
				d.a = 1.0
				img.set_pixel(f * FRAME_W + 1 + x, 1 + y, d)
	return ImageTexture.create_from_image(Villagers.outlined(img, FRAME_W, FRAME_H))


## The recruit's figure: the specialists' walk frames (`src`: their craft's
## Villagers.CRAFT_SHEET, a little taller than the sheet's) in `tunic`,
## framed and outlined as _dressed's.
static func _specialist(src: Image, tunic: Color) -> ImageTexture:
	var cell := Vector2i(Villagers.SPEC_W, Villagers.SPEC_H)
	var size := cell + Vector2i(2, 1)
	var img := Image.create_empty(FRAMES * size.x, size.y, false, Image.FORMAT_RGBA8)
	for f in FRAMES:
		img.blit_rect(src, Rect2i(f * cell.x, 0, cell.x, cell.y), Vector2i(f * size.x + 1, 1))
	Villagers.dress_tunic(img, tunic)
	return ImageTexture.create_from_image(Villagers.outlined(img, size.x, size.y))


## Pixels from `f`'s feet to the top of their frame (the talker, drawn as a
## specialist, stands taller than the others).
static func _tall(f: Folk) -> float:
	return float(f.sprite.texture.get_height()) / f.sprite.vframes
