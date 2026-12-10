class_name SaveGame
extends RefCounted
## Career save slots under user://saves (JSON, versioned). Saving happens only
## between runs, at the safe house. Hardcore careers have one slot that is
## saved after every run and deleted when you flatline.

const SLOTS := 3
static var dir := "user://saves"


static func path(slot: int) -> String:
	return "%s/slot_%d.json" % [dir, slot]


static func save(career: Career, slot: int) -> Error:
	if slot < 0 or slot >= SLOTS:
		return ERR_INVALID_PARAMETER
	DirAccess.make_dir_recursive_absolute(dir)
	var data := career.to_dict()
	data["saved_at"] = Time.get_datetime_string_from_system()
	var f := FileAccess.open(path(slot), FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	career.slot = slot
	return OK


## The career in a slot, or null if empty or unreadable.
static func load_slot(slot: int) -> Career:
	if not FileAccess.file_exists(path(slot)):
		return null
	var data = _parse(path(slot))
	if typeof(data) != TYPE_DICTIONARY or int(data.get("version", 0)) < 1 or int(data.get("version", 0)) > Career.VERSION:
		return null
	var c := Career.from_dict(data)
	c.slot = slot
	return c


## A short line per slot for the load menu: "" when empty, "(unreadable)" when broken.
static func describe(slot: int) -> String:
	if not FileAccess.file_exists(path(slot)):
		return ""
	var data = _parse(path(slot))
	if typeof(data) != TYPE_DICTIONARY:
		return "(unreadable)"
	return "%s%s · %d Credits · rep %d · %d runs · %s" % [data.get("name", "?"), " [HARDCORE]" if data.get("hardcore", false) else "",
		int(data.get("credits", 0)), int(data.get("reputation", 0)), int(data.get("runs", 0)), String(data.get("saved_at", "")).replace("T", " ")]


## Parses quietly: a broken file is just "unreadable", not an engine error.
static func _parse(p: String) -> Variant:
	var j := JSON.new()
	if j.parse(FileAccess.get_file_as_string(p)) != OK:
		return null
	return j.data


static func delete(slot: int) -> void:
	if FileAccess.file_exists(path(slot)):
		DirAccess.remove_absolute(path(slot))


static func first_free() -> int:
	for i in SLOTS:
		if not FileAccess.file_exists(path(i)):
			return i
	return -1


## The most recently saved slot, or -1.
static func latest() -> int:
	var best := -1
	var best_t := -1
	for i in SLOTS:
		if FileAccess.file_exists(path(i)):
			var t := FileAccess.get_modified_time(path(i))
			if t > best_t:
				best_t = t
				best = i
	return best
