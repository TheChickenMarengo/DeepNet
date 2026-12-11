class_name NetTouches
extends Node3D
## Small things that make the city read as the internet: cookie drones that
## tail you around the Core and the Harbour, personalised ad popups, avatars
## logging off and back on, and licensed AI assistants at public kiosks.

const ADS := ["PERSONALISED FOR %s: Synapse+ boost, 20%% off", "%s, your persona looks tired. Try a Dreams on Credit night",
	"PEOPLE LIKE %s ALSO BOUGHT: Halva Tek firmware", "%s! Pre-approved: Orbital Loans, 0%% for 3 months*",
	"Soda-9: the official drink of runners like %s", "%s, your Nine Lives quote is ready", "%s, Signal Nine thinks you'll like this story"]
const DRONES := 3
const AD_EVERY := 22.0

var grid: Grid
var drones: Array[Node3D] = []
var _t := 0.0
var _ad_t := 8.0
var _flicker_t := 3.0
var _ad: Label3D
var _ad_left := 0.0
var _offline: Array = []      # [node, seconds until back]
var scatter := 0.0            # seconds the cookie drones keep away (you dashed through them)
var _sign_t := 0.0            # throttles the sign animation (a tick every 0.08 s)
var _sign_district: StringName = &""


func setup(g: Grid) -> void:
	grid = g
	var m := CityKit.emissive(Color(1.0, 0.85, 0.5), 1.0)
	for i in DRONES:
		var d := Node3D.new()
		d.name = "CookieDrone%d" % i
		var body := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.12
		sm.height = 0.24
		body.mesh = sm
		body.material_override = m
		d.add_child(body)
		var eye := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.3, 0.03, 0.03)
		eye.mesh = bm
		eye.material_override = CityKit.emissive(Color(1, 0.3, 0.3), 1.5)
		d.add_child(eye)
		var tag := Label3D.new()
		tag.text = "cookie"
		tag.font_size = 24
		tag.pixel_size = 0.004
		tag.fixed_size = false
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.modulate = Color(1.0, 0.85, 0.5, 0.8)
		tag.position.y = 0.35
		d.add_child(tag)
		d.visible = false
		add_child(d)
		drones.append(d)
	_ad = Label3D.new()
	_ad.name = "AdPopup"
	_ad.font_size = 64
	_ad.pixel_size = 0.01
	_ad.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_ad.modulate = Color(1.0, 0.4, 0.8)
	_ad.outline_size = 10
	_ad.visible = false
	add_child(_ad)


## Where trackers follow you: the commercial districts.
func tracked_here() -> bool:
	if grid == null or grid.persona == null:
		return false
	var d := grid.map.district_at(grid.persona.global_position)
	return d == &"core" or d == &"harbour"


func _process(delta: float) -> void:
	if grid == null or grid.persona == null:
		return
	_t += delta
	var on := tracked_here()
	var p := grid.persona.global_position
	# Dash through the cookie drones and they scatter, then drift back.
	if grid.persona.move_state == &"dash" or grid.persona.velocity.length() > 24.0:
		if scatter <= 0.0 and on:
			Sfx.play(self, &"blip", -16.0, 1.8)
		scatter = 2.5
	scatter = maxf(0.0, scatter - delta)
	for i in drones.size():
		var d := drones[i]
		if on and not d.visible:
			d.global_position = p + Vector3(0, 8, 0)
		d.visible = on
		if on:
			var a := _t * 0.7 + TAU * i / drones.size()
			var r := 1.8 + scatter * 5.0
			var want := p + Vector3(cos(a) * r, 3.1 + sin(_t * 2.0 + i) * 0.3 + scatter * 2.5, sin(a) * r)
			d.global_position = d.global_position.lerp(want, minf(1.0, delta * 2.0))
			var to := p + Vector3(0, 1.5, 0) - d.global_position
			if Vector2(to.x, to.z).length() > 0.05:      # straight above you, look_at has no sideways to work with
				d.look_at(p + Vector3(0, 1.5, 0), Vector3.UP, true)
	_tick_ad(delta, on, p)
	_tick_flicker(delta)
	_tick_decor()
	_tick_signs(delta)


