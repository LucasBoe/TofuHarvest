class_name GuestDeeds
extends RefCounted
## Who the guests at the fire are and what comes of them (Guests runs them,
## texts/guests.txt has every word). One entry of BOOK each; what an answer
## does is in answer(), what a talk without one does in follow().
##
## The numbers here are first guesses, none of them played through.

## id -> {
##   way    "stay" (wants to live here), "look" (skilled: looks round for a
##          day, then says), "take" (takes someone with them), "pass" (gone the
##          next morning), "trade", "trouble", "back" (follows from an earlier
##          one, never by chance)
##   often  how likely among those who may come (1: usual)
##   once   comes no more once one of them lives here
##   crafts what they can ("any": one drawn), wants: what a good life is to
##          them (_want), at most two or three
##   arms   soldiers with a weapon the village can't train yet, one drawn for
##          each (_new_arms); taken in, they are the lord's men as any other
##   looks  [tunic, hair] of each; carry: a good on the first one's head }
const BOOK := {
	"family": {"way": "stay", "often": 1.4, "once": true,
		"looks": [["6f8a52", "c8a060"], ["7a5636", "3a2a20"], ["a0603a", "c8a060"], ["7a6a9a", "3a2a20"]]},
	"brothers": {"way": "stay", "often": 1.0, "once": true, "looks": [["8a4a34", "b8743a"], ["94603c", "b8743a"]]},
	"elder": {"way": "stay", "often": 0.9, "once": true, "looks": [["5c4a58", "e0dcd4"]]},
	"many": {"way": "stay", "often": 0.5, "once": true, "after": 8, "looks": [["6a5a48", "8a8478"], ["7a6a4a", "3a2a20"],
		["5a6a4a", "8a5a30"], ["6a4a3a", "4a3426"], ["7a6a5a", "c8a060"], ["4e5a5a", "2a221c"], ["806040", "7a4a2a"],
		["8a7a5a", "c8a060"], ["7a5a4a", "4a3426"]]},
	"followed": {"way": "stay", "often": 0.8, "once": true, "looks": [["3e3a38", "2a221c"]]},
	"deserter": {"way": "stay", "often": 0.8, "once": true, "looks": [["7a4a3a", "6a4a30"]]},

	"smith": {"way": "look", "often": 1.3, "once": true, "crafts": ["smith"], "wants": ["wall", "iron"],
		"looks": [["4e4640", "b8743a"]], "carry": "tools"},
	"mason": {"way": "look", "often": 1.0, "once": true, "crafts": ["mason"], "wants": ["hut", "stone"],
		"looks": [["8a8478", "4a3426"]], "carry": "stone"},
	"charburner": {"way": "look", "often": 1.1, "once": true, "crafts": ["charburner"], "wants": ["hut", "peace"],
		"looks": [["5a5048", "2a221c"]], "carry": "coal"},
	"healer": {"way": "look", "often": 1.2, "once": true, "crafts": ["healer"], "wants": ["hut", "herbs"],
		"looks": [["7a8a6a", "d6cab4"]], "carry": "herbs"},
	"boatwright": {"way": "look", "often": 1.0, "once": true, "crafts": ["boatwright"], "wants": ["foods", "water"],
		"looks": [["3f6f86", "c9a35a"]], "carry": "planks"},
	"ropemaker": {"way": "look", "often": 1.0, "once": true, "crafts": ["ropemaker"], "wants": ["hut", "water"],
		"looks": [["3f7f86", "5a3b26"]], "carry": "rope"},
	"carpenter": {"way": "look", "often": 0.35, "once": true, "crafts": ["carpenter"], "wants": ["hut", "fire"],
		"looks": [["8a6a3a", "8a8478"]], "carry": "planks"},
	"couple": {"way": "look", "often": 0.7, "once": true, "crafts": ["any", "any"], "wants": ["hut", "peace"],
		"looks": [["7a6a9a", "3a2a20"], ["5e7a5a", "c8a060"]]},
	"master": {"way": "look", "often": 0.4, "once": true, "after": 10, "crafts": ["any"], "wants": ["foods", "wall", "fire"],
		"looks": [["7a2438", "8a8478"]], "carry": "tools"},
	"boaster": {"way": "stay", "often": 0.8, "once": true, "crafts": ["any"], "looks": [["c98a3a", "b8743a"]]},

	"heir": {"way": "take", "often": 1.2, "crafts": ["any"], "looks": [["5a5048", "b8b0a0"]]},
	"foreman": {"way": "take", "often": 1.0, "looks": [["a8a04a", "7a4a2a"]]},
	"recruiter": {"way": "take", "often": 0.6, "looks": [["6a2a2a", "2a221c"]]},
	"suitor": {"way": "take", "often": 0.7, "looks": [["4a90b0", "7a4a2a"]]},
	"brother": {"way": "take", "often": 0.6, "looks": [["6a7a4a", "4a3426"]]},

	"storyteller": {"way": "pass", "often": 1.4, "looks": [["6a4a7a", "8a8478"]]},
	"pilgrim": {"way": "pass", "often": 0.7, "looks": [["9a9488", "3a2a20"]]},
	"mapwoman": {"way": "pass", "often": 1.0, "looks": [["7a5636", "d9823b"]]},
	"silent": {"way": "pass", "often": 0.7, "looks": [["4a4a44", "2a221c"]]},
	"before": {"way": "pass", "often": 0.6, "looks": [["6a6a5a", "c8c0b0"]]},
	"singer": {"way": "pass", "often": 0.9, "looks": [["b0503e", "e8dcc0"]]},

	"pedlar": {"way": "trade", "often": 1.3, "looks": [["b06a2a", "3a2a20"]]},
	"salt": {"way": "trade", "often": 0.9, "looks": [["c0bcb0", "8a5a30"]], "carry": "food"},
	"neighbour": {"way": "trade", "often": 0.9, "looks": [["6a5a3a", "8a5a30"]]},

	"sick": {"way": "trouble", "often": 0.7, "looks": [["7a7a6a", "8a7a4a"]]},
	"hurt": {"way": "trouble", "often": 0.6, "after": 4, "looks": [["7a3a34", "4a3426"]]},
	"thief": {"way": "trouble", "often": 0.7, "after": 5, "looks": [["3f7f5a", "3a2a20"]]},
	"scout": {"way": "trouble", "often": 0.5, "after": 10, "looks": [["5a5a4a", "6a4a30"]]},

	"fighter": {"way": "look", "often": 1.0, "after": 3, "arms": 1, "wants": ["foods", "peace"], "looks": [[]]},
	"comrades": {"way": "stay", "often": 0.5, "once": true, "after": 6, "arms": 2, "looks": [[], []]},
	"sworn": {"way": "stay", "often": 0.6, "once": true, "after": 2, "arms": 1, "looks": [[]]},
	"young": {"way": "stay", "often": 0.9, "once": true, "looks": [["7a5636", "c8a060"]]},
	"old": {"way": "stay", "often": 0.8, "once": true, "after": 4, "looks": [["4e5a5a", "b8b0a0"]]},
	"widow": {"way": "take", "often": 0.6, "once": true, "after": 3, "arms": 1, "brings": true, "looks": [["3e3a38", "8a5a30"]]},
	"challenger": {"way": "stay", "often": 0.8, "after": 4, "arms": 1, "looks": [[]]},
	"hunter": {"way": "take", "often": 0.7, "after": 5, "arms": 1, "looks": [[]]},
	"mail": {"way": "stay", "often": 0.7, "once": true, "after": 5, "armed": ["shield"], "looks": [[]]},
	"band": {"way": "stay", "often": 0.7, "after": 8, "arms": 3, "looks": [[], [], []]},
	# (These two not by chance: with a raid due, after a raid beaten.)
	"nightman": {"way": "stay", "often": 0.0, "arms": 1, "looks": [[]]},
	"beaten": {"way": "stay", "often": 0.0, "once": true, "looks": [["c8962c", "3a2a20"]]},
	"hired": {"way": "stay", "often": 0.9, "after": 4, "arms": 1, "looks": [[]]},

	"asker": {"way": "back", "section": "followed", "looks": [["2e2a30", "8a8478"]]},
	"owner": {"way": "back", "looks": [["7a4a3a", "8a8478"]]},
	"returned": {"way": "back", "looks": []},
	"lost": {"way": "back", "section": "heir", "looks": [["5a5048", "b8b0a0"]]},
	"debt": {"way": "back", "section": "neighbour", "looks": [["6a5a3a", "8a5a30"]]},
}
const ANY_LOOKS := [["6f8a52", "4a3426"], ["7a5636", "c8a060"], ["a0603a", "3a2a20"], ["5e6a7a", "8a5a30"], ["8a7a4a", "2a221c"]]
## The skilled still look in once more, this many days after they went.
const LOOK_AGAIN := Vector2i(5, 7)
## Unmet this many days, those who live here say so; still unmet this many
## after that, they go.
const PATIENCE := 2.0
const LAST_CALL := 3.0
## How far round the fire they look for iron, rock and open water (m).
const ABOUT := 34.0
## Days until a low fire or a death is forgotten.
const FORGOTTEN := 3.0
## What the good and the bad master bring back, in shares: a master, one late,
## one with a wife, one with nothing, nobody.
const FATES := {
	"good": {"return": 0.62, "return late": 0.15, "return wife": 0.15, "lost": 0.08},
	"bad": {"return": 0.35, "return late": 0.15, "return empty": 0.28, "lost": 0.22},
}
const LEARN_DAYS := Vector2i(5, 7)
const LATE_DAYS := Vector2i(9, 11)
const WIVES := ["Liv", "Sanna", "Edda", "Ronja", "Tove"]
## What the pedlar's goods are worth.
const WORTH := {"wood": 1.0, "reed": 1.0, "mud": 1.0, "turf": 1.0, "food": 1.5, "herbs": 1.5, "stone": 2.0, "ore": 2.0, "coal": 2.0, "rope": 2.5, "planks": 2.0, "tools": 6.0}
const WORDS := {"turf": "peat"}

