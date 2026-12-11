class_name SecurityDeckers
extends RefCounted
## Security deckers: real people (lore bible) who log in to defend their
## company's host. They join high on the alarm ladder, or straight away if the
## company has a bounty on you. They fight like you do: attack, trace you,
## repair themselves, lock the host down. Beat them for big reputation; if
## they finish a trace you're dumped and the company's heat jumps.
## Blackmail can make one stand down for your next run there.

const DATA := "res://data/net/security_deckers.json"
const TRACE_NEED := 6
const BEAT_REP := 2
const BEAT_KARMA := 2
const TRACED_HEAT := 4

static var _data := {}


static func data() -> Dictionary:
	if _data.is_empty():
		var j := JSON.new()
		if j.parse(FileAccess.get_file_as_string(DATA)) == OK:
			_data = j.data
	return _data


static func for_host(host_id: String) -> Dictionary:
	return data().get(host_id, {})


## The host a person defends, or "".
static func host_of(person: String) -> String:
	for h in data():
		if data()[h].person == person:
			return h
	return ""


## A readable name for the place a decker guards: a company, or a ruin's host name.
static func place_name(host_id: String) -> String:
	var e := Lore.entity(host_id)
	if not e.is_empty():
		return String(e.name)
	var path: String = NetMap.HOSTS.get(StringName(host_id), "")
	if path != "":
		return (load(path) as HostDef).display_name
	return host_id


static func make_def(host_id: String, d: Dictionary = {}) -> ICDef:
	if d.is_empty():
		d = for_host(host_id)
	var def := ICDef.new()
	def.id = &"decker"
	def.family = &"decker"
	def.person = String(d.person)
	def.display_name = String(Lore.person(def.person).get("name", def.person)).get_slice(" (", 0)
	def.condition_boxes = int(d.get("boxes", 8))
	return def


static func stands_down(c: Career, host_id: String) -> bool:
	return int((c.flags.get("stand_down", {}) as Dictionary).get(host_id, -1)) == c.runs


## Puts the host's security decker on the run's alarm ladder (or online at
## once with a bounty). Returns a line for the HUD, or "".
static func add_to(run: RunState, c: Career) -> String:
	var hid := String(run.host.id)
	var d := for_host(hid)
	if d.is_empty() or c == null:
		return ""
	if hid == "saint_heart":
		d = SaintStory.decker_for(c, d)      # who leads the raid depends on your choices
	var name := String(Lore.person(String(d.person)).get("name", "")).get_slice(" (", 0)
	if stands_down(c, hid):
		return "%s is standing down tonight (you made sure of that)." % name
	var at := int(d.get("at", 15))
	var bonus := int(d.get("rating_bonus", 0))
	if (c.flags.get("deckers_beaten", []) as Array).has(String(d.person)):
		at -= 3          # they remember you, and log in sooner
		bonus += 1
	var line := ""
	if Intel.has_bounty(c, hid):
		at = run.tally.value + 1
		line = "Bounty: %s is logged in and waiting for you." % name
	run.add_security_decker(make_def(hid, d), at, run.host.ic_rating() + bonus)
	return line


static func taunt(person: String, key: String) -> String:
	var h := host_of(person)
	return String(for_host(h).get("taunts", {}).get(key, "")) if h != "" else ""


static func look(person: String) -> PersonaLook:
	var d := for_host(host_of(person))
	var l := PersonaLook.default_look()
	l.kit = StringName(d.get("kit", "ghost"))
	l.primary = Color(String(d.get("primary", "#ffffff")))
	l.accent = Color(String(d.get("accent", "#ff3040")))
	l.glow_strength = 3.5
	return l.clamped()
