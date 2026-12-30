class_name StorageVisit
extends Node
## The lord looks into a storage: a right click on it while he is selected
## (Main) rides him to its door,
## and once he is there a speech bubble (SpeechBubble) opens over it with
## what it holds - per material its icon, the count and the name - and keeps
## up as haulers bring things in and take them out. Riding off closes it.
## Clicking a row takes one item of that material into the lord's pack (up
## to PlayerRider.CARRY_MAX items): it flies off the top of its stack on the
## deck onto the horse's back (PlayerRider.carry).
## Putting back (put_back: a click on an item in the lord's pack under his
## portrait): at a storage that takes it, the item flies off the horse onto
## its deck (a full one: set down by its door, for the haulers); elsewhere
## he first rides to the nearest storage for it (Storage.storage_for: one
## with room, else any that takes it), and puts it back once he is there.
## Picking up (pick_up: a right click on a loose pile's stack, no list -
## the user, 2026-12-15): he rides to the pile and takes as much of that
## good onto the horse as the pack has room for.
## Handing over (hand_over: a payment, e.g. the hamlet's mason paid in his
## talk): items fly off the horse to someone, one after another, and are
## gone - out of the village for good.

## He is there this close to the door - or once he stops this close to it,
## if that is as near as he gets; this far off closes the bubble.
const NEAR := 2.5
const STOPPED_NEAR := 4.0
const FAR := 4.5
## The bubble's tail this many pixels over the storage's deck: clear of the
## goods stacked on it (Storage: up to MAX_STACK icons, STEP apart).
const LIFT_PX := 26.0
## An item's flight onto the horse: seconds, and how high it arcs (world units).
const FLY_TIME := 0.45
const FLY_ARC := 0.9
## Handed over: one item every HAND_GAP s, landing HAND_LIFT over the
## feet of the one paid.
const HAND_GAP := 0.18
const HAND_LIFT := 0.5
## What taking out shows as in the resource bar's tooltip.
const ACTIVITY := "Lord's pack"

## The storage system of the settlement he is at (Storage) - and all of them
## (`stores`, () -> Array[Storage]): the pack carries from one to another.
var _storage: Storage
var stores: Callable
## The storage system of the place nearest a point ((Vector2) -> Storage):
## what no storage takes is set down there, in that place's stock.
var storage_near: Callable
var _lord: PlayerRider
var _render_cam: Camera3D
var _rig: CameraController
var _view_cam: Camera3D
var _bubble: SpeechBubble
## The storage he rides to / looks into (null: none), and what its bubble
## shows ({resource: units}).
var _target: PlacedBuilding
var _shown := {}
var _icons := {}
## Items taken out and still in the air (they count against the pack's room).
var _flying := 0
## Items handed over (hand_over) and still in the pack until each one's turn
## to fly comes (resource -> units): given already, not to be given again.
var _leaving := {}
## Items to put back once he is at _target (put_back while away from it).
var _pending: Array[String] = []
## Items put back and still in the air, per storage (they count against its
## room).
var _landing := {}
## The loose pile he rides to, to pick up (pick_up): [Pile, resource, where
## the stack stands (world)] - empty: none; and for how long (s).
var _pick: Array = []
var _pick_t := 0.0
## Gives up on a pile he stopped short of after this long (s): blocked.
const PICK_GIVE_UP := 0.6


## `render_cam`: the low-res image's camera; `ui`: the UI layer the bubble
## goes on, placed with the `rig`'s camera (as HamletFolk places its
## bubbles).
func setup(storage: Storage, lord: PlayerRider, render_cam: Camera3D, rig: CameraController,
		ui: CanvasLayer) -> void:
	_storage = storage
	_lord = lord
	_render_cam = render_cam
	_rig = rig
	_view_cam = rig.camera
	# After PixelView (100) has snapped its camera this frame: the bubble
	# follows the low-res image without lagging a frame.
	process_priority = 101
	_bubble = SpeechBubble.new()
	_bubble.name = "StorageBubble"
	_bubble.voice = 0.0 # a storage does not mumble
	# Interface, not world: in the UI's pixels, the text in Grape Soda.
	_bubble.ui = true
	_bubble.visible = false
	_bubble.picked.connect(_take)
	ui.add_child(_bubble)


