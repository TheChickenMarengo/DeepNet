class_name Lore
extends RefCounted
## The world's who's who: entities (corps, agencies, AIs, gangs, shops), the
## people who work for them, and connections (two facts that together reveal a
## bigger one). Read-only data from data/lore; loaded once and cached.

const ENTITIES := "res://data/lore/entities.json"
const PEOPLE := ["res://data/lore/people_corps.json", "res://data/lore/people_institutions.json",
	"res://data/lore/people_street.json"]
const CONNECTIONS := "res://data/lore/connections.json"
const TIERS := ["public", "private", "damaging", "explosive"]

static var _entities: Dictionary = {}
static var _people: Dictionary = {}
static var _connections: Array = []
static var _facts: Dictionary = {}  # fact id -> {fact, owner, kind}
static var _loaded := false


static func _read(path: String) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("Lore: cannot open %s" % path)
		return null
	var j := JSON.new()
	if j.parse(f.get_as_text()) != OK:
		push_error("Lore: %s line %d: %s" % [path, j.get_error_line(), j.get_error_message()])
		return null
	return j.data


static func load_all() -> void:
	if _loaded:
		return
	_loaded = true
	var e: Variant = _read(ENTITIES)
	_entities = e if e is Dictionary else {}
	_people = {}
	for p in PEOPLE:
		var d: Variant = _read(p)
		if d is Dictionary:
			for id in d:
				if _people.has(id):
					push_error("Lore: person %s defined twice" % id)
				_people[id] = d[id]
	var c: Variant = _read(CONNECTIONS)
	_connections = c if c is Array else []
	_facts = {}
	for id in _entities:
		for f in _entities[id].get("facts", []):
			_facts[f.id] = {"fact": f, "owner": id, "kind": "entity"}
	for id in _people:
		for f in _people[id].get("facts", []):
			_facts[f.id] = {"fact": f, "owner": id, "kind": "person"}
	for con in _connections:
		var r: Dictionary = con.reveal
		_facts[r.id] = {"fact": r, "owner": con.id, "kind": "connection"}


static func entities() -> Dictionary:
	load_all()
	return _entities


static func people() -> Dictionary:
	load_all()
	return _people


static func connections() -> Array:
	load_all()
	return _connections


static func entity(id: String) -> Dictionary:
	return entities().get(id, {})


static func person(id: String) -> Dictionary:
	return people().get(id, {})


static func staff(entity_id: String) -> Array:
	var out: Array = []
	for id in people():
		if _people[id].entity == entity_id:
			out.append(id)
	return out


static func fact(id: String) -> Dictionary:
	load_all()
	return _facts.get(id, {}).get("fact", {})


static func fact_owner(id: String) -> String:
	load_all()
	return _facts.get(id, {}).get("owner", "")


static func fact_kind(id: String) -> String:
	load_all()
	return _facts.get(id, {}).get("kind", "")


static func connection(id: String) -> Dictionary:
	for c in connections():
		if c.id == id:
			return c
	return {}


static func all_fact_ids() -> Array:
	load_all()
	return _facts.keys()


static func entity_for_gate(gate_id: String) -> String:
	for id in entities():
		if _entities[id].get("gate") == gate_id:
			return id
	return ""
