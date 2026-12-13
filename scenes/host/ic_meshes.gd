class_name ICMeshes
extends RefCounted
## Smooth procedural shapes for the IC, cached so every copy shares them:
##   tube: a tapering, optionally curving limb (UV.y runs root 0 -> tip 1,
##         which the skin and energy shaders use to sway it);
##   lathe: a profile spun round the Y axis (hoods, carapaces, skulls, spikes);
##   sickle: a curved crescent blade, sharp at both ends.

static var _cache := {}


static func _key(parts: Array) -> String:
	return ",".join(parts.map(func(v): return str(v)))


## A limb hanging down local -Y, `length` long, radius r0 at the root to r1 at
## the tip. `bend` curls it toward +X (in metres at the tip) like a claw.
static func tube(length: float, r0: float, r1: float, bend := 0.0, sides := 8, segs := 14) -> ArrayMesh:
	var k := _key(["tube", length, r0, r1, bend, sides, segs])
	if _cache.has(k):
		return _cache[k]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array = []
	for i in segs + 1:
		var t := float(i) / segs
		var r := lerpf(r0, r1, pow(t, 0.8))
		var centre := Vector3(bend * t * t, -length * t, 0)
		var ring := []
		for j in sides + 1:
			var a := TAU * j / sides
			ring.append([centre + Vector3(cos(a) * r, 0, sin(a) * r), Vector2(float(j) / sides, t), Vector3(cos(a), 0, sin(a))])
		rings.append(ring)
	for i in segs:
		for j in sides:
			var a: Array = rings[i][j]
			var b: Array = rings[i][j + 1]
			var c: Array = rings[i + 1][j]
			var d: Array = rings[i + 1][j + 1]
			for v in [a, c, b, b, c, d]:
				st.set_normal(v[2])
				st.set_uv(v[1])
				st.add_vertex(v[0])
	var m := st.commit()
	_cache[k] = m
	return m


## A tube along a circular arc in the XY plane (centre at the origin), from
## angle a0 to a1 (radians, 0 = +X): ribs, horns, curling tails.
static func arc_tube(radius: float, a0: float, a1: float, r0: float, r1: float, sides := 8, segs := 20) -> ArrayMesh:
	var k := _key(["arc", radius, a0, a1, r0, r1, sides, segs])
	if _cache.has(k):
		return _cache[k]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array = []
	for i in segs + 1:
		var t := float(i) / segs
		var a := lerpf(a0, a1, t)
		var centre := Vector3(cos(a), sin(a), 0) * radius
		var out := Vector3(cos(a), sin(a), 0)       # away from the arc's centre
		var side := Vector3(0, 0, 1)
		var r := lerpf(r0, r1, t) * (1.0 + 0.25 * sin(PI * t))
		var ring := []
		for j in sides + 1:
			var b := TAU * j / sides
			var nrm := out * cos(b) + side * sin(b)
			ring.append([centre + nrm * r, Vector2(float(j) / sides, t), nrm])
		rings.append(ring)
	for i in segs:
		for j in sides:
			var a: Array = rings[i][j]
			var b: Array = rings[i][j + 1]
			var c: Array = rings[i + 1][j]
			var d: Array = rings[i + 1][j + 1]
			for v in [a, b, c, b, d, c]:
				st.set_normal(v[2])
				st.set_uv(v[1])
				st.add_vertex(v[0])
	var m := st.commit()
	_cache[k] = m
	return m


## A profile of [radius, height] points spun round Y. UV.y follows the profile.
static func lathe(profile: PackedVector2Array, sides := 16) -> ArrayMesh:
	var k := _key(["lathe", profile, sides])
	if _cache.has(k):
		return _cache[k]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := profile.size()
	for i in n - 1:
		for j in sides:
			var a0 := TAU * j / sides
			var a1 := TAU * (j + 1) / sides
			var p := [profile[i], profile[i + 1]]
			var quad := []
			for pr in [[p[0], a0, i], [p[1], a0, i + 1], [p[0], a1, i], [p[1], a1, i + 1]]:
				var v: Vector2 = pr[0]
				var ang: float = pr[1]
				quad.append([Vector3(cos(ang) * v.x, v.y, sin(ang) * v.x), Vector2(ang / TAU, float(pr[2]) / (n - 1))])
			for v in [quad[0], quad[2], quad[1], quad[1], quad[2], quad[3]]:
				st.set_uv(v[1])
				st.add_vertex(v[0])
	st.generate_normals()
	var m := st.commit()
	_cache[k] = m
	return m


## A crescent blade in the XY plane: an arc of `radius`, `arc` radians long,
## `width` at its widest and `thick` through, tapering to points at both ends.
static func sickle(radius: float, arc: float, width: float, thick := 0.03, segs := 18) -> ArrayMesh:
	var k := _key(["sickle", radius, arc, width, thick, segs])
	if _cache.has(k):
		return _cache[k]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outer := []
	var inner := []
	for i in segs + 1:
		var t := float(i) / segs
		var a := -arc * 0.5 + arc * t
		var w := width * sin(PI * t) * (0.6 + 0.4 * (1.0 - t))
		outer.append(Vector2(cos(a), sin(a)) * radius)
		inner.append(Vector2(cos(a), sin(a)) * (radius - w))
	var half := thick * 0.5
	for i in segs:
		var o0: Vector2 = outer[i]
		var o1: Vector2 = outer[i + 1]
		var i0: Vector2 = inner[i]
		var i1: Vector2 = inner[i + 1]
		var t0 := float(i) / segs
		var t1 := float(i + 1) / segs
		# The spine is thick; the cutting edge (outer) is a sharp line.
		for side in [-1.0, 1.0]:
			var tri := [[Vector3(i0.x, i0.y, half * side), t0], [Vector3(o0.x, o0.y, 0), t0], [Vector3(i1.x, i1.y, half * side), t1],
				[Vector3(i1.x, i1.y, half * side), t1], [Vector3(o0.x, o0.y, 0), t0], [Vector3(o1.x, o1.y, 0), t1]]
			if side < 0:
				tri = [tri[0], tri[2], tri[1], tri[3], tri[5], tri[4]]
			for v in tri:
				st.set_uv(Vector2(0.5, v[1]))
				st.add_vertex(v[0])
		for v in [[Vector3(i0.x, i0.y, half), t0], [Vector3(i1.x, i1.y, half), t1], [Vector3(i0.x, i0.y, -half), t0],
				[Vector3(i0.x, i0.y, -half), t0], [Vector3(i1.x, i1.y, half), t1], [Vector3(i1.x, i1.y, -half), t1]]:
			st.set_uv(Vector2(0.0, v[1]))
			st.add_vertex(v[0])
	st.generate_normals()
	var m := st.commit()
	_cache[k] = m
	return m


static func quad(size: float) -> QuadMesh:
	var k := _key(["quad", size])
	if not _cache.has(k):
		var q := QuadMesh.new()
		q.size = Vector2(size, size)
		_cache[k] = q
	return _cache[k]


static func sphere(r: float, segs := 24) -> SphereMesh:
	var k := _key(["sphere", r, segs])
	if not _cache.has(k):
		var s := SphereMesh.new()
		s.radius = r
		s.height = r * 2.0
		s.radial_segments = segs
		s.rings = segs / 2
		_cache[k] = s
	return _cache[k]
