class_name SaveCodec
extends RefCounted
## Turns the running game's data into plain values for a file (encode) and
## back (decode): numbers, text and vectors as they are, arrays and
## dictionaries through and through, and the game's own small objects (a
## villager, a site, a boat ...) by class, each written once however many
## point at it. What belongs to the scene is not written but named: a system
## (name_it: "folk:0"), a building, a cell, a resource by its path.
##
## A node, a Callable or a runtime mesh can't be written: the field holding it
## is left out, and keeps what it has when the object is made again (whoever
## restores a system makes its nodes). `left` says which fields those were.
##
## A value that is no plain one is a Dictionary with the key MARK (its kind).

const MARK := "~"

## Stands for "not to be written".
class Skip:
	pass
static var SKIP := Skip.new()

## Class name -> Script of the objects written field by field (SaveRules).
var classes := {}
## Class name -> Callable() -> Object, for those _init needs something of.
var makers := {}
## Class name -> fields never written (made anew, or of no use later).
var ignore := {}
## Class name -> Callable(obj) -> Variant: more of an object that is not in its
## fields (where its sprite stands); decode: `extras` has it.
var more := {}

var _by_script := {}
## Object -> its name (systems), name -> Object.
var _names := {}
var _named := {}
var cells: Array = []
## Written: objects' records [class, {field: value}, more]; read: the objects.
var records: Array = []
var _index := {}
var objects: Array = []
var extras := {}
## class id -> the variable with its figure, which its `pos` is read from.
var bodies := {}
var _filled := {}
var _bound := {}
## The buildings, in the order they are written.
var buildings: Array = []
var _building_index := {}
## "Class.field" of what was left out -> why.
var left := {}

static var _fields := {}


func add_class(id: String, script: Script, maker := Callable()) -> void:
	classes[id] = script
	_by_script[script] = id
	if maker.is_valid():
		makers[id] = maker


func name_it(o: Object, id: String) -> void:
	if o != null:
		_names[o] = id
		_named[id] = o


## Building `b`'s number, in a save being written or one being read.
func number_of(b: PlacedBuilding) -> int:
	var i := buildings.find(b)
	return i if i >= 0 else add_building(b)


func add_building(b: PlacedBuilding) -> int:
	if not _building_index.has(b):
		_building_index[b] = buildings.size()
		buildings.append(b)
	return _building_index[b]


# --- writing -----------------------------------------------------------------

func encode(v: Variant, where := "") -> Variant:
	match typeof(v):
		TYPE_ARRAY:
			return _encode_array(v, where)
		TYPE_DICTIONARY:
			return _encode_dict(v, where)
		TYPE_OBJECT:
			return _encode_object(v, where)
		TYPE_CALLABLE, TYPE_SIGNAL, TYPE_RID:
			return SKIP
	return v


func _encode_array(a: Array, where: String) -> Variant:
	var out := []
	out.resize(a.size())
	for i in a.size():
		var e: Variant = encode(a[i], where)
		if is_same(e, SKIP):
			return SKIP
		out[i] = e
	if not a.is_typed():
		return out
	var type := _type_of(a.get_typed_builtin(), a.get_typed_class_name(), a.get_typed_script(), where)
	return SKIP if type.is_empty() else {MARK: "a", "t": type, "v": out}


## The type of a typed array: [Variant.Type, class name, class's id here]; [] if
## it is one of nodes or of a class not known here.
func _type_of(builtin: int, cls: StringName, script: Variant, where: String) -> Array:
	if script != null:
		if not _by_script.has(script):
			_leave(where, "typed for %s" % script)
			return []
		return [builtin, String(cls), _by_script[script]]
	if builtin == TYPE_OBJECT and ClassDB.is_parent_class(cls, &"Node"):
		return []
	return [builtin, String(cls), ""]


func _encode_dict(d: Dictionary, where: String) -> Variant:
	var plain := true
	var ks := []
	var vs := []
	for k: Variant in d:
		var ek: Variant = encode(k, where)
		var ev: Variant = encode(d[k], where)
		if is_same(ek, SKIP) or is_same(ev, SKIP):
			return SKIP
		plain = plain and typeof(k) != TYPE_OBJECT and typeof(k) != TYPE_ARRAY and typeof(k) != TYPE_DICTIONARY
		ks.append(ek)
		vs.append(ev)
	if d.is_typed():
		_leave(where, "a typed dictionary: read back untyped")
	if not plain:
		return {MARK: "d", "k": ks, "v": vs}
	var out := {}
	for i in ks.size():
		out[ks[i]] = vs[i]
	return out


func _encode_object(o: Variant, where: String) -> Variant:
	if o == null or not is_instance_valid(o):
		return null
	if _names.has(o):
		return {MARK: "n", "n": _names[o]}
	if o is PlacedBuilding:
		return {MARK: "b", "i": add_building(o)}
	if o is Cell:
		return {MARK: "c", "i": (o as Cell).id}
	if o is RandomNumberGenerator:
		return {MARK: "g", "s": o.seed, "t": o.state}
	var script: Variant = (o as Object).get_script()
	if script != null and _by_script.has(script):
		return {MARK: "o", "i": _write(o, _by_script[script])}
	if o is Resource and (o as Resource).resource_path != "" and not (o as Resource).resource_path.contains("::"):
		return {MARK: "r", "p": (o as Resource).resource_path}
	if not (o is Node or o is Tween or o is Resource):
		_leave(where, "an object of no known class (%s)" % (o as Object).get_class())
	return SKIP


