class_name HarbourDistrict
extends District
## Data Harbour: rows of container data blocks stacked high, gantry cranes
## with hanging loads, and a dark data sea beyond the quay. Stacks are solid,
## so you can climb and run across them.

const COLOURS := [Color(0.75, 0.22, 0.1), Color(0.1, 0.45, 0.55), Color(0.85, 0.6, 0.12),
	Color(0.2, 0.25, 0.32), Color(0.45, 0.12, 0.35)]
const CONTAINER := Vector3(12.0, 2.6, 2.6)


func _build() -> void:
	var radius: float = info.radius - 60.0
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var bm := BoxMesh.new()
	bm.size = CONTAINER - Vector3(0.1, 0.08, 0.1)
	mm.mesh = bm
	var xforms := []
	var colours := []
	var steel := CityKit.dark(Color(0.07, 0.08, 0.09), 0.7, 0.4)
	var stacks := {}        # Vector2i(col, row) -> [local centre, height in containers]
	var tight_row := {}     # row index -> true if it sits close behind the previous row
	var row := -radius
	var ri := 0
	while row < radius:
		# One body per row of stacks (many shapes): far fewer nodes than one each.
		var body := StaticBody3D.new()
		body.name = "Row%d" % ri
		add_child(body)
		var col := -radius
		var ci := 0
		while col < radius:
			var c := Vector3(col, 0, row)
			if c.length() < radius and r() < 0.6 and is_clear(c, 20.0):
				var stack := 1 + int(pow(r(), 0.8) * 5.0)
				var cs := CollisionShape3D.new()
				var box := BoxShape3D.new()
				box.size = Vector3(CONTAINER.x, stack * CONTAINER.y, CONTAINER.z)
				cs.shape = box
				cs.position = c + Vector3(0, stack * CONTAINER.y * 0.5, 0)
				body.add_child(cs)
				stacks[Vector2i(ci, ri)] = [c, stack]
				# Sprays on container ends: the Harbour's crews tag everything.
				Graffiti.dress_wall(self, c + Vector3(CONTAINER.x * 0.5, 0, 0), Vector3(1, 0, 0), CONTAINER.z, stack * CONTAINER.y,
					hash(Vector2i(ci, ri) * 13), 0.0, 0.18)
				for k in stack:
					xforms.append(Transform3D(Basis(), c + Vector3(0, CONTAINER.y * (k + 0.5), 0)))
					colours.append(COLOURS[int(r() * COLOURS.size()) % COLOURS.size()])
			col += CONTAINER.x + 1.5
			ci += 1
		var tight := r() < 0.6
		row += CONTAINER.z + (1.2 if tight else 8.0)
		ri += 1
		tight_row[ri] = tight
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, colours[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/container.gdshader")
	mmi.material_override = mat
	add_child(mmi)
	_climbable_caches(stacks, tight_row)
	_cranes(steel)
	_floodlights(steel)
	_sea()
	for nid in map.nodes_in(id):
		if map.node(nid).kind == &"market":
			loiterers(map.node(nid).pos, 4)
	LoreScenery.district_staff(self)
	LoreScenery.mother_of_pearl(self, Vector3(1150, 70, -150))


## Caches on the highest stacks you can climb to: from the ground you can get
## onto a one-high stack, and from any stack onto a neighbour (same row, or the
## row just behind when it's close) at most one container higher.
func _climbable_caches(stacks: Dictionary, tight_row: Dictionary) -> void:
	var reach := {}
	var frontier: Array[Vector2i] = []
	for key in stacks:
		if int(stacks[key][1]) <= 1:
			reach[key] = true
			frontier.append(key)
	while not frontier.is_empty():
		var k: Vector2i = frontier.pop_back()
		var h := int(stacks[k][1])
		var around: Array[Vector2i] = [k + Vector2i(1, 0), k + Vector2i(-1, 0)]
		if tight_row.get(k.y + 1, false):
			around.append(k + Vector2i(0, 1))
		if tight_row.get(k.y, false):
			around.append(k + Vector2i(0, -1))
		for n in around:
			if stacks.has(n) and not reach.has(n) and int(stacks[n][1]) <= h + 1:
				reach[n] = true
				frontier.append(n)
	var best := reach.keys()
	best.sort_custom(func(x, y): return stacks[x][1] > stacks[y][1])
	for i in mini(3, best.size()):
		var st: Array = stacks[best[i]]
		if int(st[1]) >= 2:
			cache_points.append((st[0] as Vector3) + Vector3(0, int(st[1]) * CONTAINER.y + 1.2, 0))


func _cranes(steel: Material) -> void:
	var glow := CityKit.emissive(info.color, 3.0)
	var warn := CityKit.emissive(Color(1.0, 0.25, 0.1), 5.0)
	var placed := 0
	var tries := 0
	while placed < 6 and tries < 60:
		tries += 1
		var a := r() * TAU
		var c: Vector3 = Vector3(cos(a), 0, sin(a)) * (info.radius - 40.0 - r() * 80.0)
		if not is_clear(c, 30.0):
			continue
		placed += 1
		var h := 38.0 + r() * 20.0
		var yaw := r() * TAU
		var crane := Node3D.new()
		crane.position = c
		crane.rotation.y = yaw
		add_child(crane)
		for sx in [-6.0, 6.0]:
			CityKit.solid(crane, Vector3(1.2, h, 1.2), Vector3(sx, h * 0.5, 0), steel)
		CityKit.solid(crane, Vector3(14.0, 2.0, 2.0), Vector3(0, h, 0), steel)
		CityKit.prop(crane, Vector3(2.0, 1.5, 46.0), Vector3(0, h + 1.5, 10.0), steel)
		CityKit.prop(crane, Vector3(2.2, 0.15, 46.2), Vector3(0, h + 2.3, 10.0), glow)
		CityKit.prop(crane, Vector3(0.1, h * 0.5, 0.1), Vector3(0, h * 0.75, 26.0), steel)
		CityKit.prop(crane, CONTAINER, Vector3(0, h * 0.5 - 1.0, 26.0), CityKit.emissive(COLOURS[placed % COLOURS.size()], 0.4))
		var lamp := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.6
		sm.height = 1.2
		lamp.mesh = sm
		lamp.material_override = warn
		lamp.position = Vector3(0, h + 3.0, 32.0)
		crane.add_child(lamp)


## Tall sodium floodlights over the stacks.
func _floodlights(steel: Material) -> void:
	var lamp := CityKit.emissive(Color(1.0, 0.75, 0.4), 6.0)
	for k in 7:
		var a := TAU * k / 7.0 + 0.3
		var p := Vector3(cos(a), 0, sin(a)) * (info.radius as float) * 0.45
		if not is_clear(p, 15.0, 40.0):
			p *= 0.6
		CityKit.solid(self, Vector3(0.8, 30, 0.8), p + Vector3(0, 15, 0), steel)
		CityKit.prop(self, Vector3(4.0, 0.8, 1.6), p + Vector3(0, 30.5, 0), lamp)
		var l := OmniLight3D.new()
		l.position = p + Vector3(0, 29, 0)
		l.light_color = Color(1.0, 0.72, 0.4)
		l.light_energy = 4.0
		l.omni_range = 90.0
		l.omni_attenuation = 1.4
		add_child(l)


## The data sea around the quay: a dark, faintly lit surface you can't walk on.
func _sea() -> void:
	var sea := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(info.radius * 4.0, info.radius * 4.0)
	sea.mesh = pm
	sea.position = Vector3(0, -6.0, 0)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.0, 0.03, 0.04)
	m.metallic = 0.9
	m.roughness = 0.05
	m.emission_enabled = true
	m.emission = (info.color as Color) * 0.05
	sea.material_override = m
	add_child(sea)