var g: Guests
## Skilled people who came as guests and live here: {w, id, wants, bad, warned}.
var settled: Array[Dictionary] = []
## Days in the village's life worth waiting for: {at, what, w, data}.
var dates: Array[Dictionary] = []
## Soldiers on terms: {id, men, at, data}: at `at` they are by the fire, their
## own again (the band for its pay, the one-night man to go).
var contracts: Array[Dictionary] = []
## On their way to a nest: {hunter, men, nest, until}.
var hunts: Array[Dictionary] = []
## Those in mail that isn't theirs: gone at the first real fight.
var cowards: Array = []
## The old fighter by the camp.
var _old: Villagers.Worker
var _low_day := -INF
var _death_day := -INF
var _death_at := Vector2.INF
## The salt woman: how it went the last time ("", "friend", "stranger"), and
## until when the salt lasts.
var _salt := ""
var _salted := -INF
var _late_from := -INF
var _why := {}
var _audience: Array = []
var _audience_until := 0.0


func setup(p_guests: Guests) -> void:
	g = p_guests


func reset() -> void:
	settled.clear()
	dates.clear()
	contracts.clear()
	hunts.clear()
	cowards.clear()
	_old = null
	_audience.clear()
	_low_day = -INF
	_death_day = -INF
	_death_at = Vector2.INF
	_salt = ""
	_salted = -INF
	_late_from = -INF
	_joined.clear()


func ids() -> PackedStringArray:
	return PackedStringArray(BOOK.keys().filter(func(id: String) -> bool: return BOOK[id].way != "back"))


func knows(id: String) -> bool:
	return BOOK.has(id) and BOOK[id].way != "back"


func why_not(id: String) -> String:
	return _why.get(id, "no way here")


func way(p: Guests.Party) -> String:
	return BOOK[p.id].way if BOOK.has(p.id) else ""


## The section `key` is said from: the guest's own, else the shared wants'.
func section_for(p: Guests.Party, key: String) -> String:
	return p.section if g.lines.has(p.section, key) or not g.lines.has("wants", key) else "wants"


# ---------------------------------------------------------------------------
# Who may come
# ---------------------------------------------------------------------------

## The next one, drawn by how often they come and how often they were here
## ("": nobody).
func choose() -> String:
	var weights := {}
	var sum := 0.0
	for id: String in ids():
		if not may(id):
			continue
		var w := float(BOOK[id].often) / (1.0 + 3.0 * int(g.been.get(id, 0)))
		# (The first evening is a kind one.)
		if g.been.is_empty() and id not in ["family", "storyteller", "brothers", "elder", "pedlar"]:
			w = 0.0
		weights[id] = w
		sum += w
	var x := g.rng.randf() * sum
	for id: String in weights:
		x -= weights[id]
		if x <= 0.0 and weights[id] > 0.0:
			return id
	return ""


func may(id: String) -> bool:
	var b: Dictionary = BOOK[id]
	var why := ""
	if b.get("once", false) and _lives_here(id):
		why = "lives here already"
	elif g.now < float(b.get("after", 0)):
		why = "too early in the game"
	elif _on_the_way(id):
		why = "is expected already"
	else:
		why = _missing(id)
	_why[id] = why
	return why == ""


func _on_the_way(id: String) -> bool:
	return g.later.any(func(d: Dictionary) -> bool: return d.id == id) \
		or contracts.any(func(c: Dictionary) -> bool: return c.id == id) \
		or (id == "hunter" and not hunts.is_empty()) \
		or g.parties.any(func(p: Guests.Party) -> bool: return p.id == id)


func _lives_here(id: String) -> bool:
	return _joined.has(id)


## Once here they come no more (their name and lines are theirs).
var _joined := {}
## Dev: called by name (Guests.call_in), they come whatever the village lacks.
var forced := false
## Dev: wants taken as met or not, whatever is so (want -> bool; tests).
var pretend := {}


## What the village lacks for them to come at all ("": nothing).
func _missing(id: String) -> String:
	match id:
		"heir", "suitor", "brother":
			if _hands().is_empty():
				return "nobody here is free"
		"foreman":
			if _hands().size() < 4:
				return "too few helpers"
		"recruiter":
			if g.map.spearmen().count() < 2:
				return "too few soldiers"
		"widow", "challenger":
			if _men().is_empty():
				return "no soldiers"
		"hunter":
			if _men().size() < 2:
				return "too few soldiers"
			if g.map.nests().nearest(g.fire()) == null:
				return "no nest left"
		"old":
			if _camp() == null:
				return "no training camp"
		"thief":
			if not g.has("tools", 3):
				return "no tools to steal"
		"neighbour":
			if not g.has("food", 14):
				return "too little food"
		"many":
			if g.village().mouths() < 8:
				return "the village is too small"
	if BOOK[id].has("arms") and _new_arms().is_empty():
		return "every weapon is trained here"
	for want: String in BOOK[id].get("wants", []):
		if want in ["water", "stone"] and not bool(_want(want)[0]):
			return "no %s near" % want
	return ""


## Folk who could go or be asked for: grown, no craft, on their feet; helpers
## first.
func _hands() -> Array:
	var vg := g.village()
	var out := []
	var crew := []
	for i in vg.villager_count():
		var w := vg.worker(i)
		if w.craft != "" or w.job in [Villagers.Job.IDLER, Villagers.Job.TRAINEE, Villagers.Job.CAPTAIN, Villagers.Job.DRIVER] \
				or w.state in [Villagers.St.DOWN, Villagers.St.CARRIED, Villagers.St.FETCH, Villagers.St.BRING] \
				or g.words.has(w) or w.trip != null or _going(w):
			continue
		(out if w.job == Villagers.Job.HELPER else crew).append(w)
	out.append_array(crew)
	return out


## The weapons nobody learns here yet: no training camp, or none of that kind
## in store, in the making, or in the hands of a man who learned it here.
func _new_arms() -> Array:
	return Villagers.KITS.keys().filter(func(arm: String) -> bool: return arm != "spear" and not _trains(arm))


func _trains(arm: String) -> bool:
	var vg := g.village()
	var sp := g.map.spearmen()
	for i in sp.count():
		if sp.man(i).arm == arm and not sp.man(i).came_armed:
			return true
	var kit := Villagers._kit(arm)
	var camp := false
	var made := g.has(kit, 1)
	for b in g.map.settlements[0].buildings():
		if not is_instance_valid(b.node):
			continue
		camp = camp or b.def_id == "training_camp"
		made = made or (b.def_id == "carpenter" and vg.bench_of(b) == kit) or (b.def_id == "forge" and vg.forge_of(b) == kit)
	return camp and made


func _going(w: Object) -> bool:
	return g.parties.any(func(p: Guests.Party) -> bool: return p.going.has(w))


# ---------------------------------------------------------------------------
# How they come
# ---------------------------------------------------------------------------

