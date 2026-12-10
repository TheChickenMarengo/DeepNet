class_name HostDef
extends Resource
## A host system: grade, subsystems, tally sheet and node graph (rules sheet §4).

@export var display_name: String = ""
## Matches the NetMap gate's "host" (e.g. kessler_mori).
@export var id: StringName = &""
## Which HostTheme builds it: cathedral, clinic or junkyard.
@export var theme: StringName = &"cathedral"
@export_range(1, 5) var grade: int = 1
@export var gate: int = 4
@export var control: int = 4
@export var index: int = 4
@export var vault: int = 4
@export var relay: int = 4
## Sorted by `at`.
@export var tally_sheet: Array[TallyEvent] = []
## Each entry: {id: StringName, label: String, links: Array[StringName], kind: StringName}
@export var nodes: Array[Dictionary] = []
@export var entry_node: StringName = &"entry"


func security_dice() -> int:
	return grade + 3


## Extra IC rating for hosts that run nastier IC than their grade suggests.
@export var ic_bonus: int = 0


func ic_rating() -> int:
	return grade + 2 + ic_bonus


func subsystem(name: StringName) -> int:
	match name:
		&"gate": return gate
		&"control": return control
		&"index": return index
		&"vault": return vault
		&"relay": return relay
	push_error("Unknown subsystem %s" % name)
	return 0


func node_def(id: StringName) -> Dictionary:
	for n in nodes:
		if n.id == id:
			return n
	return {}


## Links are stored one way in data; this returns both directions.
func node_links(id: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for n in nodes:
		if n.id == id:
			for l in n.links:
				if not out.has(l):
					out.append(l)
		elif (n.links as Array).has(id) and not out.has(n.id):
			out.append(n.id)
	return out


## Shortest path from `from` to `to`, excluding `from`. Empty if unreachable or equal.
func path_between(from: StringName, to: StringName) -> Array[StringName]:
	if from == to:
		return []
	var prev := {from: &""}
	var queue: Array[StringName] = [from]
	while not queue.is_empty():
		var cur: StringName = queue.pop_front()
		for nxt in node_links(cur):
			if prev.has(nxt):
				continue
			prev[nxt] = cur
			if nxt == to:
				var path: Array[StringName] = [to]
				var back: StringName = cur
				while back != from:
					path.push_front(back)
					back = prev[back]
				return path
			queue.append(nxt)
	return []


## Where a host keeps its valuable files: the node called "vault", else the last node.
func vault_node() -> StringName:
	for n in nodes:
		if n.id == &"vault":
			return n.id
	return nodes[-1].id if nodes.size() > 0 else entry_node
