class_name Grid
extends Node3D
## The open DeepNet between hosts: a smog-lit night city you run through.
## Corporate hosts are landmarks with an entrance gate (press E there). Towers
## are solid, so you can wall-run along them; data highways start at launch
## pads you jump up to catch. Layout randomness goes through a seeded Dice.

signal host_chosen(host: HostDef)
signal message(text: String)

const SKY := preload("res://shaders/smog_sky.gdshader")
const GROUND := preload("res://shaders/grid_ground.gdshader")
const TOWER := preload("res://shaders/tower_windows.gdshader")
const ADD := preload("res://shaders/additive.gdshader")
const SIGNS := ["ORBITAL LOANS", "KOBA NOODLE 24H", "SYNAPSE+", "DREAMS ON CREDIT", "VOLT",
	"NINE LIVES INSURANCE", "BLACK LOTUS", "MEMORY CLINIC", "SODA-9", "NO REFUNDS", "HALVA TEK"]

## Entrance gates, at street level in front of each landmark.
const ICON_SPOTS := [
	{"pos": Vector3(0, 2, -212), "landmark": Vector3(0, 0, -260), "shape": &"ziggurat", "color": Color(1.0, 0.78, 0.3), "enterable": true, "label": "Kessler-Mori Financial"},
	{"pos": Vector3(-150, 2, -170), "landmark": Vector3(-150, 0, -200), "shape": &"rings", "color": Color(0.3, 0.95, 1.0), "enterable": false, "label": "Civic Transit Authority"},
	{"pos": Vector3(170, 2, -90), "landmark": Vector3(200, 0, -110), "shape": &"crystal", "color": Color(1.0, 0.3, 0.6), "enterable": false, "label": "Redline Clinic"},
	{"pos": Vector3(130, 2, -200), "landmark": Vector3(150, 0, -230), "shape": &"monolith", "color": Color(1.0, 0.15, 0.25), "enterable": false, "label": "Halberd Security"},
]
const START := Vector3(0, 0.05, 20)

var job: JobDef
var persona: Persona
var highways: Array[Path3D] = []
var _near_icon: Dictionary = {}
var _icons: Array[Area3D] = []
var _dice := Dice.new(77)
var _packets: Array[MultiMeshInstance3D] = []
var _riders: Array[Node3D] = []
var _rider_t: Array[float] = []
var _rings: Array[Node3D] = []
var _searchlight: Node3D
var _t := 0.0


func setup(p_job: JobDef) -> void:
	job = p_job


func _ready() -> void:
	_environment()
	_ground()
	for spot in ICON_SPOTS:
		_landmark(spot)
		_build_icon(spot)
	_towers()
	_ridges()
	_highways()
	_rain()
	_riders_build()
	persona = preload("res://scenes/persona/persona.tscn").instantiate()
	persona.position = START
	add_child(persona)
	persona.pivot.rotation.x = -0.15


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		try_interact()
		get_viewport().set_input_as_handled()   # don't let Main open the ops menu with the same press


## Returns true if a host was chosen.
func try_interact() -> bool:
	if _near_icon.is_empty():
		return false
	if _near_icon.enterable and job != null:
		host_chosen.emit(job.host)
		return true
	message.emit("%s: no contract here." % _near_icon.label)
	return false


static func emissive(color: Color, energy := 3.0, alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color, alpha)
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


func _r() -> float:
	var v := 0
	for i in 4:
		v = v * 6 + _dice.d6() - 1
	return float(v) / 1295.0


func _additive(c: Color, e: float, fade := 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = ADD
	m.set_shader_parameter("color", c)
	m.set_shader_parameter("energy", e)
	m.set_shader_parameter("fade_axis", fade)
	return m


func _solid(size: Vector3, pos: Vector3, mat: Material) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.position = pos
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


# --- world ------------------------------------------------------------------------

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
	e.fog_density = 0.0028
	e.fog_sky_affect = 0.25
	we.environment = e
	add_child(we)
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-18, 160, 0)
	moon.light_color = Color(1.0, 0.55, 0.3)
	moon.light_energy = 0.5
	add_child(moon)


func _ground() -> void:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3000, 2, 3000)
	cs.shape = box
	cs.position.y = -1.0
	b.add_child(cs)
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(3000, 3000)
	g.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = GROUND
	g.material_override = m
	b.add_child(g)
	add_child(b)