## Puts the people of `p` on their feet. False: they can't come after all.
func make(p: Guests.Party) -> bool:
	var b: Dictionary = BOOK.get(p.id, {})
	if b.is_empty():
		return false
	p.section = b.get("section", p.id)
	if p.id == "returned":
		return _make_returned(p)
	var why := _missing(p.id) if b.way != "back" and not forced else ""
	if forced and p.id in ["widow", "challenger", "hunter"]:
		why = _missing(p.id)
		if why == "every weapon is trained here":
			why = ""
	if forced and p.id == "nightman" and not _raid_tonight():
		g.raid_later(2, 0) # (called by name: his kind of night with him)
	if forced and p.id in ["suitor", "brother"] and _hands().is_empty():
		why = "nobody here is free"
	if why != "":
		_why[p.id] = why
		return false
	var vg := g.village()
	var names := g.lines.names(p.section, "asker" if p.id == "asker" else "")
	var used := {}
	for i in vg.villager_count():
		used[vg.worker(i).name] = true
	for i in g.map.spearmen().count():
		used[g.map.spearmen().man(i).name] = true
	var arms: Array = _draw_arms(p) if b.has("arms") or b.has("armed") else []
	if p.data.has("who"):
		names = PackedStringArray(p.data.who)
	for k in (b.looks as Array).size():
		var tag := names[k] if k < names.size() else "any"
		var person := tag
		if tag.to_lower() == "any":
			for q in 30:
				person = vg._new_name()
				if not used.has(person) and not names.has(person):
					break
		used[person] = true
		if not arms.is_empty() and not b.has("brings"):
			var man := g.armed_figure(person, arms[k])
			man.tag = tag
			p.people.append(man)
			continue
		var look: Array = b.looks[k]
		if p.id == "silent":
			look = ANY_LOOKS[g.rng.randi() % ANY_LOOKS.size()]
		var sheet := vg.folk_sheet(Color(look[0]), Color(look[1]))
		var small := (p.id == "family" and k >= 2) or (p.id == "many" and k >= 7)
		var f := g.figure(person, g.child_sheet(sheet) if small else sheet)
		f.tag = tag
		f.child = small
		f.old = p.id in ["elder", "old"] or (p.id == "many" and k == 0)
		f.speed = 0.95 if f.old or p.id == "sick" or small or p.id in ["family", "many"] else Guests.SPEED
		p.people.append(f)
	var crafts: Array = b.get("crafts", [])
	var pool: Array = _crafts()
	for k in crafts.size():
		var c: String = crafts[k]
		if c == "any":
			c = pool.pop_at(g.rng.randi() % pool.size())
		p.people[k].craft = c
	if not crafts.is_empty():
		p.data["craft"] = Buildings.craft_name(p.people[0].craft).to_lower()
	p.data["name"] = p.data.get("name", p.people[0].name)
	if b.has("carry"):
		g.load_up(p.people[0], b.carry)
	match p.id:
		"heir":
			p.flags["kind"] = p.data.get("kind", "good" if g.rng.randf() < 0.6 else "bad")
		"hurt":
			p.people[0].health = Guests.HEALTH * 0.35
			p.people[0].speed = Guests.RUN
		"suitor", "brother":
			var hands := _hands().filter(func(w: Villagers.Worker) -> bool: return w.partner < 0)
			if hands.is_empty():
				hands = _hands()
			var w: Villagers.Worker = hands[g.rng.randi() % hands.size()]
			p.flags["for"] = w
			p.data["name"] = w.name
		"widow":
			g.load_up(p.people[0], Villagers._kit(arms[0]))
		"pedlar":
			_stock_cart(p)
		"debt":
			if p.data.get("pays", true):
				g.load_up(p.people[0], "food")
	return true


## A weapon for each of them, different ones while there are; those who come
## back have theirs. {weapon}, {other}: what the text calls them.
func _draw_arms(p: Guests.Party) -> Array:
	var out: Array = p.data.get("arms", (BOOK[p.id].get("armed", []) as Array).duplicate())
	if out.is_empty():
		var pool := []
		for k in int(BOOK[p.id].arms):
			if pool.is_empty():
				pool = _new_arms()
				if pool.is_empty(): # (called by name)
					pool = ["shield", "axe", "bow"]
			out.append(pool.pop_at(g.rng.randi() % pool.size()))
	p.data["arms"] = out
	p.data["weapon"] = out[0]
	p.data["other"] = out[-1]
	return out


## The crafts that mean something on this map.
func _crafts() -> Array:
	var out := Buildings.CRAFTS.keys()
	if not bool(_want("water")[0]):
		out.erase("boatwright")
		out.erase("ropemaker")
	if not bool(_want("stone")[0]):
		out.erase("mason")
	if not g.map.generator.settings.wild_finds:
		out.erase("healer")
	return out


## Someone of the village comes home: {names, crafts, moment, section, arm...}.
func _make_returned(p: Guests.Party) -> bool:
	var vg := g.village()
	p.section = p.data.section
	for k in (p.data.who as Array).size():
		var name_of: String = p.data.who[k]
		var plain: Texture2D = vg._sheets[""] if not vg._sheets.is_empty() else null
		var f := g.figure(name_of, vg.folk_sheet(Color("7a6a9a"), Color("c8a060")) if name_of == p.data.get("wife", "") else plain)
		f.craft = p.data.get("craft_id", "") if k == 0 else ""
		f.arm = p.data.get("arm", "")
		if p.data.has("carry"):
			g.load_up(f, p.data.carry)
		p.people.append(f)
	p.data["name"] = p.data.who[0]
	return not p.people.is_empty()


## Seen on the road: somebody says so.
func in_sight(p: Guests.Party) -> void:
	if p.id == "returned":
		g.shout("home", p.data)
	elif p.id == "beaten":
		g.shout("face")
	elif p.id == "master":
		g.shout("famous", {"name": p.people[0].name})
	else:
		g.shout("coming")


## They reached the fire.
func arrived(p: Guests.Party) -> void:
	var b: Dictionary = BOOK[p.id]
	p.word = "hello"
	match String(b.way):
		"look", "stay", "take":
			p.leave_at = g.morning(1)
		"back":
			p.leave_at = g.morning(1)
		_:
			p.leave_at = g.morning()
	match p.id:
		"smith", "mason", "charburner", "healer", "boatwright", "ropemaker", "carpenter", "couple", "master", "fighter":
			if p.data.get("back", false):
				p.word = "back"
			p.flags["verdict_at"] = g.evening(1 if g.tod() > 0.4 else 0) + 0.02
		"asker":
			p.word = "asker"
			p.data["n"] = 4
			p.leave_at = g.morning()
		"lost":
			p.word = "lost"
			p.leave_at = g.morning()
		"debt":
			p.word = "pays" if p.data.get("pays", true) else "cannot"
			p.leave_at = g.morning()
		"returned":
			p.word = p.data.moment
			p.leave_at = INF
		"foreman":
			p.data["n"] = 14
		"recruiter":
			p.data["tools"] = 4
			p.data["food"] = 10
		"hurt":
			p.leave_at = INF
			_beasts_after(p)
		"silent":
			p.leave_at = floorf(g.morning()) + 0.25
			p.flags["awake"] = true
		"thief":
			p.leave_at = floorf(g.morning()) + 0.22
			p.flags["awake"] = true
		"sick":
			p.edge = true
			g.seat_all(p)
		"scout":
			p.leave_at = g.morning()
		"sworn":
			p.flags["awake"] = true # (he stands guard unasked)
		"beaten":
			p.edge = true
			g.seat_all(p)
		"band":
			p.data["tools"] = p.people.size()
			p.data["food"] = p.people.size() * 5
			p.data["n"] = p.people.size()
		"nightman":
			p.data["tools"] = 1
			p.data["food"] = 8
			p.flags["awake"] = true
			p.leave_at = g.morning()
		"hired":
			p.data["tools"] = 3
			p.data["food"] = 12


# ---------------------------------------------------------------------------
# The talk
# ---------------------------------------------------------------------------

## The moment `key` opens with, as things are now.
func opening(p: Guests.Party, key: String) -> String:
	if key == "hello":
		match p.id:
			"heir":
				if _hands().is_empty():
					return "nobody"
				p.flags["hands"] = _hands().slice(0, 3)
				return "hello " + p.flags.kind
			"pedlar":
				_stock_cart(p)
				return "hello" if p.data.has("want") else "poor"
			"salt":
				p.data["n"] = {"": 6, "friend": 4, "stranger": 9}[_salt]
				if not g.has("food", int(p.data.n) + 2):
					return "poor"
				return ("hello " + _salt).strip_edges() if g.lines.has("salt", "hello " + _salt) else "hello"
			"neighbour":
				p.data["n"] = 8
				return "hello" if g.has("food", 10) else "poor"
			"hired", "nightman":
				if not _can_hire(p):
					return "poor"
			"widow":
				p.flags["hands"] = _men().slice(0, 3)
				if p.flags.hands.is_empty():
					return "nobody"
			"challenger":
				var best := _best_man()
				if best == null:
					return "nobody"
				p.data["man"] = best.name
	if key == "due" and not _can_hire(p):
		return "due poor"
	if key == "again":
		p.data["n"] = g.map.spearmen().count()
	# (Soldiers: a moment for their weapon, if the text has one.)
	if p.data.has("weapon") and g.lines.has(p.section, "%s %s" % [key, p.data.weapon]):
		return "%s %s" % [key, p.data.weapon]
	return key


