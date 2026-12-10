extends HostTheme
## The Rustjaw Collective's server: a junkyard built from stolen junk.
## Car-wreck towers, burning barrels, a sunken pit, a workshop, and the
## takings up on a crane platform reached by long chain-link catwalks.
## Lots of vertical routes and walls to run on.

const RUST := Color(1.0, 0.54, 0.16)
const FIRE := Color(1.0, 0.45, 0.12)

const LAYOUT_A := {
	&"yard": Vector3(0, 0, 0),
	&"heap": Vector3(0, 0, -46),
	&"pit": Vector3(-42, -6, -46),
	&"workshop": Vector3(42, 0, -46),
	&"crane": Vector3(0, 12, -92),
}
const SIZE := {
	&"yard": Vector3(24, 12, 22),
	&"heap": Vector3(30, 16, 30),
	&"pit": Vector3(22, 10, 22),
	&"workshop": Vector3(22, 10, 22),
	&"crane": Vector3(18, 10, 18),
}


func layouts() -> Array:
	return [LAYOUT_A]


func sizes() -> Dictionary:
	return SIZE


func environment() -> Environment:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.04, 0.02, 0.015)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.45, 0.3, 0.22)
	e.ambient_light_energy = 0.45
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.glow_enabled = true
	e.glow_intensity = 0.9
	e.fog_enabled = true
	e.fog_light_color = Color(0.2, 0.1, 0.06)
	e.fog_density = 0.014
	return e


func _ground() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/junk_ground.gdshader")
	return m


func build_room(kind: StringName, label: String) -> Node3D:
	var root := Node3D.new()
	var size := room_size(kind)
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	var dice := Dice.new(hash(kind) & 0xffff)
	var rust := matte(Color(0.3, 0.13, 0.05), 0.85, 0.3)
	var steel := matte(Color(0.22, 0.22, 0.24), 0.4, 0.8)
	if kind == &"crane":
		_crane_platform(root, size, steel)
	else:
		CathedralKit.solid(root, Vector3(size.x, 1.0, size.z), Vector3(0, -0.5, 0), _ground())
	match kind:
		&"yard":
			_fence(root, size, steel)
			for i in 3:
				_barrel(root, Vector3(-8 + i * 8, 0, -6 + (i % 2) * 10))
		&"heap":
			# Car wrecks stacked into towers around the edge, an open middle.
			for i in 8:
				var a := TAU * i / 8.0 + 0.3
				var p := Vector3(cos(a) * (hx - 4.0), 0, sin(a) * (hz - 4.0))
				if absf(p.x) < 5.0 or absf(p.z) < 5.0:
					continue   # keep the four ways in clear
				var levels := 1 + dice.d6() % 3
				for k in levels:
					_wreck(root, p + Vector3(0, k * 1.6, 0), dice.d6() * 0.5, rust if k % 2 == 0 else steel)
			for i in 2:
				_barrel(root, Vector3(-3 + i * 6, 0, 3))
			_tyres(root, Vector3(6, 0, -6), steel)
		&"pit":
			for side in [-1.0, 1.0]:
				CathedralKit.solid(root, Vector3(size.x, 3.0, 1.0), Vector3(0, 1.5, side * (hz - 0.5)), rust)
			_wreck(root, Vector3(-4, 0, -2), 0.4, steel)
			_wreck(root, Vector3(5, 0, 4), 1.9, rust)
			_barrel(root, Vector3(0, 0, -6))
		&"workshop":
			CathedralKit.solid(root, Vector3(10, 1.0, 2.0), Vector3(0, 0.5, -5), steel)   # workbench to vault
			CathedralKit.solid(root, Vector3(0.5, 6.0, 0.5), Vector3(-8, 3.0, -8), steel)
			CathedralKit.solid(root, Vector3(0.5, 6.0, 0.5), Vector3(8, 3.0, -8), steel)
			CathedralKit.solid(root, Vector3(17, 0.5, 0.5), Vector3(0, 6.0, -8), steel)
			var spark := CPUParticles3D.new()
			spark.position = Vector3(2, 1.2, -5)
			spark.amount = 30
			spark.lifetime = 0.8
			spark.direction = Vector3(0, 1, 0)
			spark.spread = 70.0
			spark.initial_velocity_min = 2.0
			spark.initial_velocity_max = 5.0
			var sm := SphereMesh.new()
			sm.radius = 0.03
			sm.height = 0.06
			sm.material = glow(Color(1.0, 0.8, 0.3), 6.0)
			spark.mesh = sm
			root.add_child(spark)
			_wreck(root, Vector3(5, 0, 4), 0.2, rust)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 6, 0)
	lamp.light_color = Color(1.0, 0.6, 0.3)
	lamp.light_energy = 1.8
	lamp.omni_range = maxf(size.x, size.z) * 0.9
	root.add_child(lamp)
	label3d(root, label, Vector3(0, 7.5 if kind != &"crane" else 6.0, 0), RUST * 1.6)
	return root


## A car body: chassis, cabin and wheels, tipped at an angle. Solid: climb it.
func _wreck(root: Node3D, p: Vector3, yaw: float, mat: Material) -> void:
	var body := CathedralKit.solid(root, Vector3(4.2, 1.0, 1.9), p + Vector3(0, 0.6, 0), mat, Vector3(0, yaw, 0.05))
	CathedralKit.solid(body, Vector3(2.2, 0.7, 1.7), Vector3(-0.3, 0.85, 0), mat)
	var dark := matte(Color(0.05, 0.05, 0.05), 0.9)
	for wx in [-1.4, 1.4]:
		for wz in [-1.0, 1.0]:
			var w := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.38
			cm.bottom_radius = 0.38
			cm.height = 0.3
			w.mesh = cm
			w.rotation_degrees.x = 90
			w.position = Vector3(wx, -0.4, wz)
			w.material_override = dark
			body.add_child(w)


