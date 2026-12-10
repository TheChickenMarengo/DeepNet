class_name CityKit
extends RefCounted
## Shared builders for the DeepNet city: solid blocks, glowing materials,
## tubes along curves and neon signs. Everything is original geometry.

const TOWER := preload("res://shaders/tower_windows.gdshader")
const ADD := preload("res://shaders/additive.gdshader")


static func emissive(color: Color, energy := 3.0, alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color, alpha)
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


static func additive(c: Color, e: float, fade := 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = ADD
	m.set_shader_parameter("color", c)
	m.set_shader_parameter("energy", e)
	m.set_shader_parameter("fade_axis", fade)
	return m


static func tower_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = TOWER
	return m


static func dark(c := Color(0.02, 0.02, 0.025), metal := 0.6, rough := 0.35) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	return m


## A box you can stand on and run along.
static func solid(parent: Node, size: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.position = pos
	b.rotation = rot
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
	parent.add_child(b)
	return b


## A box that is only seen (distant skylines, trim).
static func prop(parent: Node, size: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	parent.add_child(mi)
	return mi


static func sign_label(parent: Node, text: String, pos: Vector3, color: Color, size := 200, vertical := false) -> Label3D:
	var l := Label3D.new()
	l.text = "\n".join(text.replace(" ", "").split("")) if vertical else text
	if vertical:
		l.line_spacing = -40
	l.font_size = size
	l.pixel_size = 0.025
	l.shaded = false
	l.double_sided = true
	l.modulate = color * 2.2
	l.position = pos
	parent.add_child(l)
	return l


static func curve_through(points: Array, interval := 1.0) -> Curve3D:
	var c := Curve3D.new()
	for i in points.size():
		var p: Vector3 = points[i]
		var tangent := Vector3.ZERO
		if i > 0 and i < points.size() - 1:
			tangent = ((points[i + 1] as Vector3) - (points[i - 1] as Vector3)) * 0.25
		c.add_point(p, -tangent, tangent)
	c.bake_interval = interval
	return c


static func tube(c: Curve3D, radius: float, mat: Material, sides := 8, step := 3.0) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var length := c.get_baked_length()
	var steps := maxi(int(length / step), 2)
	var rings: Array = []
	for i in steps + 1:
		var xf := c.sample_baked_with_rotation(length * i / steps)
		var ring: Array = []
		for s in sides:
			var a := TAU * s / sides
			ring.append(xf.origin + xf.basis.x * cos(a) * radius + xf.basis.y * sin(a) * radius)
		rings.append(ring)
	for i in steps:
		for s in sides:
			var a: Vector3 = rings[i][s]
			var b: Vector3 = rings[i][(s + 1) % sides]
			var cc: Vector3 = rings[i + 1][s]
			var d: Vector3 = rings[i + 1][(s + 1) % sides]
			for v in [a, cc, b, b, cc, d]:
				st.set_uv(Vector2(0, 0.6))
				st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	return mi


## A rideable rail with a glowing core and halo; joins the runner's rail group.
static func rail(parent: Node, points: Array, color: Color, radius := 0.35) -> Path3D:
	var c := curve_through(points)
	var path := Path3D.new()
	path.curve = c
	path.add_to_group(Runner.RAIL_GROUP)
	parent.add_child(path)
	parent.add_child(tube(c, radius, emissive(color, 5.0)))
	parent.add_child(tube(c, radius * 4.0, additive(color, 0.12)))
	return path


## A uniform 0..1 from the seeded dice (layout randomness must go through Dice).
static func rand(dice: Dice) -> float:
	var v := 0
	for i in 4:
		v = v * 6 + dice.d6() - 1
	return float(v) / 1295.0