func _tick_ad(delta: float, on: bool, p: Vector3) -> void:
	if _ad_left > 0.0:
		_ad_left -= delta
		_ad.modulate.a = clampf(_ad_left, 0.0, 1.0)
		if _ad_left <= 0.0:
			_ad.visible = false
		return
	_ad_t -= delta
	if _ad_t > 0.0 or not on:
		return
	_ad_t = AD_EVERY
	var who := grid.career.name.to_upper() if grid.career else "RUNNER"
	_ad.text = ADS[int(_t * 7.0) % ADS.size()] % who
	var fwd := -grid.persona.pivot.global_transform.basis.z
	fwd.y = 0
	_ad.global_position = p + fwd.normalized() * 7.0 + Vector3(0, 3.2, 0)
	_ad.visible = true
	_ad_left = 4.5


## Every few seconds an avatar somewhere logs off, and comes back later.
func _tick_flicker(delta: float) -> void:
	for o in _offline.duplicate():
		o[1] -= delta
		if o[1] <= 0.0:
			_offline.erase(o)
			if is_instance_valid(o[0]):
				o[0].visible = true
	_flicker_t -= delta
	if _flicker_t > 0.0:
		return
	_flicker_t = 2.5 + fmod(_t * 3.7, 3.0)
	var avatars := get_tree().get_nodes_in_group(&"avatars")
	if avatars.is_empty():
		return
	var a: Node3D = avatars[int(_t * 13.0) % avatars.size()]
	if a.visible:
		a.visible = false
		_offline.append([a, 3.0 + fmod(_t, 4.0)])