## Rides the lord to storage b's door to look in.
func visit(b: PlacedBuilding) -> void:
	end()
	_target = b
	for s in _all():
		if s.storages().has(b):
			_storage = s
	_lord.walk_to(Storage.door(b))


func _all() -> Array[Storage]:
	return stores.call() if stores.is_valid() else ([_storage] as Array[Storage])


## Back to the home village's storages (a new map).
func home(s: Storage) -> void:
	_storage = s


## No more looking (he was sent elsewhere): the bubble closes.
func end() -> void:
	_pick = []
	_target = null
	_shown = {}
	_pending.clear()
	if _bubble:
		_bubble.close()


func _process(delta: float) -> void:
	if not _pick.is_empty():
		_pick_step(delta)
	if _target == null:
		return
	if not is_instance_valid(_target.node) or not _storage.storages().has(_target):
		end() # gone (a new map)
		return
	var d := _lord.map_position().distance_to(Storage.door(_target))
	var held := _storage.contents(_target)
	if _bubble.closing():
		return # (the last one's list: it is not about this storage)
	if _bubble.visible:
		if d > FAR:
			end()
			return
		if held != _shown:
			_show(held)
	elif d < NEAR or (not _lord.is_moving() and d < STOPPED_NEAR):
		_show(held)
		_bubble.visible = true
	else:
		return
	# There: what he came to put back goes in.
	while not _pending.is_empty():
		_put(_pending.pop_front())
	_place()


## Rides the lord to a loose pile's stack (Storage.pile_stack_at: [Pile,
## resource, its position]) to pick that good up: once there, as much of it
## as the pack has room for flies onto the horse.
func pick_up(stack: Array) -> void:
	end()
	if stack.size() < 3:
		return
	_pick = stack
	for s in _all():
		if s.has_pile(stack[0]):
			_storage = s
	_pick_t = 0.0
	_lord.walk_to(Storage.approach(stack[0], _lord.map_position()))


## On the way to the pile (pick_up): there, the goods go up; it gone (picked
## up or hauled away meanwhile) or he stopped short of it, no more.
func _pick_step(delta: float) -> void:
	_pick_t += delta
	var pile: Storage.Pile = _pick[0]
	if not _storage.has_pile(pile):
		_pick = []
		return
	var d := _lord.map_position().distance_to(pile.pos)
	var stopped := not _lord.is_moving()
	if d >= NEAR and not (stopped and d < STOPPED_NEAR):
		if stopped and _pick_t > PICK_GIVE_UP:
			_pick = []
		return
	var res: String = _pick[1]
	var from: Vector3 = _pick[2]
	var kind: String = _pick[3] if _pick.size() > 3 else ""
	_pick = []
	var n := mini(pile.available(res), PlayerRider.CARRY_MAX - _lord.carried() - _flying)
	for k in maxi(n, 0):
		if not _storage.withdraw(pile, res, 1, false, ACTIVITY, kind):
			break
		_fly_on(res, from, k * HAND_GAP, _kind(_storage.taken))


## One item of `res` (out of the stock already) from `from` (world) onto the
## horse's back in an arc, after `delay` s; packed when it lands.
func _fly_on(res: String, from: Vector3, delay: float, kind := "") -> void:
	var flyer := _storage.item_sprite(res, kind)
	flyer.global_position = from
	flyer.visible = false
	_flying += 1
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(func() -> void:
		if is_instance_valid(flyer):
			flyer.visible = true)
	tw.tween_method(func(k: float) -> void:
		if is_instance_valid(flyer):
			flyer.global_position = from.lerp(_lord.back_position(), k * k * (3.0 - 2.0 * k)) \
				+ Vector3.UP * sin(k * PI) * FLY_ARC,
		0.0, 1.0, FLY_TIME)
	tw.tween_callback(func() -> void:
		_flying -= 1
		if is_instance_valid(flyer):
			flyer.queue_free()
			_lord.carry(res, 1, kind))


