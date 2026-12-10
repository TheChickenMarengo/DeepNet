extends HostTheme
## Redline Clinic: a sterile hospital maze. White-tiled rooms with walls and
## doorways, curtained wards, gurneys and low counters to vault, aisles of
## filing cabinets, an operating theatre under a ring of lamps, and a frosty
## cold-storage vault down a ramp. Hallways join the rooms.

const PINK := Color(1.0, 0.3, 0.6)
const COLD := Color(0.5, 0.85, 1.0)
const DOOR := 8.0
const WALL_H := 5.0

const LAYOUT_A := {
	&"reception": Vector3(0, 0, 0),
	&"ward": Vector3(0, 0, -42),
	&"records": Vector3(-40, 0, -42),
	&"theatre": Vector3(40, 0, -42),
	&"cold": Vector3(0, -8, -86),
}
const SIZE := {
	&"reception": Vector3(22, 6, 18),
	&"ward": Vector3(26, 6, 30),
	&"records": Vector3(22, 6, 22),
	&"theatre": Vector3(22, 7, 22),
	&"cold": Vector3(24, 6, 22),
}


func layouts() -> Array:
	return [LAYOUT_A]


func sizes() -> Dictionary:
	return SIZE


func environment() -> Environment:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.02, 0.03, 0.035)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.7, 0.85, 0.85)
	e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.glow_enabled = true
	e.glow_intensity = 0.7
	e.fog_enabled = true
	e.fog_light_color = Color(0.25, 0.3, 0.3)
	e.fog_density = 0.012
	return e


func _tiles(stripe := PINK) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/clinic_tiles.gdshader")
	m.set_shader_parameter("stripe", stripe)
	return m


func build_room(kind: StringName, label: String) -> Node3D:
	var root := Node3D.new()
	var size := room_size(kind)
	var tiles := _tiles(COLD if kind == &"cold" else PINK)
	CathedralKit.solid(root, Vector3(size.x, 1.0, size.z), Vector3(0, -0.5, 0), tiles)
	_walls(root, size, tiles)
	var white := matte(Color(0.85, 0.88, 0.88), 0.4)
	var steel := matte(Color(0.55, 0.6, 0.62), 0.3, 0.8)
	var curtain := matte(Color(0.55, 0.75, 0.72), 0.9)
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	match kind:
		&"reception":
			CathedralKit.solid(root, Vector3(8, 1.1, 1.2), Vector3(0, 0.55, -3), white)       # counter to vault
			CathedralKit.solid(root, Vector3(8.4, 0.1, 1.6), Vector3(0, 1.15, -3), glow(PINK, 1.5))
			for i in 4:
				CathedralKit.solid(root, Vector3(1.6, 0.5, 0.6), Vector3(-7 + i * 4.6, 0.25, 5), steel)   # waiting benches
		&"ward":
			# Beds behind curtains in bays: a maze of cloth.
			# Two rows of bays, clear of the side doorways in the middle.
			for z in [hz - 5.5, -hz + 5.5]:
				for side in [-1.0, 1.0]:
					CathedralKit.solid(root, Vector3(2.2, 0.8, 1.0), Vector3(side * (hx - 4.0), 0.4, z), white)
					CathedralKit.solid(root, Vector3(0.1, 3.2, 6.0), Vector3(side * (hx - 7.5), 1.6, z), curtain)
					CathedralKit.solid(root, Vector3(5.0, 3.2, 0.1), Vector3(side * (hx - 4.5), 1.6, z - 3.0), curtain)
			for k in 3:
				CathedralKit.solid(root, Vector3(1.0, 0.9, 2.0), Vector3((k - 1) * 3.0, 0.45, (k - 1) * 7.0), steel)   # gurneys
		&"records":
			for i in 4:
				CathedralKit.solid(root, Vector3(1.2, 3.4, size.z - 8.0), Vector3(-7.5 + i * 5.0, 1.7, 0), steel)   # cabinet aisles
		&"theatre":
			CathedralKit.solid(root, Vector3(2.4, 1.0, 5.0), Vector3(0, 0.5, 0), steel)
			var ring := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 2.4
			tm.outer_radius = 2.8
			ring.mesh = tm
			ring.position = Vector3(0, 5.2, 0)
			ring.material_override = glow(Color(1.0, 0.95, 0.85), 4.0)
			root.add_child(ring)
			var spot := SpotLight3D.new()
			spot.position = Vector3(0, 5.0, 0)
			spot.rotation_degrees.x = -90
			spot.spot_range = 12.0
			spot.spot_angle = 35.0
			spot.light_energy = 6.0
			root.add_child(spot)
			for side in [-1.0, 1.0]:
				CathedralKit.solid(root, Vector3(1.0, 1.4, 1.0), Vector3(side * 4.0, 0.7, 2.0), steel)   # trolleys
		&"cold":
			for side in [-1.0, 1.0]:
				var drawers := CathedralKit.solid(root, Vector3(1.4, 4.0, size.z - 6.0), Vector3(side * (hx - 1.5), 2.0, 0), steel)
				for k in 5:
					CathedralKit.solid(drawers, Vector3(0.08, 0.06, size.z - 7.0), Vector3(-side * 0.72, -1.5 + k * 0.8, 0), glow(COLD, 2.0))
			var mist := CPUParticles3D.new()
			mist.amount = 60 if not OS.has_feature("web") else 25
			mist.lifetime = 6.0
			mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
			mist.emission_box_extents = Vector3(hx - 2, 0.2, hz - 2)
			mist.position.y = 0.3
			mist.gravity = Vector3(0, 0.03, 0)
			var s := SphereMesh.new()
			s.radius = 0.4
			s.height = 0.8
			var sm := StandardMaterial3D.new()
			sm.albedo_color = Color(0.8, 0.95, 1.0, 0.08)
			sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			s.material = sm
			mist.mesh = s
			root.add_child(mist)
	# Strip lights, one flickering.
	for i in 3:
		var strip := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(size.x * 0.6, 0.12, 0.5)
		strip.mesh = bm
		strip.position = Vector3(0, size.y - 0.3, (i - 1) * size.z * 0.3)
		strip.material_override = glow(Color(0.85, 1.0, 0.95) if kind != &"cold" else COLD, 3.0)
		if i == 2:
			strip.set_script(preload("res://scripts/look/hot_flicker.gd"))
		root.add_child(strip)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, size.y - 1.0, 0)
	lamp.light_color = Color(0.85, 1.0, 0.95) if kind != &"cold" else COLD
	lamp.light_energy = 2.0
	lamp.omni_range = maxf(size.x, size.z) * 0.9
	root.add_child(lamp)
	label3d(root, label, Vector3(0, size.y - 1.2, 0), PINK * 1.6)
	return root


