class_name LookdevNave
extends Node3D
## Look-test only: Kessler-Mori's nave as a data cathedral.
## The nave runs from z = 0 (entrance) to z = -LENGTH (the data window).

const STAINED := preload("res://prototypes/lookdev/stained_data.gdshader")
const PILLAR := preload("res://prototypes/lookdev/glyph_pillar.gdshader")
const FLOOR := preload("res://prototypes/lookdev/nave_floor.gdshader")
const ADD := preload("res://prototypes/lookdev/additive.gdshader")
const LENGTH := 70.0
const HALF := 8.0          # columns stand at x = ±HALF
const SPRING := 15.0       # where the vault springs from the columns
const BAY := 7.0

var watcher: Node3D
var _eye: Node3D
var _cone: Node3D
var _t := 0.0


func _ready() -> void:
	_environment()
	_floor()
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.07, 0.06, 0.075)
	stone.roughness = 0.75
	var gold := _glow(Color(1.0, 0.72, 0.28), 2.5)
	var pillar := ShaderMaterial.new()
	pillar.shader = PILLAR
	var bays := int(LENGTH / BAY)
	for i in bays + 1:
		var z := -i * BAY
		for side in [-1.0, 1.0]:
			var col := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.7
			cm.bottom_radius = 0.9
			cm.height = SPRING
			cm.radial_segments = 8
			col.mesh = cm
			col.position = Vector3(HALF * side, SPRING * 0.5, z)
			col.material_override = pillar if i % 2 == 0 else stone
			add_child(col)
			if i < bays:
				# Side arcade arch between this column and the next.
				add_child(_arch_rib(Vector3(HALF * side, 9.0, z), Vector3(HALF * side, 9.0, z - BAY), 0.35, stone, true))
		# Transverse rib across the nave, with a thin gold line under it.
		add_child(_arch_rib(Vector3(-HALF, SPRING, z), Vector3(HALF, SPRING, z), 0.55, stone, false))
		add_child(_arch_rib(Vector3(-HALF + 0.2, SPRING - 0.35, z), Vector3(HALF - 0.2, SPRING - 0.35, z), 0.08, gold, false))
		if i < bays:
			# Diagonal ribs of the vault.
			add_child(_arch_rib(Vector3(-HALF, SPRING, z), Vector3(HALF, SPRING, z - BAY), 0.3, stone, false))
			add_child(_arch_rib(Vector3(HALF, SPRING, z), Vector3(-HALF, SPRING, z - BAY), 0.3, stone, false))
	_walls(stone)
	_window()
	_light_beams()
	_dust()
	_watcher()


func _environment() -> void:
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.01, 0.008, 0.015)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.3, 0.22, 0.32)
	e.ambient_light_energy = 0.35
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.glow_enabled = true
	e.glow_intensity = 0.85
	e.glow_bloom = 0.1
	e.fog_enabled = true
	e.fog_light_color = Color(0.12, 0.08, 0.1)
	e.fog_density = 0.012
	we.environment = e
	add_child(we)
	for i in 5:
		var l := OmniLight3D.new()
		l.position = Vector3(0, 10, -8 - i * 14)
		l.light_color = Color(1.0, 0.68, 0.32)
		l.light_energy = 2.2
		l.omni_range = 16.0
		add_child(l)


func _glow(c: Color, e: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = e
	return m


func _floor() -> void:
	var f := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(30, LENGTH + 20)
	f.mesh = pm
	f.position = Vector3(0, 0, -LENGTH * 0.5)
	var m := ShaderMaterial.new()
	m.shader = FLOOR
	f.material_override = m
	add_child(f)


## A pointed (equilateral) gothic arch swept with a square profile, from a to b.
## `vertical_plane`: the arch stands in the wall plane (side arcades).
func _arch_rib(a: Vector3, b: Vector3, thick: float, mat: Material, vertical_plane: bool) -> MeshInstance3D:
	var span := a.distance_to(b)
	var r := span
	var pts: Array[Vector3] = []
	var dir := (b - a).normalized()
	var steps := 14
	for i in steps + 1:
		# Left half: arc centred on b side; right half mirrored.
		var t := float(i) / steps
		var ang := deg_to_rad(180.0 - 60.0 * t)
		var x := r * cos(ang) + span       # from 0 to span/2
		var y := r * sin(ang)
		pts.append(a + dir * x + Vector3.UP * y)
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
		var tan := (p1 - p0).normalized()
		var nrm := tan.cross(side).normalized()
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


func _walls(stone: Material) -> void:
	for side in [-1.0, 1.0]:
		var w := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.6, 30, LENGTH + 10)
		w.mesh = bm
		w.position = Vector3(12.0 * side, 15, -LENGTH * 0.5)
		w.material_override = stone
		add_child(w)
		# Tall lancet windows of data glass between the bays.
		var bays := int(LENGTH / BAY)
		for i in bays:
			var win := MeshInstance3D.new()
			var q := QuadMesh.new()
			q.size = Vector2(2.2, 9.0)
			win.mesh = q
			win.position = Vector3(11.6 * side, 13, -BAY * 0.5 - i * BAY)
			win.rotation_degrees.y = -90.0 * side
			var m := ShaderMaterial.new()
			m.shader = STAINED
			m.set_shader_parameter("energy", 1.4)
			win.material_override = m
			add_child(win)


