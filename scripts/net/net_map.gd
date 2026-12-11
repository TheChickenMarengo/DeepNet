class_name NetMap
extends RefCounted
## The DeepNet as a graph: districts, and nodes (plazas, gates, public places,
## information nodes, chat hubs) joined by links. Links between districts are
## data highways. Drives both the 3D city and the map screen. Data lives in
## data/net/deepnet.json so the DeepNet can keep growing.

const DEFAULT_PATH := "res://data/net/deepnet.json"
const KINDS := [&"plaza", &"gate", &"jobs", &"info", &"chat", &"safehouse", &"market", &"broker", &"bazaar", &"shrine", &"arena", &"casino", &"arcade"]
const KIND_NAMES := {&"plaza": "Plaza", &"gate": "Host gate", &"jobs": "Gig board", &"info": "Message board",
	&"chat": "Chat lounge", &"safehouse": "Your server", &"market": "Market", &"broker": "Info broker", &"bazaar": "Goods market", &"shrine": "Shrine", &"arena": "Stream arena", &"casino": "Casino", &"arcade": "Arcade"}
## Host data by the id a gate names.
const HOSTS := {&"kessler_mori": "res://data/host_kessler_mori.tres", &"redline": "res://data/host_redline.tres",
	&"rustjaw": "res://data/host_rustjaw.tres",
	&"ruin_commons": "res://data/host_ruin_commons.tres", &"ruin_friendloop": "res://data/host_ruin_friendloop.tres",
	&"ruin_mutual": "res://data/host_ruin_mutual.tres",
	&"registry": "res://data/host_registry.tres", &"saint_heart": "res://data/host_saint_heart.tres"}

var start: StringName
var districts := {}   # id -> {id, label, center: Vector3, radius, color: Color, blurb}
var nodes := {}       # id -> {id, kind, district, pos: Vector3, label, links: Array[StringName], ...}


static func load_default() -> NetMap:
	return from_json_text(FileAccess.get_file_as_string(DEFAULT_PATH))


static func from_json_text(text: String) -> NetMap:
	var m := NetMap.new()
	var data = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		push_error("NetMap: bad JSON")
		return m
	m.start = StringName(data.get("start", ""))
	for id in data.get("districts", {}):
		var d: Dictionary = data.districts[id]
		m.districts[StringName(id)] = {
			"id": StringName(id), "label": String(d.get("label", id)), "center": _v3(d.get("center", [0, 0, 0])),
			"radius": float(d.get("radius", 300)), "color": Color(String(d.get("color", "#ffffff"))),
			"blurb": String(d.get("blurb", "")),
		}
	for n in data.get("nodes", []):
		var node: Dictionary = n.duplicate()
		node.id = StringName(n.id)
		node.kind = StringName(n.get("kind", "plaza"))
		node.district = StringName(n.get("district", ""))
		node.pos = _v3(n.get("pos", [0, 0, 0]))
		node.label = String(n.get("label", n.id))
		var links: Array[StringName] = []
		for l in n.get("links", []):
			links.append(StringName(l))
		node.links = links
		if n.has("landmark"):
			node.landmark = _v3(n.landmark)
		if n.has("color"):
			node.color = Color(String(n.color))
		if n.has("shape"):
			node.shape = StringName(n.shape)
		if n.has("host"):
			node.host = StringName(n.host)
		m.nodes[node.id] = node
	return m


static func _v3(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


func node(id: StringName) -> Dictionary:
	return nodes.get(id, {})


func district(id: StringName) -> Dictionary:
	return districts.get(id, {})


func neighbours(id: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	if nodes.has(id):
		out.assign(nodes[id].links)
	return out


## A link between nodes in different districts is a data highway.
func is_highway(a: StringName, b: StringName) -> bool:
	return nodes.has(a) and nodes.has(b) and nodes[a].district != nodes[b].district


## Every highway once, as [a, b] pairs.
func highways() -> Array:
	var out := []
	for id in nodes:
		for l in nodes[id].links:
			if String(id) < String(l) and is_highway(id, l):
				out.append([id, l])
	return out


func nodes_in(district_id: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for id in nodes:
		if nodes[id].district == district_id:
			out.append(id)
	return out


func nodes_of_kind(kind: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for id in nodes:
		if nodes[id].kind == kind:
			out.append(id)
	return out


## The district whose area contains `p` (flat distance), or &"" in between.
func district_at(p: Vector3) -> StringName:
	var best: StringName = &""
	var best_d := INF
	for id in districts:
		var d: Dictionary = districts[id]
		var dist := Vector2(p.x - d.center.x, p.z - d.center.z).length()
		if dist <= d.radius and dist < best_d:
			best = id
			best_d = dist
	return best


func nearest_node(p: Vector3, within := INF) -> StringName:
	var best: StringName = &""
	var best_d := within
	for id in nodes:
		var dist: float = p.distance_to(nodes[id].pos)
		if dist <= best_d:
			best = id
			best_d = dist
	return best


## Shortest route by hops, from and to included; empty if none.
func route(from: StringName, to: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	if not nodes.has(from) or not nodes.has(to):
		return out
	var prev := {from: &""}
	var queue: Array[StringName] = [from]
	while not queue.is_empty():
		var cur: StringName = queue.pop_front()
		if cur == to:
			break
		for l in nodes[cur].links:
			if not prev.has(l) and nodes.has(l):
				prev[l] = cur
				queue.append(l)
	if not prev.has(to):
		return out
	var cur2: StringName = to
	while cur2 != &"":
		out.push_front(cur2)
		cur2 = prev[cur2]
	return out


func host_def(node_id: StringName) -> HostDef:
	var n := node(node_id)
	if n.is_empty() or not n.has("host") or not HOSTS.has(n.host):
		return null
	return load(HOSTS[n.host])


## Empty when consistent; one message per problem.
func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if not nodes.has(start):
		errors.append("start node %s missing" % start)
	for id in nodes:
		var n: Dictionary = nodes[id]
		if not KINDS.has(n.kind):
			errors.append("%s: unknown kind %s" % [id, n.kind])
		if not districts.has(n.district):
			errors.append("%s: unknown district %s" % [id, n.district])
		for l in n.links:
			if not nodes.has(l):
				errors.append("%s links to missing %s" % [id, l])
			elif not nodes[l].links.has(id):
				errors.append("%s -> %s is one-way" % [id, l])
		if n.kind == &"gate" and not n.has("landmark"):
			errors.append("%s: gate without a landmark" % id)
	return errors
