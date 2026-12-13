class_name ICAvatar
extends Node3D
## How one IC looks and moves. Each family has a silhouette that tells you
## what it does (Watchers: spindly sentries; Shredders: low bladed
## predators; Neuroburn: tall, wrong figures), and each host theme dresses it
## in its own style. "idle" and "hunt" loops play while it patrols; the battle
## director calls tell(), attack(), hurt() and die() during fights. A faint
## search cone shows its detection radius.

const ADD := preload("res://shaders/additive.gdshader")
const THEME_COLORS := {
	&"cathedral": [Color(1.0, 0.76, 0.3), Color(1.0, 0.2, 0.25)],
	&"clinic": [Color(0.9, 0.95, 0.95), Color(1.0, 0.3, 0.6)],
	&"junkyard": [Color(0.78, 0.42, 0.2), Color(1.0, 0.85, 0.25)],
	&"default": [Color(0.3, 0.95, 1.0), Color(1.0, 0.3, 0.25)],
}
const NAMES := {
	&"cathedral": {&"watcher": "Saint sentinel", &"shredder": "Censer", &"neuroburn": "The Confessor"},
	&"clinic": {&"watcher": "Orderly cam", &"shredder": "Gurney-hound", &"neuroburn": "The Surgeon"},
	&"junkyard": {&"watcher": "Headlight crow", &"shredder": "Scrap dog", &"neuroburn": "Scrap golem"},
}

var ic: ICInstance
var theme: StringName = &"cathedral"
var anim: AnimationPlayer
var look: Node3D
var cone: Node3D
## Body colour and accent (eyes, blades, the "noticed you" flare).
var color := Color.WHITE
var accent := Color.RED
var dying := false
var _glow_mats: Array[StandardMaterial3D] = []
var _target := Vector3.ZERO
var _t := 0.0
## Procedural motion for the body's parts (ICBodies registers them):
## [node, axis, speed] spin; [node, base rotation, axis, amp, freq, phase] wave;
## eyes that turn to the look target; shells that glitch; cores that pulse.
var _spins: Array = []
var _waves: Array = []
var _eyes: Array[Node3D] = []
var _glitches: Array = []
var _pulses: Array = []
var _shader_mats: Array[ShaderMaterial] = []
var look_target := Vector3.INF


func setup(p_ic: ICInstance, at: Vector3, p_theme: StringName = &"cathedral") -> void:
	ic = p_ic
	theme = p_theme if THEME_COLORS.has(p_theme) else &"default"
	color = THEME_COLORS[theme][0]
	accent = THEME_COLORS[theme][1]
	position = at
	_target = at
	look = Node3D.new()
	look.name = "Look"
	add_child(look)
	if p_ic.def.family == &"decker":
		_build_decker(p_ic.def)
	else:
		_build(p_ic.def.id)
	cone = _build_cone()
	add_child(cone)
	anim = AnimationPlayer.new()
	anim.name = "Anim"
	add_child(anim)
	var lib := AnimationLibrary.new()
	lib.add_animation("idle", _loop(false))
	lib.add_animation("hunt", _loop(true))
	anim.add_animation_library("", lib)
	anim.play("idle")


## The themed name, e.g. "Gurney-hound" for a clinic Shredder.
func display_name() -> String:
	return NAMES.get(theme, {}).get(ic.def.id, ic.def.display_name) if ic else ""


func move_to_point(p: Vector3) -> void:
	_target = p


## The cone reaches exactly as far as the IC can detect you.
func set_detection_radius(r: float) -> void:
	if cone:
		cone.scale = Vector3(r, r, r) / 9.0


func spin(n: Node3D, axis: Vector3, speed: float) -> void:
	_spins.append([n, axis.normalized(), speed])


func wave(n: Node3D, axis: Vector3, amp: float, freq: float, phase := 0.0, offset := Vector3.ZERO) -> void:
	_waves.append([n, n.rotation + offset, axis.normalized(), amp, freq, phase])


func track(n: Node3D) -> void:
	_eyes.append(n)