func _can_hire(p: Guests.Party) -> bool:
	return g.has("tools", int(p.data.tools)) and g.has("food", int(p.data.food))


## The lord's answers in this moment; the heirless master's are the names of
## who could go.
func answers(p: Guests.Party, written: Array) -> Array:
	if p.id not in ["heir", "widow"] or not p.flags.has("hands"):
		return written
	var out := []
	for a: Array in written:
		if String(a[0]).contains("{name}"):
			for w: Object in p.flags.hands:
				if _here(w) if w is Spearmen.Spearman else g.village().has_worker(w):
					out.append([String(a[0]).replace("{name}", w.name), a[1], w])
		else:
			out.append(a)
	return out


## Whether the answer can be given now at all (not: it isn't offered).
func can(p: Guests.Party, key: String) -> bool:
	match "%s %s" % [p.id, key]:
		"foreman yes":
			return _hands().size() >= 3
		"hired yes", "nightman yes", "band pay", "band more":
			return _can_hire(p)
		"hunter yes":
			return _men().size() >= 2
		"recruiter yes":
			return g.map.spearmen().count() > 0
		"pedlar first", "pedlar second":
			return g.has(p.flags.want, int(p.data["p1" if key == "first" else "p2"]))
		"suitor go", "suitor stay", "suitor no":
			return g.village().has_worker(p.flags["for"])
	return true


func picked(p: Guests.Party, a: Array) -> void:
	if a.size() > 2:
		p.flags["chosen"] = a[2]


## The lord answered: what follows from it. Returns the moment said next
## (mostly the answer's own).
func answer(p: Guests.Party, key: String) -> String:
	p.flags["answered"] = true
	var soon := g.morning()
	if way(p) == "look":
		if key in ["yes", "no"]:
			if key == "yes":
				p.after.append(_settle.bind(p))
			else:
				p.flags["refused"] = true
				p.leave_at = soon
		return key # (the carpenter's "we" and "dead": only talk)
	match "%s %s" % [p.id, key]:
		"family yes", "brothers yes", "elder yes", "followed yes", "deserter hoe", "boaster yes", "many all", "comrades yes", "sworn yes":
			p.after.append(_all_join.bind(p))
		"hired yes":
			_pay(p)
			p.after.append(_all_join.bind(p))
		"nightman yes":
			_pay(p)
			p.after.append(_sign.bind(p, g.morning()))
		"band yes":
			p.after.append(_sign.bind(p, _pay_day()))
		"band more":
			_pay(p)
			p.after.append(_sign.bind(p, _pay_day()))
		"band pay":
			_pay(p)
			p.leave_at = g.now
		"band refuse":
			p.leave_at = g.now
			_band_wants_its_own(p)
		"young spear", "beaten spear", "owner stay":
			p.after.append(_to_arms.bind(p))
		"young field", "beaten hoe", "old yes":
			p.after.append(_all_join.bind(p))
		"young arm":
			p.after.append(_worker_to_arms.bind(p.flags.get("worker")))
		"beaten no":
			p.leave_at = soon
			_grudge(0.3)
		"mail yes":
			p.after.append(func() -> void: cowards.append_array(_all_join(p)))
		"widow give":
			var s: Spearmen.Spearman = p.flags.chosen
			p.data["who"] = s.name
			p.leave_at = soon
			p.after.append(func() -> void:
				g.load_up(p.people[0], "")
				_joined["widow"] = true
				g.map.spearmen().give_arm(s, p.data.weapon))
		"challenger yes":
			p.after.append(_fist_fight.bind(p))
		"challenger stay":
			p.after.append(_all_join.bind(p))
		"challenger go":
			p.leave_at = soon
		"hunter yes":
			p.flags["hunt"] = true
			p.leave_at = INF
		"many some":
			p.after.append(_some_join.bind(p, 4))
			p.leave_at = soon
		"many no":
			p.edge = true
			p.after.append(g.seat_all.bind(p))
			p.leave_at = soon
			_grudge(0.3)
		"deserter no":
			p.leave_at = soon
			_grudge(0.2)
		"deserter spear":
			p.after.append(_as_soldier.bind(p))
		"asker lie":
			if g.rng.randf() < 0.4:
				p.leave_at = g.now
				g.raid_later(3)
				return "lie badly"
			p.leave_at = g.now
		"asker give":
			p.after.append(_give_up.bind(p))

		"heir go":
			var w: Villagers.Worker = p.flags.chosen
			p.data["who"] = w.name
			p.called = [w]
			p.going = [w]
			p.leave_at = soon
			_call_beside(p)
		"foreman yes":
			p.going = _hands().slice(0, 3)
			p.leave_at = soon
		"recruiter yes":
			p.after.append(_to_war.bind(p))
			p.leave_at = soon
		"suitor go":
			p.going = [p.flags["for"]]
			p.leave_at = soon
		"suitor stay":
			p.after.append(_suitor_stays.bind(p))
		"suitor no":
			p.leave_at = soon
			if g.rng.randf() < 0.35:
				p.going = [p.flags["for"]]
				p.leave_at = floorf(soon) + 0.23 # (before anyone is up)
				p.flags["awake"] = true
				p.flags["eloped"] = true

		"mapwoman iron":
			var at := _iron(true)
			if not at.is_finite():
				return "iron none"
			p.after.append(g.mark.bind(at, "iron spot", {"name": p.people[0].name}))
		"mapwoman nest":
			var nest := g.map.nests().nearest(g.fire())
			if nest == null:
				return "nest none"
			p.after.append(g.mark.bind(nest.pos, "nest spot", {"name": p.people[0].name}))
		"singer sing":
			p.flags["awake"] = true
			_gather(p, 0.95)
			_late_from = floorf(soon)
		"pedlar first", "pedlar second":
			var i := "1" if key == "first" else "2"
			p.after.append(_buy.bind(p, i))
		"salt buy":
			p.after.append(_buy_salt.bind(p))
		"salt no":
			_salt = "stranger"
			g.come_later(g.rng.randi_range(6, 8), "salt")
		"neighbour yes":
			p.after.append(_lend.bind(p))

		"sick yes":
			p.edge = false
			p.flags["nursed"] = true
			p.leave_at = g.morning(3)
			p.flags["well_at"] = g.evening(2)
			p.after.append(g.seat_all.bind(p))
			_catch_it()
		"sick no":
			p.after.append(_sick_goes.bind(p))
		"sick stay", "hurt stay":
			p.after.append(_all_join.bind(p))
		"sick go", "hurt go":
			p.leave_at = g.now if not g.by_night() else soon
		"hurt no":
			p.after.append(g.leave.bind(p, true))
		"scout count":
			_scouted(0.5)
		"scout enough":
			_scouted(0.8)

		"family learn":
			var w: Villagers.Worker = p.flags.worker
			p.after.append(func() -> void: g.village().learn_here(w))
		"boaster out":
			p.after.append(_throw_out.bind(p.flags.get("worker")))
		"boaster helper":
			p.after.append(_unskill.bind(p.flags.get("worker")))
	# (Everyone else goes in the morning, as they meant to; "no" to somebody
	# who wanted to stay: they too.)
	if key == "no" and way(p) in ["stay", "take"] and p.leave_at > soon:
		p.leave_at = soon
	return key


## `key` was said to its end, with nothing to answer: the moment after it, if
## one follows by itself.
func follow(p: Guests.Party, key: String) -> String:
	match "%s %s" % [p.id, key]:
		"storyteller hello":
			_gather(p, 0.84)
			return "story"
		"storyteller story":
			_true_story(p)
			# (He tells the next place about this one: someone comes sooner.)
			g.next_day = maxi(g.next_day - 1, floori(g.now) + 1)
			return "end"
		"brother hello":
			var good := _good_life() >= 3
			if not good:
				p.going = [p.flags["for"]]
				p.leave_at = g.morning()
				return "she goes"
			p.leave_at = g.morning()
			return "she stays"
		"brother she stays":
			if g.village().well_fed() and g.village().free_beds() > 0:
				p.after.append(_all_join.bind(p))
				return "he stays"
		"thief caught":
			p.after.append(_give_back.bind(p))
		"band due poor":
			p.after.append(_take_owed.bind(p))
		"debt pays":
			p.after.append(func() -> void:
				g.give("food", int(p.data.n), p.people[0].pos)
				g.load_up(p.people[0], ""))
	if p.id == "returned":
		p.after.append(_come_home.bind(p))
	elif p.flags.has("worker"):
		var w: Object = p.flags.worker
		if key == "leaves":
			p.after.append(func() -> void: _move_out(w))
		elif key == "knows":
			var at: Vector2 = p.data.get("at", Vector2.INF)
			if at.is_finite():
				p.after.append(g.mark.bind(at, "iron spot", {"name": p.data.name}, 3.0))
		elif key == "last":
			dates.append({"at": g.morning() - 0.05, "what": "passes", "w": w, "data": {}})
	return ""


