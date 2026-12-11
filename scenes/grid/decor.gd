class_name Decor
extends RefCounted
## Cosmetic dressing for the DeepNet: neon hologram trees, floating data
## koi, light posts, hologram statues and building variations. All scenery
## (no collision except buildings), built from code.

const TREE_COLOURS := [Color(0.3, 1.0, 0.7), Color(1.0, 0.35, 0.8), Color(0.4, 0.8, 1.0), Color(1.0, 0.8, 0.3), Color(0.7, 0.5, 1.0)]


## A hologram tree: a glowing trunk branching into thin lines of light, with
## leaf points at the tips. Recursive, seeded.
static func holo_tree(parent: Node3D, pos: Vector3, col: Color, height := 6.0, seed_value := 1) -> Node3D:
	var root := Node3D.new()
	root.name = "HoloTree"
	root.position = pos
	var d := Dice.new(seed_value)
	var line := CityKit.additive(col, 1.2)
	var leaf := CityKit.emissive(col.lightened(0.3), 3.0)
	_branch(root, Vector3.ZERO, Vector3.UP, height * 0.45, 0.06 * height / 6.0, 0, d, line, leaf)
	var base := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = height * 0.12
	tm.outer_radius = height * 0.14
	base.mesh = tm
	base.material_override = CityKit.emissive(col, 2.0)
	base.position.y = 0.03
	base.scale.y = 0.2
	root.add_child(base)
	root.add_to_group(&"holo_sway")
	parent.add_child(root)
	return root


static func _branch(parent: Node3D, from: Vector3, dir: Vector3, length: float, thick: float, depth: int, d: Dice, line: Material, leaf: Material) -> void:
	var to := from + dir * length
	var seg := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = thick * 0.7
	cm.bottom_radius = thick
	cm.height = length
	cm.radial_segments = 5
	cm.rings = 1
	seg.mesh = cm
	seg.material_override = line
	seg.position = (from + to) * 0.5
	seg.basis = _basis_along(dir)
	parent.add_child(seg)
	if depth >= 3:
		var p := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = thick * 3.0 + 0.06
		sm.height = sm.radius * 2.0
		sm.radial_segments = 6
		sm.rings = 3
		p.mesh = sm
		p.material_override = leaf
		p.position = to
		parent.add_child(p)
		return
	var n := 2 + d.d6() % 2
	for i in n:
		var yaw := TAU * i / n + CityKit.rand(d) * 0.8
		var tilt := 0.45 + CityKit.rand(d) * 0.35
		var nd := (dir * cos(tilt) + Vector3(cos(yaw), 0, sin(yaw)) * sin(tilt)).normalized()
		_branch(parent, to, nd, length * (0.62 + CityKit.rand(d) * 0.15), thick * 0.65, depth + 1, d, line, leaf)


static func _basis_along(dir: Vector3) -> Basis:
	var up := dir.normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var fwd := side.cross(up).normalized()
	return Basis(side, up, fwd)


## A light post: a thin pole with a floating ring of light.
static func light_post(parent: Node3D, pos: Vector3, col: Color) -> void:
	CityKit.prop(parent, Vector3(0.15, 5.0, 0.15), pos + Vector3(0, 2.5, 0), CityKit.dark(Color(0.06, 0.06, 0.08)))
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.5
	tm.outer_radius = 0.6
	ring.mesh = tm
	ring.material_override = CityKit.emissive(col, 3.5)
	ring.position = pos + Vector3(0, 5.3, 0)
	parent.add_child(ring)


## A data koi: a little glowing fish shape that swims a lazy loop in the air.
static func koi(parent: Node3D, centre: Vector3, col: Color, seed_value: int) -> Node3D:
	var k := Node3D.new()
	k.name = "Koi"
	var body := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(0.5, 1.4, 0.25)
	body.mesh = pm
	body.rotation.x = PI * 0.5
	body.material_override = CityKit.additive(col, 1.4)
	k.add_child(body)
	var tail := MeshInstance3D.new()
	var tp := PrismMesh.new()
	tp.size = Vector3(0.6, 0.5, 0.05)
	tail.mesh = tp
	tail.rotation.x = -PI * 0.5
	tail.position.z = 0.9
	tail.material_override = CityKit.additive(col.lightened(0.3), 1.6)
	k.add_child(tail)
	k.set_meta("centre", centre)
	k.set_meta("phase", float(seed_value % 100) / 100.0 * TAU)
	k.set_meta("radius", 3.0 + float(seed_value % 5))
	k.add_to_group(&"koi")
	parent.add_child(k)
	return k