func glitch(n: Node3D) -> void:
	_glitches.append([n, n.position])


func pulse(m: StandardMaterial3D, base: float, amp: float, freq: float) -> void:
	_pulses.append([m, base, amp, freq])


## Everything on the body moves: faster and twitchier when it's hunting you.
func _animate(delta: float) -> void:
	var hunting := ic != null and (ic.state == &"hunting" or ic.state == &"engaged")
	var pace := 1.8 if hunting else 1.0
	_clock += delta * pace
	for sp in _spins:
		var n: Node3D = sp[0]
		n.rotate_object_local(sp[1], sp[2] * pace * delta)
	for w in _waves:
		var n: Node3D = w[0]
		n.rotation = w[1] + w[2] * sin(_clock * w[4] + w[5]) * w[3]
	if look_target != Vector3.INF:
		for e in _eyes:
			# Turn in the eye's own space: the bodies are scaled, so global bases aren't pure rotations.
			var local := (e.get_parent() as Node3D).global_transform.affine_inverse() * look_target
			var to := local - e.position
			if to.length() > 0.05 and absf(to.normalized().y) < 0.98:
				var want := Basis.looking_at(to.normalized(), Vector3.UP, true).get_rotation_quaternion()
				e.quaternion = e.quaternion.slerp(want, clampf(delta * 6.0, 0.0, 1.0))
	for g in _glitches:
		var n: Node3D = g[0]
		var on := randf() < (0.25 if hunting else 0.1)
		n.visible = on
		if on:
			n.position = g[1] + Vector3(randf_range(-0.08, 0.08), randf_range(-0.04, 0.04), randf_range(-0.08, 0.08))
	for pu in _pulses:
		var m: StandardMaterial3D = pu[0]
		m.emission_energy_multiplier = pu[1] + sin(_clock * pu[3]) * pu[2]


var _clock := 0.0


func _process(delta: float) -> void:
	_t += delta
	_animate(delta)
	position = position.move_toward(_target, 10.0 * delta)
	if not dying:
		visible = ic != null and ic.is_active()
	if ic and anim and not dying:
		var want := "hunt" if ic.state == &"hunting" or ic.state == &"engaged" else "idle"
		if anim.current_animation != want:
			anim.play(want, 0.3)
	if cone:
		cone.rotation.y = sin(_t * 0.6) * 1.2
		cone.visible = not dying and (ic == null or ic.state != &"engaged")


# --- battle beats (called by the battle director) -----------------------------------

func face(p: Vector3) -> void:
	look_target = p + Vector3(0, 1.2, 0)
	var to := p - global_position
	if Vector2(to.x, to.z).length() > 0.1:
		look.rotation.y = atan2(to.x, to.z)


## The tell: it notices you. Eyes flare and it rears up.
func tell(speed := 1.0) -> void:
	_flare(4.0, 0.4 / speed)
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(look, "scale", Vector3(1.12, 1.18, 1.12), 0.12 / speed)
	tw.tween_property(look, "scale", Vector3.ONE, 0.2 / speed)


## The attack motion toward a point (the effect itself is the director's).
func attack(at: Vector3, speed := 1.0) -> void:
	face(at)
	var home := look.position
	var to := (at - global_position)
	to.y = 0
	var reach := to.normalized() * minf(to.length() * 0.55, 3.0)
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	match ic.def.family:
		&"harmful":
			tw.tween_property(look, "position", home - reach * 0.15, 0.12 / speed)     # wind up
			tw.tween_property(look, "position", home + reach, 0.08 / speed).set_ease(Tween.EASE_IN)
			tw.tween_interval(0.12 / speed)
			tw.tween_property(look, "position", home, 0.25 / speed)
		&"lethal":
			tw.tween_property(look, "position", home + Vector3(0, 0.6, 0), 0.25 / speed)
			tw.tween_callback(func(): _flare(6.0, 0.5 / speed))
			tw.tween_interval(0.2 / speed)
			tw.tween_property(look, "position", home, 0.3 / speed)
		_:
			tw.tween_property(look, "rotation:x", -0.3, 0.15 / speed)
			tw.tween_interval(0.25 / speed)
			tw.tween_property(look, "rotation:x", 0.0, 0.2 / speed)


