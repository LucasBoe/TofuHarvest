extends RefCounted
## Everything of a saved game that lives on the ground (the ground itself:
## save_land.gd): stocks, sites, walls, people, soldiers, beasts, boats, carts,
## guests, the lord, the clock. take() writes it; restore() puts it back once
## the level stands with its own fresh village: what a system makes with nodes
## is made by that system first, then filled from the save (SaveCodec.bind).

const RULES := preload("res://scripts/save/save_rules.gd")
const BOG := preload("res://scripts/save/save_bog.gd")

const ECONOMY := ["stock", "left_out", "_had"]
const STORAGE := ["_held", "_piles", "_food", "_incoming", "_gap"]
const BUILDING := ["_sites", "_first", "_first_mend", "_placed", "_easing", "_clock"]
const HEARTH := ["starving", "shrunk", "warned", "_cold", "_was_night", "_last", "_due"]
const WALLS := ["_cells", "_stone", "_leaving", "_to_set", "_closed", "_comp", "struck", "_loops", "_falling",
	"_moving", "_clock", "rammed", "rammed_at"]
const FOLK := ["archery", "town_houses", "sawing", "work_end", "late_start", "start_people", "start_crafts",
	"wait_by_bed", "sleep_spots", "crowded", "kept_in", "time_of_day", "night", "_staffed", "stopped", "broken",
	"_craft_sites", "_apprentice_wanted", "_claims", "_workers", "boat_orders", "train_orders", "forges",
	"ropewalks", "digs", "forages", "_herbs_due", "_heal_look", "pit_loads", "_fished", "benches", "_free_beds", "_guards",
	"_open_jobs", "_arrival", "arrivals", "beds_kept", "never_learn", "kept_names", "spared", "_farm_check",
	"_farm_harvests", "_field_cells", "_field_crops", "_farm_frac", "_drying", "_bundles", "_shunned", "_hire_t",
	"_next_uid", "_by_uid", "_together", "_meet_t", "_last_tod", "_food_due", "_wood_due", "torches_lit",
	"hungry", "meals", "_food_frac", "hunger_step", "_rng"]
const TOOLS := ["_due", "_day", "_since", "_log", "_slice", "_slice_day", "_low", "_out", "worked"]
const BOATS := ["fleet", "_boarding", "_spread_t", "_rng"]
const LOGS := ["_camps", "_all", "_time"]
const YARD := ["due", "lit", "made", "_t", "_last"]
const MEN := ["not_ours", "_men", "_night", "_last_tod", "_rng"]
const BEASTS := ["time_of_day", "night", "raids", "_raiders", "_raided", "_monsters", "_pending", "_tonight",
	"_clock", "_person_ready", "_rousing", "brood", "unguarded", "swarms", "brood_to", "guarded", "_regrow",
	"_guard_look", "_rng"]
const NESTS := ["_clock", "_rng"]
const OUTLAWS := ["_bands", "_all", "_rng"]
const CARTS := ["_days", "_said"]
const ZONES := ["planned", "_locked", "_announced", "_held"]
const GUESTS := ["later", "now", "rng", "next_day", "been", "words", "_day", "_tod", "_raids", "soldier_dates", "parties"]
const DEEDS := ["settled", "dates", "contracts", "hunts", "cowards", "_old", "_low_day", "_death_day", "_death_at",
	"_salt", "_salted", "_late_from", "_joined"]
const LORD := ["health", "stagger", "cargo", "food", "_home", "_path", "_path_i", "_goal", "_target", "_moving", "walk_orders"]
const CLOCK := ["time_of_day"]

var codec: SaveCodec
var level: Chapter1
var map: Land
var bog: BOG


func _init(p_codec: SaveCodec, p_level: Chapter1) -> void:
	codec = p_codec
	level = p_level
	map = level.map
	bog = BOG.new(codec, level)


# --- writing -----------------------------------------------------------------

