class_name Grid
extends Node3D
## The open DeepNet between hosts: black void, neon floor, data lines, host icons.

signal host_chosen(host: HostDef)
signal message(text: String)

const ICON_SPOTS := [
	{"pos": Vector3(0, 6, -60), "shape": &"cube", "color": Color(1.0, 0.85, 0.3), "enterable": true, "label": "Kessler-Mori Financial"},
	{"pos": Vector3(-55, 10, -30), "shape": &"octa", "color": Color(0.25, 0.95, 1.0), "enterable": false, "label": "Civic Transit Authority"},
	{"pos": Vector3(50, 4, -40), "shape": &"star", "color": Color(1.0, 0.2, 0.4), "enterable": false, "label": "Redline Clinic"},
	{"pos": Vector3(25, 14, -95), "shape": &"octa", "color": Color(1.0, 0.25, 0.85), "enterable": false, "label": "Halberd Security"},
]

var job: JobDef
var persona: Persona
var _near_icon: Dictionary = {}
var _icons: Array[Area3D] = []


func setup(p_job: JobDef) -> void:
	job = p_job


func _ready() -> void:
	_build_environment()
	_build_floor()
	for spot in ICON_SPOTS:
		_build_icon(spot)
	_build_data_lines()
	persona = preload("res://scenes/persona/persona.tscn").instantiate()
	persona.position = Vector3(0, 3, 0)
	add_child(persona)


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


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.015, 0.02, 0.045)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.1, 0.15, 0.3)
	env.glow_enabled = true
	env.glow_intensity = 1.1
	env.glow_bloom = 0.15
	env.fog_enabled = true
	env.fog_light_color = Color(0.04, 0.08, 0.2)
	env.fog_density = 0.006
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _build_floor() -> void:
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(600, 600)
	mi.mesh = plane
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/grid_floor.gdshader")
	mi.material_override = mat
	add_child(mi)


static func emissive(color: Color, energy := 3.0, alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color, alpha)
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


func _build_icon(spot: Dictionary) -> void:
	var area := Area3D.new()
	area.position = spot.pos
	var cs := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 7.0
	cs.shape = sphere
	area.add_child(cs)
	var mi := MeshInstance3D.new()
	match spot.shape:
		&"cube":
			var box := BoxMesh.new()
			box.size = Vector3.ONE * 5
			mi.mesh = box
		&"octa":
			var prism := SphereMesh.new()
			prism.radial_segments = 4
			prism.rings = 2
			prism.radius = 3.5
			prism.height = 7
			mi.mesh = prism
		_:
			var torus := TorusMesh.new()
			torus.inner_radius = 2.0
			torus.outer_radius = 3.5
			mi.mesh = torus
	mi.material_override = emissive(spot.color, 2.0, 0.35)
	area.add_child(mi)
	var label := Label3D.new()
	label.text = spot.label
	label.position.y = 6
	label.pixel_size = 0.02
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = spot.color
	area.add_child(label)
	var light := OmniLight3D.new()
	light.light_color = spot.color
	light.omni_range = 16
	light.light_energy = 2.0
	area.add_child(light)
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


## Test and scene hook: pretend the persona is at this icon.
func set_near(label: String) -> void:
	for a in _icons:
		if a.get_meta("spot").label == label:
			_near_icon = a.get_meta("spot")


func _build_data_lines() -> void:
	var im := ImmediateMesh.new()
	var mi := MeshInstance3D.new()
	mi.mesh = im
	mi.material_override = emissive(Color(1.0, 0.25, 0.85), 4.0)
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	var hub := Vector3(0, 2, -20)
	for spot in ICON_SPOTS:
		im.surface_add_vertex(hub)
		im.surface_add_vertex(spot.pos)
	for i in ICON_SPOTS.size():
		im.surface_add_vertex(ICON_SPOTS[i].pos)
		im.surface_add_vertex(ICON_SPOTS[(i + 1) % ICON_SPOTS.size()].pos)
	im.surface_end()
	add_child(mi)
