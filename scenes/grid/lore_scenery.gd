class_name LoreScenery
extends RefCounted
## The lore made visible: the High Stack over the Core, corp towers with
## their logos, employees with name tags, and the two AIs as strange shapes
## in the void. All original geometry.

const GOLD := Color(1.0, 0.8, 0.4)
## Where the High Stack floats (world), above the Core.
const HIGH_STACK_POS := Vector3(0, 360, -260)

## Corp plots in the Core, world positions: [entity id, pos, height, footprint, colour, logo].
const CORE_PLOTS := [
	["valcourt", Vector3(-80, 0, -360), 230.0, 46.0, Color(1.0, 0.82, 0.45), "ring"],
	["deed_registry", Vector3(160, 0, -80), 60.0, 70.0, Color(0.7, 0.85, 1.0), "grid"],
	["signal_nine", Vector3(-170, 0, -50), 150.0, 34.0, Color(1.0, 0.35, 0.3), "bars"],
	["nine_lives", Vector3(240, 0, -300), 110.0, 30.0, Color(0.6, 1.0, 0.8), "ring"],
]
## Employees standing near their company's door: [entity, world pos].
const STAFF_SPOTS := [
	["kessler_mori", Vector3(0, 0, -195)], ["civic_transit", Vector3(-150, 0, -152)], ["halberd", Vector3(130, 0, -183)],
	["valcourt", Vector3(-80, 0, -325)], ["deed_registry", Vector3(160, 0, -36)], ["signal_nine", Vector3(-170, 0, -22)],
	["redline", Vector3(-1250, 0, -45)], ["rustjaw", Vector3(-1050, 0, -312)], ["koba_noodle", Vector3(-1205, 0, -300)],
	["harbour_exchange", Vector3(1110, 0, -95)], ["wardens", Vector3(14, 0, -945)], ["the_broker", Vector3(1220, 0, -225)], ["halva_tek", Vector3(1050, 0, -40)],
]


static func _fogless(m: BaseMaterial3D) -> BaseMaterial3D:
	m.disable_fog = true
	return m


## The elite arcology host: stacked gold-edged tiers tapering upward, rings,
## and the Valcourt floors glowing at the top. Seen from every district.
static func high_stack(parent: Node3D) -> Node3D:
	var root := Node3D.new()
	root.name = "HighStack"
	root.position = HIGH_STACK_POS
	var body := _fogless(CityKit.dark(Color(0.05, 0.04, 0.03), 0.9, 0.2))
	var lit := CityKit.tower_material()
	var edge := _fogless(CityKit.emissive(GOLD, 4.0))
	var top := _fogless(CityKit.emissive(Color(1.0, 0.95, 0.8), 6.0))
	var w := 170.0
	var y := 0.0
	for i in 7:
		var h := 26.0 - i * 2.0
		CityKit.prop(root, Vector3(w, h, w), Vector3(0, y + h * 0.5, 0), lit, Vector3(0, i * 0.18, 0))
		for s in [-1.0, 1.0]:
			CityKit.prop(root, Vector3(w + 1, 1.2, 1.2), Vector3(0, y + h, w * 0.5 * s), edge, Vector3(0, i * 0.18, 0))
			CityKit.prop(root, Vector3(1.2, 1.2, w + 1), Vector3(w * 0.5 * s, y + h, 0), edge, Vector3(0, i * 0.18, 0))
		y += h + 4.0
		w *= 0.8
	CityKit.prop(root, Vector3(w, 18, w), Vector3(0, y + 9, 0), top)
	# The underside: an inverted spire pointing at the Core.
	var spire := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 50.0
	cm.bottom_radius = 0.5
	cm.height = 120.0
	cm.radial_segments = 4
	spire.mesh = cm
	spire.material_override = body
	spire.position = Vector3(0, -60, 0)
	root.add_child(spire)
	for r in [130.0, 175.0]:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = r
		tm.outer_radius = r + 1.6
		tm.rings = 48
		ring.mesh = tm
		ring.material_override = edge
		ring.position = Vector3(0, 40 + r * 0.2, 0)
		ring.rotation = Vector3(0.12 if r > 100 else -0.08, 0, 0.05)
		ring.name = "Ring"
		root.add_child(ring)
	var beam := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 2.0
	bm.bottom_radius = 8.0
	bm.height = HIGH_STACK_POS.y - 60.0
	beam.mesh = bm
	beam.material_override = CityKit.additive(GOLD, 0.06)
	beam.position = Vector3(0, -60 - bm.height * 0.5, 0)
	root.add_child(beam)
	# Searchlights sweep down from the Stack over the Core.
	for k in 4:
		var a := TAU * k / 4.0 + 0.4
		Decor.light_shaft(root, Vector3(cos(a) * 60.0, -10.0, sin(a) * 60.0), Vector3(cos(a) * 0.45, -1.0, sin(a) * 0.45), 330.0, 26.0,
			GOLD, 0.35, 0.22, false)
	var l := Label3D.new()
	l.text = "THE HIGH STACK"
	l.font_size = 400
	l.pixel_size = 0.06
	l.shaded = false
	l.fixed_size = false
	l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	l.modulate = GOLD * 1.6
	l.position = Vector3(0, y + 40, 0)
	l.no_depth_test = false
	root.add_child(l)
	parent.add_child(root)
	return root


