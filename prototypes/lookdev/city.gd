class_name LookdevCity
extends Node3D
## Look-test only: the grid as a smoggy night city of corporate hosts.

const SKY := preload("res://prototypes/lookdev/smog_sky.gdshader")
const GROUND := preload("res://prototypes/lookdev/grid_ground.gdshader")
const TOWER := preload("res://prototypes/lookdev/tower_windows.gdshader")
const ADD := preload("res://prototypes/lookdev/additive.gdshader")
const OUTLINE := preload("res://prototypes/lookdev/outline.gdshader")
const SIGNS := ["ORBITAL LOANS", "KOBA NOODLE 24H", "SYNAPSE+", "DREAMS ON CREDIT", "VOLT", "NINE LIVES INSURANCE",
	"BLACK LOTUS", "MEMORY CLINIC", "SODA-9", "NO REFUNDS", "HALVA TEK", "ICE COLD BEER"]

var dice := Dice.new(77)
var highways: Array[Curve3D] = []
var _packets: Array[MultiMeshInstance3D] = []
var _searchlight: Node3D
var _rings: Array[Node3D] = []
var traffic: Array[Node3D] = []
var _traffic_t: Array[float] = []
var _t := 0.0


func _ready() -> void:
	_environment()
	_ground()
	_towers()
	_landmarks()
	_ridges()
	_highways()
	_rain()
	_traffic()


func _r() -> float:
	var v := 0
	for i in 4:
		v = v * 6 + dice.d6() - 1
	return float(v) / 1295.0


func _environment() -> void:
	var we := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = SKY
	sky.sky_material = sm
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.25, 0.2, 0.3)
	e.ambient_light_energy = 0.35
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.glow_enabled = true
	e.glow_intensity = 0.9
	e.glow_bloom = 0.12
	e.fog_enabled = true
	e.fog_light_color = Color(0.11, 0.06, 0.1)
	e.fog_density = 0.0024
	e.fog_sky_affect = 0.25
	we.environment = e
	add_child(we)
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-18, 160, 0)
	moon.light_color = Color(1.0, 0.55, 0.3)
	moon.light_energy = 0.5
	add_child(moon)


func _ground() -> void:
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(3000, 3000)
	g.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = GROUND
	g.material_override = m
	add_child(g)


func _towers() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = TOWER
	var beacon := StandardMaterial3D.new()
	beacon.albedo_color = Color(1, 0.15, 0.1)
	beacon.emission_enabled = true
	beacon.emission = Color(1, 0.15, 0.1)
	beacon.emission_energy_multiplier = 6.0
	var sign_i := 0
	for i in 90:
		var ang := _r() * TAU
		var dist := 90.0 + _r() * 520.0
		var pos := Vector3(sin(ang) * dist, 0, -cos(ang) * dist * 0.9 - 60.0)
		if absf(pos.x) < 45.0 and pos.z < 0.0 and pos.z > -380.0:
			pos.x += 70.0 * signf(pos.x + 0.01)   # keep the flight corridor to the ziggurat open
		var w := 18.0 + _r() * 30.0
		var d := 18.0 + _r() * 30.0
		var h := 30.0 + pow(_r(), 1.6) * 190.0
		var t := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(w, h, d)
		t.mesh = bm
		t.position = pos + Vector3(0, h * 0.5, 0)
		t.material_override = mat
		add_child(t)
		if _r() < 0.35:
			var b := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.9
			sm.height = 1.8
			b.mesh = sm
			b.material_override = beacon
			b.position = pos + Vector3(0, h + 1.5, 0)
			add_child(b)
		if _r() < 0.3 and pos.z > -500.0:
			var l := Label3D.new()
			l.text = SIGNS[sign_i % SIGNS.size()]
			sign_i += 1
			l.font_size = 220
			l.pixel_size = 0.03
			l.shaded = false
			l.double_sided = true
			var hue := _r()
			l.modulate = Color.from_hsv(hue, 0.85, 1.0) * 2.2
			l.outline_size = 0
			var vertical := _r() < 0.5
			if vertical:
				l.text = "\n".join(l.text.replace(" ", "").split(""))
				l.line_spacing = -40
			l.position = pos + Vector3(0, h * (0.45 + _r() * 0.35), d * 0.5 + 0.3)
			add_child(l)


func _box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	add_child(mi)
	return mi