# ---------------------------------------------------------------------------
# While they are here
# ---------------------------------------------------------------------------

func party_tick(p: Guests.Party) -> void:
	var t := g.tod()
	match way(p):
		"look":
			if not p.flags.has("looked") and t >= Guests.DAY_FROM and t < Guests.DAY_TO - 0.05:
				p.flags["looked"] = true
				for want: String in BOOK[p.id].wants:
					var x := _want(want)
					p.looks.append([want, x[1], x[0]])
			if g.now >= float(p.flags.get("verdict_at", INF)) and not p.flags.has("verdict"):
				p.flags["verdict"] = true
				p.looks.clear()
				p.looking = false
				var lacks := _lacks(p.id)
				p.word = "offer" if lacks == "" else "misses " + lacks
				p.leave_at = g.morning()
		"back":
			# (Home again: he need not hear it to have them back.)
			if p.id == "returned" and g.now > p.came + 0.6 and not g._talking:
				_come_home(p)
	match p.id:
		"storyteller", "singer":
			if g.by_night() and t < 0.84 and not p.flags.has("heard") and t > Villagers.WORK_END:
				p.flags["heard"] = true
				_gather(p, 0.84)
		"sick":
			if p.flags.has("well_at") and g.now >= float(p.flags.well_at):
				p.flags.erase("well_at")
				p.word = "well"
		"hunter":
			if p.flags.has("hunt") and not g.by_night() and not g._talking:
				p.flags.erase("hunt")
				_hunt(p)
		"sworn":
			if not p.flags.has("asked") and not g.by_night() and g.now > p.came + 0.3:
				p.flags["asked"] = true
				p.word = "morning"
		"hurt":
			if p.flags.has("answered") and p.leave_at == INF and not p.flags.has("morning") and not g.by_night():
				p.flags["morning"] = true
				p.word = "morning"
				p.leave_at = g.morning()
			elif p.leave_at == INF and not p.flags.has("answered") and not g.by_night():
				p.leave_at = g.now


## Just before they set out.
func leaving(p: Guests.Party) -> void:
	p.word = ""
	match p.id:
		"silent":
			g.give("wood", 8, _hall_side())
			g.dates_shout(0.30, "stacked")
		"thief":
			var n := g.take("tools", clampi(int(g.map.economy.amount("tools")) - 1, 1, 4))
			if n > 0:
				p.flags["loot"] = n
				p.data["n"] = n
				g.load_up(p.people[0], "tools")
				p.word = "caught"
				g.dates_shout(0.30, "robbed")
		"heir", "foreman":
			_sent(p)
		"band":
			# (Their day came and went, and nobody spoke to them.)
			if p.flags.has("due") and not p.flags.has("answered") and not p.flags.has("took"):
				_take_owed(p)
		"suitor":
			if p.flags.has("eloped"):
				g.dates_shout(0.32, "eloped", "suitor", p.data)
	if way(p) == "look" and not p.flags.has("refused") and not p.data.get("back", false) \
			and not g.later.any(func(d: Dictionary) -> bool: return d.id == p.id):
		g.come_later(g.rng.randi_range(LOOK_AGAIN.x, LOOK_AGAIN.y), p.id,
			{"back": true} if not p.data.has("arms") else {"back": true, "arms": p.data.arms, "who": p.people.map(func(f: Guests.Figure) -> String: return f.name)})


## All of them are gone (home, joined, dead).
func over(p: Guests.Party) -> void:
	if p.id == "storyteller" or p.id == "singer":
		_send_home()


func fell(p: Guests.Party, f: Guests.Figure) -> void:
	_death_day = g.now
	_death_at = f.pos
	if p.lead() == null:
		p.word = ""


func on_death(_who: String, pos: Vector2) -> void:
	_death_day = g.now
	_death_at = pos


## The village's own days: the salt, the late morning, the people who came as
## guests.
func tick() -> void:
	var vg := g.village()
	var home := g.map.settlements[0]
	if home.hearth and home.hearth.starving and g.by_night():
		_low_day = g.now
	vg.meals = 0.7 if g.now < _salted else 1.0
	vg.late_start = 0.07 if floorf(g.now) == _late_from and g.tod() < 0.45 else 0.0
	if not _audience.is_empty() and (g.now >= _audience_until):
		_send_home()
	_mind_soldiers()
	for d: Dictionary in dates.duplicate():
		if g.now >= float(d.at) and not g._talking:
			dates.erase(d)
			_on_date(d)
	_mind_settled()


func _on_date(d: Dictionary) -> void:
	var vg := g.village()
	var w := d.w as Villagers.Worker
	if d.what == "shout":
		g.shout(d.data.key, d.data.get("data", {}), 40.0, d.data.get("section", "village"))
		return
	if w == null or not vg.has_worker(w):
		return
	match String(d.what):
		"grown":
			vg.grow_up(w)
			var craft := vg.teaching_craft()
			if craft != "" and not d.data.get("quiet", false):
				# ("The mason needs ...": the master's name.)
				var who := Buildings.craft_name(craft)
				for i in vg.villager_count():
					var m := vg.worker(i)
					if m.craft == craft and m.rank == Villagers.RANK_MASTER:
						who = m.name
				g.word(w, "family", "grown", {"craft": who, "name": w.name})
		"knows":
			var at := _iron(true)
			g.word(w, "elder", "knows" if at.is_finite() else "knows nothing", {"at": at, "name": w.name})
		"last":
			g.word(w, "elder", "last", {"name": w.name})
			dates.append({"at": g.morning(1) - 0.05, "what": "passes", "w": w, "data": {}})
		"passes":
			_passes(w)
		"asked":
			var p := g.come("asker", {"name": g.lines.names("followed", "asker")[0] if not g.lines.names("followed", "asker").is_empty() else "Seward"})
			if p != null:
				p.flags["for"] = w
		"itch":
			g.word(w, "young", "again", {"name": w.name})
		"praise":
			g.word(w, "boaster", "praise", {"craft": Buildings.craft_name(w.craft).to_lower(), "name": w.name})


# ---------------------------------------------------------------------------
# A good life
# ---------------------------------------------------------------------------

## [whether it is so, where one sees it].
func _want(what: String) -> Array:
	var x := _see(what)
	return [pretend.get(what, x[0]), x[1]]


func _see(what: String) -> Array:
	var vg := g.village()
	var home := g.map.settlements[0]
	var c := g.fire()
	match what:
		"foods":
			var kinds := {}
			var at := c
			for b in home.buildings():
				if b.def_id in ["farm", "gatherers", "fishers"] and is_instance_valid(b.node):
					kinds[b.def_id] = true
					at = Storage.door(b)
			return [kinds.size() >= 2, at]
		"wall":
			# (Most of the houses stand inside a wall that is up all round.)
			var walls := g.map.palisades()
			var inside := 0
			var n := 0
			var far := c
			for b in home.buildings():
				if b.def_id == "fire" or not is_instance_valid(b.node):
					continue
				n += 1
				if walls.stands_round(b.cell_id):
					inside += 1
				var p := Vector2(b.node.global_position.x, b.node.global_position.z)
				if p.distance_to(c) > far.distance_to(c):
					far = p
			return [n > 0 and inside >= ceili(n * 0.6), far + (far - c).normalized() * 2.5]
		"hut":
			var at := c
			for b in home.buildings():
				if Buildings.is_home(b.def_id) and is_instance_valid(b.node):
					at = Storage.door(b)
			return [vg.free_huts() > 0, at]
		"fire":
			return [g.now - _low_day > FORGOTTEN, c + Vector2(1.5, 1.5)]
		"peace":
			return [g.now - _death_day > FORGOTTEN, _death_at if g.now - _death_day <= FORGOTTEN and _death_at.is_finite() else c + Vector2(-2.0, 2.0)]
		"iron":
			var at := _iron(false)
			return [at.is_finite() or g.has("ore", 6), at if at.is_finite() else _nearest(func(x: Cell) -> bool: return x.terrain == Cell.Terrain.SWAMP)]
		"stone":
			var at := _nearest(func(x: Cell) -> bool: return x.rock or x.terrain == Cell.Terrain.ROCKY)
			return [at.is_finite(), at if at.is_finite() else c]
		"herbs":
			var near: Array = g.map.find_props("herb", c, ABOUT)
			var at := c
			for p: Vector2 in near:
				if at == c or p.distance_to(c) < at.distance_to(c):
					at = p
			return [not near.is_empty() or g.has("herbs", 6), at]
		"water":
			var at := _nearest(func(x: Cell) -> bool: return x.terrain == Cell.Terrain.LAKE)
			return [at.is_finite(), at if at.is_finite() else c]
	return [true, c]


