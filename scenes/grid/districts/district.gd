class_name District
extends Node3D
## One district of the DeepNet city, built when you come near and freed when
## you leave (Grid streams them). Children use coordinates local to the
## district's centre. Subclasses fill in `_build()`.

var id: StringName
var info: Dictionary          # the NetMap district entry
var map: NetMap
var dice: Dice
var signs: Array[Label3D] = []   # for flicker events
var rails: Array[Path3D] = []
## People you can walk up to and talk to (Grid wires up their areas).
var talkers: Array[Area3D] = []


func setup(p_map: NetMap, district_id: StringName, seed_value: int) -> District:
	map = p_map
	id = district_id
	info = map.district(district_id)
	dice = Dice.new(seed_value)
	name = "District_" + String(district_id)
	position = info.center
	return self


func build() -> void:
	_build()
	Decor.dress(self, _decor_trees(), _decor_posts(), _decor_koi())


## How much decor each district gets (subclasses override).
func _decor_trees() -> int:
	return 10


func _decor_posts() -> int:
	return 10


func _decor_koi() -> int:
	return 6


func _build() -> void:
	pass


## Where this district hides caches (local positions you can reach). Built
## districts fill this in during `_build()`.
var cache_points: Array[Vector3] = []


func cache_spots() -> Array[Vector3]:
	return cache_points


func r() -> float:
	return CityKit.rand(dice)


func to_local_pos(world: Vector3) -> Vector3:
	return world - info.center


## Keep space clear around this district's nodes, every gate's landmark and
## the highways, so streets and routes stay open. `p` is local.
func is_clear(p: Vector3, node_room := 24.0, landmark_room := 70.0) -> bool:
	var w: Vector3 = p + info.center
	for nid in map.nodes:
		var n: Dictionary = map.nodes[nid]
		if Vector2(w.x - n.pos.x, w.z - n.pos.z).length() < node_room:
			return false
		if n.has("landmark") and Vector2(w.x - n.landmark.x, w.z - n.landmark.z).length() < landmark_room:
			return false
		# Buildings you can enter stand behind their node.
		if InteriorScene.enterable(n.kind) and Vector2(w.x - n.pos.x, w.z - (n.pos.z - 13.0)).length() < 15.0 + node_room * 0.5:
			return false
	for seg in Grid.HIGHWAY_SPECS:
		var pts: Array = seg.points
		for i in pts.size() - 1:
			if _seg_dist(Vector2(w.x, w.z), Vector2(pts[i].x, pts[i].z), Vector2(pts[i + 1].x, pts[i + 1].z)) < 20.0:
				return false
	return true


static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
	return p.distance_to(a + ab * t)


func add_sign(text: String, pos: Vector3, color: Color, vertical := false, size := 200) -> Label3D:
	var l := CityKit.sign_label(self, text, pos, color, size, vertical)
	signs.append(l)
	# Hologram signs aren't all steady: some buzz, scroll, pulse or are half broken.
	var anim := absi((hash(text + str(pos)) * 2654435761) >> 13) % 6        # 0, 1: steady (hash mixed: string hashes run in order)
	l.set_meta("anim", anim)
	l.set_meta("text", l.text)
	l.set_meta("base", l.modulate)
	return l