func _barrel(root: Node3D, p: Vector3) -> void:
	var b := StaticBody3D.new()
	b.position = p + Vector3(0, 0.6, 0)
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.45
	cyl.height = 1.2
	cs.shape = cyl
	b.add_child(cs)
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.45
	cm.bottom_radius = 0.45
	cm.height = 1.2
	mi.mesh = cm
	mi.material_override = matte(Color(0.25, 0.1, 0.05), 0.8, 0.4)
	b.add_child(mi)
	var fire := CPUParticles3D.new()
	fire.position.y = 0.7
	fire.amount = 24 if not OS.has_feature("web") else 10
	fire.lifetime = 0.9
	fire.direction = Vector3(0, 1, 0)
	fire.spread = 15.0
	fire.initial_velocity_min = 1.0
	fire.initial_velocity_max = 2.2
	fire.gravity = Vector3(0, 0.5, 0)
	fire.scale_amount_min = 0.6
	fire.scale_amount_max = 1.2
	var q := QuadMesh.new()
	q.size = Vector2(0.35, 0.5)
	var m := glow(FIRE, 5.0)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	q.material = m
	fire.mesh = q
	b.add_child(fire)
	var l := OmniLight3D.new()
	l.position.y = 1.2
	l.light_color = FIRE
	l.light_energy = 2.2
	l.omni_range = 7.0
	l.set_script(preload("res://scripts/look/hot_flicker.gd"))
	b.add_child(l)
	root.add_child(b)


func _tyres(root: Node3D, p: Vector3, mat: Material) -> void:
	for k in 4:
		var t := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.3
		tm.outer_radius = 0.6
		t.mesh = tm
		t.position = p + Vector3(0, 0.2 + k * 0.4, 0)
		t.material_override = matte(Color(0.04, 0.04, 0.04), 0.9)
		root.add_child(t)
	CathedralKit.solid(root, Vector3(1.2, 1.6, 1.2), p + Vector3(0, 0.8, 0), mat).visible = false


## A chain-link fence round the yard, open front and back.
func _fence(root: Node3D, size: Vector3, steel: Material) -> void:
	var mesh_mat := StandardMaterial3D.new()
	mesh_mat.albedo_color = Color(0.5, 0.5, 0.5, 0.25)
	mesh_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for side in [-1.0, 1.0]:
		CathedralKit.solid(root, Vector3(0.1, 3.0, size.z), Vector3(side * size.x * 0.5, 1.5, 0), mesh_mat)
		for k in 5:
			CathedralKit.solid(root, Vector3(0.2, 3.2, 0.2), Vector3(side * size.x * 0.5, 1.6, -size.z * 0.5 + k * size.z / 4.0), steel)


## The crane's platform: a steel deck high up on legs, with the jib above.
func _crane_platform(root: Node3D, size: Vector3, steel: Material) -> void:
	var grate := matte(Color(0.2, 0.2, 0.22), 0.5, 0.7)
	CathedralKit.solid(root, Vector3(size.x, 0.6, size.z), Vector3(0, -0.3, 0), grate)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			CathedralKit.solid(root, Vector3(1.0, 14.0, 1.0), Vector3(sx * (size.x * 0.5 - 1.0), -7.3, sz * (size.z * 0.5 - 1.0)), steel)
	CathedralKit.solid(root, Vector3(2.0, 1.5, 40.0), Vector3(0, 9.0, -8.0), steel)
	var warn := glow(Color(1.0, 0.2, 0.1), 5.0)
	var lamp := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	lamp.mesh = sm
	lamp.material_override = warn
	lamp.position = Vector3(0, 10.2, -27)
	root.add_child(lamp)
	for side in [-1.0, 1.0]:
		CathedralKit.solid(root, Vector3(size.x, 1.0, 0.15), Vector3(0, 0.5, side * size.z * 0.5), matte(Color(0.6, 0.3, 0.1), 0.6, 0.5))


## Chain-link catwalks: a steel grate with rails.
func build_passage(a_center: Vector3, a_size: Vector3, b_center: Vector3, b_size: Vector3) -> Node3D:
	var root := Node3D.new()
	var deck := passage_deck(root, a_center, a_size, b_center, b_size, 5.0, matte(Color(0.2, 0.2, 0.22), 0.5, 0.7))
	var length: float = deck.get_meta("length")
	var rail := glow(RUST, 2.0)
	for side in [-1.0, 1.0]:
		var bar := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.08, 0.08, length)
		bar.mesh = bm
		bar.position = Vector3(side * 2.4, 1.1, 0)
		bar.material_override = rail
		deck.add_child(bar)
		for k in maxi(int(length / 4.0), 1):
			var post := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(0.1, 1.1, 0.1)
			post.mesh = pm
			post.position = Vector3(side * 2.4, 0.55, -length * 0.5 + 2.0 + k * 4.0)
			post.material_override = rail
			deck.add_child(post)
	return root


func build_data_store() -> Node3D:
	var root := Node3D.new()
	CathedralKit.solid(root, Vector3(1.8, 1.2, 1.2), Vector3(0, 0.6, 0), matte(Color(0.35, 0.25, 0.1), 0.6, 0.6))
	var strip := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.82, 0.15, 1.22)
	strip.mesh = bm
	strip.position.y = 0.9
	strip.material_override = glow(Color(1.0, 0.85, 0.25), 4.0)
	root.add_child(strip)
	var l := OmniLight3D.new()
	l.position.y = 2.0
	l.light_color = Color(1.0, 0.8, 0.3)
	l.light_energy = 2.5
	l.omni_range = 8.0
	root.add_child(l)
	return root
