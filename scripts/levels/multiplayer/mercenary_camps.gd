class_name MercenaryCamps
extends CraftVillages
## The neutral mercenary camps of a game with others (the user, 2026-12-30):
## where one's people learn to fight. As the craft villages - one of each lord's
## in each camp, whichever arm he picks, his cloth by the gate -,
## but who learned here leaves the villagers for good: a soldier with his weapon,
## a veteran (Spearmen.Spearman.veteran) who can train others at home. In a game
## with others nobody learns an arm without one, not even its first man
## (Spearmen.first_alone). A camp for each arm but the spear: the lord's own two
## men are veterans of that one; every camp teaches it as well.

const NAMES := {"spear": "Spearman", "shield": "Shield-bearer", "axe": "Axeman", "bow": "Archer"}
## A pupil's strokes (Villagers.WORK_KINDS), as at a training camp.
const DRILL := {"spear": "spear", "shield": "axe", "axe": "axe", "bow": "bow"}
## The mercenaries: a stroke's frames per second, how long one takes in all (s).
const FPS := 7.0
const STROKE := 1.5
const PACE := 1.2

var _looks := {}


func _init() -> void:
	word = &"merc"
	title = "Mercenary Camp"
	named = "mercenary camp"
	hint = "[RMB] Learn to fight here"
	opens = {
		"spear": "Long reach, holds beasts off",
		"shield": "Slow, catches arrows",
		"axe": "Fast, breaks shields",
		"bow": "Hits hard from afar",
	}


func _ids() -> PackedInt32Array:
	return map.village().camp_ids


func _taught() -> Array[String]:
	var out: Array[String] = []
	out.assign(MercCamp.YARD.keys())
	return out


func called(craft: String) -> String:
	return NAMES[craft]


func has_one(craft: String) -> bool:
	var sp := map.spearmen()
	return range(sp.count()).any(func(i: int) -> bool: return sp.man(i).arm == craft and sp.man(i).veteran)


func picture(craft: String) -> AtlasTexture:
	var look := _look(craft)
	var sheet: Texture2D = look.sheet
	var size := Vector2(sheet.get_width() / float(Spearmen.FRAMES), sheet.get_height() / float(look.rows))
	var art := AtlasTexture.new()
	art.atlas = sheet
	# (The figure alone: the cells are wide, for the long spears.)
	var w := minf(size.x, 26.0)
	art.region = Rect2(roundf((size.x - w) * 0.5), size.y, w, size.y)
	return art


func question(who: String) -> String:
	return "Which weapon shall %s learn? It takes %d days, and they stay a soldier." % [who, int(DAYS)]


func _look(arm: String) -> Dictionary:
	if not _looks.has(arm):
		_looks[arm] = map.spearmen().arm_look(arm)
	return _looks[arm]


func _lay(id: int) -> void:
	var p := Place.new()
	p.index = places.size()
	p.town = map.add_merc_camp(id, deg_to_rad(Chapter1.START_YAW))
	p.at = p.town.mid
	places.append(p)
	_lay_gate(p)
	for arm in crafts:
		var s: Array = p.town.yard[arm]
		p.spots[arm] = [_reach(p, s[0]), s[1], _reach(p, s[2])]
		var look := _look(arm)
		var f := _figure(look.sheet)
		f.vframes = look.rows
		f.offset = look.offset
		f.position = _ground(p.spots[arm][0])
		add_child(f)
		p.masters[arm] = f
	p.fire = WatchFire.new()
	add_child(p.fire)
	p.fire.build(_ground(p.town.fire, 0.05), 0.62, hash(id), map.generator)
	_lay_smoke(p)


## By day at their straw men; by night round the fire, crouched.
func _work(p: Place, night: bool) -> void:
	p.fire.night = map.village()._outpost_night
	var step := PACE * get_process_delta_time()
	for k in crafts.size():
		var arm := crafts[k]
		var f: Sprite3D = p.masters[arm]
		var look := _look(arm)
		var to: Vector2 = p.town.rest[k] if night else p.spots[arm][0]
		var at := _flat(f.position)
		if at.distance_to(to) > 0.04:
			f.position = _ground(at.move_toward(to, step))
			_turn(f, to)
			f.frame = int(look.walk) * Spearmen.FRAMES + int(_t * 6.0) % Spearmen.FRAMES
		elif night:
			_turn(f, p.town.fire)
			f.frame = int(look.bend) * Spearmen.FRAMES + 1
		else:
			_turn(f, p.spots[arm][1])
			var t := fmod(_t + p.index * 1.7 + k * 2.3, (STROKE * 3.0 + BREATH))
			var on := fmod(t, STROKE)
			f.frame = Spearmen.FRAMES + mini(int(on * FPS), Spearmen.FRAMES - 1) if t < STROKE * 3.0 and on < 1.0 \
				else int(look.walk) * Spearmen.FRAMES


func _learns(u: Pupil) -> void:
	_stroke(u.who.sprite, u.craft, _t + 1.1, u.place.spots[u.craft][1])


func _kind(craft: String) -> String:
	return DRILL[craft]


## He is a soldier from now on, and comes to his lord.
func _done(u: Pupil) -> void:
	var sp := map.spearmen()
	var at := u.who.pos
	map.villagers().to_arms(u.who)
	sp.enlist(u.name, at, level.player, u.craft)
	u.man = sp.man(sp.count() - 1)
	u.man.nights = Spearmen.VETERAN_NIGHTS
	level.game_hud.say("%s is a veteran %s now, and on the way to you." % [u.name, called(u.craft).to_lower()])


func _lives(u: Pupil) -> bool:
	return map.spearmen().has(u.man) if u.man != null else super(u)