## A licensed AI assistant: a translucent hologram bust with a name tag.
static func assistant(parent: Node3D, pos: Vector3, name: String, role: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Assistant_" + name
	root.position = pos
	var col := Color(0.55, 0.85, 1.0)
	var holo := CityKit.additive(col, 0.9)
	var torso := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.25
	cm.bottom_radius = 0.5
	cm.height = 0.9
	torso.mesh = cm
	torso.material_override = holo
	torso.position.y = 1.45
	root.add_child(torso)
	var head := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.24
	sm.height = 0.48
	head.mesh = sm
	head.material_override = holo
	head.position.y = 2.15
	root.add_child(head)
	var base := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.45
	tm.outer_radius = 0.55
	base.mesh = tm
	base.material_override = CityKit.emissive(col, 3.0)
	base.position.y = 0.9
	root.add_child(base)
	var tag := Label3D.new()
	tag.text = "%s\n%s" % [name, role]
	tag.font_size = 40
	tag.pixel_size = 0.006
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.modulate = col * 1.4
	tag.position.y = 2.65
	root.add_child(tag)
	parent.add_child(root)
	return root


## Koi swim lazy loops; hologram trees sway, and ripple when you walk past;
## doors open as you come near; ads turn to watch you; trophies spin.
func _tick_decor() -> void:
	var p := grid.persona.global_position
	var dt := get_process_delta_time()
	for v in get_tree().get_nodes_in_group(&"facade_veil"):
		var near: bool = (v as Node3D).global_position.distance_to(p) < 7.0
		var was: bool = v.get_meta("open", false)
		if near != was:
			v.set_meta("open", near)
			if near:
				Sfx.play(self, &"blip", -14.0, 1.3)
		var m := v.material_override as ShaderMaterial
		if m:
			var e: float = m.get_shader_parameter("energy")
			m.set_shader_parameter("energy", move_toward(e, 0.04 if near else 0.35, dt * 1.5))
		v.scale.y = move_toward(v.scale.y, 0.08 if near else 1.0, dt * 3.0)
		v.position.y = 2.0 + (1.0 - v.scale.y) * 1.9
	for a in get_tree().get_nodes_in_group(&"ad_follow"):
		var to: Vector3 = p - a.global_position
		if Vector2(to.x, to.z).length() < 70.0:
			var base: float = a.get_meta("base_yaw", a.rotation.y)
			a.set_meta("base_yaw", base)
			var want := clampf(wrapf(atan2(to.x, to.z) - base, -PI, PI), -0.7, 0.7)
			a.rotation.y = lerp_angle(a.rotation.y, base + want, dt * 2.0)
	for tr in get_tree().get_nodes_in_group(&"trophies"):
		tr.rotation.y += dt * 0.8
	for sw in get_tree().get_nodes_in_group(&"sweep"):
		var base: Basis = sw.get_meta("base")
		var a: float = sin(_t * 0.25 + float(sw.get_meta("phase"))) * float(sw.get_meta("sweep"))
		sw.basis = Basis(Vector3.UP, a) * base
	for k in get_tree().get_nodes_in_group(&"koi"):
		var c: Vector3 = k.get_meta("centre")
		var a: float = _t * 0.35 + float(k.get_meta("phase"))
		var r: float = k.get_meta("radius")
		k.position = c + Vector3(cos(a) * r, sin(a * 2.0) * 0.6, sin(a) * r)
		k.rotation.y = -a
	for t in get_tree().get_nodes_in_group(&"holo_sway"):
		t.rotation.z = sin(_t * 0.8 + t.position.x * 0.1) * 0.03
		var near: bool = (t as Node3D).global_position.distance_to(p) < 6.0
		var ripple: float = t.get_meta("ripple", 0.0)
		if near and ripple <= 0.0:
			ripple = 1.0
		ripple = maxf(0.0, ripple - dt * 0.8)
		t.set_meta("ripple", ripple if near or ripple > 0.0 else 0.0)
		var s := 1.0 + sin(_t * 9.0) * 0.08 * ripple
		t.scale = Vector3(s, 1.0 + sin(_t * 9.0 + 1.0) * 0.06 * ripple, s)
		t.rotation.y += dt * 1.5 * ripple


## Hologram signs in the district you're in come alive: 2 buzz and flicker,
## 3 scroll like a marquee, 4 have a broken letter, 5 pulse.
func _tick_signs(delta: float) -> void:
	_sign_t += delta
	if _sign_t < 0.08:
		return
	_sign_t = 0.0
	if (grid.weather and grid.weather.active()) or grid._event != &"":
		return        # storms, blackouts and flicker events drive the signs themselves
	if grid.current_district != _sign_district:
		# Leaving a district: put its signs back to rest, whole and lit.
		var old: District = grid.districts.get(_sign_district)
		if old:
			for s in old.signs:
				if is_instance_valid(s):
					s.visible = true
					s.text = s.get_meta("text", s.text)
					s.modulate = s.get_meta("base", s.modulate)
		_sign_district = grid.current_district
	var d: District = grid.districts.get(grid.current_district)
	if d == null:
		return
	var tick := int(_t * 12.5)
	for s in d.signs:
		if not is_instance_valid(s):
			continue
		var anim: int = s.get_meta("anim", 0)
		var text: String = s.get_meta("text", s.text)
		var h := absi(hash(text))
		match anim:
			2:
				# Buzz: now and then it drops out for a moment.
				s.visible = (tick + h) % 37 > 1 and not ((tick + h) % 53 == 0)
				var base: Color = s.get_meta("base")
				s.modulate = base * (0.85 + 0.15 * float((tick * 7 + h) % 5) / 4.0)
			3:
				if text.length() > 8 and not text.contains("\n"):
					var off := (tick / 2 + h) % (text.length() + 3)
					var padded := text + "   "
					s.text = (padded + padded).substr(off, text.length())
			4:
				# A broken letter flickering in and out.
				var i := h % maxi(text.length(), 1)
				if text[i] != " " and text[i] != "\n":
					s.text = text if (tick + h) % 6 < 3 else text.substr(0, i) + "_" + text.substr(i + 1)
			5:
				var base2: Color = s.get_meta("base")
				s.modulate = base2 * (0.65 + 0.35 * (0.5 + 0.5 * sin(_t * 2.5 + float(h % 10))))
