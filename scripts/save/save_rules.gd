extends RefCounted
## Which small objects of the game a save writes field by field (SaveCodec),
## and which of their fields it leaves out: nodes leave themselves out, what is
## listed here is worked out anew or counts on this run's clock.

const LOG_DRIVE := preload("res://scripts/core/village/log_drive.gd")
const DAMAGE := preload("res://scripts/core/village/building_damage.gd")
const FIRES := preload("res://scripts/core/village/forward_fires.gd")
const CARTS := preload("res://scripts/core/village/ox_carts.gd")
const WATCHES := preload("res://scripts/core/village/lookouts.gd")
const GRUBS := preload("res://scripts/core/units/miregrub.gd")
const HORNS := preload("res://scripts/core/units/badgehorn.gd")
const WORMS := preload("res://scripts/core/units/mireworm.gd")


static func codec() -> SaveCodec:
	var c := SaveCodec.new()
	c.add_class("FencePiece", Village.FencePiece, func() -> Object:
		return Village.FencePiece.new(Vector2.ZERO, Vector2.ZERO, Vector2.ZERO))
	c.add_class("Felled", Timber.Felled)
	c.add_class("Worker", Villagers.Worker)
	c.add_class("Site", Construction.Site)
	c.add_class("SitePile", Construction.Pile)
	c.add_class("Stretch", Construction.Stretch)
	c.add_class("Stake", Palisades.Stake)
	c.add_class("Pile", Storage.Pile)
	c.add_class("Boat", Boats.Boat)
	c.add_class("Trunk", LOG_DRIVE.Trunk)
	c.add_class("Mill", LOG_DRIVE.Mill)
	c.add_class("Ring", CharcoalYard.Ring)
	c.add_class("Harm", DAMAGE.Harm)
	c.add_class("Fire", FIRES.Fire)
	c.add_class("Cart", CARTS.Cart, func() -> Object: return null)
	c.add_class("Watch", WATCHES.Watch)
	c.add_class("Spearman", Spearmen.Spearman)
	c.add_class("Work", Spearmen.Work)
	c.add_class("Post", Spearmen.Post)
	c.add_class("Monster", Monsters.Monster)
	c.add_class("Nest", Nests.Nest)
	c.add_class("Band", Outlaws.Band)
	c.add_class("Outlaw", Outlaws.Outlaw)
	c.add_class("Ram", Rams.Ram)
	c.add_class("Trebuchet", Trebuchets.Thrower)
	c.add_class("Shot", Trebuchets.Shot)
	c.add_class("Grub", GRUBS.Grub)
	c.add_class("Meal", GRUBS.Meal)
	c.add_class("Stranger", GRUBS.Stranger)
	c.add_class("Sett", HORNS.Sett)
	c.add_class("Raid", HORNS.Raid)
	c.add_class("Colony", HORNS.Colony)
	c.add_class("Beast", HORNS.Beast)
	c.add_class("Worm", WORMS.Worm)
	c.add_class("Crew", SoldierBuilders.Crew)
	c.add_class("Hand", SoldierBuilders.Hand)
	c.add_class("Group", ControlGroups.Group)
	c.add_class("Figure", Guests.Figure)
	c.add_class("Party", Guests.Party)
	c.add_class("Pupil", CraftVillages.Pupil)
	c.ignore = {
		# (struck_at: this run's clock. sheets: _craft_sheets.)
		"Worker": ["sheets", "struck_at"],
		"Stake": ["slot", "beams"],
		"Harm": ["stage", "dust", "struck_at", "whole", "whole_parts", "tops", "box", "seen", "lift"],
		"Ring": ["stage"],
		"Fire": ["lit", "shown"],
		"Nest": ["poked_at"],
		"Site": ["flag", "bounce_tween"],
		"Pupil": ["place"], # (SaveLife: its number)
	}
	var stands := func(o: Object) -> Dictionary: return looks(o.get("sprite") as Sprite3D)
	for id: String in ["Spearman", "Outlaw", "Beast", "Stranger", "Meal"]:
		c.more[id] = stands
	c.more["Worker"] = func(w: Villagers.Worker) -> Dictionary:
		var out := looks(w.sprite)
		# (A child's or an elder's own clothes.)
		if w.craft == "" and w.sheets.has("") and w.sheets.size() == 1:
			out.sheet = png(w.sheets[""])
		return out
	c.more["Figure"] = func(f: Guests.Figure) -> Dictionary:
		var out := looks(f.sprite)
		out.armed = not f.kit.is_empty()
		out.sheet = png(f.sheet) if f.kit.is_empty() and f.sprite != null else PackedByteArray()
		out.lies = f.sprite != null and ((f.lying != null and f.sprite.texture == f.lying) or \
			(not f.kit.is_empty() and f.sprite.frame / Villagers.FRAMES == int(f.kit.lie)))
		out.load = String(f.load.get_meta("res", "")) if f.load != null else ""
		return out
	c.more["Monster"] = func(m: Monsters.Monster) -> Dictionary:
		var out := looks(m.sprite)
		out.root = m.root.position
		out.up = m.root.visible
		if not out.up: # (nobody sees them)
			out.erase("at")
			out.erase("frame")
		return out
	c.more["Fire"] = func(f: Object) -> Dictionary: return {"lit": f.lit, "shown": f.shown}
	c.more["Harm"] = func(h: Object) -> Dictionary: return {"stage": h.stage}
	c.more["Site"] = func(s: Construction.Site) -> Dictionary: return {"flag": s.flag != null and is_instance_valid(s.flag)}
	c.bodies = {"Worker": "sprite", "Spearman": "sprite", "Outlaw": "sprite", "Monster": "root"}
	return c