## A hologram statue: a giant translucent figure on a plinth (an ad, or a
## memorial, depending on who paid).
static func holo_statue(parent: Node3D, pos: Vector3, col: Color, caption: String) -> void:
	CityKit.solid(parent, Vector3(5, 1.2, 5), pos + Vector3(0, 0.6, 0), CityKit.dark(Color(0.06, 0.06, 0.08)))
	var l := PersonaLook.default_look()
	l.primary = col
	l.accent = col.lightened(0.4)
	var rig := RigBuilder.build(l.clamped(), null, true)
	rig.scale = Vector3.ONE * 4.0
	rig.position = pos + Vector3(0, 1.2, 0)
	parent.add_child(rig)
	for m in rig.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).material_override = CityKit.additive(col, 0.6)
	var ap := RigBuilder.animation_player(rig)
	if ap and ap.has_animation("Spell_Simple_Idle"):
		ap.play("Spell_Simple_Idle")
	var t := CityKit.sign_label(parent, caption, pos + Vector3(0, 0.6, 2.6), col, 90)
	t.pixel_size = 0.012


## Building variations for the tall districts: setback steps, a cylinder,
## a twisted stack, a spire with a mast. `p` is the footprint centre (local).
static func tower_variant(parent: Node3D, p: Vector3, w: float, h: float, kind: int, mat: Material, accent: Color) -> void:
	var trim := CityKit.emissive(accent, 2.5)
	match kind % 4:
		0:     # setbacks: three steps, a lit ledge on each
			var y := 0.0
			var ww := w
			for k in 3:
				var hh: float = h * [0.5, 0.3, 0.2][k]
				CityKit.solid(parent, Vector3(ww, hh, ww), p + Vector3(0, y + hh * 0.5, 0), mat)
				CityKit.prop(parent, Vector3(ww + 0.4, 0.4, ww + 0.4), p + Vector3(0, y + hh, 0), trim)
				y += hh
				ww *= 0.72
		1:     # a round tower with glowing bands
			var t := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = w * 0.5
			cm.bottom_radius = w * 0.5
			cm.height = h
			t.mesh = cm
			t.material_override = mat
			t.position = p + Vector3(0, h * 0.5, 0)
			parent.add_child(t)
			var body := StaticBody3D.new()
			var cs := CollisionShape3D.new()
			var cyl := CylinderShape3D.new()
			cyl.radius = w * 0.5
			cyl.height = h
			cs.shape = cyl
			body.add_child(cs)
			body.position = t.position
			parent.add_child(body)
			for k in int(h / 20.0):
				var band := MeshInstance3D.new()
				var tm := TorusMesh.new()
				tm.inner_radius = w * 0.5
				tm.outer_radius = w * 0.5 + 0.4
				band.mesh = tm
				band.material_override = trim
				band.position = p + Vector3(0, 10.0 + k * 20.0, 0)
				band.scale.y = 0.3
				parent.add_child(band)
		2:     # twisted: slabs turning as they rise
			var n := int(h / 6.0)
			for k in n:
				CityKit.solid(parent, Vector3(w, 6.0, w * 0.7), p + Vector3(0, 3.0 + k * 6.0, 0), mat, Vector3(0, k * 0.09, 0))
				if k % 3 == 0:
					CityKit.prop(parent, Vector3(w + 0.3, 0.3, 0.3), p + Vector3(0, 6.0 + k * 6.0, 0), trim, Vector3(0, k * 0.09, 0))
		3:     # a spire: a slim tower, a needle and a blinking mast light
			CityKit.solid(parent, Vector3(w * 0.7, h, w * 0.7), p + Vector3(0, h * 0.5, 0), mat)
			CityKit.prop(parent, Vector3(0.6, h * 0.35, 0.6), p + Vector3(0, h + h * 0.175, 0), CityKit.dark(Color(0.08, 0.08, 0.1)))
			var tip := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.9
			sm.height = 1.8
			tip.mesh = sm
			tip.material_override = CityKit.emissive(Color(1, 0.2, 0.15), 6.0)
			tip.position = p + Vector3(0, h * 1.35 + 0.5, 0)
			parent.add_child(tip)


