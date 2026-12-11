class_name Relics
extends RefCounted
## Relic programs: old-net software you can only find in the Dead Zone's
## ruins, one in each ruin's vault. Each gives a lasting edge.

const ALL := {
	"ghostkey": {"name": "Ghostkey", "ruin": "ruin_commons",
		"text": "A master key from before the walls: +1 die to log on to any host."},
	"old_root": {"name": "Old Root", "ruin": "ruin_friendloop",
		"text": "Root access to a dead network's identity system: security deckers' traces are 2 harder."},
	"patchwork": {"name": "Patchwork", "ruin": "ruin_mutual",
		"text": "A self-repairing banking daemon: after every run it mends 2 boxes of persona damage."},
}
const TRACE_SHIELD := 2
const PATCH := 2


static func has(c: Career, id: String) -> bool:
	return c != null and c.has_item("relics", id)


static func for_ruin(host_id: String) -> String:
	for id in ALL:
		if ALL[id].ruin == host_id:
			return id
	return ""


static func is_ruin(host_id: String) -> bool:
	return host_id.begins_with("ruin_")