func take() -> Dictionary:
	_name_all()
	var out := {"joined": [], "towns": []}
	for t in map.settlements.slice(1):
		for i in map.village().places.size():
			if map.village().places[i].title == t.title:
				out.joined.append(i)
	for t in map.settlements:
		out.towns.append(_take_town(t))
	out.walls = codec.take(map.palisades(), WALLS)
	out.hurt = codec.encode(map.damage._hurt)
	var fires := level.get_node_or_null("ForwardFires")
	if fires:
		out.fires = codec.encode(fires.fires)
		out.fires_last = fires._last
	out.men = codec.take(map.spearmen(), MEN)
	out.bodies = _take_bodies()
	out.beasts = codec.take(map.monsters(), BEASTS)
	out.nests = codec.encode(map.nests().list())
	out.nest_state = codec.take(map.nests(), NESTS)
	out.outlaws = codec.take(level.outlaws, OUTLAWS)
	out.rams = codec.encode(level.rams.all)
	out.trebuchets = codec.encode(level.trebuchets.all)
	out.stones = codec.encode(level.trebuchets._air)
	out.crews = codec.encode(level.world_input.soldier_builders._crews)
	out.groups = codec.encode(level.world_input.groups._groups)
	if map.ox_carts:
		out.carts = codec.encode(map.ox_carts._carts)
		out.carts_state = codec.take(map.ox_carts, CARTS)
		out.loose = codec.take(map.ox_carts.loose, STORAGE)
	out.watches = codec.encode(map.watch._watches)
	out.zones = codec.take(level.zones, ZONES)
	var guests: Guests = level.get("guests")
	if guests:
		out.guests = codec.take(guests, GUESTS)
		out.deeds = codec.take(guests.deeds, DEEDS)
	# The craft towns and mercenary camps: who is away there, and who was taught.
	out.neutral = {}
	for n: CraftVillages in level.world_input.neutral:
		out.neutral[String(n.word)] = {"lords": n.places.map(func(p: CraftVillages.Place) -> Dictionary: return p.lords.duplicate(true)),
			"pupils": n.pupils.map(func(u: CraftVillages.Pupil) -> Array: return [codec.encode(u), u.place.index])}
	out.bog = bog.take()
	out.lord = _take_lord()
	out.clock = codec.take(level.day_night, CLOCK)
	out.day = level.sky_clock.day
	out.lived = level.defeat._lived
	out.view = [level.rig._target_pos, level.rig._target_yaw, level.rig._zoom_step, level.rig.following]
	return out


func _name_all() -> void:
	RULES.name_systems(codec, level)
	bog.name_all()
	# (What one climbs: a building's by its number, the map's own in order.)
	var towers: Node = map.watch.towers
	var k := 0
	for r: Object in map.generator.rocks:
		if towers.building_of(r) == null:
			codec.name_it(r, "rock:%d" % k)
			k += 1
	for b: PlacedBuilding in towers._climbs:
		codec.name_it(towers._climbs[b], "climb:%d" % codec.number_of(b))


func _take_town(t: Settlement) -> Dictionary:
	var f := t.villagers
	var out := {"economy": codec.take(t.economy, ECONOMY), "storage": codec.take(t.storage, STORAGE),
		"folk": codec.take(f, FOLK), "tools": codec.take(f.tools, TOOLS), "building": codec.take(t.construction, BUILDING),
		"boats": codec.take(f.boats, BOATS), "logs": codec.take(f.logs, LOGS),
		"mills": codec.encode(f.logs._mills), "stay": codec.encode(f.logs.stay),
		"hearth": codec.take(t.hearth, HEARTH) if t.hearth else {}, "clamps": [], "yards": []}
	for b: PlacedBuilding in f.clamps:
		if is_instance_valid(f.clamps[b]):
			out.clamps.append([codec.encode(b), codec.encode(f.clamps[b].rings), codec.take(f.clamps[b], YARD)])
	for b: PlacedBuilding in f._yards:
		out.yards.append(codec.encode(b))
	return out