## Hit: knocked back away from `from`, harder for bigger hits, and a white flash.
func hurt(from: Vector3, level: int, speed := 1.0) -> void:
	var away := global_position - from
	away.y = 0
	away = away.normalized() * (0.3 + 0.35 * level)
	var home := look.position
	_flare(8.0, 0.15 / speed, Color.WHITE)
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(look, "position", home + away, 0.06 / speed).set_ease(Tween.EASE_OUT)
	tw.tween_property(look, "rotation:z", 0.25 * signf(away.x + 0.01), 0.05 / speed)
	tw.tween_property(look, "position", home, 0.35 / speed).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(look, "rotation:z", 0.0, 0.35 / speed)


## Its own death: Watchers shatter, Shredders burn out into glyphs, Neuroburn
## collapse into a column of code.
func die(speed := 1.0) -> void:
	dying = true
	visible = true
	var parent := get_parent()
	var at := global_position + Vector3(0, 0.8, 0)
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	match ic.def.family if ic else &"nuisance":
		&"harmful":
			BattleFX.sparks(parent, at, accent, 60, 6.0)
			BattleFX.code_burst(parent, at, accent, 16)
			tw.tween_property(look, "scale", Vector3(1.2, 0.1, 1.2), 0.5 / speed)
		&"lethal":
			BattleFX.code_burst(parent, at + Vector3(0, 1.0, 0), Color(1.0, 0.25, 0.3), 30)
			tw.tween_property(look, "scale", Vector3(0.05, 1.8, 0.05), 0.45 / speed)
			tw.tween_property(look, "scale", Vector3(0.05, 0.01, 0.05), 0.2 / speed)
		_:
			BattleFX.shards(parent, at, color.lerp(accent, 0.4), 24)
			tw.tween_property(look, "scale", Vector3.ZERO, 0.08 / speed)
	tw.tween_callback(func():
		visible = false
		dying = false)


## Shader surfaces (ICBodies' skin, energy and sigils) take part in flares.
func register_shader(m: ShaderMaterial) -> void:
	_shader_mats.append(m)


func _flare(energy: float, seconds: float, c := Color(0, 0, 0, 0)) -> void:
	if not _shader_mats.is_empty():
		var tw := create_tween()
		tw.set_ignore_time_scale(true)
		tw.tween_method(func(v: float):
			for m in _shader_mats:
				m.set_shader_parameter("flare", v * energy * 0.4)
				if c.a > 0.0:
					m.set_shader_parameter("flash_color", Color(c.r, c.g, c.b, v)), 1.0, 0.0, seconds)
	for m in _glow_mats:
		var base := m.emission_energy_multiplier
		var col := m.emission
		if c.a > 0.0:
			m.emission = c
		m.emission_energy_multiplier = energy
		var tw := create_tween()
		tw.set_ignore_time_scale(true)
		tw.tween_property(m, "emission_energy_multiplier", base, seconds)
		tw.parallel().tween_property(m, "emission", col, seconds)


# --- bodies -----------------------------------------------------------------------