func _towers() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = TOWER
	var beacon := emissive(Color(1, 0.15, 0.1), 6.0)
	var sign_i := 0
	var placed := 0
	var tries := 0
	while placed < 80 and tries < 400:
		tries += 1
		var ang := (_r() - 0.5) * PI * 1.7
		var dist := 45.0 + _r() * 420.0
		var pos := Vector3(sin(ang) * dist, 0, -cos(ang) * dist * 0.8 + 20.0)
		if not _clear_of_routes(pos):
			continue
		placed += 1
		var w := 14.0 + _r() * 24.0
		var d := 14.0 + _r() * 24.0
		var h := 25.0 + pow(_r(), 1.6) * 170.0
		_solid(Vector3(w, h, d), pos + Vector3(0, h * 0.5, 0), mat)
		if _r() < 0.35:
			var b := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.9
			sm.height = 1.8
			b.mesh = sm
			b.material_override = beacon
			b.position = pos + Vector3(0, h + 1.5, 0)
			add_child(b)
		if _r() < 0.3:
			var l := Label3D.new()
			l.text = SIGNS[sign_i % SIGNS.size()]
			sign_i += 1
			l.font_size = 200
			l.pixel_size = 0.025
			l.shaded = false
			l.double_sided = true
			l.modulate = Color.from_hsv(_r(), 0.85, 1.0) * 2.2
			if _r() < 0.5:
				l.text = "\n".join(l.text.replace(" ", "").split(""))
				l.line_spacing = -40
			l.position = pos + Vector3(0, minf(h * 0.5, 30.0) + _r() * 10.0, d * 0.5 + 0.3)
			add_child(l)


## Keep streets open: the avenue to Kessler-Mori, the start plaza and each gate.
func _clear_of_routes(p: Vector3) -> bool:
	if absf(p.x) < 40.0 and p.z > -240.0:
		return false
	for spot in ICON_SPOTS:
		if Vector2(p.x, p.z).distance_to(Vector2(spot.landmark.x, spot.landmark.z)) < 70.0:
			return false
	return true


func _landmark(spot: Dictionary) -> void:
	var base: Vector3 = spot.landmark
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.01, 0.01, 0.012)
	black.roughness = 0.08
	black.metallic = 0.9
	match spot.shape:
		&"ziggurat":
			var stone := StandardMaterial3D.new()
			stone.albedo_color = Color(0.06, 0.045, 0.03)
			stone.roughness = 0.4
			stone.metallic = 0.6
			var gold := emissive(spot.color, 4.0)
			for k in 6:
				var w := 76.0 - k * 12.0
				var y := k * 13.0
				_solid(Vector3(w, 13, w), base + Vector3(0, y + 6.5, 0), stone)
				var band := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(w + 0.6, 0.7, w + 0.6)
				band.mesh = bm
				band.position = base + Vector3(0, y + 13, 0)
				band.material_override = gold
				add_child(band)
			var beam := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 6.0
			cm.bottom_radius = 2.0
			cm.height = 500.0
			beam.mesh = cm
			beam.position = base + Vector3(0, 330, 0)
			beam.material_override = _additive(spot.color, 0.25)
			add_child(beam)
			var kl := OmniLight3D.new()
			kl.position = base + Vector3(0, 90, 30)
			kl.light_color = spot.color
			kl.light_energy = 8.0
			kl.omni_range = 140.0
			add_child(kl)
		&"monolith":
			_solid(Vector3(30, 210, 30), base + Vector3(0, 105, 0), black)
			var slit := MeshInstance3D.new()
			var sb := BoxMesh.new()
			sb.size = Vector3(1.2, 180, 30.4)
			slit.mesh = sb
			slit.position = base + Vector3(0, 105, 0)
			slit.material_override = emissive(spot.color, 5.0)
			add_child(slit)
			_searchlight = Node3D.new()
			_searchlight.position = base + Vector3(0, 206, 0)
			add_child(_searchlight)
			var cone := MeshInstance3D.new()
			var cc := CylinderMesh.new()
			cc.top_radius = 1.5
			cc.bottom_radius = 45.0
			cc.height = 400.0
			cone.mesh = cc
			cone.rotation_degrees = Vector3(70, 0, 0)
			cone.position = Vector3(0, -70, 190)
			cone.material_override = _additive(spot.color, 0.05)
			_searchlight.add_child(cone)
		&"rings":
			var cyan := emissive(spot.color, 3.5)
			for k in 4:
				var ring := MeshInstance3D.new()
				var tm := TorusMesh.new()
				tm.inner_radius = 24.0 - k * 4.0
				tm.outer_radius = 26.0 - k * 4.0
				tm.rings = 48
				ring.mesh = tm
				ring.position = base + Vector3(0, 30 + k * 24, 0)
				ring.rotation_degrees = Vector3(12 * (k % 2 * 2 - 1), 0, 0)
				ring.material_override = cyan
				add_child(ring)
				_rings.append(ring)
			_solid(Vector3(4, 120, 4), base + Vector3(0, 60, 0), black)
		&"crystal":
			var crystal := MeshInstance3D.new()
			var pr := PrismMesh.new()
			pr.size = Vector3(46, 140, 38)
			crystal.mesh = pr
			crystal.position = base + Vector3(0, 70, 0)
			var pink := StandardMaterial3D.new()
			pink.albedo_color = Color(spot.color, 0.35)
			pink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			pink.emission_enabled = true
			pink.emission = spot.color
			pink.emission_energy_multiplier = 1.2
			pink.rim_enabled = true
			crystal.material_override = pink
			add_child(crystal)
	var name_label := Label3D.new()
	name_label.text = String(spot.label).to_upper()
	name_label.font_size = 240
	name_label.pixel_size = 0.03
	name_label.shaded = false
	name_label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	name_label.modulate = (spot.color as Color) * 2.0
	name_label.position = (spot.pos as Vector3) + Vector3(0, 12, 0)
	add_child(name_label)