## The dead on the ground: each as a picture of how they lie.
func _take_bodies() -> Array:
	var out := []
	var fx := map.spearmen().fx
	for f in fx.lying():
		if not is_instance_valid(f.sprite) or f.gone:
			continue
		var s := f.sprite
		var done := 0.0
		var days := FightFx.DECAY_DAYS
		for r in fx._rots:
			if r.sprite == s:
				done = r.done
				days = r.days
		var cell := (s.texture.get_size() / Vector2(s.hframes, s.vframes)).floor()
		var img := s.texture.get_image()
		if img.is_compressed():
			img.decompress()
		img = img.get_region(Rect2i(Vector2i(Vector2(s.frame_coords) * cell), Vector2i(cell)))
		out.append({"png": img.save_png_to_buffer(), "at": s.global_position, "flip": s.flip_h, "offset": s.offset,
			"centered": s.centered, "tint": s.modulate, "who": s.get_meta("who", ""), "done": done, "days": days,
			"stain": is_instance_valid(f.stain)})
	return out


func _take_lord() -> Dictionary:
	var p := level.player
	var out := codec.take(p, LORD)
	out.at = p.position
	out.flip = p._sprite.flip_h
	out.boat = codec.encode(map.boat_folk().boats.lord_boat) if map.boat_folk().boats else null
	if p.aloft:
		out.ladder = [p._ladder, p._ladder_i, p._ladder_down, p._steed.global_position]
	return out


# --- putting back ------------------------------------------------------------

## The other places that were his already, his again (before anything is read).
func join(d: Dictionary) -> void:
	for i: int in d.joined:
		level.join_place(i)


func restore(d: Dictionary) -> void:
	var towers: Node = map.watch.towers
	towers._t = 0.0
	towers._process(0.0)
	_name_all()
	for t in map.settlements:
		_clear_town(t)
		_make_town(t, d.towns[t.id])
	_make_men(d)
	_make_beasts(d)
	_make_carts(d)
	_make_guests(d)
	var fires := level.get_node_or_null("ForwardFires")
	if fires and d.has("fires"):
		_make_fires(fires, d)
	_make_gone()
	bog.make(d.bog)
	codec.fill()
	codec.put(map.palisades(), d.walls)
	map.palisades()._standing_ok = false
	map.palisades()._rebuild_instances()
	map.palisades().changed.emit()
	for t in map.settlements:
		_put_town(t, d.towns[t.id])
	_put_damage(d)
	_put_men(d)
	_put_beasts(d)
	if fires and d.has("fires"):
		_put_fires(fires, d)
	if map.ox_carts and d.has("carts"):
		codec.put(map.ox_carts, d.carts_state)
		codec.put(map.ox_carts.loose, d.loose)
		map.ox_carts.loose._dirty = true
	level.world_input.soldier_builders._crews.assign(codec.decode(d.crews))
	level.world_input.groups._groups = codec.decode(d.groups)
	map.watch._watches.assign(codec.decode(d.watches))
	codec.put(level.zones, d.zones)
	bog.put(d.bog)
	_put_neutral(d.get("neutral", {}))
	_put_guests(d)
	_put_clock(d)
	_put_lord(d)
	for t in map.settlements:
		t.villagers._build_paths()
		for res: String in t.economy.stock:
			t.economy.changed.emit(res, t.economy.stock[res], 0)
		codec.put(t.villagers.tools, d.towns[t.id].tools) # (it starts anew when a stock is set)
		t.economy.goods_changed.emit()
		t.villagers.population_changed.emit()
		t.construction.wall_changed.emit()


func _put_neutral(d: Dictionary) -> void:
	for n: CraftVillages in level.world_input.neutral:
		var was: Dictionary = d.get(String(n.word), {})
		if was.is_empty():
			continue
		for i in mini(n.places.size(), (was.lords as Array).size()):
			n.places[i].lords = (was.lords[i] as Dictionary).duplicate(true)
			n._hang(n.places[i])
		n.pupils.clear()
		for it: Array in was.pupils:
			var u: CraftVillages.Pupil = codec.decode(it[0])
			u.place = n.places[it[1]]
			n.pupils.append(u)
		n.panel.changed()


func _put_clock(d: Dictionary) -> void:
	codec.put(level.day_night, d.clock)
	level.day_night._apply()
	level.sky_clock.day = d.day
	level.sky_clock._last = -1.0
	level.sky_clock._name()
	level.defeat._lived = d.lived
	map.spearmen().fx._last_tod = -1.0


# --- a settlement