## Which food that was ("": none).
static func _kind(taken: Array[String]) -> String:
	return "" if taken.is_empty() else taken[0]


## The storage whose list is open (null: none).
func open_storage() -> PlacedBuilding:
	return _target if _target != null and _bubble.visible and not _bubble.closing() else null


## The open list's row for `res` on screen (empty: no list open, or no such
## row) - for ClickGuide.
func row_rect(res: String) -> Rect2:
	if open_storage() == null:
		return Rect2()
	return _bubble.item_rect(_shown.keys().find(res))


## One item of `res` from the lord's pack back into a storage: at once if he
## is at one that takes it and has room, else he rides to the nearest that
## does and puts it back there (nothing happens if no storage can take it).
func put_back(res: String) -> void:
	if to_give(res) - _pending.count(res) <= 0:
		return
	if _target != null and Buildings.storage_accepts(_target.def_id, res):
		if _bubble.visible:
			_put(res)
		else:
			_pending.append(res) # on his way there already
		return
	var b: PlacedBuilding = null
	for s in _all():
		var o := s.storage_for(_lord.map_position(), res)
		if o and (b == null or Storage.door(o).distance_to(_lord.map_position()) \
				< Storage.door(b).distance_to(_lord.map_position())):
			b = o
	if b == null:
		_set_down(res)
		return
	var queued := _pending.duplicate()
	visit(b)
	_pending.assign(queued)
	_pending.append(res)


## Units of `res` in his pack that are not handed over already.
func to_give(res: String) -> int:
	return int(_lord.cargo.get(res, 0)) - int(_leaving.get(res, 0))


## Hands up to `n` of `res` off the lord's horse to `to` (a payment: out of
## the village for good - the stock lost it when it was packed). One after
## another, HAND_GAP s apart, each comes off the pack as it leaves and flies
## in an arc to `to` (followed as it moves), gone once it lands. Returns how
## many go.
func hand_over(res: String, n: int, to: Node3D) -> int:
	var count := maxi(mini(n, to_give(res)), 0)
	_leaving[res] = int(_leaving.get(res, 0)) + count
	for k in count:
		var flyer := _storage.item_sprite(res, _lord.next_food(k) if res == "food" else "")
		flyer.visible = false
		var from := {"at": Vector3.ZERO} # (set as it leaves)
		var tw := create_tween()
		tw.tween_interval(k * HAND_GAP)
		tw.tween_callback(func() -> void:
			_leaving[res] = int(_leaving[res]) - 1
			if not is_instance_valid(flyer):
				return
			from.at = _lord.back_position()
			flyer.global_position = from.at
			flyer.visible = _lord.unpack(res))
		tw.tween_method(func(t: float) -> void:
			if not is_instance_valid(flyer) or not is_instance_valid(to):
				return
			var dest := to.global_position + Vector3.UP * HAND_LIFT
			flyer.global_position = (from.at as Vector3).lerp(dest, t * t * (3.0 - 2.0 * t)) + Vector3.UP * sin(t * PI) * FLY_ARC,
			0.0, 1.0, FLY_TIME)
		tw.tween_callback(func() -> void:
			if is_instance_valid(flyer):
				flyer.queue_free())
	return count