func _window() -> void:
	var win := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(14, 24)
	win.mesh = q
	win.position = Vector3(0, 14, -LENGTH - 0.5)
	var m := ShaderMaterial.new()
	m.shader = STAINED
	win.material_override = m
	add_child(win)
	var rose := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 5.2
	tm.outer_radius = 5.8
	tm.rings = 48
	rose.mesh = tm
	rose.rotation_degrees.x = 90
	rose.position = Vector3(0, 20, -LENGTH - 0.3)
	rose.material_override = _glow(Color(1.0, 0.72, 0.28), 3.0)
	add_child(rose)
	var l := OmniLight3D.new()
	l.position = Vector3(0, 12, -LENGTH + 4)
	l.light_color = Color(0.6, 0.5, 1.0)
	l.light_energy = 4.0
	l.omni_range = 30.0
	add_child(l)


func _light_beams() -> void:
	for i in 4:
		var b := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.5
		cm.bottom_radius = 1.6
		cm.height = 22.0
		b.mesh = cm
		b.position = Vector3(-4.0 if i % 2 == 0 else 4.0, 9, -10 - i * 15)
		b.rotation_degrees = Vector3(0, 0, -22.0 if i % 2 == 0 else 22.0)
		var m := ShaderMaterial.new()
		m.shader = ADD
		m.set_shader_parameter("color", Color(1.0, 0.75, 0.35))
		m.set_shader_parameter("energy", 0.07)
		m.set_shader_parameter("fade_axis", 0.0)
		b.material_override = m
		add_child(b)


func _dust() -> void:
	var p := CPUParticles3D.new()
	p.amount = 400
	p.lifetime = 8.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(8, 8, LENGTH * 0.5)
	p.position = Vector3(0, 8, -LENGTH * 0.5)
	p.gravity = Vector3(0, -0.05, 0)
	p.initial_velocity_min = 0.05
	p.initial_velocity_max = 0.2
	p.spread = 180.0
	var s := SphereMesh.new()
	s.radius = 0.025
	s.height = 0.05
	s.material = _glow(Color(1.0, 0.8, 0.45), 3.0)
	p.mesh = s
	add_child(p)


func _watcher() -> void:
	watcher = Node3D.new()
	watcher.position = Vector3(2.5, 9.0, -34)
	add_child(watcher)
	var chain_mat := _glow(Color(0.6, 0.5, 0.4), 0.3)
	for k in 10:
		var link := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.12
		tm.outer_radius = 0.2
		link.mesh = tm
		link.position = Vector3(0, 1.2 + k * 0.36, 0)
		link.rotation_degrees = Vector3(90, 90 * (k % 2), 0)
		link.material_override = chain_mat
		watcher.add_child(link)
	_eye = Node3D.new()
	watcher.add_child(_eye)
	var cage := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.5
	cm.bottom_radius = 0.75
	cm.height = 1.6
	cm.radial_segments = 6
	cage.mesh = cm
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.35, 0.25, 0.1)
	brass.metallic = 0.9
	brass.roughness = 0.3
	cage.material_override = brass
	_eye.add_child(cage)
	var ball := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.55
	sm.height = 1.1
	ball.mesh = sm
	ball.material_override = _glow(Color(1.0, 0.9, 0.75), 1.2)
	_eye.add_child(ball)
	var iris := MeshInstance3D.new()
	var sm2 := SphereMesh.new()
	sm2.radius = 0.24
	sm2.height = 0.48
	iris.mesh = sm2
	iris.position = Vector3(0, -0.1, 0.42)
	iris.material_override = _glow(Color(1.0, 0.1, 0.2), 6.0)
	_eye.add_child(iris)
	_cone = Node3D.new()
	_eye.add_child(_cone)
	var beam := MeshInstance3D.new()
	var bc := CylinderMesh.new()
	bc.top_radius = 0.2
	bc.bottom_radius = 4.5
	bc.height = 14.0
	beam.mesh = bc
	beam.position = Vector3(0, 0, 7.0)
	beam.rotation_degrees.x = 90
	var m := ShaderMaterial.new()
	m.shader = ADD
	m.set_shader_parameter("color", Color(1.0, 0.15, 0.25))
	m.set_shader_parameter("energy", 0.08)
	beam.material_override = m
	_cone.add_child(beam)
	var spot := SpotLight3D.new()
	spot.light_color = Color(1.0, 0.2, 0.3)
	spot.light_energy = 6.0
	spot.spot_range = 20.0
	spot.spot_angle = 18.0
	spot.rotation_degrees.y = 180
	_cone.add_child(spot)


func _process(delta: float) -> void:
	_t += delta
	if _eye:
		_eye.rotation = Vector3(deg_to_rad(35.0), sin(_t * 0.6) * 1.2 + PI, 0)
		watcher.position.y = 9.0 + sin(_t * 1.3) * 0.25