## Four walls with a doorway in the middle of each side.
func _walls(root: Node3D, size: Vector3, mat: Material) -> void:
	var h := WALL_H
	for s in [-1.0, 1.0]:
		var seg_x := (size.x - DOOR) * 0.5
		for t in [-1.0, 1.0]:
			CathedralKit.solid(root, Vector3(seg_x, h, 0.4), Vector3(t * (DOOR * 0.5 + seg_x * 0.5), h * 0.5, s * size.z * 0.5), mat)
		var seg_z := (size.z - DOOR) * 0.5
		for t in [-1.0, 1.0]:
			CathedralKit.solid(root, Vector3(0.4, h, seg_z), Vector3(s * size.x * 0.5, h * 0.5, t * (DOOR * 0.5 + seg_z * 0.5)), mat)


## A hallway: tiled floor, low walls either side and ceiling strips.
func build_passage(a_center: Vector3, a_size: Vector3, b_center: Vector3, b_size: Vector3) -> Node3D:
	var root := Node3D.new()
	var deck := passage_deck(root, a_center, a_size, b_center, b_size, DOOR - 1.0, _tiles())
	var length: float = deck.get_meta("length")
	var wall := matte(Color(0.75, 0.8, 0.8), 0.5)
	for side in [-1.0, 1.0]:
		CathedralKit.solid(deck, Vector3(0.3, 3.0, length), Vector3(side * (DOOR * 0.5 - 0.35), 1.75, 0), wall)
	for k in maxi(int(length / 6.0), 1):
		CathedralKit.solid(deck, Vector3(1.6, 0.1, 0.4), Vector3(0, 3.4, -length * 0.5 + 3.0 + k * 6.0), glow(Color(0.85, 1.0, 0.95), 3.0))
	return root


func build_data_store() -> Node3D:
	var root := Node3D.new()
	CathedralKit.solid(root, Vector3(1.4, 1.6, 1.0), Vector3(0, 0.8, 0), matte(Color(0.9, 0.93, 0.95), 0.3))
	var strip := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.42, 0.12, 1.02)
	strip.mesh = bm
	strip.position.y = 1.2
	strip.material_override = glow(COLD, 4.0)
	root.add_child(strip)
	var l := OmniLight3D.new()
	l.position.y = 2.0
	l.light_color = COLD
	l.light_energy = 2.5
	l.omni_range = 8.0
	root.add_child(l)
	return root
