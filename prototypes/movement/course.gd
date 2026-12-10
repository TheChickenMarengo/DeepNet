class_name MovementCourse
extends Node3D
## Prototype: a rooftop run over the grid city that uses every move and
## movement program. The lane runs along -Z at x = 0.

const TOWER := preload("res://prototypes/lookdev/tower_windows.gdshader")
const ADD := preload("res://prototypes/lookdev/additive.gdshader")

var watcher_pos := Vector3(3, 56, -308)
var _edge_cyan: StandardMaterial3D
var _edge_gold: StandardMaterial3D
var _top: StandardMaterial3D
var _side: ShaderMaterial
var _watcher: Node3D
var _ring: MeshInstance3D
var _t := 0.0


func _ready() -> void:
	add_child(LookdevCity.new())
	_edge_cyan = _glow(Color(0.25, 0.95, 1.0), 4.0)
	_edge_gold = _glow(Color(1.0, 0.75, 0.3), 4.0)
	_top = StandardMaterial3D.new()
	_top.albedo_color = Color(0.03, 0.03, 0.04)
	_top.roughness = 0.2
	_top.metallic = 0.5
	_side = ShaderMaterial.new()
	_side.shader = TOWER
	# Roofs: [z_start, z_end, top_y, width]
	for r in [[2, -30, 20, 10], [-38, -60, 20, 10], [-70, -90, 21, 10], [-111, -142, 22, 12],
			[-226, -268, 38, 14], [-272, -312, 50, 12], [-318, -345, 57, 12]]:
		_roof(r[0], r[1], r[2], r[3])
	_solid(Vector3(8, 1.0, 0.6), Vector3(0, 20.5, -15), _edge_gold)                    # vault barrier
	_solid(Vector3(1, 22, 36), Vector3(3.5, 25, -106), _side, true)                    # the run wall
	_edge(Vector3(0.12, 0.12, 36), Vector3(3.0, 30, -106), _edge_cyan)
	_edge(Vector3(0.12, 0.12, 36), Vector3(3.0, 20, -106), _edge_cyan)
	_rail([Vector3(0, 24.6, -141), Vector3(0, 29, -168), Vector3(0, 36, -200), Vector3(0, 41.5, -230)])
	_anchor(Vector3(0, 51, -272))
	_laser(Vector3(0, 54, -292))
	_make_watcher()


func _glow(c: Color, e: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = e
	return m


func _solid(size: Vector3, pos: Vector3, mat: Material, collide := true) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.position = pos
	if collide:
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		cs.shape = box
		b.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	b.add_child(mi)
	add_child(b)
	return b


func _edge(size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	add_child(mi)


## A building whose roof top is at `top`, running from z0 to z1.
func _roof(z0: float, z1: float, top: float, width: float) -> void:
	var length := absf(z1 - z0)
	var zc := (z0 + z1) * 0.5
	_solid(Vector3(width, top, length), Vector3(0, top * 0.5, zc), _side)
	_solid(Vector3(width, 0.2, length), Vector3(0, top - 0.1, zc), _top)
	for x in [-width * 0.5, width * 0.5]:
		_edge(Vector3(0.12, 0.12, length), Vector3(x, top + 0.02, zc), _edge_cyan)
	for z in [z0, z1]:
		_edge(Vector3(width, 0.12, 0.12), Vector3(0, top + 0.02, z), _edge_cyan)


func _rail(points: Array) -> void:
	var path := Path3D.new()
	var c := Curve3D.new()
	for i in points.size():
		var p: Vector3 = points[i]
		var tangent := Vector3.ZERO
		if i > 0 and i < points.size() - 1:
			tangent = ((points[i + 1] as Vector3) - (points[i - 1] as Vector3)) * 0.25
		c.add_point(p, -tangent, tangent)
	path.curve = c
	path.add_to_group(Runner.RAIL_GROUP)
	add_child(path)
	# Draw it as a glowing tube of data.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var length := c.get_baked_length()
	var steps := int(length / 1.5)
	var sides := 8
	var rings := []
	for i in steps + 1:
		var xf := c.sample_baked_with_rotation(length * i / steps)
		var ring := []
		for s in sides:
			var a := TAU * s / sides
			ring.append(xf.origin + xf.basis.x * cos(a) * 0.25 + xf.basis.y * sin(a) * 0.25)
		rings.append(ring)
	for i in steps:
		for s in sides:
			var a: Vector3 = rings[i][s]
			var b: Vector3 = rings[i][(s + 1) % sides]
			var cc: Vector3 = rings[i + 1][s]
			var d: Vector3 = rings[i + 1][(s + 1) % sides]
			for v in [a, cc, b, b, cc, d]:
				st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _glow(Color(0.4, 1.0, 0.5), 5.0)
	add_child(mi)


func _anchor(pos: Vector3) -> void:
	var a := Marker3D.new()
	a.add_to_group(Runner.ANCHOR_GROUP)
	a.position = pos
	add_child(a)
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.5
	tm.outer_radius = 0.7
	mi.mesh = tm
	mi.rotation_degrees.x = 90
	mi.material_override = _edge_gold
	a.add_child(mi)


func _laser(pos: Vector3) -> void:
	var m := ShaderMaterial.new()
	m.shader = ADD
	m.set_shader_parameter("color", Color(1.0, 0.15, 0.3))
	m.set_shader_parameter("energy", 0.6)
	m.set_shader_parameter("fade_axis", 0.0)
	_solid(Vector3(12, 8, 0.3), pos, m)
	for y in [-3.5, -1.5, 0.5, 2.5]:
		_edge(Vector3(12, 0.06, 0.06), pos + Vector3(0, y, 0), _glow(Color(1.0, 0.15, 0.3), 6.0))


func _make_watcher() -> void:
	_watcher = Node3D.new()
	_watcher.position = watcher_pos
	add_child(_watcher)
	var eye := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.6
	sm.height = 1.2
	eye.mesh = sm
	eye.material_override = _glow(Color(1.0, 0.9, 0.75), 1.2)
	_watcher.add_child(eye)
	var iris := MeshInstance3D.new()
	var s2 := SphereMesh.new()
	s2.radius = 0.25
	s2.height = 0.5
	iris.mesh = s2
	iris.position = Vector3(-0.2, -0.1, 0.5)
	iris.material_override = _glow(Color(1.0, 0.1, 0.2), 6.0)
	_watcher.add_child(iris)
	_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.97
	tm.outer_radius = 1.0
	tm.rings = 64
	_ring.mesh = tm
	_ring.material_override = _glow(Color(1.0, 0.2, 0.3), 3.0)
	_ring.position = Vector3(0, -5.5, 0)
	_watcher.add_child(_ring)


## The red ring on the roof shows the Watcher's hearing radius (it doubles when you're loud).
func set_detection_radius(r: float) -> void:
	if _ring:
		_ring.scale = _ring.scale.lerp(Vector3(r, 1, r), 0.25)


func _process(delta: float) -> void:
	_t += delta
	if _watcher:
		_watcher.position.y = watcher_pos.y + sin(_t * 1.5) * 0.3
		_watcher.rotation.y = sin(_t * 0.8) * 0.8 + PI