## A corp's plot in the Core: a tower sized to its power, its logo near the
## top and its name and slogan on the front. Positions are world; `d` is the
## district (its children use local coordinates).
static func corp_tower(d: District, entity: String, world: Vector3, h: float, foot: float, color: Color, logo: String) -> void:
	var e := Lore.entity(entity)
	var p := d.to_local_pos(world)
	var mat := CityKit.tower_material()
	var edge := CityKit.emissive(color, 1.4 if logo == "grid" else 3.0)
	if logo == "grid":
		# The Registry: a broad, columned archive.
		CityKit.solid(d, Vector3(foot, h, foot * 0.7), p + Vector3(0, h * 0.5, 0), CityKit.dark(Color(0.06, 0.07, 0.1)))
		for i in 9:
			CityKit.prop(d, Vector3(2.2, h - 6, 2.2), p + Vector3(-foot * 0.45 + i * foot * 0.1125, (h - 6) * 0.5, foot * 0.36), edge)
	else:
		CityKit.solid(d, Vector3(foot, h, foot), p + Vector3(0, h * 0.5, 0), mat)
		CityKit.solid(d, Vector3(foot * 0.6, h * 0.25, foot * 0.6), p + Vector3(0, h + h * 0.125, 0), mat)
		for s in [-1.0, 1.0]:
			CityKit.prop(d, Vector3(0.8, h, 0.8), p + Vector3(foot * 0.5 * s, h * 0.5, foot * 0.5), edge)
	logo_mesh(d, logo, p + Vector3(0, h * (1.1 if logo != "grid" else 1.0) + 14.0, foot * 0.5 + 1.0), color, foot * 0.35)
	var name_l := CityKit.sign_label(d, String(e.get("name", entity)).to_upper(), p + Vector3(0, 9, foot * 0.5 + 0.6), color, 220)
	name_l.name = "Plot_" + entity
	CityKit.sign_label(d, "\"%s\"" % e.get("slogan", ""), p + Vector3(0, 4.5, foot * 0.5 + 0.6), color.lightened(0.3), 110)


## Simple original emblems: a ring (old money), a grid (the map), bars (a signal).
static func logo_mesh(parent: Node3D, kind: String, pos: Vector3, color: Color, size: float) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.name = "Logo"
	var m := CityKit.emissive(color, 2.5)
	match kind:
		"ring":
			var ring := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = size * 0.8
			tm.outer_radius = size
			ring.mesh = tm
			ring.material_override = m
			ring.rotation.x = PI * 0.5
			root.add_child(ring)
			CityKit.prop(root, Vector3(size * 0.18, size * 2.4, size * 0.18), Vector3.ZERO, m)
		"grid":
			for i in 3:
				for j in 3:
					if (i + j) % 2 == 0:
						CityKit.prop(root, Vector3(size * 0.5, size * 0.5, 0.6), Vector3((i - 1) * size * 0.6, (j - 1) * size * 0.6, 0), m)
		"bars":
			for i in 9:
				var bh := size * (0.4 + 0.18 * (i % 5))
				CityKit.prop(root, Vector3(size * 0.15, bh, 0.6), Vector3((i - 4) * size * 0.22, bh * 0.5 - size * 0.5, 0), m)
	parent.add_child(root)
	return root


