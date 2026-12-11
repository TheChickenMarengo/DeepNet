extends SceneTree
## Writes the Dead Zone ruins' hosts (data/host_ruin_*.tres) from the three
## existing hosts: same rooms and themes, new names, feral alarm ladders
## (IC wake early and in odd orders; nobody is left to shut them down).
## Run: godot --headless --path . -s tools/build_ruins.gd

const RUINS := [
	# id, display name, from host, grade, feral tally sheet [at, kind, ic index]
	["ruin_commons", "The Commons (dead forum, 2040)", "res://data/host_rustjaw.tres", 2, [[3, 0], [7, 1], [11, 0], [15, 1], [22, 2]]],
	["ruin_friendloop", "Friendloop (dead social network, 2041)", "res://data/host_redline.tres", 3, [[2, 1], [6, 0], [9, 1], [14, 2], [20, 1]]],
	["ruin_mutual", "Meridian Mutual (dead bank, 2040)", "res://data/host_kessler_mori.tres", 4, [[4, 1], [8, 2], [12, 1], [16, 2], [24, 2]]],
]


func _init() -> void:
	var ics: Array[ICDef] = [load("res://data/ic_watcher.tres"), load("res://data/ic_shredder.tres"), load("res://data/ic_neuroburn.tres")]
	for r in RUINS:
		var src: HostDef = load(r[2])
		var h: HostDef = src.duplicate(true)
		h.id = StringName(r[0])
		h.display_name = r[1]
		h.grade = r[3]
		var sheet: Array[TallyEvent] = []
		for e in r[4]:
			var ev := TallyEvent.new()
			ev.at = e[0]
			ev.kind = &"launch_ic"
			ev.ic = ics[e[1]]
			sheet.append(ev)
		var alert := TallyEvent.new()
		alert.at = 18
		alert.kind = &"active_alert"
		sheet.append(alert)
		sheet.sort_custom(func(a, b): return a.at < b.at)
		h.tally_sheet = sheet
		var err := ResourceSaver.save(h, "res://data/host_%s.tres" % r[0])
		print("%s: %s" % [r[0], error_string(err)])
	quit()