## Scatter trees, posts and koi across a district where it's clear.
static func dress(d: District, trees: int, posts: int, kois: int, palette := TREE_COLOURS) -> void:
	var dice := Dice.new(absi(hash(String(d.id) + "decor")) % 99991 + 1)
	var radius: float = d.info.radius - 40.0
	var web := OS.has_feature("web")
	# A pair of trees flanking every public node, where people actually walk.
	var nk := 0
	for nid in d.map.nodes_in(d.id):
		var n: Dictionary = d.map.node(nid)
		if n.kind == &"gate" or (web and nk > 6):
			continue
		for sd in [-1.0, 1.0]:
			var p0: Vector3 = d.to_local_pos(n.pos) + Vector3(sd * 9.0, -n.pos.y, 3.0)
			if not _blocked(d, p0, 2.0):
				holo_tree(d, p0 + Vector3(0, n.pos.y, 0), palette[nk % palette.size()], 4.5 + float(nk % 3), nk + 101)
			nk += 1
	var made := 0
	var tries := 0
	var tree_n := trees / 2 if web else trees
	while made < tree_n and tries < tree_n * 30:
		tries += 1
		var p := Vector3((CityKit.rand(dice) - 0.5) * 2.0 * radius, 0, (CityKit.rand(dice) - 0.5) * 2.0 * radius)
		if p.length() > radius or not d.is_clear(p, 12.0, 40.0) or _blocked(d, p, 9.0):
			continue
		holo_tree(d, p, palette[made % palette.size()], 5.0 + CityKit.rand(dice) * 5.0, made + 7)
		made += 1
	made = 0
	tries = 0
	while made < posts and tries < posts * 30:
		tries += 1
		var p2 := Vector3((CityKit.rand(dice) - 0.5) * 2.0 * radius, 0, (CityKit.rand(dice) - 0.5) * 2.0 * radius)
		if p2.length() > radius or not d.is_clear(p2, 8.0, 30.0) or _blocked(d, p2, 3.0):
			continue
		light_post(d, p2, palette[(made + 2) % palette.size()])
		made += 1
	for k in (kois / 2 if web else kois):
		var a := CityKit.rand(dice) * TAU
		var c := Vector3(cos(a), 0, sin(a)) * CityKit.rand(dice) * radius + Vector3(0, 6.0 + CityKit.rand(dice) * 10.0, 0)
		koi(d, c, palette[k % palette.size()], k * 37 + 5)


## True if a solid already stands within `room` of p (so decor doesn't sink into buildings).
static func _blocked(d: District, p: Vector3, room: float) -> bool:
	for c in d.get_children():
		if c is StaticBody3D and Vector2(c.position.x - p.x, c.position.z - p.z).length() < room + 10.0:
			return true
	return false


const SHAFT := preload("res://shaders/light_shaft.gdshader")


## A shaft of light from `from`, pointing along `dir`, with motes drifting
## in it. `sweep` (radians) makes it swing slowly from side to side.
static func light_shaft(parent: Node3D, from: Vector3, dir: Vector3, length: float, radius: float, col: Color,
		sweep := 0.0, energy := 0.35, motes := true) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = "Shaft"
	pivot.position = from
	parent.add_child(pivot)
	var d := dir.normalized()
	var up := Vector3.UP if absf(d.dot(Vector3.UP)) < 0.99 else Vector3.FORWARD
	pivot.basis = Basis.looking_at(d, up)
	var cone := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius * 0.08
	cm.bottom_radius = radius
	cm.height = length
	cm.radial_segments = 20
	cm.rings = 1
	cm.cap_top = false
	cm.cap_bottom = false
	cone.mesh = cm
	var m := ShaderMaterial.new()
	m.shader = SHAFT
	m.set_shader_parameter("color", col)
	m.set_shader_parameter("energy", energy)
	cone.material_override = m
	# The cylinder runs along its Y axis: tip it to point down -Z of the pivot.
	cone.rotation.x = -PI * 0.5
	cone.position = Vector3(0, 0, -length * 0.5)
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(cone)
	if motes and not OS.has_feature("web"):
		var p := CPUParticles3D.new()
		p.name = "Motes"
		p.amount = 40
		p.lifetime = 6.0
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(radius * 0.4, radius * 0.4, length * 0.4)
		p.position = Vector3(0, 0, -length * 0.45)
		p.direction = Vector3(0, 1, 0)
		p.spread = 180.0
		p.initial_velocity_min = 0.2
		p.initial_velocity_max = 0.8
		p.gravity = Vector3.ZERO
		var q := QuadMesh.new()
		q.size = Vector2(0.12, 0.12) * maxf(1.0, radius / 6.0)
		var qm := StandardMaterial3D.new()
		qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		qm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		qm.albedo_color = Color(col.r, col.g, col.b, 0.6)
		qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		q.material = qm
		p.mesh = q
		pivot.add_child(p)
	if sweep > 0.0:
		pivot.set_meta("sweep", sweep)
		pivot.set_meta("base", pivot.basis)
		pivot.set_meta("phase", float(absi(hash(from)) % 100) / 100.0 * TAU)
		pivot.add_to_group(&"sweep")
	return pivot