## The first of `id`'s wants that is not met ("": none).
func _lacks(id: String) -> String:
	for want: String in BOOK[id].get("wants", []):
		if not bool(_want(want)[0]):
			return want
	return ""


func _good_life() -> int:
	var n := 0
	for want in ["foods", "wall", "hut", "fire", "peace"]:
		if bool(_want(want)[0]):
			n += 1
	return n


## The middle of the nearest cell that `is_it`, within ABOUT of the fire (INF:
## none).
func _nearest(is_it: Callable, reach := ABOUT) -> Vector2:
	var c := g.fire()
	var best := Vector2.INF
	for x in g.map.generator.cells:
		if x.playable and x.centroid.distance_to(c) < minf(reach, best.distance_to(c) if best.is_finite() else INF) and is_it.call(x):
			best = x.centroid
	return best


## The nearest iron: what shows red, or (`hidden`) first of all what lies under
## grass.
func _iron(hidden: bool) -> Vector2:
	if hidden:
		var at := _nearest(func(x: Cell) -> bool: return x.iron > 0 and not BogIron.seen(x), ABOUT * 1.8)
		if at.is_finite():
			return at
	return _nearest(func(x: Cell) -> bool: return x.iron > 0 and BogIron.seen(x), ABOUT * (1.8 if hidden else 1.0))


## They live here: the walls, the food, the roof as promised? They say so
## first, and go in the end.
func _mind_settled() -> void:
	var vg := g.village()
	for s: Dictionary in settled.duplicate():
		var w: Villagers.Worker = s.w
		if not vg.has_worker(w):
			settled.erase(s)
			continue
		var lacks := ""
		for want: String in s.wants:
			# (Their own bed is theirs: a roof once found is not asked again
			# unless they lost it.)
			if want == "hut" and w.house != null:
				continue
			if want in ["stone", "water"]:
				continue
			if not bool(_want(want)[0]):
				lacks = want
				break
		if lacks == "":
			s.bad = INF
			s.warned = INF
			if g.words.has(w) and String(g.words[w].key).begins_with("warns"):
				g.words.erase(w)
			continue
		if s.bad == INF:
			s.bad = g.now
		if s.warned == INF and g.now - float(s.bad) >= PATIENCE:
			s.warned = g.now
			var key := "warns " + lacks
			g.word(w, s.id if g.lines.has(s.id, key) else "wants", key, {"name": w.name})
		elif s.warned != INF and g.now - float(s.warned) >= LAST_CALL and g.tod() > 0.3 and g.tod() < 0.4:
			settled.erase(s)
			_move_out(w, s.id)


# ---------------------------------------------------------------------------
# Deeds
# ---------------------------------------------------------------------------

## Returns the soldiers among them.
func _all_join(p: Guests.Party) -> Array:
	_joined[p.id] = true
	var men: Array = []
	var made: Array = []
	for f in p.living():
		if not f.kit.is_empty():
			men.append(g.enlist(f))
			continue
		var w := g.join(f, f.craft if p.id != "heir" else "")
		if w != null:
			made.append(w)
			_new_here(p, f, w, made)
	return men


func _some_join(p: Guests.Party, n: int) -> void:
	_joined[p.id] = true
	var made: Array = []
	# (The little ones and two who can work.)
	var order := p.living()
	order.sort_custom(func(a: Guests.Figure, b: Guests.Figure) -> bool: return a.child and not b.child)
	for f in order:
		if made.size() >= n:
			break
		if f == p.people[0]:
			continue # (he stays with the others)
		var w := g.join(f)
		if w != null:
			made.append(w)
			_new_here(p, f, w, made)
	p.edge = true
	g.seat_all(p)


func _new_here(p: Guests.Party, f: Guests.Figure, w: Villagers.Worker, made: Array) -> void:
	var k := p.people.find(f)
	match p.id:
		"family":
			if k == 1 and made.size() > 1:
				g.village().pair(made[0], w)
			if f.child:
				_on(6 + (k - 2) * 3, "grown", w, {"quiet": k > 2})
		"many":
			if f.child:
				_on(6 + k % 3, "grown", w, {"quiet": true})
		"brothers":
			w.skill = 1.35
			w.eats = 2.0
		"elder":
			_on(1, "knows", w)
			_on(g.rng.randi_range(11, 15), "last", w)
		"followed":
			w.skill = 1.25
			_on(g.rng.randi_range(4, 6), "asked", w, {}, 0.55)
		"young":
			_on(4, "itch", w)
		"old":
			_old = w
			var camp := _camp()
			if camp != null:
				w.haunt = Storage.door(camp)
		"boaster":
			w.skill = 0.4
			_on(4, "praise", w)
		"couple":
			if made.size() > 1:
				g.village().pair(made[0], w)
		"master":
			w.skill = 1.6
	if way(p) == "look":
		settled.append({"w": w, "id": p.id, "wants": BOOK[p.id].wants, "bad": INF, "warned": INF})


func _settle(p: Guests.Party) -> void:
	_all_join(p)


func _on(days: int, what: String, w: Villagers.Worker, data := {}, at := 0.42) -> void:
	dates.append({"at": floorf(g.now) + days + at, "what": what, "w": w, "data": data})


## The deserter keeps his spear, for a few days.
func _as_soldier(p: Guests.Party) -> void:
	_joined[p.id] = true
	var f := p.lead()
	var sp := g.map.spearmen()
	sp.enlist(f.name, f.pos, g.level.player)
	var man := sp.man(sp.count() - 1)
	g._drop(f)
	f.gone = true
	g.soldier_dates.append({"at": g.morning(g.rng.randi_range(3, 5)) - 0.03, "man": man})


# ---------------------------------------------------------------------------
# Soldiers on terms, and other soldiers' deeds
# ---------------------------------------------------------------------------

## The band is paid after so many nights; a hunt is given up after so long.
const TERM := 3
const HUNT_DAYS := 1.4
## A stranger's fists against your best man's: his chance, and what every night
## he fought adds. The loser's health after it.
const FISTS := 0.4
const FISTS_NIGHT := 0.08
const BRUISED := 0.7
## So much faster recruits learn with the old one by.
const OLD_HELP := 1.5
## The man in stolen mail runs from enemies this near, or once hurt so far.
const COWARD_AT := 15.0
const COWARD_HURT := 0.6


## The lord's soldiers who could be asked for something: the least tried first.
func _men() -> Array:
	var sp := g.map.spearmen()
	var out := []
	for i in sp.count():
		var s := sp.man(i)
		if not s.down and not s.spared and not sp.is_character(s) and s.haul == null \
				and not contracts.any(func(c: Dictionary) -> bool: return c.men.has(s)) \
				and not hunts.any(func(h: Dictionary) -> bool: return h.men.has(s) or h.hunter == s):
			out.append(s)
	out.sort_custom(func(a: Spearmen.Spearman, b: Spearmen.Spearman) -> bool: return a.nights < b.nights)
	return out


func _best_man() -> Spearmen.Spearman:
	var all := _men()
	return all[-1] if not all.is_empty() else null


func _here(s: Spearmen.Spearman) -> bool:
	return s != null and g.map.spearmen().index_of(s) >= 0


func _camp() -> PlacedBuilding:
	for b in g.map.settlements[0].buildings():
		if b.def_id == "training_camp" and is_instance_valid(b.node):
			return b
	return null


func drill_help() -> float:
	return OLD_HELP if _old != null and g.village().has_worker(_old) else 1.0


func _pay(p: Guests.Party) -> void:
	g.take("tools", int(p.data.tools))
	g.take("food", int(p.data.food))


func _pay_day() -> float:
	return g.morning(TERM - 1) + 0.02


## They are the lord's men until `until`.
func _sign(p: Guests.Party, until: float) -> void:
	var men: Array = []
	for f in p.living():
		men.append(g.enlist(f))
	contracts.append({"id": p.id, "men": men, "at": until})


func _to_arms(p: Guests.Party) -> void:
	_joined[p.id] = true
	var f := p.lead()
	if f != null:
		g.enlist(f).came_armed = false # (his spear is the village's)


func _worker_to_arms(w: Villagers.Worker) -> void:
	if w == null or not g.village().has_worker(w):
		return
	var at := g.map.player_paths.walkable_position(w.pos)
	g.village().send_off(w)
	g.map.spearmen().enlist(w.name, at, g.level.player)


func _raid_tonight() -> bool:
	return g._raids.any(func(r: Dictionary) -> bool: return r.band != null or floorf(r.at) == floorf(g.now))