func _clear_town(t: Settlement) -> void:
	var f := t.villagers
	f.select_worker(-1)
	for w in f._workers:
		for n: Node in [w.sprite, w.bar, w.flame, w.light, w.bobber, w.line, w.heart]:
			if n:
				n.queue_free()
	f._workers.clear()
	for b in f.boats.fleet:
		if is_instance_valid(b.node):
			b.node.queue_free()
		for s in b.deck:
			s.queue_free()
	f.boats.fleet.clear()


func _make_town(t: Settlement, d: Dictionary) -> void:
	var f := t.villagers
	for ref: Variant in d.folk._workers.v:
		codec.bind(ref, _new_worker(f))
	for ref: Variant in d.boats.fleet.v:
		var b := Boats.Boat.new()
		b.kind = codec.data_of(ref).kind
		f.boats._make_node(b)
		codec.bind(ref, b)
	for ref: Variant in d.mills.v:
		var m := _mill_of(f, codec.decode(codec.data_of(ref).b))
		if m != null:
			codec.bind(ref, m)
	for c: Array in d.clamps:
		var y := f._clamp(codec.decode(c[0]))
		for i in y.rings.size():
			codec.bind(c[1].v[i], y.rings[i])


func _mill_of(f: Villagers, b: PlacedBuilding) -> Object:
	f.logs.add_mill(b)
	return f.logs._mill(b)


func _put_town(t: Settlement, d: Dictionary) -> void:
	var f := t.villagers
	codec.put(t.economy, d.economy)
	codec.put(t.storage, d.storage)
	t.storage._dirty = true
	codec.put(t.construction, d.building)
	for s in t.construction._sites:
		_stand_site(t, s)
	for s in t.construction._easing:
		if s.timeline and is_instance_valid(s.building.node):
			var mi := s.building.node as MeshInstance3D
			mi.material_override = BuildingGen.site_material()
			mi.set_instance_shader_parameter("build_progress", s.shown)
	codec.put(f, d.folk)
	codec.put(f.tools, d.tools)
	for w in f._workers:
		w.folk = f
		if w.craft != "":
			w.sheets = f._craft_sheets(w.craft)
		var m: Variant = codec.extras.get(w)
		if m is Dictionary and m.has("sheet"):
			w.sheets = {"": picture(m.sheet)}
		RULES.put_looks(w.sprite, m)
	if t.hearth:
		codec.put(t.hearth, d.hearth)
	codec.put(f.boats, d.boats)
	for b in f.boats.fleet:
		b.stroke = b.stroke
		f.boats.refresh_deck(b)
		f.boats._place(b, 0.0)
	codec.put(f.logs, d.logs)
	f.logs.stay = codec.decode(d.stay)
	for tr: Object in f.logs._all:
		if tr.at == f.logs.At.SAW:
			f.logs.show_boards(tr)
	for c: Array in d.clamps:
		codec.put(f._clamp(codec.decode(c[0])), c[2])
	f._yards.clear()
	for ref: Variant in d.yards:
		var b: PlacedBuilding = codec.decode(ref)
		if b == null or not is_instance_valid(b.node):
			continue
		f._yards[b] = null
		for it: Array in b.node.get_meta("deco", []):
			if is_instance_valid(it[0]) and String((it[0] as Node).get_meta("item", "")).begins_with("yard_"):
				f._yards[b] = it[0]
	if f.far_paths == null and map.village().buildings.any(func(b: PlacedBuilding) -> bool:
			return b.town == t.id and b.def_id == RULES.FIRES.ID):
		f.far_paths = map.player_paths
	for s in t.construction._sites:
		if s.building.def_id == RULES.FIRES.ID:
			f.far_paths = map.player_paths