## The other way (a trade's goods for him): up to `n` of `res` from `from`
## onto the lord's horse, as much as the pack has room for (counting what
## is in the air) - one after another, HAND_GAP s apart, each in an arc to
## his back, packed when it lands. Returns how many come. (Not out of the
## village's stock: they come from outside; put into a storage at home, they
## join it.)
func receive(res: String, n: int, from: Node3D) -> int:
	var count := mini(n, PlayerRider.CARRY_MAX - _lord.carried() - _flying)
	for k in maxi(count, 0):
		var flyer := _storage.item_sprite(res)
		flyer.visible = false
		_flying += 1
		var at := {"from": Vector3.ZERO} # (set as it leaves)
		var tw := create_tween()
		tw.tween_interval(k * HAND_GAP)
		tw.tween_callback(func() -> void:
			if is_instance_valid(flyer):
				at.from = (from.global_position if is_instance_valid(from) else _lord.back_position()) + Vector3.UP * HAND_LIFT
				flyer.global_position = at.from
				flyer.visible = true)
		tw.tween_method(func(t: float) -> void:
			if is_instance_valid(flyer):
				flyer.global_position = (at.from as Vector3).lerp(_lord.back_position(), t * t * (3.0 - 2.0 * t)) \
					+ Vector3.UP * sin(t * PI) * FLY_ARC,
			0.0, 1.0, FLY_TIME)
		tw.tween_callback(func() -> void:
			_flying -= 1
			if is_instance_valid(flyer):
				flyer.queue_free()
				_lord.carry(res, 1))
	return maxi(count, 0)


## All of `res` in his pack into storage `into`, one after another (null: set
## down where he is) - without a click (a quest's goods brought home).
func bring_in(res: String, into: PlacedBuilding) -> void:
	var store := _storage
	for s in _all():
		if into != null and s.storages().has(into):
			store = s
	for k in to_give(res):
		if into != null and not is_instance_valid(into.node):
			return
		if into == null:
			_set_down(res)
		else:
			_put_into(res, into, store)
		await get_tree().create_timer(HAND_GAP, false).timeout


## Set down this far (m) from him, toward the bottom of the screen.
const SET_DOWN := 1.2


## No storage takes `res` (none built yet): one comes off the horse right
## where he stands, a loose pile in the nearest place's stock that carriers
## bring in once a store is built (the user, 2026-12-21).
func _set_down(res: String) -> void:
	var p := _lord.map_position()
	var store: Storage = storage_near.call(p) if storage_near.is_valid() else _storage
	var kind := _lord.next_food() if res == "food" else ""
	if store == null or not _lord.unpack(res):
		return
	# (a step in front of the horse on the screen, not hidden under it)
	var fwd := -_view_cam.global_basis.z if _view_cam else Vector3.FORWARD
	var down := -Vector2(fwd.x, fwd.z).normalized()
	var at := p + down * SET_DOWN + Vector2(randf_range(-0.2, 0.2), randf_range(-0.2, 0.2))
	var flyer := store.item_sprite(res, kind)
	var from := _lord.back_position()
	var to := Vector3(at.x, _lord.global_position.y, at.y)
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void:
		if is_instance_valid(flyer):
			flyer.global_position = from.lerp(to, k * k * (3.0 - 2.0 * k)) + Vector3.UP * sin(k * PI) * FLY_ARC * 0.5,
		0.0, 1.0, FLY_TIME)
	tw.tween_callback(func() -> void:
		if is_instance_valid(flyer):
			flyer.queue_free()
		if is_instance_valid(store):
			store.deposit(res, 1, at, null, false, ACTIVITY, _kinds(kind)))


static func _kinds(kind: String) -> Array[String]:
	var out: Array[String] = []
	if kind != "":
		out.append(kind)
	return out


## Storage b takes `res` and has room for one more (counting what is on its
## way in from the pack).
func _fits(b: PlacedBuilding, res: String, store: Storage) -> bool:
	return Buildings.storage_accepts(b.def_id, res) \
		and store.room(b) - int(_landing.get(b, 0)) - _pending.size() > 0


## Off the horse's back in an arc onto _target's deck, stored when it lands
## (back in the settlement's stock).
func _put(res: String) -> void:
	_put_into(res, _target, _storage)