func _mind_soldiers() -> void:
	# Someone who smells a bad night, on the day of one.
	for r: Dictionary in g._raids:
		if r.band == null and not r.has("smelled") and floorf(r.at) == floorf(g.now) and g.tod() > Guests.SET_OUT.x \
				and g.tod() < Guests.SET_OUT.y:
			r["smelled"] = true
			if g.rng.randf() < 0.6 and not _on_the_way("nightman"):
				g.come("nightman")
	if g._talking:
		return
	for c: Dictionary in contracts.duplicate():
		c.men = c.men.filter(_here)
		if c.men.is_empty():
			contracts.erase(c)
		elif g.now >= float(c.at):
			_term_over(c)
	for h: Dictionary in hunts.duplicate():
		_mind_hunt(h)
	for s: Spearmen.Spearman in cowards.duplicate():
		if not _here(s):
			cowards.erase(s)
		elif s.health < s.max_health * COWARD_HURT or g.level.outlaws.fighter_near(s.pos, COWARD_AT) != null:
			_runs(s)


## Their time is up: by the fire, their own men again.
func _term_over(c: Dictionary) -> void:
	var n: int = c.men.size()
	if c.id == "band":
		var p := g.muster(c.men, "band", "due", {"tools": n, "food": n * 5, "n": n})
		if p == null:
			return
		p.flags["due"] = true
		p.leave_at = floorf(g.now) + 0.62
	else:
		var p := g.muster(c.men, c.id, "done")
		if p == null:
			return
		p.leave_at = g.now + 0.1
	contracts.erase(c)


## Unpaid, they help themselves, and go.
func _take_owed(p: Guests.Party) -> void:
	p.flags["took"] = true
	var got := g.take("tools", int(p.data.tools)) + g.take("food", int(p.data.food))
	if got > 0:
		g.load_up(p.people[0], "food")
		g.dates_shout(minf(g.tod() + 0.03, 0.99), "band took")
	p.word = ""
	if p.stage == Guests.Stage.HERE:
		g.leave(p)


## Told they get nothing: they are back by night, with their own weapons, for
## twice what they were owed.
func _band_wants_its_own(p: Guests.Party) -> void:
	var up := p.living()
	g.raid_later(up.size(), 0 if g.tod() < 0.6 else 1, up.map(func(f: Guests.Figure) -> String: return f.arm),
		up.map(func(f: Guests.Figure) -> String: return f.name),
		{"tools": int(p.data.tools) * 2, "food": int(p.data.food) * 2})


## Off to the nearest nest at first light: he and two of the lord's men. The
## nest and what lives there do as they always do.
func _hunt(p: Guests.Party) -> void:
	var sp := g.map.spearmen()
	var nest := g.map.nests().nearest(g.fire())
	var men := _men()
	men.reverse()
	men = men.slice(0, 2)
	if nest == null or men.size() < 2 or p.lead() == null:
		p.leave_at = g.now
		return
	var man := g.enlist(p.lead())
	hunts.append({"hunter": man, "men": men, "nest": nest, "until": g.now + HUNT_DAYS})
	for s: Spearmen.Spearman in men + [man]:
		sp.assign(sp.index_of(s), nest)


func _mind_hunt(h: Dictionary) -> void:
	var sp := g.map.spearmen()
	var done: bool = not h.nest.alive
	if _here(h.hunter) and not done and g.now < float(h.until):
		return
	var up: Array = h.men.filter(_here)
	if not done:
		for s: Spearmen.Spearman in up:
			if s.charge == h.nest:
				sp.assign(sp.index_of(s), g.level.player)
	if _here(h.hunter):
		var word := "late" if not done else "done" if up.size() == h.men.size() else "done dead"
		var p := g.muster([h.hunter], "hunter", word)
		if p == null:
			return
		p.leave_at = g.morning(1 if g.tod() > 0.5 else 0)
	hunts.erase(h)


## The mail was never his.
func _runs(s: Spearmen.Spearman) -> void:
	var p := g.muster([s], "mail", "")
	if p == null:
		return
	cowards.erase(s)
	g.leave(p, true)
	g.shout("ran", {"name": s.name})
	g.come_later(g.rng.randi_range(2, 3), "owner", {"man": s.name})


## A raid beaten off: one of them is back the next evening, without a weapon.
func raid_beaten(r: Dictionary) -> void:
	if (r.arms as Array).is_empty() and not _lives_here("beaten") and not _on_the_way("beaten") and int(g.been.get("beaten", 0)) == 0:
		g.come_later(1 if g.tod() > 0.5 else 0, "beaten")


## Fists, by the fire, everybody round them. Nobody dies of it.
func _fist_fight(p: Guests.Party) -> void:
	var sp := g.map.spearmen()
	var man: Spearmen.Spearman = null
	for s: Spearmen.Spearman in _men():
		if s.name == p.data.man:
			man = s
	var f := p.lead()
	if man == null or f == null:
		p.leave_at = g.morning()
		return
	p.flags["busy"] = true
	p.leave_at = INF
	g._wake(f)
	g._stand(f)
	var paths := g.map.player_paths
	var side := g.level.rig.camera.global_basis.x
	var at := paths.walkable_position(f.pos + Vector2(side.x, side.z).normalized() * 1.1)
	sp.work(sp.index_of(man), [["walk", at], ["act", 60.0, Spearmen.BUILD_FRAMES, 5.0, f.pos]], "fists")
	_gather(p, 0.99, true)
	var ok := func() -> bool: return _here(man) and f.alive and not f.gone and g.parties.has(p)
	var t := 0.0
	while t < 14.0 and ok.call() and man.pos.distance_to(at) > 0.6:
		await g.get_tree().create_timer(0.2, false).timeout
		t += 0.2
	var wins := g.rng.randf() < clampf(FISTS + FISTS_NIGHT * man.nights, 0.0, 0.85)
	if p.data.has("wins"):
		wins = p.data.wins
	if ok.call():
		g._face(f, man.pos - f.pos)
	for blow in 9:
		if not ok.call():
			break
		f.sprite.frame = int(f.kit.bend) * Villagers.FRAMES + int(Spearmen.BUILD_FRAMES[blow % 4])
		sp.struck.emit("put", f.pos)
		await g.get_tree().create_timer(0.45, false).timeout
	if ok.call():
		if wins:
			g._lie(f)
			f.health = minf(f.health, Guests.HEALTH * BRUISED)
			sp.work(sp.index_of(man), [])
		else:
			g._stand(f)
			man.health = minf(man.health, man.max_health * BRUISED)
			sp.work(sp.index_of(man), [["act", 4.0, [sp.flat_frame()], 1.0, f.pos]], "fists")
		await g.get_tree().create_timer(4.0, false).timeout
	elif _here(man):
		sp.work(sp.index_of(man), [])
	_send_home()
	p.flags.erase("busy")
	p.leave_at = g.morning(1)
	if f.alive and not f.gone:
		g._wake(f)
		p.word = "loses" if wins else "wins"


## The followed one is handed over.
func _give_up(p: Guests.Party) -> void:
	var w := p.flags.get("for") as Villagers.Worker
	if w != null and g.village().has_worker(w):
		g.give("tools", int(p.data.n), p.people[0].pos)
		p.going = [w]
	g.leave(p)


## The chosen one is asked over, to hear it.
func _call_beside(p: Guests.Party) -> void:
	var vg := g.village()
	var f := p.lead()
	for w: Object in p.called:
		vg.story_send(vg.index_of_worker(w), g.map.player_paths.walkable_position(f.pos + Vector2(1.2, 0.5)), f.pos, false, false)


## Those lent are on their way: the day they come back, and how.
func _sent(p: Guests.Party) -> void:
	var who: Array = p.going.filter(func(w: Object) -> bool: return g.village().has_worker(w)) \
		.map(func(w: Villagers.Worker) -> String: return w.name)
	if who.is_empty():
		return
	if p.id == "foreman":
		g.come_later(3, "returned", {"section": "foreman", "moment": "return", "who": who, "food": int(p.data.get("n", 14)), "carry": "food"})
		return
	var x := g.rng.randf()
	var fate := "return"
	for k: String in FATES[p.flags.kind]:
		x -= FATES[p.flags.kind][k]
		if x <= 0.0:
			fate = k
			break
	if p.data.has("fate"):
		fate = p.data.fate
	var days := LATE_DAYS if fate == "return late" else LEARN_DAYS
	var data := {"section": "heir", "moment": fate, "who": who, "craft": p.data.craft}
	if fate == "lost":
		g.come_later(g.rng.randi_range(days.x, days.y), "lost", data)
		return
	if fate != "return empty":
		data["craft_id"] = p.people[0].craft
	if fate == "return wife":
		data["wife"] = WIVES[g.rng.randi() % WIVES.size()]
		who.append(data.wife)
	g.come_later(g.rng.randi_range(days.x, days.y), "returned", data)


