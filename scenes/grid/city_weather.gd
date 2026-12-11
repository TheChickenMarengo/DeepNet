class_name CityWeather
extends Node3D
## DeepNet weather. Data storms: falling code, lightning that whites out the
## sky, highways crackling and signs stuttering. Blackouts: the city's
## lights die, then reboot district by district. Grid starts them.

const BOLT_COLOUR := Color(0.7, 1.0, 0.95)

var grid: Grid
var kind: StringName = &""
var left := 0.0
var length := 0.0
var code_rain: CPUParticles3D
var _bolt_t := 0.0
var _flash := 0.0
var _base_ambient := 0.35
var _lights := {}          # OmniLight3D -> energy
var _bolts: Array = []     # [node, seconds left]
var _dice := Dice.new(77)
var _dark_layer: CanvasLayer
var _dark: ColorRect


func setup(g: Grid) -> void:
	grid = g
	_base_ambient = g.env.ambient_light_energy if g.env else 0.35
	code_rain = CPUParticles3D.new()
	code_rain.name = "CodeRain"
	code_rain.amount = 260 if OS.has_feature("web") else 700
	code_rain.lifetime = 3.0
	code_rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	code_rain.emission_box_extents = Vector3(70, 2, 70)
	code_rain.direction = Vector3(0, -1, 0)
	code_rain.spread = 0.0
	code_rain.initial_velocity_min = 18.0
	code_rain.initial_velocity_max = 30.0
	code_rain.gravity = Vector3.ZERO
	code_rain.local_coords = false
	var q := QuadMesh.new()
	q.size = Vector2(0.35, 0.55)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.5, 1.0, 0.65, 1.0)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	q.material = m
	code_rain.mesh = q
	code_rain.emitting = false
	add_child(code_rain)
	# The dark: a screen overlay under the UI, so even glowing things dim.
	_dark_layer = CanvasLayer.new()
	_dark_layer.layer = 0
	_dark = ColorRect.new()
	_dark.color = Color(0.0, 0.0, 0.02, 0.0)
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dark_layer.add_child(_dark)
	add_child(_dark_layer)


func active() -> bool:
	return kind != &""


func start_storm(seconds := 35.0) -> void:
	kind = &"storm"
	left = seconds
	length = seconds
	code_rain.emitting = true
	_bolt_t = 2.0
	grid.post_news("WEATHER // Data storm over %s: expect packet loss and lightning" % grid.map.district(grid.current_district).get("label", "the DeepNet"))


func start_blackout(seconds := 25.0) -> void:
	kind = &"blackout"
	left = seconds
	length = seconds
	_lights.clear()
	for l in grid.find_children("*", "OmniLight3D", true, false):
		_lights[l] = l.light_energy
	_set_signs(false)
	_set_decor(false)
	grid.post_news("SYSTEM // BLACKOUT: power to the city's render farms lost. Rerouting...")


func stop() -> void:
	if kind == &"blackout":
		_restore_lights()
		_set_signs(true)
		_set_decor(true)
	_dark.color = Color(0.0, 0.0, 0.02, 0.0)
	code_rain.emitting = false
	for b in _bolts:
		if is_instance_valid(b[0]):
			b[0].queue_free()
	_bolts.clear()
	_packets_energy(6.0)
	if grid.env:
		grid.env.ambient_light_energy = _base_ambient
		grid.env.glow_intensity = 0.9
	kind = &""