## The site as it looked: how far it is up, its flag, what lies there, and who
## hears of the work.
func _stand_site(t: Settlement, s: Construction.Site) -> void:
	var c := t.construction
	var b := s.building
	if not is_instance_valid(b.node):
		return
	for p in s.piles + s.taken:
		p.icon = c.pile_icon.call(p.res, p.at)
	var m: Variant = codec.extras.get(s)
	if m is Dictionary and m.flag:
		s.flag = Zones.make_flag(Zones.building_color(b.def_id))
		b.node.get_parent().add_child(s.flag)
		s.flag.global_position = b.node.global_position
	if s.mends or s.wall:
		return # (a mended one's work tells BuildingDamage or a fire: theirs)
	var mi := b.node as MeshInstance3D
	if s.strip:
		if s.timeline and (s.shown < 1.0 or s.built > 0):
			for part in c._models(b):
				part.material_override = BuildingGen.site_material()
				part.set_instance_shader_parameter("build_progress", s.shown)
		elif not s.timeline:
			c._rise(s)
		return
	if not s.upgrade.is_empty():
		if s.timeline and s.built > 0:
			mi.material_override = BuildingGen.site_material()
			mi.set_instance_shader_parameter("build_progress", s.shown)
		return
	if s.timeline:
		mi.material_override = BuildingGen.site_material()
		mi.set_instance_shader_parameter("build_progress", s.shown)
	else:
		c._rise(s)
	# (Land.site_started, without clearing or a new line for the wall: both are done.)
	map._fell[b] = s.fell.duplicate()
	map._grass.plan_site(b, Land.cell_rect(map.generator, b.cell_id))
	map.stone_ground.site_started(b)
	if s.built > 0: # (a boatyard's slip is dug at the first work, not before)
		map.site_progress(b, float(s.built) / maxf(s.total, 1.0))


func _put_damage(d: Dictionary) -> void:
	var dam: Node = map.damage
	dam._hurt = codec.decode(d.hurt)
	for b: PlacedBuilding in dam._hurt:
		var h: Object = dam._hurt[b]
		if h.site != null:
			h.site.repair = dam._worked_in.bind(b)
		# (Mended halfway it still shows: only a whole one is whole again.)
		var x: Variant = codec.extras.get(h)
		var share: float = h.share
		if x is Dictionary and int(x.stage) == 1:
			h.share = maxf(share, dam.SHOWS)
		dam._show(b, h)
		h.share = share
		dam._bar(b, h)


# --- soldiers, beasts, foes

func _make_men(d: Dictionary) -> void:
	var sp := map.spearmen()
	sp.select(-1)
	for s in sp._men:
		for n: Node in [s.sprite, s.bar, s.flame, s.light]:
			if is_instance_valid(n):
				n.queue_free()
	sp._men.clear()
	for ref: Variant in d.men._men.v:
		var rec := codec.data_of(ref)
		var s := sp._spawn(null, Vector2.ZERO, 0.0, rec.name, rec.arm)
		codec.bind(ref, s)
	sp._men.clear()
	# (Theirs: a bandit's place in his band says how he looks.)
	var out := level.outlaws
	var there := out.bands().duplicate()
	for ref: Variant in d.outlaws._bands.v:
		var men: Array = codec.data_of(ref).men.v
		if men.is_empty():
			continue
		var first := codec.data_of(men[0])
		var band: Outlaws.Band = null
		if first.soldier:
			band = Outlaws.Band.new()
			for m: Variant in men:
				codec.bind(m, out.reinforce(band, codec.data_of(m).arm, Vector2.ZERO, Vector2.RIGHT))
		else:
			band = there.pop_front() if not there.is_empty() else null # (the map's own: Aremol's pirates)
			if band == null or band.men.size() != men.size():
				band = out.spawn_band(men.size(), Vector2.ZERO)
			for i in men.size():
				codec.bind(men[i], band.men[i])
		codec.bind(ref, band)
	for ref: Variant in d.rams.v:
		var rec := codec.data_of(ref)
		codec.bind(ref, level.rams.add(rec.pos, rec.dir))
	for ref: Variant in d.trebuchets.v:
		var rec := codec.data_of(ref)
		codec.bind(ref, level.trebuchets.add(rec.pos, rec.dir))


