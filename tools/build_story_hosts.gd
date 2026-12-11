extends SceneTree
## Writes the story hosts for "The Saint's Archive" (docs/story/outlines.md):
## the Deed Registry (a Core host, Kessler-Mori's cathedral layout) and the
## Saint's Heart (the Wire Saint's hidden core in the Dead Zone, where the
## Wardens raid). Run: godot --headless --path . -s tools/build_story_hosts.gd

const HOSTS := [
	# id, display name, from host, grade, theme, tally sheet [at, ic index] (-1 = active alert)
	["registry", "The Deed Registry", "res://data/host_kessler_mori.tres", 3, &"cathedral", [[4, 0], [8, 1], [12, 0], [16, -1], [18, 2]]],
	["saint_heart", "The Saint's Heart", "res://data/host_ruin_friendloop.tres", 4, &"clinic", [[3, 1], [7, 0], [10, 2], [14, 1], [18, -1], [22, 2]]],
]


func _init() -> void:
	var ics: Array[ICDef] = [load("res://data/ic_watcher.tres"), load("res://data/ic_shredder.tres"), load("res://data/ic_neuroburn.tres")]
	for r in HOSTS:
		var src: HostDef = load(r[2])
		var h: HostDef = src.duplicate(true)
		h.id = StringName(r[0])
		h.display_name = r[1]
		h.grade = r[3]
		h.theme = r[4]
		var sheet: Array[TallyEvent] = []
		for e in r[5]:
			var ev := TallyEvent.new()
			ev.at = e[0]
			if e[1] < 0:
				ev.kind = &"active_alert"
			else:
				ev.kind = &"launch_ic"
				ev.ic = ics[e[1]]
			sheet.append(ev)
		h.tally_sheet = sheet
		var err := ResourceSaver.save(h, "res://data/host_%s.tres" % r[0])
		print("%s: %s" % [r[0], error_string(err)])
	quit()