## The entrance gate: a glowing frame with a trigger. Press E inside it.
func _build_icon(spot: Dictionary) -> void:
	var area := Area3D.new()
	area.position = spot.pos
	var cs := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 6.0
	cs.shape = sphere
	area.add_child(cs)
	var frame := emissive(spot.color, 4.0)
	for side in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.5, 7, 0.5)
		post.mesh = pm
		post.position = Vector3(3.5 * side, 1.5, 0)
		post.material_override = frame
		area.add_child(post)
	var lintel := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(7.5, 0.5, 0.5)
	lintel.mesh = lm
	lintel.position = Vector3(0, 5.0, 0)
	lintel.material_override = frame
	area.add_child(lintel)
	var veil := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(6.5, 6.5)
	veil.mesh = q
	veil.position = Vector3(0, 1.6, 0)
	veil.material_override = _additive(spot.color, 0.25, 0.0)
	area.add_child(veil)
	var light := OmniLight3D.new()
	light.light_color = spot.color
	light.omni_range = 14
	light.light_energy = 2.5
	light.position.y = 3
	area.add_child(light)
	var label := Label3D.new()
	label.text = "PRESS E" if spot.enterable else "NO CONTRACT"
	label.position.y = 6.2
	label.pixel_size = 0.012
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = spot.color
	area.add_child(label)
	area.body_entered.connect(func(b): if b is Persona: _near_icon = spot)
	area.body_exited.connect(func(b): if b is Persona and _near_icon == spot: _near_icon = {})
	area.set_meta("spot", spot)
	_icons.append(area)
	add_child(area)


func icon_area(label: String) -> Area3D:
	for a in _icons:
		if a.get_meta("spot").label == label:
			return a
	return null


## Test and scene hook: pretend the persona is at this gate.
func set_near(label: String) -> void:
	for a in _icons:
		if a.get_meta("spot").label == label:
			_near_icon = a.get_meta("spot")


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


# --- data highways -----------------------------------------------------------------