## Those only somebody else still knows of (dead, sent off: a beast's last prey):
## made like the rest, but unseen and on no list.
func _make_gone() -> void:
	var sp := map.spearmen()
	var men := sp._men.duplicate()
	var mon := map.monsters()
	var beasts := mon._monsters.duplicate()
	var f := map.villagers()
	for ref: Dictionary in codec.loose("Spearman"):
		var rec := codec.data_of(ref)
		var s := sp._spawn(null, Vector2.ZERO, 0.0, rec.name, rec.arm)
		s.sprite.visible = false
		codec.bind(ref, s)
	sp._men.assign(men)
	for ref: Dictionary in codec.loose("Monster"):
		var m := mon._new_monster(Vector2.ZERO)
		m.root.visible = false
		codec.bind(ref, m)
	mon._monsters.assign(beasts)
	for ref: Dictionary in codec.loose("Worker"):
		codec.bind(ref, _new_worker(f))
	for ref: Dictionary in codec.loose("Outlaw"):
		var o := level.outlaws.reinforce(Outlaws.Band.new(), codec.data_of(ref).arm, Vector2.ZERO, Vector2.RIGHT)
		o.sprite.visible = false
		codec.bind(ref, o)


func _new_worker(f: Villagers) -> Villagers.Worker:
	var w := Villagers.Worker.new()
	w.folk = f
	w.sprite = f._sprite()
	w.sprite.visible = false
	f.add_child(w.sprite)
	w.bar = Villagers.health_bar()
	f.add_child(w.bar)
	f._add_torch(w)
	return w


func _put_men(d: Dictionary) -> void:
	var sp := map.spearmen()
	codec.put(sp, d.men)
	for i in sp._men.size():
		var s := sp._men[i]
		if s.look != "":
			sp.dress(i, s.look)
		RULES.put_looks(s.sprite, codec.extras.get(s))
	codec.put(level.outlaws, d.outlaws)
	for o in level.outlaws._all:
		RULES.put_looks(o.sprite, codec.extras.get(o))
	for r in level.rams.all:
		level.rams._place(r, 0.0)
	for e in level.trebuchets.all:
		level.trebuchets._place(e, 0.0)
	for s: Trebuchets.Shot in codec.decode(d.stones):
		level.trebuchets._send_up(s)
	# (Aboard: each boat seats its own.)
	for f in map.folks():
		for b in f.boats.fleet:
			for s: Object in b.riders:
				_seat(f.boats, b, s)
		if not f.boats._boarding.is_empty() and f.boats.spearmen and not f.boats.spearmen.task_done.is_connected(f.boats._on_task_done):
			f.boats.spearmen.task_done.connect(f.boats._on_task_done)
	for it: Dictionary in d.bodies:
		_lay_body(it)


func _seat(boats: Boats, b: Boats.Boat, s: Object) -> void:
	s.ride = func() -> Vector3:
		return boats.seat(b, 1 + maxi(b.riders.find(s), 0))


func _lay_body(it: Dictionary) -> void:
	var fx := map.spearmen().fx
	var img := Image.new()
	img.load_png_from_buffer(it.png)
	var s := Sprite3D.new()
	s.texture = ImageTexture.create_from_image(img)
	s.pixel_size = CameraController.SPRITE_PIXEL
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = true
	s.double_sided = true
	s.centered = it.centered
	s.offset = it.offset
	s.flip_h = it.flip
	s.modulate = it.tint
	if it.who != "":
		s.set_meta("who", it.who)
	map.add_child(s)
	s.global_position = it.at
	fx.lay(s)
	s.queue_free()
	var f := fx._fallen[-1]
	var r := fx._rots[-1]
	if it.stain:
		f.stain = fx.stain(it.at)
		r.stain = f.stain
	r.days = it.days
	r.done = it.done
	fx._show_decay(r)


func _make_beasts(d: Dictionary) -> void:
	var mon := map.monsters()
	for m in mon._monsters.duplicate():
		mon._remove(m)
	for ref: Variant in d.beasts._monsters.v:
		codec.bind(ref, mon._new_monster(Vector2.ZERO))
	var nests := map.nests().list()
	for i in d.nests.v.size():
		var rec := codec.data_of(d.nests.v[i])
		if i >= nests.size():
			map.nests().add(rec.pos, rec.cells)
		codec.bind(d.nests.v[i], nests[i])


