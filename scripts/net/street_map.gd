class_name StreetMap
extends RefCounted
## Where people can walk in one district: the places they go (stops), the
## paths between them, doors, gate queues, gathering spots and the pads where
## they step onto a data stream. Built from the NetMap; no nodes, no graphics.
##
## data/net/streets.json holds, for every street ("a|b", ids in order), the
## waypoints round any buildings ("via") and how far off the middle people can
## walk on each stretch ("room"). tools/build_streets.gd writes it: run it
## again when a district's layout changes.

const DATA := "res://data/net/streets.json"
const QUEUE_GAP := 1.3
const QUEUE_START := 3.0        # the front of a queue stands this far from its gate
const GATHER_MIN := 4.0
const GATHER_MAX := 14.0
const RIDE_LENGTH := 150.0
const RAIL_STEP := 2.0

static var _streets := {}
static var _loaded := false

var map: NetMap
var district: StringName
## Ground-level places you can walk to in this district, and its gates.
var stops: Array[StringName] = []
## Places to stand where there is no street (the Dead Zone's broken tiles).
var perches: PackedVector3Array = []
var _paths := {}
var _rooms := {}
var _pads: Array[Dictionary] = []


static func create(p_map: NetMap, p_district: StringName) -> StreetMap:
	var s := StreetMap.new()
	s.map = p_map
	s.district = p_district
	for id in p_map.nodes_in(p_district):
		var n: Dictionary = p_map.node(id)
		if n.kind == &"shrine":
			continue
		# Gates float 2 m above the street; the Dead Zone's ruins are far higher.
		if n.pos.y < 0.5 or (n.kind == &"gate" and n.pos.y <= 2.5):
			s.stops.append(id)
	s._find_pads()
	return s


static func streets() -> Dictionary:
	if not _loaded:
		_loaded = true
		var data = JSON.parse_string(FileAccess.get_file_as_string(DATA))
		if data is Dictionary:
			_streets = data
	return _streets


func at(stop: StringName) -> Vector3:
	var p: Vector3 = map.node(stop).pos
	return Vector3(p.x, 0, p.z)


## Points at feet height from one stop to another, along the map's links.
func path(from: StringName, to: StringName) -> PackedVector3Array:
	if from == to or not stops.has(from) or not stops.has(to):
		return PackedVector3Array()
	var key := "%s>%s" % [from, to]
	if not _paths.has(key):
		_paths[key] = _find_path(from, to)
	return _paths[key]


## How far off the middle you can walk on each leg of path(from, to).
func path_room(from: StringName, to: StringName) -> PackedFloat32Array:
	path(from, to)
	return _rooms.get("%s>%s" % [from, to], PackedFloat32Array())


func _find_path(from: StringName, to: StringName) -> PackedVector3Array:
	var out := PackedVector3Array()
	var room := PackedFloat32Array()
	var hops := map.route(from, to)
	for h in hops:
		if not stops.has(h):
			return PackedVector3Array()
	for i in hops.size():
		if i > 0:
			var a := hops[i - 1]
			var b := hops[i]
			var flip := String(a) > String(b)
			var street: Dictionary = streets().get("%s|%s" % ([b, a] if flip else [a, b]), {})
			var via: Array = street.get("via", []).duplicate()
			var sides: Array = street.get("room", [0.0]).duplicate()
			if flip:
				via.reverse()
				sides.reverse()
			for p in via:
				out.append(Vector3(float(p[0]), 0, float(p[2])))
			for r in sides:
				room.append(float(r))
		out.append(at(hops[i]))
	_rooms["%s>%s" % [from, to]] = room
	return out


## Just outside a walk-in building's door, or Vector3.INF if there isn't one.
func door(stop: StringName) -> Vector3:
	if not stops.has(stop) or not InteriorScene.enterable(map.node(stop).kind):
		return Vector3.INF
	return at(stop) + Vector3(0, 0, -Grid.FACADE_FRONT + 0.4)


func is_gate(stop: StringName) -> bool:
	return map.node(stop).get("kind", &"") == &"gate"


## Which way a gate's queue stretches: toward the street it's reached by.
func queue_dir(gate: StringName) -> Vector3:
	for l in map.node(gate).links:
		if stops.has(l):
			return (path(gate, l)[1] - at(gate)).normalized()
	return Vector3.BACK


## Where the `index`th person in a gate's queue stands (0 is at the front).
func queue_spot(gate: StringName, index: int) -> Vector3:
	return at(gate) + queue_dir(gate) * (QUEUE_START + index * QUEUE_GAP)


## A spot to stand near a stop: in front of a building, never inside it, and
## to either side of a gate's queue.
func gather_spot(stop: StringName, dice: Dice) -> Vector3:
	var spot := Vector3.ZERO
	for tries in 8:
		var a := TAU * CityKit.rand(dice)
		if InteriorScene.enterable(map.node(stop).kind) or map.node(stop).kind == &"jobs":
			a = PI * (0.1 + 0.8 * CityKit.rand(dice))
		elif is_gate(stop):
			var q := queue_dir(stop)
			a = atan2(q.z, q.x) + deg_to_rad(lerpf(20.0, 75.0, CityKit.rand(dice))) * (1.0 if CityKit.rand(dice) < 0.5 else -1.0)
		spot = Vector3(cos(a), 0, sin(a)) * lerpf(GATHER_MIN, GATHER_MAX, CityKit.rand(dice))
		var post := obstacle(stop)
		if post == Vector3.INF or (at(stop) + spot).distance_to(post) > 2.0:
			break
	return at(stop) + spot


## Something solid people have to step round at a stop (the uplink mast on a
## plaza, the board at a gig stand), or Vector3.INF.
func obstacle(stop: StringName) -> Vector3:
	match map.node(stop).kind:
		&"plaza": return at(stop) + Vector3(9.5, 0, 0)
		&"jobs": return at(stop) + Vector3(0, 0, -2.5)
	return Vector3.INF


## Where people step onto the streams that leave this district:
## {stop, start, dir, rail: points every RAIL_STEP metres along the first 150 m}.
func pads() -> Array[Dictionary]:
	return _pads


func _find_pads() -> void:
	for spec in Grid.HIGHWAY_SPECS:
		if not spec.has("to"):
			continue
		var pts: Array = (spec.points as Array).duplicate()
		if spec.to == district:
			pts.reverse()
		elif district != &"core":
			continue
		var start := Vector3(pts[0].x, 0, pts[0].z)
		var stop: StringName = &""
		var best := INF
		for s in stops:
			if at(s).distance_to(start) < best and not is_gate(s):
				best = at(s).distance_to(start)
				stop = s
		if stop == &"":
			continue
		var curve := CityKit.curve_through(pts)
		var rail := PackedVector3Array()
		var d := 0.0
		while d <= RIDE_LENGTH:
			rail.append(curve.sample_baked(d))
			d += RAIL_STEP
		var dir: Vector3 = pts[1] - pts[0]
		dir.y = 0
		_pads.append({"stop": stop, "start": start, "dir": dir.normalized(), "rail": rail})
