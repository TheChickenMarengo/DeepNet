class_name ICAvatar
extends Node3D
## How one IC looks in the cathedral. Watcher: an eye-lantern on a chain whose
## iris tracks you. Shredder: a bladed sentinel whose blades unfold when it
## hunts. Neuroburn: a dark winged figure with a burning core. Each has
## "idle" and "hunt" animations and a faint search cone whose length is its
## detection radius. It moves between rooms when the rules move it.

const ADD := preload("res://shaders/additive.gdshader")

var ic: ICInstance
var anim: AnimationPlayer
var look: Node3D
var cone: Node3D
var _target := Vector3.ZERO
var _t := 0.0


func setup(p_ic: ICInstance, at: Vector3) -> void:
	ic = p_ic
	position = at
	_target = at
	look = _build_look(p_ic.def.id)
	look.name = "Look"
	add_child(look)
	cone = _build_cone(p_ic.def.id)
	add_child(cone)
	anim = AnimationPlayer.new()
	anim.name = "Anim"
	add_child(anim)
	_build_animations(p_ic.def.id)
	anim.play("idle")


func move_to_point(p: Vector3) -> void:
	_target = p


## The cone reaches exactly as far as the IC can detect you.
func set_detection_radius(r: float) -> void:
	if cone:
		cone.scale = Vector3(r, r, r) / 9.0


func _process(delta: float) -> void:
	_t += delta
	position = position.move_toward(_target, 10.0 * delta)
	visible = ic != null and ic.is_active()
	if ic and anim:
		var want := "hunt" if ic.state == &"hunting" else "idle"
		if anim.current_animation != want:
			anim.play(want, 0.3)
	if cone:
		cone.rotation.y = sin(_t * 0.6) * 1.2