## (`store`: `into`'s own - he may be off to another place before it lands.)
func _put_into(res: String, into: PlacedBuilding, store: Storage) -> void:
	var kind := _lord.next_food() if res == "food" else ""
	if into == null or not Buildings.storage_accepts(into.def_id, res) or not _lord.unpack(res):
		return
	var flyer := store.item_sprite(res, kind)
	# A full storage: set down by its door instead (deposit: loose there).
	var room := _fits(into, res, store)
	_landing[into] = int(_landing.get(into, 0)) + (1 if room else 0)
	var from := _lord.back_position()
	var box := into.local_box
	var c := box.get_center()
	var to := into.node.global_transform * Vector3(c.x, box.end.y, c.z)
	if not room:
		var d := Storage.door(into)
		to = Vector3(d.x, into.node.global_position.y, d.y)
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void:
		if is_instance_valid(flyer):
			flyer.global_position = from.lerp(to, k * k * (3.0 - 2.0 * k)) + Vector3.UP * sin(k * PI) * FLY_ARC,
		0.0, 1.0, FLY_TIME)
	tw.tween_callback(func() -> void:
		_landing[into] = int(_landing.get(into, 0)) - (1 if room else 0)
		if is_instance_valid(flyer):
			flyer.queue_free()
		# Into the storage if it still stands, else set down by the lord.
		if not is_instance_valid(store):
			return # (a new map)
		var there := is_instance_valid(into.node) and store.storages().has(into)
		store.deposit(res, 1, Storage.door(into) if there else _lord.map_position(),
			into if there else null, false, ACTIVITY, _kinds(kind)))


## What the bubble lists: per material its icon, count and name.
func _show(held: Dictionary) -> void:
	_shown = held
	if held.is_empty():
		_bubble.say("Empty", PackedStringArray())
		return
	var rows: Array = []
	for r: String in held:
		rows.append([_icon(r), str(held[r]), Economy.good_name(r).capitalize()])
	_bubble.show_items(rows)


## Row i clicked: one item of that material into the lord's pack, if it has
## room - out of the storage (and the settlement's stock) now, flying onto
## the horse.
func _take(i: int) -> void:
	if _target == null or i < 0 or i >= _shown.size():
		return
	if _lord.carried() + _flying >= PlayerRider.CARRY_MAX:
		return # the pack is full
	var res: String = _shown.keys()[i]
	var flyer := _storage.lift_item(_target, res)
	if not _storage.withdraw(_target, res, 1, false, ACTIVITY):
		if flyer:
			flyer.queue_free()
		return
	var kind := _kind(_storage.taken)
	if flyer == null:
		_lord.carry(res, 1, kind)
		return
	_flying += 1
	# Off the deck in an arc, onto the horse's back wherever he is by then;
	# packed when it lands.
	var from := flyer.global_position
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void:
		if not is_instance_valid(flyer):
			return # a new map
		var to := _lord.back_position()
		flyer.global_position = from.lerp(to, k * k * (3.0 - 2.0 * k)) + Vector3.UP * sin(k * PI) * FLY_ARC,
		0.0, 1.0, FLY_TIME)
	tw.tween_callback(func() -> void:
		_flying -= 1
		if is_instance_valid(flyer):
			flyer.queue_free()
			_lord.carry(res, 1, kind))


## The resource's icon (as the resource bar shows it), null if it has none.
func _icon(res: String) -> Texture2D:
	if not _icons.has(res):
		var path := Storage.ICON % Storage.ICON_FILE.get(res, res)
		_icons[res] = load(path) if ResourceLoader.exists(path) else null
	return _icons[res]


## Over the storage's top (this runs after PixelView snapped its camera, so
## it follows the low-res image).
func _place() -> void:
	var box := _target.local_box
	var c := box.get_center()
	var top := _target.node.global_transform * Vector3(c.x, box.end.y, c.z)
	top += _view_cam.global_basis.y * LIFT_PX * CameraController.SPRITE_PIXEL
	_bubble.anchor = _view_cam.unproject_position(top).round()