## Home again, as what they are now.
func _come_home(p: Guests.Party) -> void:
	if p.living().is_empty():
		return
	var made: Array = []
	var soldier: String = p.data.get("arm", "")
	if p.data.has("food"):
		g.give("food", int(p.data.food), p.people[0].pos)
	for f in p.living():
		if soldier != "":
			var sp := g.map.spearmen()
			sp.enlist(f.name, f.pos, g.level.player, soldier)
			sp.man(sp.count() - 1).nights = Spearmen.VETERAN_NIGHTS
			g._drop(f)
			f.gone = true
			continue
		var w := g.join(f, f.craft)
		if w != null:
			made.append(w)
	if p.data.has("wife") and made.size() == 2:
		g.village().pair(made[0], made[1])


## A soldier for somebody else's war: one of the least tried.
func _to_war(p: Guests.Party) -> void:
	var sp := g.map.spearmen()
	var man: Spearmen.Spearman = null
	for i in sp.count():
		var s := sp.man(i)
		if not s.down and not s.spared and (man == null or s.nights < man.nights):
			man = s
	if man == null:
		return
	g.give("tools", int(p.data.tools), p.people[0].pos)
	g.give("food", int(p.data.food), p.people[0].pos)
	var f := g.soldier_figure(man)
	p.people.append(f)
	g._set_out(f, g._seat(p, p.people.size() - 1))
	if g.rng.randf() < float(p.data.get("back", 0.5)):
		g.come_later(g.rng.randi_range(8, 11), "returned",
			{"section": "recruiter", "moment": "return", "who": [man.name], "arm": man.arm})


func _suitor_stays(p: Guests.Party) -> void:
	_joined[p.id] = true
	var w := g.join(p.lead())
	var love: Object = p.flags["for"]
	if w != null and g.village().has_worker(love):
		g.village().pair(w, love)


## What the pedlar has with him, and what he wants for it: whatever the village
## has most of.
func _stock_cart(p: Guests.Party) -> void:
	if p.data.has("want"):
		return
	var eco := g.map.economy
	var want := ""
	var most := 0
	for res: String in ["wood", "reed", "mud", "turf", "stone", "food"]:
		var n := g.level.storage.available(res)
		if res == "food":
			n -= ceili(g.village().mouths() * Villagers.FOOD_PER_DAY * 3.0)
		if n > most:
			most = n
			want = res
	var goods: Array = ["tools", "food", "planks", "stone", "reed", "wood", "ore"].filter(func(r: String) -> bool:
		return r != want and (r == "tools" or eco.in_play(r)))
	# (Tools first, if they are short of them.)
	var a: String = "tools" if not g.has("tools", 6) else goods[g.rng.randi() % goods.size()]
	goods.erase(a)
	var b: String = goods[g.rng.randi() % goods.size()]
	g.load_up(p.people[0], a)
	if want == "" or most < 12:
		return
	p.flags["want"] = want
	p.data["want"] = WORDS.get(want, want)
	for i: String in ["1", "2"]:
		var res := a if i == "1" else b
		var n := 2 if res == "tools" else 6
		p.flags["good" + i] = res
		p.data["good" + i] = WORDS.get(res, res)
		p.data["n" + i] = n
		p.data["p" + i] = maxi(ceili(n * float(WORTH[res]) / float(WORTH[want]) * 1.1), 2)


func _buy(p: Guests.Party, i: String) -> void:
	var price := int(p.data["p" + i])
	if g.take(p.flags.want, price) > 0:
		g.give(p.flags["good" + i], int(p.data["n" + i]), p.people[0].pos)
		g.load_up(p.people[0], p.flags.want)


func _buy_salt(p: Guests.Party) -> void:
	g.take("food", int(p.data.n))
	_salted = g.now + 6.0
	_salt = "friend"
	g.load_up(p.people[0], "")
	g.come_later(g.rng.randi_range(6, 8), "salt")


func _lend(p: Guests.Party) -> void:
	g.take("food", int(p.data.n))
	g.load_up(p.people[0], "food")
	g.come_later(g.rng.randi_range(5, 7), "debt", {"pays": g.rng.randf() < 0.8, "n": 12})


## Some who sat by him cough now, too.
func _catch_it() -> void:
	if g.rng.randf() > 0.6:
		return
	var hands := _hands()
	hands.shuffle()
	for w: Villagers.Worker in hands.slice(0, 2):
		w.health = minf(w.health, Villagers.MAX_HEALTH * 0.3)


## Not let near the fire: he goes, and does not always get far.
func _sick_goes(p: Guests.Party) -> void:
	g.leave(p)
	if g.rng.randf() < 0.5:
		p.flags["falls_at"] = 17.0


func _scouted(chance: float) -> void:
	var men := g.map.spearmen().count()
	if men >= 6 or g.rng.randf() > chance:
		return # (too many spears for them)
	g.raid_later(clampi(men, 2, 4), 2)


func _grudge(chance: float) -> void:
	if g.rng.randf() < chance:
		g.raid_later(3, g.rng.randi_range(5, 8))


## Beasts came after him: out of the dark behind him, and as wary of the light
## as ever.
func _beasts_after(p: Guests.Party) -> void:
	var c := g.fire()
	var dir := (p.exit - c).normalized()
	for k in 4:
		g.map.monsters().arrive(c + dir.rotated((k - 1.5) * 0.25) * (15.0 + k), true)


func _throw_out(w: Object) -> void:
	if w != null and g.village().has_worker(w):
		_move_out(w)


func _unskill(w: Object) -> void:
	if w != null and g.village().has_worker(w):
		g.village().demote(w)
		(w as Villagers.Worker).skill = 0.8


## A villager leaves for good, seen going (both of a couple).
func _move_out(w: Object, id := "") -> void:
	var vg := g.village()
	if not vg.has_worker(w):
		return
	var them: Array = [w]
	if id == "couple":
		var other := vg._by_uid.get((w as Villagers.Worker).partner) as Villagers.Worker
		if other != null:
			them.append(other)
			settled = settled.filter(func(s: Dictionary) -> bool: return s.w != other)
	var p := Guests.Party.new()
	p.id = "gone"
	p.section = id if id != "" else "wants"
	p.exit = g._way_in()
	if not p.exit.is_finite():
		return
	p.stage = Guests.Stage.HERE
	p.going = them
	g.parties.append(p)
	for x: Object in them:
		p.people.append(g.walk_off(x))
	p.going.clear()
	g.leave(p)
	if id != "" and g.lines.has(id, "leaves"):
		p.word = "leaves"


## She lies down by the fire and does not get up.
func _passes(w: Villagers.Worker) -> void:
	var vg := g.village()
	vg.story_release(vg.index_of_worker(w))
	w.sprite.visible = true
	vg._place(w, vg._fire_spot(w))
	w.sprite.texture = vg._sheets[""]
	w.sprite.frame = vg._down_row * Villagers.FRAMES + 1
	w.state = Villagers.St.DOWN
	vg._die(w)


func _give_back(p: Guests.Party) -> void:
	var n := int(p.flags.get("loot", 0))
	p.flags["loot"] = 0
	p.word = ""
	g.load_up(p.people[0], "")
	g.give("tools", n, p.people[0].pos)
	dates = dates.filter(func(d: Dictionary) -> bool: return d.what != "shout" or d.data.key != "robbed")


## A few of the village sit down with them till `until` (time of day).
func _gather(p: Guests.Party, until: float, by_day := false) -> void:
	_audience_until = floorf(g.now) + until
	var vg := g.village()
	var f := p.lead()
	if f == null:
		return
	var n := _audience.size()
	for i in vg.villager_count():
		if n >= 6:
			break
		var w := vg.worker(i)
		if _audience.has(w) or g.words.has(w) or p.called.has(w) or not (by_day or g.by_night()):
			continue
		var a := (f.pos - g.fire()).angle() + PI + (n - 2.5) * 0.42
		if vg.story_send(i, g.map.player_paths.walkable_position(g.fire() + Vector2.from_angle(a) * 2.6), f.pos, false, false):
			w.story_pose = 1
			w.story_line = "Listening, by the fire." if not by_day else "Watching the fight."
			_audience.append(w)
			n += 1


func _send_home() -> void:
	var vg := g.village()
	for w: Object in _audience:
		var i := vg.index_of_worker(w)
		if i >= 0:
			vg.story_release(i)
	_audience.clear()


## The smith under the grass: the one story that is true.
func _true_story(p: Guests.Party) -> void:
	var all := g.lines.versions("storyteller", "story")
	if p.flags.get("version", -1) != all.size() - 1 or all.is_empty():
		return
	var at := _iron(true)
	if at.is_finite():
		p.after.append(g.mark.bind(at, "iron spot", {"name": p.people[0].name}, 3.0))


func _hall_side() -> Vector2:
	return g.village()._hall()