## Employees of a company by its door, in its colours, with name tags.
## Seeded so the same faces stand there each visit.
static func staff(d: District, entity: String, world: Vector3, count: int) -> void:
	var people := Lore.staff(entity)
	if people.is_empty():
		return
	var web := OS.has_feature("web")
	var col := _entity_color(entity)
	for i in (mini(count, 1) if web else mini(count, people.size())):
		var pid: String = people[i]
		var p := Lore.person(pid)
		var l := PersonaLook.default_look()
		l.kit = PersonaLook.KITS[absi(hash(pid)) % 2]
		l.primary = col.darkened(0.3)
		l.accent = col
		# Charter staff wear the best personas money buys; street staff cheap flat ones.
		var rank := String(Lore.entity(entity).get("rank", "street"))
		l.glow_strength = 3.5 if rank == "charter" else 2.0
		var rig := RigBuilder.build(l.clamped().licensed(2 if rank == "charter" else 0), null, web or rank == "street")
		var a := TAU * i / maxf(count, 1) + absi(hash(entity)) % 7
		rig.position = d.to_local_pos(world) + Vector3(cos(a), 0, sin(a)) * 4.5
		rig.rotation.y = a + PI * 0.5
		rig.name = "Staff_" + pid
		rig.add_to_group(&"avatars")
		d.add_child(rig)
		var ap := RigBuilder.animation_player(rig)
		if ap and ap.has_animation("Idle"):
			ap.play("Idle")
			ap.seek(float(absi(hash(pid)) % 20) / 10.0, true)
		var tag := Label3D.new()
		tag.name = "Tag"
		tag.text = "%s\n%s · %s" % [String(p.name).get_slice(" (", 0), p.role, Lore.entity(entity).get("name", "")]
		tag.font_size = 48
		tag.pixel_size = 0.006
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.shaded = false
		tag.modulate = col.lightened(0.4)
		tag.outline_size = 8
		tag.position = Vector3(0, 2.25, 0)
		rig.add_child(tag)


static func _entity_color(entity: String) -> Color:
	for plot in CORE_PLOTS:
		if plot[0] == entity:
			return plot[4]
	var m := {"kessler_mori": Color(1.0, 0.78, 0.3), "civic_transit": Color(0.4, 0.8, 1.0), "halberd": Color(0.9, 0.3, 0.3),
		"redline": Color(1.0, 0.25, 0.35), "rustjaw": Color(1.0, 0.55, 0.2)}
	return m.get(entity, Color.from_hsv(float(absi(hash(entity)) % 100) / 100.0, 0.7, 1.0))


## Staff for every company standing in this district.
static func district_staff(d: District) -> void:
	for s in STAFF_SPOTS:
		if d.map.district_at(s[1]) == d.id:
			staff(d, s[0], s[1], 3)


## The Wire Saint: a slowly turning impossible shape over the Dead Zone, ringed
## with prayers runners left. Mother of Pearl: a shimmering pearl over the Harbour.
static func wire_saint(d: District, world: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = "WireSaint"
	root.position = d.to_local_pos(world)
	var m := _fogless(CityKit.emissive(Color(0.75, 1.0, 0.45), 4.0))
	for i in 3:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 14.0 + i * 5.0
		tm.outer_radius = 14.6 + i * 5.0
		tm.rings = 40
		ring.mesh = tm
		ring.material_override = m
		ring.rotation = Vector3(i * 1.05, i * 0.7, 0)
		root.add_child(ring)
	var core := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(6, 6, 6)
	core.mesh = bm
	core.material_override = _fogless(CityKit.emissive(Color(1, 1, 0.9), 6.0))
	core.rotation = Vector3(0.6, 0.6, 0.6)
	root.add_child(core)
	var prayers := ["LET ME THROUGH", "WATCH MY BACK", "BLIND THE WATCHERS", "ONE MORE RUN", "REMEMBER ME"]
	for i in prayers.size():
		var a := TAU * i / prayers.size()
		var l := Label3D.new()
		l.text = prayers[i]
		l.font_size = 120
		l.pixel_size = 0.03
		l.shaded = false
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.modulate = Color(0.75, 1.0, 0.45, 0.6) * 1.5
		l.no_depth_test = false
		l.position = Vector3(cos(a) * 30.0, sin(a * 2.0) * 6.0, sin(a) * 30.0)
		root.add_child(l)
	d.add_child(root)
	return root


static func mother_of_pearl(d: District, world: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = "MotherOfPearl"
	root.position = d.to_local_pos(world)
	var pearl := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 12.0
	sm.height = 24.0
	pearl.mesh = sm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.95, 0.92, 1.0)
	m.metallic = 0.9
	m.roughness = 0.1
	m.rim_enabled = true
	m.rim = 1.0
	m.emission_enabled = true
	m.emission = Color(0.6, 0.8, 1.0)
	m.emission_energy_multiplier = 0.8
	m.disable_fog = true
	pearl.material_override = m
	root.add_child(pearl)
	var halo := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 17.0
	tm.outer_radius = 17.5
	halo.mesh = tm
	halo.material_override = _fogless(CityKit.emissive(Color(1.0, 0.75, 0.95), 3.0))
	root.add_child(halo)
	d.add_child(root)
	return root
