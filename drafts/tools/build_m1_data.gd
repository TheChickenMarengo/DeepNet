extends SceneTree
## Writes the milestone 1 content to data/*.tres.
## Run: godot --headless -s tools/build_m1_data.gd
## The .tres files are the source of truth afterwards: edit them in the Godot
## editor. Re-running this overwrites them.

func _init() -> void:
	var decker := DeckerDef.new()
	decker.computer = 5
	decker.reaction = 4
	decker.intelligence = 5
	decker.willpower = 4
	_save(decker, "res://data/decker_premade.tres")

	var deck := DeckDef.new()
	deck.core = 6
	deck.armor = 3
	deck.evasion = 4
	deck.mask = 4
	deck.sensors = 3
	deck.response_boost = 1
	deck.hot = false
	var progs: Array[ProgramDef] = []
	for pair in [[&"probe", 4], [&"spoof", 4], [&"breach", 3], [&"siphon", 4], [&"spike", 4]]:
		var p := ProgramDef.new()
		p.id = pair[0]
		p.rating = pair[1]
		progs.append(p)
	deck.programs = progs
	_save(deck, "res://data/deck_premade.tres")

	var watcher := _ic(&"watcher", "Watcher", &"nuisance", "res://data/ic_watcher.tres")
	var shredder := _ic(&"shredder", "Shredder", &"harmful", "res://data/ic_shredder.tres")
	var neuroburn := _ic(&"neuroburn", "Neuroburn", &"lethal", "res://data/ic_neuroburn.tres")

	var host := HostDef.new()
	host.display_name = "Kessler-Mori Financial"
	host.grade = 3
	host.gate = 6
	host.control = 6
	host.index = 5
	host.vault = 7
	host.relay = 5
	var sheet: Array[TallyEvent] = [
		_ev(5, &"launch_ic", watcher),
		_ev(10, &"launch_ic", shredder),
		_ev(15, &"passive_alert", null),
		_ev(20, &"launch_ic", neuroburn),
		_ev(25, &"active_alert", null),
		_ev(30, &"shutdown", null),
	]
	host.tally_sheet = sheet
	var nodes: Array[Dictionary] = [
		{"id": &"entry", "label": "Narthex", "kind": &"narthex", "links": [&"nave"]},
		{"id": &"nave", "label": "Nave", "kind": &"nave", "links": [&"index", &"control", &"vault"]},
		{"id": &"index", "label": "Index Chapel", "kind": &"chapel", "links": []},
		{"id": &"control", "label": "Choir Loft", "kind": &"choir", "links": []},
		{"id": &"vault", "label": "Crypt", "kind": &"crypt", "links": []},
	]
	host.nodes = nodes
	host.entry_node = &"entry"
	_save(host, "res://data/host_kessler_mori.tres")

	var job := JobDef.new()
	job.title = "The Halvorsen ledger"
	job.briefing = "Pull the Halvorsen ledger from Kessler-Mori's branch office. It's encrypted and sitting in their vault. Get in, get it, get out."
	job.host = load("res://data/host_kessler_mori.tres")
	job.file_id = &"halvorsen_ledger"
	job.file_label = "Halvorsen ledger"
	job.file_node = &"vault"
	job.file_size = 3
	job.encrypted = true
	_save(job, "res://data/job_halvorsen_ledger.tres")
	print("milestone 1 data written")
	quit(0)


func _ic(id: StringName, label: String, family: StringName, path: String) -> ICDef:
	var ic := ICDef.new()
	ic.id = id
	ic.display_name = label
	ic.family = family
	ic.condition_boxes = 6
	_save(ic, path)
	return load(path)


func _ev(at: int, kind: StringName, ic: ICDef) -> TallyEvent:
	var e := TallyEvent.new()
	e.at = at
	e.kind = kind
	e.ic = ic
	return e


func _save(res: Resource, path: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://data"))
	var err := ResourceSaver.save(res, path)
	if err != OK:
		push_error("Could not save %s: %s" % [path, err])
		quit(1)