static func png(t: Texture2D) -> PackedByteArray:
	if t == null:
		return PackedByteArray()
	var img := t.get_image()
	if img.is_compressed():
		img.decompress()
	return img.save_png_to_buffer()


## How a figure stands there.
static func looks(s: Sprite3D) -> Dictionary:
	if s == null or not is_instance_valid(s):
		return {}
	return {"at": s.position, "shown": s.visible, "flip": s.flip_h, "frame": s.frame, "turn": s.rotation}


static func put_looks(s: Sprite3D, m: Variant) -> void:
	if s == null or not m is Dictionary or not (m as Dictionary).has("at"):
		return
	s.position = m.at
	s.visible = m.shown
	s.flip_h = m.flip
	s.rotation = m.turn
	if int(m.frame) < s.hframes * s.vframes:
		s.frame = m.frame


## The systems a saved value may point at, by name (the same names both ways).
static func name_systems(c: SaveCodec, level: Chapter1) -> void:
	var map := level.map
	for it: Array in [[level, "level"], [map, "land"], [map.village(), "village"], [level.player, "player"],
			[map.spearmen(), "spearmen"], [map.monsters(), "monsters"], [map.nests(), "nests"],
			[level.outlaws, "outlaws"], [level.rams, "rams"], [level.trebuchets, "trebuchets"], [map.palisades(), "palisades"],
			[map.damage, "damage"], [map.timber(), "timber"], [map.ox_carts, "carts"], [map.watch, "watch"],
			[level.zones, "zones"], [level.get("guests"), "guests"], [level.rig, "rig"]]:
		c.name_it(it[0], it[1])
	for t in map.settlements:
		for it: Array in [[t, "town"], [t.villagers, "folk"], [t.economy, "economy"], [t.construction, "building"],
				[t.storage, "storage"], [t.villagers.boats, "boats"], [t.villagers.logs, "logs"], [t.villagers.tools, "tools"],
				[t.hearth, "hearth"], [t.fire, "bigfire"]]:
			c.name_it(it[0], "%s:%d" % [it[1], t.id])
