class_name CathedralKit
extends RefCounted
## Kessler-Mori's data cathedral, built to run through: solid floors, ramps
## and bridges between rooms, side galleries and pews in the nave, gothic rib
## vaults, glyph pillars and stained glass made of data. All geometry is
## generated here (no imported models).

const GOLD := Color(1.0, 0.75, 0.3)
const FLOOR_SHADER := preload("res://shaders/cathedral_floor.gdshader")
const STAINED := preload("res://shaders/stained_data.gdshader")
const PILLAR := preload("res://shaders/glyph_pillar.gdshader")
const ADD := preload("res://shaders/additive.gdshader")

## Room centres (floor level) and sizes (width x, height y, depth z).
const LAYOUT := {
	&"narthex": Vector3(0, 0, 0),
	&"nave": Vector3(0, 0, -50),
	&"chapel": Vector3(-40, 0, -53.5),
	&"choir": Vector3(42, 10, -53.5),
	&"crypt": Vector3(0, -14, -106),
}
const SIZE := {
	&"narthex": Vector3(20, 14, 20),
	&"nave": Vector3(24, 26, 56),
	&"chapel": Vector3(20, 16, 20),
	&"choir": Vector3(20, 12, 20),
	&"crypt": Vector3(24, 10, 24),
}
const GALLERY_HEIGHT := 6.0
const BAY := 7.0


static func environment() -> Environment:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.01, 0.008, 0.015)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.3, 0.22, 0.32)
	e.ambient_light_energy = 0.4
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.glow_enabled = true
	e.glow_intensity = 0.85
	e.glow_bloom = 0.1
	e.fog_enabled = true
	e.fog_light_color = Color(0.12, 0.08, 0.1)
	e.fog_density = 0.011
	return e


static func room_size(kind: StringName) -> Vector3:
	return SIZE.get(kind, Vector3(18, 14, 18))


static func _glow(c: Color, e: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = e
	return m


static func _stone() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.07, 0.06, 0.075)
	m.roughness = 0.75
	return m


## A solid box (mesh + collision) under `parent`, positioned in parent space.
static func solid(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> StaticBody3D:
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


static func build_room(kind: StringName, label: String) -> Node3D:
	var root := Node3D.new()
	var size := room_size(kind)
	var floor_mat := ShaderMaterial.new()
	floor_mat.shader = FLOOR_SHADER
	solid(root, Vector3(size.x, 1.0, size.z), Vector3(0, -0.5, 0), floor_mat)
	var stone := _stone()
	var pillar := ShaderMaterial.new()
	pillar.shader = PILLAR
	var gold := _glow(GOLD, 2.5)
	var hx := size.x * 0.5 - 1.0
	var hz := size.z * 0.5
	var spring := size.y * 0.6
	# Columns down both long sides, with transverse pointed ribs every bay.
	var bays := maxi(int(size.z / BAY), 1)
	for i in bays + 1:
		var z := hz - i * (size.z / bays)
		for side in [-1.0, 1.0]:
			var col := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.6
			cm.bottom_radius = 0.8
			cm.height = spring
			cm.radial_segments = 8
			col.mesh = cm
			col.position = Vector3(hx * side, spring * 0.5, z)
			col.material_override = pillar if i % 2 == 0 else stone
			root.add_child(col)
		root.add_child(arch_rib(Vector3(-hx, spring, z), Vector3(hx, spring, z), 0.45, stone))
		root.add_child(arch_rib(Vector3(-hx + 0.2, spring - 0.3, z), Vector3(hx - 0.2, spring - 0.3, z), 0.07, gold))
		if i < bays:
			var z2 := z - size.z / bays
			root.add_child(arch_rib(Vector3(-hx, spring, z), Vector3(hx, spring, z2), 0.25, stone))
			root.add_child(arch_rib(Vector3(hx, spring, z), Vector3(-hx, spring, z2), 0.25, stone))
			# Lancet windows of data glass behind the arcade.
			for side in [-1.0, 1.0]:
				var win := MeshInstance3D.new()
				var q := QuadMesh.new()
				q.size = Vector2(2.0, spring * 0.55)
				win.mesh = q
				win.position = Vector3((hx + 1.4) * side, spring * 0.55, (z + z2) * 0.5)
				win.rotation_degrees.y = -90.0 * side
				var m := ShaderMaterial.new()
				m.shader = STAINED
				m.set_shader_parameter("energy", 1.3)
				win.material_override = m
				root.add_child(win)
	match kind:
		&"nave":
			_nave_extras(root, size, stone, gold)
		&"crypt":
			var l := OmniLight3D.new()
			l.position = Vector3(0, 5, 0)
			l.light_color = Color(0.4, 1.0, 0.55)
			l.light_energy = 3.0
			l.omni_range = 22.0
			root.add_child(l)
		&"choir":
			# Loft rails, open in the middle where the bridge from the nave lands.
			var run_len := (size.z - 4.0) * 0.5 - 4.0
			for side in [-1.0, 1.0]:
				for end_z in [-1.0, 1.0]:
					solid(root, Vector3(0.4, 1.1, run_len), Vector3(hx * side, 0.55, end_z * (4.0 + run_len * 0.5)), gold)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, spring * 0.8, 0)
	lamp.light_color = Color(1.0, 0.68, 0.32)
	lamp.light_energy = 2.2
	lamp.omni_range = maxf(size.x, size.z) * 0.8
	root.add_child(lamp)
	_dust(root, size)
	var title := Label3D.new()
	title.text = label
	title.font_size = 96
	title.pixel_size = 0.02
	title.shaded = false
	title.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	title.modulate = GOLD * 1.6
	title.position = Vector3(0, spring * 0.75, 0)
	root.add_child(title)
	return root