func _glow(c: Color, e: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = e
	_glow_mats.append(m)
	return m


static func _matte(c: Color, rough := 0.5, metal := 0.3) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


func _part(parent: Node3D, m: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, p_name := "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	if p_name != "":
		mi.name = p_name
	parent.add_child(mi)
	return mi


func _box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b


func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	return s


func _cyl(top: float, bottom: float, h: float, sides := 12) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = sides
	return c


func _limb(name_: String, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = name_
	n.position = pos
	look.add_child(n)
	return n


func _build(id: StringName) -> void:
	ICBodies.build(self, theme, id)


## A security decker is a person: a full-quality persona with a name tag.
func _build_decker(def: ICDef) -> void:
	var l := SecurityDeckers.look(def.person)
	color = l.primary
	accent = l.accent
	var rig := RigBuilder.build(l, null, OS.has_feature("web"))
	rig.name = "Persona"
	rig.position.y = -1.0
	look.add_child(rig)
	var ap := RigBuilder.animation_player(rig)
	if ap and ap.has_animation("Spell_Simple_Idle"):
		ap.play("Spell_Simple_Idle")
	var tag := Label3D.new()
	tag.name = "Tag"
	tag.text = "%s\nSECURITY DECKER · %s" % [def.display_name, Lore.entity(String(Lore.person(def.person).get("entity", ""))).get("name", "")]
	tag.font_size = 36
	tag.pixel_size = 0.005
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.modulate = accent.lightened(0.3)
	tag.outline_size = 8
	tag.position = Vector3(0, 1.4, 0)
	look.add_child(tag)


func _build_cone() -> Node3D:
	var holder := Node3D.new()
	holder.name = "Cone"
	var beam := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.15
	cm.bottom_radius = 3.0
	cm.height = 9.0                       # unit length; scaled to the radius
	beam.mesh = cm
	beam.rotation_degrees.x = 90
	beam.position = Vector3(0, 0, 4.5)
	var m := ShaderMaterial.new()
	m.shader = ADD
	m.set_shader_parameter("color", accent)
	m.set_shader_parameter("energy", 0.07)
	beam.material_override = m
	holder.add_child(beam)
	holder.rotation_degrees.x = 25
	return holder


## Patrol loops: a bob and sway idle, quicker and tenser when hunting, plus
## whatever limbs the body has (legs scuttle, blades flex, arms sway, halos spin).
func _loop(hunting: bool) -> Animation:
	var a := Animation.new()
	a.length = 2.0 if not hunting else 1.0
	a.loop_mode = Animation.LOOP_LINEAR
	var bob := a.add_track(Animation.TYPE_VALUE)
	a.track_set_path(bob, "Look:position")
	var amp := 0.15 if not hunting else 0.08
	a.track_insert_key(bob, 0.0, Vector3(0, 0, 0))
	a.track_insert_key(bob, a.length * 0.5, Vector3(0, amp, 0))
	a.track_insert_key(bob, a.length, Vector3(0, 0, 0))
	var turn := a.add_track(Animation.TYPE_VALUE)
	a.track_set_path(turn, "Look:rotation")
	var sway := 0.4 if not hunting else 0.15
	a.track_insert_key(turn, 0.0, Vector3(0, -sway, 0))
	a.track_insert_key(turn, a.length * 0.5, Vector3(0, sway, 0))
	a.track_insert_key(turn, a.length, Vector3(0, -sway, 0))
	for c in look.get_children():
		var n := String(c.name)
		var t := -1
		if n.begins_with("Leg") or n.begins_with("Arm"):
			t = a.add_track(Animation.TYPE_VALUE)
			a.track_set_path(t, "Look/%s:rotation" % n)
			var swing := (0.35 if hunting else 0.15) * (1.0 if hash(n) % 2 == 0 else -1.0)
			var base: Vector3 = c.rotation
			a.track_insert_key(t, 0.0, base + Vector3(0, 0, swing))
			a.track_insert_key(t, a.length * 0.5, base + Vector3(0, 0, -swing))
			a.track_insert_key(t, a.length, base + Vector3(0, 0, swing))
		elif n == "Blades":
			t = a.add_track(Animation.TYPE_VALUE)
			a.track_set_path(t, "Look/Blades:rotation")
			var spin := TAU if hunting else PI * 0.25
			a.track_insert_key(t, 0.0, Vector3.ZERO)
			a.track_insert_key(t, a.length, Vector3(0, spin, 0))
		elif n == "Halo":
			t = a.add_track(Animation.TYPE_VALUE)
			a.track_set_path(t, "Look/Halo:rotation")
			a.track_insert_key(t, 0.0, Vector3(deg_to_rad(80), 0, 0))
			a.track_insert_key(t, a.length, Vector3(deg_to_rad(80), 0, TAU * (2.0 if hunting else 1.0)))
	return a