func _glow(c: Color, e: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = e
	return m


func _add(c: Color, e: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = ADD
	m.set_shader_parameter("color", c)
	m.set_shader_parameter("energy", e)
	return m


func _landmarks() -> void:
	# Kessler-Mori: a stepped gold ziggurat with a beacon.
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.06, 0.045, 0.03)
	stone.roughness = 0.4
	stone.metallic = 0.6
	var gold := _glow(Color(1.0, 0.75, 0.25), 4.0)
	var base := Vector3(0, 0, -430)
	for k in 6:
		var w := 90.0 - k * 14.0
		var y := k * 16.0
		_box(Vector3(w, 16, w), base + Vector3(0, y + 8, 0), stone)
		_box(Vector3(w + 0.6, 0.8, w + 0.6), base + Vector3(0, y + 16, 0), gold)
	var core := _box(Vector3(6, 12, 6), base + Vector3(0, 102, 0), gold)
	core.material_override = _glow(Color(1.0, 0.85, 0.4), 8.0)
	var beam := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 6.0
	cm.bottom_radius = 2.0
	cm.height = 500.0
	beam.mesh = cm
	beam.position = base + Vector3(0, 360, 0)
	beam.material_override = _add(Color(1.0, 0.7, 0.25), 0.25)
	add_child(beam)
	var kl := OmniLight3D.new()
	kl.position = base + Vector3(0, 110, 30)
	kl.light_color = Color(1.0, 0.7, 0.3)
	kl.light_energy = 8.0
	kl.omni_range = 160.0
	add_child(kl)
	var label := Label3D.new()
	label.text = "KESSLER-MORI FINANCIAL"
	label.font_size = 300
	label.pixel_size = 0.05
	label.shaded = false
	label.modulate = Color(1.0, 0.8, 0.35) * 2.0
	label.position = base + Vector3(0, 30, 46)
	add_child(label)
	# Halberd Security: a black monolith with a red slit and a sweeping searchlight.
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.01, 0.01, 0.012)
	black.roughness = 0.08
	black.metallic = 0.9
	var mono := Vector3(190, 0, -330)
	_box(Vector3(34, 240, 34), mono + Vector3(0, 120, 0), black)
	_box(Vector3(1.2, 200, 34.4), mono + Vector3(0, 120, 0), _glow(Color(1, 0.1, 0.2), 5.0))
	_searchlight = Node3D.new()
	_searchlight.position = mono + Vector3(0, 236, 0)
	add_child(_searchlight)
	var cone := MeshInstance3D.new()
	var cc := CylinderMesh.new()
	cc.top_radius = 1.5
	cc.bottom_radius = 45.0
	cc.height = 420.0
	cone.mesh = cc
	cone.rotation_degrees = Vector3(70, 0, 0)
	cone.position = Vector3(0, -70, 200)
	cone.material_override = _add(Color(1, 0.15, 0.25), 0.05)
	_searchlight.add_child(cone)
	# Civic Transit: stacked turning rings.
	var cyan := _glow(Color(0.3, 0.95, 1.0), 3.5)
	for k in 4:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 26.0 - k * 4.0
		tm.outer_radius = 28.0 - k * 4.0
		tm.rings = 48
		ring.mesh = tm
		ring.position = Vector3(-210, 30 + k * 26, -300)
		ring.rotation_degrees = Vector3(12 * (k % 2 * 2 - 1), 0, 0)
		ring.material_override = cyan
		add_child(ring)
		_rings.append(ring)
	_box(Vector3(4, 120, 4), Vector3(-210, 60, -300), black)
	# Redline Clinic: a cracked pink crystal.
	var crystal := MeshInstance3D.new()
	var pr := PrismMesh.new()
	pr.size = Vector3(50, 150, 40)
	crystal.mesh = pr
	crystal.position = Vector3(320, 75, -170)
	var pink := StandardMaterial3D.new()
	pink.albedo_color = Color(1.0, 0.3, 0.6, 0.35)
	pink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pink.emission_enabled = true
	pink.emission = Color(1.0, 0.25, 0.55)
	pink.emission_energy_multiplier = 1.2
	pink.rim_enabled = true
	crystal.material_override = pink
	add_child(crystal)


func _ridges() -> void:
	var im := ImmediateMesh.new()
	var mi := MeshInstance3D.new()
	mi.mesh = im
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.3, 0.7) * 1.3
	mi.material_override = m
	im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i in 121:
		var a := -PI * 0.75 + (i / 120.0) * PI * 1.5
		var hgt := 40.0 + 60.0 * absf(sin(i * 0.7)) * (0.5 + 0.5 * sin(i * 0.23)) + 30.0 * _r()
		im.surface_add_vertex(Vector3(sin(a) * 1300.0, hgt, -cos(a) * 1300.0))
	im.surface_end()
	add_child(mi)