static func _nave_extras(root: Node3D, size: Vector3, stone: Material, gold: Material) -> void:
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	var gallery_len := size.z - 14.0
	var gz := -hz + gallery_len * 0.5 + 2.0     # galleries run to the far end
	for side in [-1.0, 1.0]:
		var gx: float = (hx - 1.8) * side
		# Raised side gallery, its gold edge, and a ramp up at the near end.
		solid(root, Vector3(3.2, 0.5, gallery_len), Vector3(gx, GALLERY_HEIGHT, gz), stone)
		var edge := MeshInstance3D.new()
		var em := BoxMesh.new()
		em.size = Vector3(0.1, 0.1, gallery_len)
		edge.mesh = em
		edge.position = Vector3(gx - 1.6 * side, GALLERY_HEIGHT + 0.3, gz)
		edge.material_override = gold
		root.add_child(edge)
		var ramp_len := 12.0
		var pitch := atan2(GALLERY_HEIGHT, ramp_len)
		var near_end := gz + gallery_len * 0.5
		var ramp_center := Vector3(gx, GALLERY_HEIGHT * 0.5, near_end + ramp_len * 0.5 - 0.3)
		solid(root, Vector3(3.2, 0.4, sqrt(ramp_len * ramp_len + GALLERY_HEIGHT * GALLERY_HEIGHT)), ramp_center, stone, Vector3(pitch, 0, 0))
	# Pews to vault over, either side of the aisle.
	for row in 5:
		for side in [-1.0, 1.0]:
			solid(root, Vector3(5.0, 1.0, 0.8), Vector3(4.2 * side, 0.5, hz - 8.0 - row * 4.0), stone)
	# The great data window over the far end.
	var win := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(12, 18)
	win.mesh = q
	win.position = Vector3(0, 14, -hz - 0.5)
	var m := ShaderMaterial.new()
	m.shader = STAINED
	win.material_override = m
	root.add_child(win)
	var rose := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 4.4
	tm.outer_radius = 4.9
	tm.rings = 48
	rose.mesh = tm
	rose.rotation_degrees.x = 90
	rose.position = Vector3(0, 19, -hz - 0.3)
	rose.material_override = _glow(GOLD, 3.0)
	root.add_child(rose)
	for i in 3:
		var beam := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.5
		cm.bottom_radius = 1.6
		cm.height = 20.0
		beam.mesh = cm
		beam.position = Vector3(-3.0 if i % 2 == 0 else 3.0, 9, hz - 12.0 - i * 14.0)
		beam.rotation_degrees = Vector3(0, 0, -22.0 if i % 2 == 0 else 22.0)
		var bm := ShaderMaterial.new()
		bm.shader = ADD
		bm.set_shader_parameter("color", Color(1.0, 0.75, 0.35))
		bm.set_shader_parameter("energy", 0.07)
		bm.set_shader_parameter("fade_axis", 0.0)
		beam.material_override = bm
		root.add_child(beam)