func _write(o: Object, id: String) -> int:
	if _index.has(o):
		return _index[o]
	var i := records.size()
	_index[o] = i
	var data := {}
	records.append([id, data, null])
	var skip: Array = ignore.get(id, [])
	# (Dead and gone, but still known to somebody: no body to ask where it is.)
	var gone: bool = bodies.has(id) and not is_instance_valid(o.get(bodies[id]))
	if gone:
		skip = skip + ["pos"]
	for f in fields(o.get_script()):
		if skip.has(f):
			continue
		var v: Variant = encode(o.get(f), id + "." + f)
		if is_same(v, SKIP):
			_leave(id + "." + f, "nodes")
		else:
			data[f] = v
	if more.has(id) and not gone:
		records[i][2] = encode((more[id] as Callable).call(o), id + " (more)")
	return i


## The variables of `script`'s class.
static func fields(script: Script) -> PackedStringArray:
	if not _fields.has(script):
		var out := PackedStringArray()
		for p: Dictionary in script.get_script_property_list():
			if int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE:
				out.append(p.name)
		_fields[script] = out
	return _fields[script]


func _leave(where: String, why: String) -> void:
	if not left.has(where):
		left[where] = why


## Variables `names` of `o` (a system), as a Dictionary.
func take(o: Object, names: Array) -> Dictionary:
	var out := {}
	for n: String in names:
		if not n in o:
			push_warning("Save: %s has no %s" % [_names.get(o, o), n])
			continue
		var v: Variant = encode(o.get(n), "%s.%s" % [_names.get(o, o), n])
		if is_same(v, SKIP):
			_leave("%s.%s" % [_names.get(o, o), n], "nodes")
		else:
			out[n] = v
	return out


# --- reading -----------------------------------------------------------------

## The objects of `p_records`, made (makers, else new()) but still empty: fill()
## them once everything they may point at is there.
func open(p_records: Array) -> void:
	records = p_records
	objects.clear()
	for r: Array in records:
		var id: String = r[0]
		var o: Object = null
		if makers.has(id):
			o = (makers[id] as Callable).call()
		elif classes.has(id):
			o = (classes[id] as Script).new()
		else:
			push_warning("Save: no class %s any more" % id)
		objects.append(o)


## `only`: the objects of these classes, ahead of the rest.
func fill(only: Array = []) -> void:
	for i in records.size():
		if objects[i] != null and not _filled.has(i) and (only.is_empty() or only.has(records[i][0])):
			_filled[i] = true
			put(objects[i], records[i][1])
			if records[i][2] != null:
				extras[objects[i]] = decode(records[i][2])


## Object `ref` (as encode wrote it) is `o`, one a system made itself with its
## nodes: filled like any other. Its record's `more`.
func bind(ref: Variant, o: Object) -> void:
	if ref is Dictionary and (ref as Dictionary).get(MARK) == "o":
		objects[ref.i] = o
		_bound[ref.i] = true


## The objects of class `id` nobody was bound to yet.
func loose(id: String) -> Array:
	var out := []
	for i in records.size():
		if records[i][0] == id and not _bound.has(i):
			out.append({MARK: "o", "i": i})
	return out


## What was written of object `ref`: {field: value}, still encoded.
func data_of(ref: Variant) -> Dictionary:
	return records[ref.i][1]


func more_of(ref: Variant) -> Variant:
	return decode(records[ref.i][2])


## Sets `o`'s variables from `data` (take's); one that is gone since is left.
func put(o: Object, data: Dictionary, names: Array = []) -> void:
	for f: String in (names if not names.is_empty() else data.keys()):
		if data.has(f) and f in o:
			o.set(f, decode(data[f]))


func decode(v: Variant) -> Variant:
	if v is Array:
		var out := []
		out.resize((v as Array).size())
		for i in out.size():
			out[i] = decode(v[i])
		return out
	if typeof(v) >= TYPE_PACKED_BYTE_ARRAY:
		return v.duplicate() # (else it is the save's own that grows on)
	if not v is Dictionary:
		return v
	var d: Dictionary = v
	if not d.has(MARK):
		var out := {}
		for k: Variant in d:
			out[k] = decode(d[k])
		return out
	match String(d[MARK]):
		"a":
			var t: Array = d.t
			var script: Variant = classes.get(t[2]) if t[2] != "" else null
			return Array(decode(d.v) as Array, t[0], StringName(t[1]), script)
		"d":
			var out := {}
			for i in (d.k as Array).size():
				out[decode(d.k[i])] = decode(d.v[i])
			return out
		"n":
			return _named.get(d.n)
		"b":
			return buildings[d.i] if int(d.i) < buildings.size() else null
		"c":
			return cells[d.i] if int(d.i) >= 0 and int(d.i) < cells.size() else null
		"g":
			var g := RandomNumberGenerator.new()
			g.seed = d.s
			g.state = d.t
			return g
		"o":
			return objects[d.i]
		"r":
			return load(d.p) if ResourceLoader.exists(d.p) else null
	return null
