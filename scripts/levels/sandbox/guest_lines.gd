class_name GuestLines
extends RefCounted
## What the guests say (Guests), read from one plain text file the user edits
## (texts/guests.txt, which tells its own rules at its top).
##   var t := GuestLines.load_file()
##   t.names("family")           who comes, in order
##   t.has("smith", "misses wall")
##   t.pick("smith", "offer")    one version: {lines: [[who, text]], answers: [[text, key]]}

const FILE := "res://texts/guests.txt"

## guest -> {names, blocks: {moment -> [version]}, block_names: {moment -> names}}
var guests := {}
## What could not be read, line by line (for the log).
var troubles := PackedStringArray()


static func load_file(path := FILE) -> GuestLines:
	var t := GuestLines.new()
	var text := FileAccess.get_file_as_string(path)
	if text == "":
		push_error("The guests' lines are missing: %s" % path)
	t._read(text)
	for x in t.troubles:
		push_warning("%s: %s" % [path.get_file(), x])
	return t


func _read(text: String) -> void:
	var guest := {}
	var block := ""
	var version := {}
	var n := 0
	for raw in text.split("\n"):
		n += 1
		var line := raw.strip_edges()
		if line == "" or line.begins_with("//"):
			continue
		if line.begins_with("[") and line.ends_with("]"):
			guest = {"names": PackedStringArray(), "blocks": {}, "block_names": {}}
			guests[line.trim_prefix("[").trim_suffix("]").strip_edges().to_lower()] = guest
			block = ""
			continue
		if guest.is_empty():
			troubles.append("line %d comes before the first [guest]" % n)
			continue
		if line.begins_with(":"):
			block = line.substr(1).strip_edges().to_lower()
			version = _version()
			guest.blocks[block] = [version]
			continue
		var set := line.get_slice("=", 0).strip_edges().to_lower()
		if set == "names" and line.contains("="):
			var who := PackedStringArray()
			for x in line.get_slice("=", 1).split(",", false):
				who.append(x.strip_edges())
			if block == "":
				guest.names = who
			else:
				guest.block_names[block] = who
			continue
		if block == "":
			troubles.append("line %d belongs to no :moment" % n)
			continue
		if line == "--":
			version = _version()
			guest.blocks[block].append(version)
		elif line.begins_with(">"):
			var at := line.rfind("=")
			if at < 0:
				troubles.append("line %d: an answer needs \" = moment\" at its end" % n)
				continue
			version.answers.append([line.substr(1, at - 1).strip_edges(), line.substr(at + 1).strip_edges().to_lower()])
		else:
			version.lines.append(_said(line, guest))


## "Pim: Is that soup?" -> ["Pim", ...]; no name (or a colon in the middle of
## what is said): ["", line].
func _said(line: String, guest: Dictionary) -> Array:
	var at := line.find(": ")
	if at > 0:
		var who := line.substr(0, at)
		if who.begins_with("{") or (guest.names as PackedStringArray).has(who):
			return [who.trim_prefix("{").trim_suffix("}"), line.substr(at + 2).strip_edges()]
	return ["", line]


static func _version() -> Dictionary:
	return {"lines": [], "answers": []}


func names(guest: String, block := "") -> PackedStringArray:
	var g: Dictionary = guests.get(guest, {})
	if g.is_empty():
		return PackedStringArray()
	return g.block_names.get(block, g.names)


func has(guest: String, block: String) -> bool:
	return not versions(guest, block).is_empty()


## The versions with anything in them (all lines cut: the moment is silent).
func versions(guest: String, block: String) -> Array:
	return (guests.get(guest, {}).get("blocks", {}).get(block, []) as Array).filter(
		func(v: Dictionary) -> bool: return not v.lines.is_empty() or not v.answers.is_empty())


func pick(guest: String, block: String, rng: RandomNumberGenerator = null) -> Dictionary:
	var all := versions(guest, block)
	if all.is_empty():
		return _version()
	return all[rng.randi() % all.size() if rng else 0]
