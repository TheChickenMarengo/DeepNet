class_name LookStore
extends RefCounted
## Saves the persona you're wearing and up to ten named presets, under user://.

const DEFAULT_DIR := "user://looks"
const MAX_PRESETS := 10
const CURRENT := "current.cfg"

## Tests point this somewhere else.
static var dir := DEFAULT_DIR


static func save_current(look: PersonaLook) -> void:
	_write(dir.path_join(CURRENT), "", look)


static func has_current() -> bool:
	return FileAccess.file_exists(dir.path_join(CURRENT))


static func load_current() -> PersonaLook:
	return _read(dir.path_join(CURRENT))


## Preset names, sorted. Doesn't include the current look.
static func list_presets() -> PackedStringArray:
	var out := PackedStringArray()
	var da := DirAccess.open(dir)
	if da == null:
		return out
	for f in da.get_files():
		if f.ends_with(".cfg") and f != CURRENT:
			var cfg := ConfigFile.new()
			if cfg.load(dir.path_join(f)) == OK:
				out.append(cfg.get_value("look", "name", f.get_basename()))
	out.sort()
	return out


## False when there are already ten presets and `name` is a new one.
static func save_preset(name: String, look: PersonaLook) -> bool:
	name = name.strip_edges()
	if name.is_empty():
		return false
	var path := _preset_path(name)
	if not FileAccess.file_exists(path) and list_presets().size() >= MAX_PRESETS:
		return false
	_write(path, name, look)
	return true


static func load_preset(name: String) -> PersonaLook:
	return _read(_preset_path(name.strip_edges()))


static func delete_preset(name: String) -> void:
	DirAccess.remove_absolute(_preset_path(name.strip_edges()))


## Removes every saved look in `dir` (tests use this).
static func clear_all() -> void:
	var da := DirAccess.open(dir)
	if da == null:
		return
	for f in da.get_files():
		if f.ends_with(".cfg"):
			da.remove(f)


static func _preset_path(name: String) -> String:
	# The hash keeps names that differ only in case or punctuation apart.
	return dir.path_join("preset_%s_%08x.cfg" % [name.validate_filename(), name.hash()])


static func _write(path: String, name: String, look: PersonaLook) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var cfg := ConfigFile.new()
	cfg.set_value("look", "name", name)
	cfg.set_value("look", "data", look.to_dict())
	cfg.save(path)


static func _read(path: String) -> PersonaLook:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return null
	var d = cfg.get_value("look", "data", {})
	return PersonaLook.from_dict(d if d is Dictionary else {})