func _highways() -> void:
	var specs := [
		# From a launch pad by the start plaza straight to Kessler-Mori's gate.
		[Color(0.45, 1.0, 0.5), [Vector3(6, 3.0, 4), Vector3(8, 9, -60), Vector3(4, 12, -140), Vector3(0, 4.0, -196)]],
		# A loop past the transit rings and Halberd.
		[Color(0.3, 0.95, 1.0), [Vector3(-6, 3.0, 4), Vector3(-80, 18, -90), Vector3(-130, 22, -150), Vector3(20, 30, -180), Vector3(120, 14, -170)]],
		[Color(1.0, 0.3, 0.75), [Vector3(150, 3.0, -60), Vector3(60, 20, -110), Vector3(-40, 26, -60), Vector3(-200, 30, -20)]],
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
		c.bake_interval = 1.0
		var path := Path3D.new()
		path.curve = c
		path.add_to_group(Runner.RAIL_GROUP)
		add_child(path)
		highways.append(path)
		add_child(_tube(c, 0.35, emissive(spec[0], 5.0)))
		add_child(_tube(c, 1.4, _additive(spec[0], 0.12)))
		_launch_pad(pts[0], spec[0])
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var bm := BoxMesh.new()
		bm.size = Vector3(0.4, 0.4, 2.0)
		mm.mesh = bm
		mm.instance_count = 30
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = emissive((spec[0] as Color).lerp(Color.WHITE, 0.5), 6.0)
		add_child(mmi)
		_packets.append(mmi)


func _launch_pad(rail_start: Vector3, color: Color) -> void:
	var pad := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 2.2
	cm.bottom_radius = 2.4
	cm.height = 0.15
	pad.mesh = cm
	pad.position = Vector3(rail_start.x, 0.08, rail_start.z)
	pad.material_override = emissive(color, 3.0)
	add_child(pad)
	var label := Label3D.new()
	label.text = "JUMP TO RIDE"
	label.pixel_size = 0.01
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = color
	label.position = Vector3(rail_start.x, 4.5, rail_start.z)
	add_child(label)


func _tube(c: Curve3D, radius: float, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var length := c.get_baked_length()
	var steps := maxi(int(length / 3.0), 2)
	var sides := 8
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


func _rain() -> void:
	var p := CPUParticles3D.new()
	p.name = "Rain"
	p.amount = 1200 if not OS.has_feature("web") else 500
	p.lifetime = 2.5
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(120, 2, 120)
	p.direction = Vector3(0, -1, 0)
	p.spread = 2.0
	p.initial_velocity_min = 60.0
	p.initial_velocity_max = 80.0
	p.gravity = Vector3.ZERO
	var q := QuadMesh.new()
	q.size = Vector2(0.05, 2.0)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.4, 1.0, 0.55, 0.45)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	q.material = m
	p.mesh = q
	p.position = Vector3(0, 120, -60)
	add_child(p)


## Other deckers surfing the highways (scenery for now).
func _riders_build() -> void:
	for i in 3:
		var l := PersonaLook.default_look()
		l.kit = PersonaLook.KITS[i % 2]
		l.primary = Color.from_hsv(_r(), 0.8, 1.0)
		l.accent = Color.from_hsv(_r(), 0.8, 1.0)
		var r := RigBuilder.build(l.clamped(), null, OS.has_feature("web"))
		add_child(r)
		var ap := RigBuilder.animation_player(r)
		if ap and ap.has_animation("Crouch_Idle"):
			ap.play("Crouch_Idle")
		_riders.append(r)
		_rider_t.append(_r())


func _process(delta: float) -> void:
	_t += delta
	for h in highways.size():
		var c := highways[h].curve
		var length := c.get_baked_length()
		var mm := _packets[h].multimesh
		for i in mm.instance_count:
			var off := fmod(float(i) / mm.instance_count * length + _t * (30.0 + h * 8.0), length)
			mm.set_instance_transform(i, c.sample_baked_with_rotation(off))
	for i in _riders.size():
		var c := highways[(i + 1) % highways.size()].curve
		var length := c.get_baked_length()
		var off := fmod(_rider_t[i] * length + _t * 22.0, length - 2.0)
		var p := c.sample_baked(off)
		var ahead := c.sample_baked(off + 2.0)
		var r := _riders[i]
		r.position = p
		var dir := ahead - p
		if dir.length() > 0.01:
			r.rotation.y = atan2(dir.x, dir.z) + deg_to_rad(70)
	if _searchlight:
		_searchlight.rotation.y = sin(_t * 0.35) * 1.1 - 0.5
	for i in _rings.size():
		_rings[i].rotation.y += delta * (0.3 if i % 2 == 0 else -0.25)