func _highways() -> void:
	var specs := [
		[Color(0.2, 0.95, 1.0), [Vector3(-600, 60, 200), Vector3(-200, 45, -100), Vector3(40, 50, -260), Vector3(500, 70, -420)]],
		[Color(1.0, 0.3, 0.75), [Vector3(600, 30, 150), Vector3(150, 28, 0), Vector3(-60, 35, -200), Vector3(-560, 50, -380)]],
		[Color(0.5, 1.0, 0.4), [Vector3(-300, 110, 260), Vector3(-80, 95, -40), Vector3(60, 105, -330), Vector3(120, 130, -700)]],
	]
	for spec in specs:
		var c := Curve3D.new()
		var pts: Array = spec[1]
		for i in pts.size():
			var p: Vector3 = pts[i]
			var tangent := Vector3.ZERO
			if i > 0 and i < pts.size() - 1:
				tangent = ((pts[i + 1] as Vector3) - (pts[i - 1] as Vector3)) * 0.25
			c.add_point(p, -tangent, tangent)
		c.bake_interval = 4.0
		highways.append(c)
		add_child(_tube(c, 1.6, _add(spec[0], 0.16)))
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var bm := BoxMesh.new()
		bm.size = Vector3(0.9, 0.9, 4.0)
		mm.mesh = bm
		mm.instance_count = 50
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = _glow((spec[0] as Color).lerp(Color.WHITE, 0.5), 6.0)
		add_child(mmi)
		_packets.append(mmi)


func _tube(c: Curve3D, radius: float, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var length := c.get_baked_length()
	var steps := int(length / 6.0)
	var sides := 10
	var rings: Array = []
	for i in steps + 1:
		var off := length * i / steps
		var xf := c.sample_baked_with_rotation(off)
		var ring: Array = []
		for s in sides:
			var a := TAU * s / sides
			ring.append(xf.origin + xf.basis.x * cos(a) * radius + xf.basis.y * sin(a) * radius)
		rings.append([ring, float(i) / steps])
	for i in steps:
		for s in sides:
			var a: Vector3 = rings[i][0][s]
			var b: Vector3 = rings[i][0][(s + 1) % sides]
			var cc: Vector3 = rings[i + 1][0][s]
			var d: Vector3 = rings[i + 1][0][(s + 1) % sides]
			for v in [a, cc, b, b, cc, d]:
				st.set_uv(Vector2(0, 0.6))
				st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	return mi


func _rain() -> void:
	var p := CPUParticles3D.new()
	p.name = "Rain"
	p.amount = 1600
	p.lifetime = 2.5
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(160, 2, 160)
	p.direction = Vector3(0, -1, 0)
	p.spread = 2.0
	p.initial_velocity_min = 60.0
	p.initial_velocity_max = 80.0
	p.gravity = Vector3.ZERO
	var q := QuadMesh.new()
	q.size = Vector2(0.06, 2.4)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.4, 1.0, 0.55, 0.5)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	q.material = m
	p.mesh = q
	p.position = Vector3(0, 140, -100)
	add_child(p)


func _traffic() -> void:
	var kits := [[&"ghost", Color(1.0, 0.6, 0.2), Color(0.3, 0.9, 1.0)], [&"punk", Color(1.0, 0.3, 0.8), Color(0.4, 1.0, 0.5)],
		[&"ghost", Color(0.6, 1.0, 0.4), Color(1.0, 0.2, 0.3)], [&"punk", Color(0.3, 0.9, 1.0), Color(1.0, 0.8, 0.2)]]
	for i in kits.size():
		var k: Array = kits[i]
		var p := LookdevKits.make(k[0], k[1], k[2])
		p.scale = Vector3.ONE * 1.6
		add_child(p)
		LookdevKits.play(p, "Swim_Fwd_Loop", 0.0, 1.3)
		traffic.append(p)
		_traffic_t.append(_r())


func _process(delta: float) -> void:
	_t += delta
	for h in highways.size():
		var c := highways[h]
		var length := c.get_baked_length()
		var mm := _packets[h].multimesh
		for i in mm.instance_count:
			var off := fmod(float(i) / mm.instance_count * length + _t * (40.0 + h * 12.0), length)
			var xf := c.sample_baked_with_rotation(off)
			mm.set_instance_transform(i, xf)
	if _searchlight:
		_searchlight.rotation.y = sin(_t * 0.35) * 1.1 - 0.5
	for i in _rings.size():
		_rings[i].rotation.y += delta * (0.3 if i % 2 == 0 else -0.25)
	for i in traffic.size():
		var c := highways[i % highways.size()]
		var length := c.get_baked_length()
		var off := fmod(_traffic_t[i] * length + _t * 30.0, length - 8.0)
		var xf := c.sample_baked_with_rotation(off)
		var ahead := c.sample_baked(off + 6.0)
		var p := traffic[i]
		p.position = xf.origin + Vector3(0, 6.0, 0)
		p.look_at(ahead + Vector3(0, 6.0, 0), Vector3.UP, true)