static func _glow(c: Color, e: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = e
	return m


static func _mesh(m: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, name := "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	if name != "":
		mi.name = name
	return mi


static func _build_look(id: StringName) -> Node3D:
	var root := Node3D.new()
	match id:
		&"watcher":
			var brass := StandardMaterial3D.new()
			brass.albedo_color = Color(0.35, 0.25, 0.1)
			brass.metallic = 0.9
			brass.roughness = 0.3
			for k in 8:
				var tm := TorusMesh.new()
				tm.inner_radius = 0.1
				tm.outer_radius = 0.17
				root.add_child(_mesh(tm, brass, Vector3(0, 1.0 + k * 0.3, 0), Vector3(90, 90 * (k % 2), 0)))
			var cage := CylinderMesh.new()
			cage.top_radius = 0.45
			cage.bottom_radius = 0.65
			cage.height = 1.4
			cage.radial_segments = 6
			root.add_child(_mesh(cage, brass))
			var eye := SphereMesh.new()
			eye.radius = 0.5
			eye.height = 1.0
			root.add_child(_mesh(eye, _glow(Color(1.0, 0.9, 0.75), 1.2), Vector3.ZERO, Vector3.ZERO, "Eye"))
			var iris := SphereMesh.new()
			iris.radius = 0.22
			iris.height = 0.44
			root.add_child(_mesh(iris, _glow(Color(1.0, 0.1, 0.2), 6.0), Vector3(0, -0.05, 0.38), Vector3.ZERO, "Iris"))
		&"shredder":
			var statue := StandardMaterial3D.new()
			statue.albedo_color = Color(0.75, 0.77, 0.85)
			statue.roughness = 0.35
			statue.metallic = 0.6
			var torso := CapsuleMesh.new()
			torso.radius = 0.45
			torso.height = 2.4
			root.add_child(_mesh(torso, statue))
			var head := PrismMesh.new()
			head.size = Vector3(0.5, 0.6, 0.4)
			root.add_child(_mesh(head, statue, Vector3(0, 1.5, 0)))
			root.add_child(_mesh(BoxMesh.new(), _glow(Color(1.0, 0.25, 0.35), 5.0), Vector3(0, 1.45, 0.2), Vector3.ZERO, "Visor"))
			(root.get_child(-1) as MeshInstance3D).scale = Vector3(0.4, 0.06, 0.05)
			for side in [-1, 1]:
				var arm := Node3D.new()
				arm.name = "Blades%s" % ("L" if side < 0 else "R")
				arm.position = Vector3(side * 0.55, 0.6, 0)
				root.add_child(arm)
				for k in 3:
					var blade := PrismMesh.new()
					blade.size = Vector3(0.22, 1.8, 0.06)
					arm.add_child(_mesh(blade, _glow(Color(1.0, 0.3, 0.42), 3.0), Vector3(side * 0.35, -0.2, 0), Vector3(0, 0, -side * (25 + k * 22))))
		_:
			var dark := StandardMaterial3D.new()
			dark.albedo_color = Color(0.05, 0.03, 0.08)
			dark.roughness = 0.2
			dark.metallic = 0.5
			var body := CapsuleMesh.new()
			body.radius = 0.4
			body.height = 2.2
			root.add_child(_mesh(body, dark))
			var core := SphereMesh.new()
			core.radius = 0.24
			core.height = 0.48
			root.add_child(_mesh(core, _glow(Color(1.0, 0.15, 0.1), 7.0), Vector3(0, 0.3, 0.32), Vector3.ZERO, "Core"))
			for side in [-1, 1]:
				var wing := Node3D.new()
				wing.name = "Wing%s" % ("L" if side < 0 else "R")
				wing.position = Vector3(side * 0.3, 0.8, -0.2)
				root.add_child(wing)
				for k in 4:
					var feather := PrismMesh.new()
					feather.size = Vector3(0.18, 1.6 - k * 0.25, 0.04)
					wing.add_child(_mesh(feather, dark, Vector3(side * (0.4 + k * 0.32), -0.1 * k, 0), Vector3(0, 0, -side * (40 + k * 15))))
	return root


func _build_cone(id: StringName) -> Node3D:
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
	m.set_shader_parameter("color", Color(1.0, 0.15, 0.25) if id != &"neuroburn" else Color(1.0, 0.35, 0.1))
	m.set_shader_parameter("energy", 0.07)
	beam.material_override = m
	holder.add_child(beam)
	holder.rotation_degrees.x = 25
	return holder


func _build_animations(id: StringName) -> void:
	var lib := AnimationLibrary.new()
	lib.add_animation("idle", _anim(id, false))
	lib.add_animation("hunt", _anim(id, true))
	anim.add_animation_library("", lib)


## Procedural loops: a slow bob and sway when idle, faster and sharper when hunting.
func _anim(id: StringName, hunting: bool) -> Animation:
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
	match id:
		&"shredder":
			for side in ["L", "R"]:
				var t := a.add_track(Animation.TYPE_VALUE)
				a.track_set_path(t, "Look/Blades%s:rotation" % side)
				var open := 0.9 if hunting else 0.0
				var sgn := 1.0 if side == "L" else -1.0
				a.track_insert_key(t, 0.0, Vector3(0, 0, sgn * open))
				a.track_insert_key(t, a.length * 0.5, Vector3(0, 0, sgn * (open + 0.15)))
				a.track_insert_key(t, a.length, Vector3(0, 0, sgn * open))
		&"neuroburn":
			for side in ["L", "R"]:
				var t := a.add_track(Animation.TYPE_VALUE)
				a.track_set_path(t, "Look/Wing%s:rotation" % side)
				var sgn := 1.0 if side == "L" else -1.0
				var flap := 0.5 if hunting else 0.2
				a.track_insert_key(t, 0.0, Vector3(0, 0, -sgn * flap))
				a.track_insert_key(t, a.length * 0.5, Vector3(0, 0, sgn * flap))
				a.track_insert_key(t, a.length, Vector3(0, 0, -sgn * flap))
		_:
			var t := a.add_track(Animation.TYPE_VALUE)
			a.track_set_path(t, "Look/Iris:position")
			var dart := 0.12 if hunting else 0.06
			a.track_insert_key(t, 0.0, Vector3(-dart, -0.05, 0.38))
			a.track_insert_key(t, a.length * 0.5, Vector3(dart, -0.05, 0.38))
			a.track_insert_key(t, a.length, Vector3(-dart, -0.05, 0.38))
	return a