func _process(delta: float) -> void:
	if grid == null:
		return
	for b in _bolts.duplicate():
		b[1] -= delta
		if b[1] <= 0.0:
			if is_instance_valid(b[0]):
				b[0].queue_free()
			_bolts.erase(b)
	if grid.env:
		_flash = maxf(0.0, _flash - delta * 4.0)
	if not active():
		if grid.env:
			grid.env.ambient_light_energy = _base_ambient + _flash
		return
	left -= delta
	if grid.persona:
		code_rain.global_position = grid.persona.global_position + Vector3(0, 60, 0)
	match kind:
		&"storm":
			_bolt_t -= delta
			if _bolt_t <= 0.0:
				_bolt_t = 2.0 + CityKit.rand(_dice) * 4.0
				lightning()
			# Highways crackle; signs stutter.
			_packets_energy(3.0 + CityKit.rand(_dice) * 9.0)
			if grid.districts.has(grid.current_district):
				for s in (grid.districts[grid.current_district] as District).signs:
					s.visible = fmod(grid._t * 7.0 + s.position.x * 0.3, 1.0) > 0.12
			if grid.env:
				grid.env.ambient_light_energy = _base_ambient + _flash
		&"blackout":
			var rebooting := left < 4.0
			var dark := 0.12
			if grid.env:
				grid.env.ambient_light_energy = _base_ambient * (0.25 if not rebooting else 0.25 + (4.0 - left) / 4.0 * 0.75)
				grid.env.glow_intensity = 0.4 if not rebooting else 0.9
			for l in _lights:
				if is_instance_valid(l):
					l.light_energy = _lights[l] * (dark if not rebooting else (1.0 if CityKit.rand(_dice) > left / 4.0 else dark))
			_packets_energy(0.5 if not rebooting else 6.0 * (4.0 - left) / 4.0)
			var want := 0.72 if not rebooting else 0.72 * left / 4.0
			if rebooting and CityKit.rand(_dice) < 0.15:
				want = 0.1      # the reboot stutters
			_dark.color = Color(0.0, 0.0, 0.02, move_toward(_dark.color.a, want, delta * 2.5))
			if rebooting:
				for d in grid.districts.values():
					for s in (d as District).signs:
						s.visible = CityKit.rand(_dice) > left / 4.0
	if left <= 0.0:
		if kind == &"blackout":
			grid.post_news("SYSTEM // Power restored. The Transit Authority blames 'rogue packets'.")
		stop()


## A bolt of lightning somewhere near you: a jagged line of light from the
## sky, a white flash and a crack of thunder.
func lightning() -> void:
	if grid.persona == null:
		return
	# Somewhere you can see it: ahead of the camera, off to one side.
	var fwd := -grid.persona.pivot.global_basis.z
	fwd.y = 0
	fwd = fwd.normalized().rotated(Vector3.UP, (CityKit.rand(_dice) - 0.5) * 1.2)
	var ground := grid.persona.global_position + fwd * (30.0 + CityKit.rand(_dice) * 40.0)
	ground.y = 0.0
	var top := ground + Vector3((CityKit.rand(_dice) - 0.5) * 30.0, 140.0, (CityKit.rand(_dice) - 0.5) * 30.0)
	var bolt := Node3D.new()
	bolt.name = "Bolt"
	add_child(bolt)
	var m := CityKit.emissive(BOLT_COLOUR, 9.0)
	var prev := top
	for k in 10:
		var t := float(k + 1) / 10.0
		var nxt := top.lerp(ground, t) + (Vector3((CityKit.rand(_dice) - 0.5) * 8.0, 0, (CityKit.rand(_dice) - 0.5) * 8.0) if k < 9 else Vector3.ZERO)
		var seg := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.7, prev.distance_to(nxt), 0.7)
		seg.mesh = bm
		seg.material_override = m
		bolt.add_child(seg)
		seg.global_position = (prev + nxt) * 0.5
		var dir := (nxt - prev).normalized()
		if absf(dir.dot(Vector3.FORWARD)) < 0.99:
			seg.global_basis = Basis(dir.cross(Vector3.FORWARD).normalized(), dir, dir.cross(dir.cross(Vector3.FORWARD)).normalized() * -1.0).orthonormalized()
		prev = nxt
	_bolts.append([bolt, 0.35])
	_dark.color = Color(0.85, 1.0, 1.0, 0.35)      # the white-out
	var tw := _dark.create_tween()
	tw.tween_property(_dark, "color:a", 0.0, 0.3)
	_flash = 1.6
	Sfx.play(grid, &"thud", -6.0, 0.5)
	Sfx.play(grid, &"glitch", -12.0, 0.7)


func _packets_energy(e: float) -> void:
	for mmi in grid._packets:
		if is_instance_valid(mmi) and mmi.material_override is StandardMaterial3D:
			(mmi.material_override as StandardMaterial3D).emission_energy_multiplier = e


func _set_signs(on: bool) -> void:
	for d in grid.districts.values():
		for s in (d as District).signs:
			s.visible = on
	for t in grid._tickers:
		t.visible = on


func _set_decor(on: bool) -> void:
	for g in [&"holo_sway", &"koi", &"ad_follow"]:
		for n in grid.get_tree().get_nodes_in_group(g):
			n.visible = on


func _restore_lights() -> void:
	for l in _lights:
		if is_instance_valid(l):
			l.light_energy = _lights[l]
	_lights.clear()