func _put_beasts(d: Dictionary) -> void:
	var nests := map.nests()
	codec.put(nests, d.nest_state)
	for n in nests.list():
		if n.pos.distance_to(Vector2(n.node.position.x, n.node.position.z)) > 0.01:
			nests.move(n, n.pos)
		n.node.visible = n.alive
	var mon := map.monsters()
	codec.put(mon, d.beasts)
	for m in mon._monsters:
		var x: Variant = codec.extras.get(m)
		var t := m.anim_t
		mon._play(m, m.anim)
		m.anim_t = t
		if x is Dictionary and x.has("root"):
			m.root.position = x.root
			m.root.visible = x.up
			m.sprite.flip_h = x.get("flip", false)
			if x.up:
				mon._place(m, m.pos)


# --- fires, carts, guests, the lord

func _make_fires(fires: Node, d: Dictionary) -> void:
	fires._forget()
	for ref: Variant in d.fires.v:
		var b: PlacedBuilding = codec.decode(codec.data_of(ref).building)
		if b != null and is_instance_valid(b.node):
			fires._add(b)
			codec.bind(ref, fires.fires[-1])


func _put_fires(fires: Node, d: Dictionary) -> void:
	fires._last = d.fires_last
	for f: Object in fires.fires:
		var x: Variant = codec.extras.get(f)
		if f.feed != null:
			f.feed.feed = func(_res: String) -> void: f.wood += 1
		if x is Dictionary:
			fires._light(f, x.lit)
			if x.shown != "":
				fires._show(f, x.shown)


func _make_carts(d: Dictionary) -> void:
	if map.ox_carts == null or not d.has("carts"):
		return
	map.ox_carts._look_round()
	for ref: Variant in d.carts.v:
		var c: Object = map.ox_carts.cart_at(codec.decode(codec.data_of(ref).station))
		if c != null:
			codec.bind(ref, c)


func _make_guests(d: Dictionary) -> void:
	var g: Guests = level.get("guests")
	if g == null or not d.has("guests"):
		return
	for ref: Variant in d.guests.parties.v:
		for who: Variant in codec.data_of(ref).people.v:
			var rec := codec.data_of(who)
			if rec.gone or not rec.alive:
				continue # (no figure of theirs any more)
			var x: Dictionary = codec.more_of(who)
			codec.bind(who, g.armed_figure(rec.name, rec.arm) if x.armed else g.figure(rec.name, picture(x.sheet)))


func _put_guests(d: Dictionary) -> void:
	var g: Guests = level.get("guests")
	if g == null or not d.has("guests"):
		return
	codec.put(g.deeds, d.deeds)
	codec.put(g, d.guests)
	for p in g.parties:
		for f in p.people:
			if f.sprite == null:
				continue
			var x: Dictionary = codec.extras[f]
			if x.lies:
				g._lie(f)
			RULES.put_looks(f.sprite, x)
			g.load_up(f, x.load)
			g._place(f)


func _put_lord(d: Dictionary) -> void:
	var p := level.player
	var r: Dictionary = d.lord
	p.teleport(Vector2(r.at.x, r.at.z))
	p.position = r.at
	codec.put(p, r, LORD)
	p._sprite.flip_h = r.flip
	p._pack.visible = not p.cargo.is_empty()
	if not p.cargo.is_empty():
		p._pack.texture = Storage.pack_texture(p.cargo, p.food)
	p.cargo_changed.emit()
	if r.has("ladder"):
		p.position = r.ladder[3]
		p.climb(r.ladder[0])
		p._ladder_i = r.ladder[1]
		p._ladder_down = r.ladder[2]
		p.position = r.at
	var boat: Variant = codec.decode(r.boat)
	if boat != null:
		map.boat_folk().boats.lord_boat = boat
		p.ride_at(r.at)
	level.rig.set_view(d.view[0], d.view[1], 30.0)
	level.rig._zoom_step = clampi(d.view[2], 0, level.rig._step_zoom.size() - 1)
	level.rig._target_zoom = level.rig._step_zoom[level.rig._zoom_step]
	level.rig._zoom = level.rig._target_zoom
	if d.view[3]:
		level.rig.follow(p)


static func picture(png: Variant) -> Texture2D:
	if not png is PackedByteArray or (png as PackedByteArray).is_empty():
		return null
	var img := Image.new()
	img.load_png_from_buffer(png)
	return ImageTexture.create_from_image(img)
