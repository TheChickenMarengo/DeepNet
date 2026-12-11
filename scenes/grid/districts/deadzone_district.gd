class_name DeadZoneDistrict
extends District
## Dead Zone: abandoned grid floating over the void. No ground: chains of
## broken tiles you jump between lead from the Last Stable Node to the far
## nodes. Gaps are 2.5–4.5 m and rises at most 1.2 m, so a running jump
## always makes it; a fall drops you back at the last safe spot.

const MAX_GAP := 4.5
const MIN_GAP := 2.5
const MAX_RISE := 1.2

var tiles: Array[StaticBody3D] = []


func _build() -> void:
	var slab := CityKit.dark(Color(0.03, 0.04, 0.035), 0.3, 0.6)
	var edge := CityKit.emissive(info.color, 2.2)
	var dim := CityKit.emissive((info.color as Color).darkened(0.5), 1.0)
	var landing := _landing_node()
	# The Last Stable Node: one big intact slab.
	var lp := to_local_pos(map.node(landing).pos)
	_tile(lp + Vector3(0, 0, -5), Vector2(40, 40), slab, edge)
	for nid in map.nodes_in(id):
		if nid == landing:
			continue
		var target := to_local_pos(map.node(nid).pos)
		var gate: bool = map.node(nid).kind == &"gate"
		if gate:
			target.y -= 2.0      # gates float 2 m above their floor, as in the city
		var first := tiles.size()
		_chain(lp + Vector3(0, 0, -25), target, slab, edge)
		_side_cache(tiles.slice(first), slab, edge)
		# A platform to stand on at the node; gates get room for where travel puts you.
		_tile(target + (Vector3(0, 0, 4) if gate else Vector3.ZERO), Vector2(24, 26) if gate else Vector2(16, 16), slab, edge)
	_debris(dim)
	_pylons(edge)
	loiterers(map.node(landing).pos + Vector3(0, 0, -8), 2)
	LoreScenery.wire_saint(self, Vector3(0, 45, -1060))


func _landing_node() -> StringName:
	for nid in map.nodes_in(id):
		if map.node(nid).kind == &"plaza":
			return nid
	return map.nodes_in(id)[0]


## Tiles from `a` to `b`, always jumpable, wandering a little.
func _chain(a: Vector3, b: Vector3, slab: Material, edge: Material) -> void:
	var cur := a
	var cur_half := 4.0
	var guard := 0
	while Vector2(b.x - cur.x, b.z - cur.z).length() > cur_half + 8.0 + MAX_GAP and guard < 200:
		guard += 1
		var to := Vector3(b.x - cur.x, 0, b.z - cur.z).normalized()
		to = to.rotated(Vector3.UP, (r() - 0.5) * 0.9)
		var size := 5.0 + r() * 5.0
		var gap := MIN_GAP + r() * (MAX_GAP - MIN_GAP)
		var step := cur_half + gap + size * 0.5
		var nxt := cur + to * step
		nxt.y = cur.y + clampf(b.y - cur.y, -MAX_RISE * 2.0, MAX_RISE) * (0.6 + r() * 0.4)
		_tile(nxt, Vector2(size, size), slab, edge, (r() - 0.5) * 0.3)
		cur = nxt
		cur_half = size * 0.5
	# Ramp up to the target's height if the chain arrived low.
	while b.y - cur.y > MAX_RISE and guard < 260:
		guard += 1
		var to2 := Vector3(b.x - cur.x, 0, b.z - cur.z).normalized()
		var nxt2 := cur + to2.rotated(Vector3.UP, PI * 0.5 * (1 if guard % 2 == 0 else -1)) * (cur_half + MIN_GAP + 3.0)
		nxt2.y = cur.y + MAX_RISE
		_tile(nxt2, Vector2(6, 6), slab, edge)
		cur = nxt2
		cur_half = 3.0


## A small platform off the side of a chain, a running jump away, with a cache.
func _side_cache(chain: Array, slab: Material, edge: Material) -> void:
	if chain.size() < 6:
		return
	var a: StaticBody3D = chain[chain.size() / 2]
	var b: StaticBody3D = chain[chain.size() / 2 + 1]
	var along := (b.position - a.position)
	along.y = 0
	var side := along.normalized().cross(Vector3.UP)
	var p := a.position + Vector3(0, 0.5, 0) + side * (5.0 + MIN_GAP + 1.0) + Vector3(0, 0.8, 0)
	_tile(p, Vector2(4, 4), slab, edge)
	cache_points.append(p + Vector3(0, 1.2, 0))


func _tile(c: Vector3, size: Vector2, slab: Material, edge: Material, yaw := 0.0) -> StaticBody3D:
	var t := CityKit.solid(self, Vector3(size.x, 1.0, size.y), c + Vector3(0, -0.5, 0), slab, Vector3(0, yaw, 0))
	for s in [-1.0, 1.0]:
		var e1 := CityKit.prop(t, Vector3(size.x, 0.12, 0.12), Vector3(0, 0.5, size.y * 0.5 * s), edge)
		var e2 := CityKit.prop(t, Vector3(0.12, 0.12, size.y), Vector3(size.x * 0.5 * s, 0.5, 0), edge)
		e1.name = "Edge"
		e2.name = "Edge"
	# Broken grid underneath: a few dangling shards.
	for k in int(r() * 3.0):
		CityKit.prop(t, Vector3(0.6 + r(), 2.0 + r() * 4.0, 0.6 + r()), Vector3((r() - 0.5) * size.x * 0.7, -2.5 - r() * 2.0, (r() - 0.5) * size.y * 0.7), slab,
			Vector3(r() - 0.5, 0, r() - 0.5))
	tiles.append(t)
	return t


## Drifting shards far below and around, for depth.
func _debris(dim: Material) -> void:
	for k in (40 if OS.has_feature("web") else 90):
		var a := r() * TAU
		var d := 30.0 + r() * (info.radius as float)
		var p := Vector3(cos(a) * d, -20.0 - r() * 120.0, sin(a) * d)
		var s := 2.0 + r() * 10.0
		CityKit.prop(self, Vector3(s, s * 0.15, s * (0.5 + r())), p, dim, Vector3(r(), r() * TAU, r()))


## Dead pylons of the old grid, still sparking.
func _pylons(edge: Material) -> void:
	var metal := CityKit.dark(Color(0.05, 0.05, 0.05), 0.8, 0.3)
	for k in 10:
		var a := r() * TAU
		var p := Vector3(cos(a), 0, sin(a)) * (60.0 + r() * 250.0)
		if not is_clear(p, 30.0):
			continue
		var h := 40.0 + r() * 60.0
		CityKit.prop(self, Vector3(2.0, h, 2.0), p + Vector3(0, -h * 0.5 + 20.0, 0), metal, Vector3(r() * 0.3, 0, r() * 0.3))
		CityKit.prop(self, Vector3(8.0, 0.3, 0.3), p + Vector3(0, 18.0, 0), edge, Vector3(0, r() * TAU, 0.4))


## The Dead Zone gets no city dressing: only broken things live here.
func _decor_trees() -> int:
	return 0


func _decor_posts() -> int:
	return 0


func _decor_koi() -> int:
	return 4
