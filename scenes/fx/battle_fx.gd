class_name BattleFX
extends RefCounted
## One-shot effects for fights and abilities. Each builder adds a node under
## `parent` that animates and frees itself. Original procedural shapes only.

const ADD := preload("res://shaders/additive.gdshader")


static func _web() -> bool:
	return OS.has_feature("web")


static func _add(c: Color, e: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = ADD
	m.set_shader_parameter("color", c)
	m.set_shader_parameter("energy", e)
	m.set_shader_parameter("fade_axis", 0.0)
	return m


static func _glow(c: Color, e: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = e
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


## Frees `n` after `seconds` of real time. The timer is n's own child, so it
## goes away with n and never calls into a freed node.
static func _free_after(n: Node, seconds: float) -> void:
	n.add_child(real_timer(seconds, n.queue_free))


## A one-shot timer node that ignores time scale (hit-stop) and pause.
static func real_timer(seconds: float, on_timeout: Callable) -> Timer:
	var t := Timer.new()
	t.one_shot = true
	t.wait_time = maxf(seconds, 0.001)
	t.autostart = true
	t.ignore_time_scale = true
	t.process_mode = Node.PROCESS_MODE_ALWAYS
	t.timeout.connect(on_timeout)
	t.timeout.connect(t.queue_free)
	return t


static func _place(parent: Node, n: Node3D, at: Vector3) -> void:
	parent.add_child(n)
	n.global_position = at


## A burst of glowing sparks.
static func sparks(parent: Node, at: Vector3, color: Color, amount := 40, speed := 8.0) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = amount / 2 if _web() else amount
	p.lifetime = 0.6
	p.direction = Vector3(0, 1, 0)
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -14, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var m := BoxMesh.new()
	m.size = Vector3(0.05, 0.05, 0.25)
	m.material = _glow(color, 6.0)
	p.mesh = m
	_place(parent, p, at)
	p.emitting = true
	_free_after(p, 1.2)
	return p


## Shards that tumble and fall: something breaking apart.
static func shards(parent: Node, at: Vector3, color: Color, count := 18) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = count
	p.lifetime = 1.4
	p.spread = 180.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 7.0
	p.angular_velocity_min = -400.0
	p.angular_velocity_max = 400.0
	p.gravity = Vector3(0, -12, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.6
	var m := PrismMesh.new()
	m.size = Vector3(0.25, 0.35, 0.06)
	m.material = _glow(color, 3.0)
	p.mesh = m
	_place(parent, p, at)
	p.emitting = true
	_free_after(p, 2.0)
	return p


## Dice results as glyphs that pop out and float up.
static func glyphs(parent: Node, at: Vector3, text: String, color: Color, big := false) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = load(ThemeUtil.TERMINAL_FONT)
	l.font_size = 120 if big else 80
	l.pixel_size = 0.0055
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.shaded = false
	l.modulate = color * 1.8
	l.outline_size = 10
	l.outline_modulate = Color(0, 0, 0, 0.8)
	_place(parent, l, at)
	l.scale = Vector3.ONE * 0.4
	var tw := l.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(l, "scale", Vector3.ONE * (1.25 if big else 1.0), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "global_position", at + Vector3(0, 1.4, 0), 1.3)
	tw.tween_property(l, "modulate:a", 0.0, 0.4)
	tw.tween_callback(l.queue_free)
	return l


## Spike as a spear of light flying from hand to target.
static func spear(parent: Node, from: Vector3, to: Vector3, color: Color, time := 0.18) -> Node3D:
	var root := Node3D.new()
	var core := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.08, 0.08, 1.6)
	core.mesh = bm
	core.material_override = _glow(Color.WHITE.lerp(color, 0.3), 8.0)
	root.add_child(core)
	var halo := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(0.35, 0.35, 2.4)
	halo.mesh = hm
	halo.material_override = _add(color, 0.6)
	root.add_child(halo)
	_place(parent, root, from)
	root.look_at(to, Vector3.UP)
	var tw := root.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(root, "global_position", to, time).set_ease(Tween.EASE_IN)
	tw.tween_callback(root.queue_free)
	return root


## Spike as a wide vector slash: a glowing arc that sweeps and fades.
static func slash(parent: Node, at: Vector3, facing: Vector3, color: Color) -> MeshInstance3D:
	var arc := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.25
	tm.outer_radius = 1.4
	tm.rings = 32
	arc.mesh = tm
	arc.material_override = _add(color, 2.0)
	_place(parent, arc, at)
	arc.look_at(at + facing, Vector3.UP)
	arc.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	arc.rotate_object_local(Vector3.FORWARD, -0.7)
	arc.scale = Vector3(0.6, 0.6, 0.15)
	var tw := arc.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(arc, "scale", Vector3(1.3, 1.3, 0.05), 0.18)
	tw.parallel().tween_method(func(v): (arc.material_override as ShaderMaterial).set_shader_parameter("energy", v), 2.0, 0.0, 0.3)
	tw.tween_callback(arc.queue_free)
	return arc


## A straight beam between two points (scan beam, neural lance).
static func beam(parent: Node, from: Vector3, to: Vector3, color: Color, width := 0.2, time := 0.5) -> MeshInstance3D:
	var b := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	var length := from.distance_to(to)
	cm.top_radius = width
	cm.bottom_radius = width
	cm.height = length
	b.mesh = cm
	b.material_override = _add(color, 1.5)
	_place(parent, b, (from + to) * 0.5)
	if length > 0.01:
		b.look_at(to, Vector3.UP if absf((to - from).normalized().y) < 0.99 else Vector3.RIGHT)
		b.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	var tw := b.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_method(func(v): (b.material_override as ShaderMaterial).set_shader_parameter("energy", v), 1.5, 0.0, time)
	tw.tween_callback(b.queue_free)
	return b


## Expanding rings (Probe scanning, a shockwave on a heavy hit).
static func rings(parent: Node, at: Vector3, color: Color, count := 3, size := 6.0, flat := true) -> void:
	for k in count:
		var r := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.9
		tm.outer_radius = 1.0
		tm.rings = 48
		r.mesh = tm
		r.material_override = _add(color, 1.6)
		_place(parent, r, at)
		if not flat:
			r.rotation_degrees.x = 90
		r.scale = Vector3.ONE * 0.2
		var tw := r.create_tween()
		tw.set_ignore_time_scale(true)
		tw.tween_interval(k * 0.15)
		tw.tween_property(r, "scale", Vector3(size, 1.0 if flat else size, size), 0.7)
		tw.parallel().tween_method(func(v): (r.material_override as ShaderMaterial).set_shader_parameter("energy", v), 1.6, 0.0, 0.7)
		tw.tween_callback(r.queue_free)


## Blocks of data streaming from one point to another (Siphon).
static func stream(parent: Node, from: Vector3, to: Vector3, color: Color, count := 12) -> void:
	for k in count:
		var b := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3.ONE * 0.18
		b.mesh = bm
		b.material_override = _glow(color, 5.0)
		_place(parent, b, from)
		b.visible = false
		var mid := (from + to) * 0.5 + Vector3(0, 1.0 + randf() * 0.5, 0)
		var tw := b.create_tween()
		tw.set_ignore_time_scale(true)
		tw.tween_interval(k * 0.06)
		tw.tween_callback(func(): b.visible = true)
		tw.tween_method(func(t: float): b.global_position = from.lerp(mid, t).lerp(mid.lerp(to, t), t), 0.0, 1.0, 0.5)
		tw.tween_callback(b.queue_free)


## A ring of glyphs that cracks and flies apart (Breach).
static func lock_break(parent: Node, at: Vector3, color: Color) -> void:
	var chars := "#%&@$*+=<>"
	for k in 10:
		var l := Label3D.new()
		l.text = chars[k % chars.length()]
		l.font = load(ThemeUtil.TERMINAL_FONT)
		l.font_size = 90
		l.pixel_size = 0.01
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.shaded = false
		l.modulate = color * 2.0
		var a := TAU * k / 10.0
		_place(parent, l, at + Vector3(cos(a), sin(a), 0) * 0.9)
		var tw := l.create_tween()
		tw.set_ignore_time_scale(true)
		tw.tween_interval(0.35)
		tw.tween_property(l, "global_position", at + Vector3(cos(a), sin(a) - 0.6, 0.3) * 2.5, 0.5)
		tw.parallel().tween_property(l, "modulate:a", 0.0, 0.5)
		tw.tween_callback(l.queue_free)


## A vertical tear in space (Blink), at the start and end of the jump.
static func tear(parent: Node, at: Vector3, color: Color) -> void:
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.4, 2.6)
	q.mesh = qm
	q.material_override = _add(color, 3.0)
	(q.material_override as ShaderMaterial).set_shader_parameter("fade_axis", 0.0)
	_place(parent, q, at + Vector3(0, 1.2, 0))
	var mat := q.material_override as ShaderMaterial
	var tw := q.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(q, "scale", Vector3(4.0, 1.1, 1.0), 0.12)
	tw.tween_property(q, "scale", Vector3(0.05, 1.3, 1.0), 0.25)
	tw.parallel().tween_method(func(v): mat.set_shader_parameter("energy", v), 3.0, 0.0, 0.25)
	tw.tween_callback(q.queue_free)


## Code characters bursting outward (jack out, a crash).
static func code_burst(parent: Node, at: Vector3, color: Color, count := 24) -> void:
	for k in (count / 2 if _web() else count):
		var l := Label3D.new()
		l.text = "01"[randi() % 2] + ("" if randf() < 0.5 else "01"[randi() % 2])
		l.font = load(ThemeUtil.TERMINAL_FONT)
		l.font_size = 70
		l.pixel_size = 0.01
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.shaded = false
		l.modulate = color * 2.0
		_place(parent, l, at)
		var dir := Vector3(randf_range(-1, 1), randf_range(-0.3, 1.2), randf_range(-1, 1)).normalized()
		var tw := l.create_tween()
		tw.set_ignore_time_scale(true)
		tw.tween_property(l, "global_position", at + dir * randf_range(2.0, 4.5), 0.8).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(l, "modulate:a", 0.0, 0.8)
		tw.tween_callback(l.queue_free)


## Fading copies of a rig along a dash (Evade). Each copy is a duplicate of
## the rig frozen in the current pose (bone poses copied, no animation) and
## painted with a glowing additive material.
static func afterimages(parent: Node, rig: Node3D, color: Color, count := 4, spacing := 0.25) -> void:
	if rig == null or not rig.is_inside_tree():
		return
	var src_skel := rig.find_children("*", "Skeleton3D", true, false)
	var n := mini(count, 2) if _web() else count
	for k in n:
		var ghost := rig.duplicate(0) as Node3D
		for ap in ghost.find_children("*", "AnimationPlayer", true, false):
			ap.queue_free()
		ghost.set_script(null)
		_place(parent, ghost, rig.global_position)
		ghost.global_transform = rig.global_transform
		var dst_skel := ghost.find_children("*", "Skeleton3D", true, false)
		for i in mini(src_skel.size(), dst_skel.size()):
			var a := src_skel[i] as Skeleton3D
			var b := dst_skel[i] as Skeleton3D
			for bone in a.get_bone_count():
				b.set_bone_pose(bone, a.get_bone_pose(bone))
		var mat := _add(color, 0.5)
		for mi in ghost.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = mat
		for gi in ghost.find_children("*", "GPUParticles3D", true, false) + ghost.find_children("*", "CPUParticles3D", true, false):
			gi.queue_free()
		ghost.visible = false
		var tw := ghost.create_tween()
		tw.set_ignore_time_scale(true)
		tw.tween_interval(k * spacing)
		tw.tween_callback(func(): ghost.visible = true)
		tw.tween_method(func(v): mat.set_shader_parameter("energy", v), 0.5, 0.0, 0.5)
		tw.tween_callback(ghost.queue_free)


## Glitch a node: jitter and blink for a moment (Deceive).
static func glitch(node: Node3D, seconds := 0.6) -> void:
	if node == null:
		return
	var base := node.position
	var tw := node.create_tween()
	tw.set_ignore_time_scale(true)
	for k in int(seconds / 0.05):
		tw.tween_callback(func():
			node.position = base + Vector3(randf_range(-0.15, 0.15), 0, randf_range(-0.15, 0.15))
			node.visible = randf() > 0.2)
		tw.tween_interval(0.05)
	tw.tween_callback(func():
		node.position = base
		node.visible = true)