static func _dust(root: Node3D, size: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.amount = 120 if not OS.has_feature("web") else 50
	p.lifetime = 8.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = size * Vector3(0.4, 0.3, 0.4)
	p.position = Vector3(0, size.y * 0.35, 0)
	p.gravity = Vector3(0, -0.05, 0)
	p.initial_velocity_min = 0.05
	p.initial_velocity_max = 0.2
	p.spread = 180.0
	var s := SphereMesh.new()
	s.radius = 0.025
	s.height = 0.05
	s.material = _glow(Color(1.0, 0.8, 0.45), 3.0)
	p.mesh = s
	root.add_child(p)


## How far from a room's centre to its edge, heading along flat `dir`.
static func _edge_distance(dir: Vector3, size: Vector3) -> float:
	var tx := size.x * 0.5 / absf(dir.x) if absf(dir.x) > 0.001 else INF
	var tz := size.z * 0.5 / absf(dir.z) if absf(dir.z) > 0.001 else INF
	return minf(tx, tz)


## A walkable bridge or ramp between two rooms, edge to edge, on the floors.
static func build_passage(a_center: Vector3, a_size: Vector3, b_center: Vector3, b_size: Vector3) -> Node3D:
	var root := Node3D.new()
	var flat := Vector3(b_center.x - a_center.x, 0, b_center.z - a_center.z)
	var dir := flat.normalized()
	# Edge to edge: the higher end meets its floor flush at the room's edge (no
	# lip), the lower end sinks a little into its floor (no gap).
	var start := a_center + dir * _edge_distance(dir, a_size)
	var end := b_center - dir * _edge_distance(dir, b_size)
	var along := (end - start).normalized()
	if start.y <= end.y:
		start -= along * 0.6
	if end.y <= start.y:
		end += along * 0.6
	var span := end - start
	var length := span.length()
	var yaw := atan2(dir.x, dir.z)
	var pitch := -asin(clampf(span.y / maxf(length, 0.01), -1.0, 1.0))
	var mid := (start + end) * 0.5 - Vector3(0, 0.25, 0)
	var stone := _stone()
	var b := solid(root, Vector3(6.0, 0.5, length), mid, stone)
	b.rotation = Vector3(pitch, yaw, 0)
	var gold := _glow(GOLD, 3.0)
	for side in [-1.0, 1.0]:
		var rail := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(0.08, 0.08, length)
		rail.mesh = rm
		rail.position = Vector3(3.0 * side, 0.3, 0)
		rail.material_override = gold
		b.add_child(rail)
	return root


static func build_data_store() -> Node3D:
	var root := Node3D.new()
	var box := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.6, 1.3, 1.1)
	box.mesh = bm
	box.position.y = 0.65
	box.material_override = _glow(GOLD, 2.5)
	root.add_child(box)
	var roof := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(1.8, 0.7, 1.2)
	roof.mesh = pm
	roof.position.y = 1.65
	roof.material_override = _glow(GOLD, 3.5)
	root.add_child(roof)
	var l := OmniLight3D.new()
	l.position.y = 2.0
	l.light_color = GOLD
	l.light_energy = 2.5
	l.omni_range = 8.0
	root.add_child(l)
	return root


## A pointed (equilateral) gothic arch swept with a square profile, from a to b.
static func arch_rib(a: Vector3, b: Vector3, thick: float, mat: Material) -> MeshInstance3D:
	var span := a.distance_to(b)
	var r := span
	var pts: Array[Vector3] = []
	var dir := (b - a).normalized()
	var steps := 12
	for i in steps + 1:
		var ang := deg_to_rad(180.0 - 60.0 * float(i) / steps)
		pts.append(a + dir * (r * cos(ang) + span) + Vector3.UP * (r * sin(ang)))
	for i in range(steps - 1, -1, -1):
		var p: Vector3 = pts[i]
		var along := (p - a).dot(dir)
		pts.append(a + dir * (span - along) + Vector3.UP * (p.y - a.y))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side := dir.cross(Vector3.UP).normalized()
	for i in pts.size() - 1:
		var p0 := pts[i]
		var p1 := pts[i + 1]
		var nrm := (p1 - p0).normalized().cross(side).normalized()
		var c0 := [p0 + side * thick + nrm * thick, p0 - side * thick + nrm * thick, p0 - side * thick - nrm * thick, p0 + side * thick - nrm * thick]
		var c1 := [p1 + side * thick + nrm * thick, p1 - side * thick + nrm * thick, p1 - side * thick - nrm * thick, p1 + side * thick - nrm * thick]
		for k in 4:
			var k2 := (k + 1) % 4
			for v in [c0[k], c1[k], c0[k2], c0[k2], c1[k], c1[k2]]:
				st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	return mi
