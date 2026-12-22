extends SceneTree
## Finds the way round buildings for every street whose straight line is
## blocked or too tight, measures how much room each stretch has to the
## sides, and writes both to data/net/streets.json.
## Run: godot --headless --path . -s tools/build_streets.gd

const CELL := 3.0
const WIDE := 4.8        # room for people walking up to 4 m off the centre line
const TIGHT := 1.0

var g
var space: PhysicsDirectSpaceState3D
var q := PhysicsShapeQueryParameters3D.new()
var _cache := {}


func _init() -> void:
	_go.call_deferred()


func _go() -> void:
	var out := {}
	g = load("res://scenes/grid/grid.tscn").instantiate()
	g.setup(null)
	root.add_child(g)
	g.set_physics_process(false)
	g.set_process(false)      # or it unloads the districts you aren't in
	await process_frame
	space = g.get_world_3d().direct_space_state
	q.exclude = [g.persona.get_rid()]
	for did in [&"core", &"sprawl", &"harbour", &"strip"]:
		g._ensure_district(did)
		for i in 4:
			await physics_frame
		_cache.clear()
		var s := StreetMap.create(g.map, did)
		for a in s.stops:
			for b in g.map.node(a).links:
				if String(a) < String(b) and s.stops.has(b):
					var w := _way(s.at(a), s.at(b), did)
					var all := [s.at(a)] + w + [s.at(b)]
					var room := []
					for i in all.size() - 1:
						room.append(_side_room(all[i], all[i + 1], i == 0, i == all.size() - 2))
					out["%s|%s" % [a, b]] = {"room": room, "via": w.map(func(p): return [snappedf(p.x, 0.1), 0, snappedf(p.z, 0.1)])}
	var f := FileAccess.open(StreetMap.DATA, FileAccess.WRITE)
	f.store_string("{\n" + ",\n".join(out.keys().map(func(k): return "\t\"%s\": %s" % [k, JSON.stringify(out[k])])) + "\n}\n")
	f.close()
	print("streets: ", out.size())
	quit()


## How far off the middle people can walk along this stretch, on either side.
func _side_room(a: Vector3, b: Vector3, from_stop: bool, to_stop: bool) -> float:
	var dir := (b - a).normalized()
	# At a stop itself people head for its middle, so the last metres don't count.
	if from_stop:
		a += dir * minf(8.0, a.distance_to(b) * 0.4)
	if to_stop:
		b -= dir * minf(8.0, a.distance_to(b) * 0.4)
	var ball := SphereShape3D.new()
	ball.radius = 0.5
	q.shape = ball
	var side := dir.cross(Vector3.UP)
	var room := 0.0
	for k in range(1, 9):
		for s in [-1.0, 1.0]:
			q.transform.origin = a + side * s * k * 0.5 + Vector3.UP
			q.motion = b - a
			if not space.intersect_shape(q, 1).is_empty() or space.cast_motion(q)[0] < 1.0:
				q.motion = Vector3.ZERO
				return room
		room = k * 0.5
	q.motion = Vector3.ZERO
	return room


## 2 roomy, 1 tight, 0 blocked.
func _room(p: Vector3) -> int:
	var k := Vector2i(roundi(p.x / CELL * 2), roundi(p.z / CELL * 2))
	if not _cache.has(k):
		var sh := CylinderShape3D.new()
		sh.height = 1.0
		sh.radius = WIDE
		q.shape = sh
		q.transform.origin = Vector3(p.x, 1.1, p.z)
		var r := 2
		if not space.intersect_shape(q, 1).is_empty():
			sh.radius = TIGHT
			r = 1 if space.intersect_shape(q, 1).is_empty() else 0
		_cache[k] = r
	return _cache[k]


func _open(a: Vector3, b: Vector3, ends: Array) -> bool:
	var n := ceili(a.distance_to(b) / 1.5)
	for i in n + 1:
		var p := a.lerp(b, float(i) / maxi(n, 1))
		var near_end: bool = ends.any(func(e): return p.distance_to(e) < 9.0)
		if _room(p) < (1 if near_end else 2):
			return false
	return true


func _way(a: Vector3, b: Vector3, did: StringName) -> Array:
	if _open(a, b, [a, b]):
		return []
	var d: Dictionary = g.map.district(did)
	var c: Vector3 = d.center
	var half := int(d.radius / CELL)
	var astar := AStarGrid2D.new()
	astar.region = Rect2i(-half, -half, half * 2 + 1, half * 2 + 1)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()
	for x in range(-half, half + 1):
		for z in range(-half, half + 1):
			var p := Vector3(c.x + x * CELL, 0, c.z + z * CELL)
			var room := _room(p) if Vector2(x, z).length() * CELL < d.radius - 8.0 else 0
			astar.set_point_solid(Vector2i(x, z), room == 0)
			if room == 1:
				astar.set_point_weight_scale(Vector2i(x, z), 8.0)
	var ca := Vector2i(roundi((a.x - c.x) / CELL), roundi((a.z - c.z) / CELL))
	var cb := Vector2i(roundi((b.x - c.x) / CELL), roundi((b.z - c.z) / CELL))
	astar.set_point_solid(ca, false)
	astar.set_point_solid(cb, false)
	var ids := astar.get_id_path(ca, cb)
	if ids.is_empty():
		push_error("no way from %s to %s" % [a, b])
		return []
	var pts := [a]
	for i in range(1, ids.size() - 1):
		pts.append(Vector3(c.x + ids[i].x * CELL, 0, c.z + ids[i].y * CELL))
	pts.append(b)
	# Pull it tight: keep only the corners.
	var out := []
	var i := 0
	while i < pts.size() - 1:
		var j := pts.size() - 1
		while j > i + 1 and not _open(pts[i], pts[j], [a, b]):
			j -= 1
		if j < pts.size() - 1:
			out.append(pts[j])
		i = j
	# Tight stretches come out as a point per cell: drop the ones on a straight line.
	var k := 1
	while k < out.size() - 1:
		var u: Vector3 = (out[k] - out[k - 1]).normalized()
		var v: Vector3 = (out[k + 1] - out[k]).normalized()
		if u.dot(v) > 0.9999:
			out.remove_at(k)
		else:
			k += 1
	return out
