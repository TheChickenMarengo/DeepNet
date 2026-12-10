class_name CathedralKit
extends RefCounted
## Builds rooms for the glass-cathedral host theme (corporate banking).

const GLASS := Color(0.66, 0.78, 1.0)
const GOLD := Color(1.0, 0.82, 0.38)
const FLOOR := Color(0.23, 0.2, 0.56)

## Room layout positions by node kind. Unknown kinds get placed by the host scene.
const LAYOUT := {
	&"narthex": Vector3(0, 0, 0),
	&"nave": Vector3(0, 0, -45),
	&"chapel": Vector3(-42, 0, -62),
	&"choir": Vector3(42, 10, -62),
	&"crypt": Vector3(0, -14, -92),
}
const SIZE := {
	&"narthex": Vector3(18, 14, 18),
	&"nave": Vector3(26, 22, 34),
	&"chapel": Vector3(18, 16, 18),
	&"choir": Vector3(18, 12, 18),
	&"crypt": Vector3(22, 10, 22),
}


static func environment() -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.025, 0.11)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.25, 0.22, 0.5)
	env.glow_enabled = true
	env.glow_intensity = 1.0
	env.glow_bloom = 0.2
	env.fog_enabled = true
	env.fog_light_color = Color(0.12, 0.1, 0.32)
	env.fog_density = 0.01
	return env


static func room_size(kind: StringName) -> Vector3:
	return SIZE.get(kind, Vector3(18, 14, 18))


static func build_room(kind: StringName, label: String) -> Node3D:
	var root := Node3D.new()
	var size := room_size(kind)
	# Reflective floor slab.
	var floor_mi := MeshInstance3D.new()
	var slab := BoxMesh.new()
	slab.size = Vector3(size.x, 0.4, size.z)
	floor_mi.mesh = slab
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = FLOOR
	fmat.metallic = 0.9
	fmat.roughness = 0.08
	floor_mi.material_override = fmat
	floor_mi.position.y = -size.y / 2.0
	root.add_child(floor_mi)
	# Glass arches down both long sides.
	var arch_count := maxi(2, int(size.z / 9.0))
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(GLASS, 0.18)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.emission_enabled = true
	glass.emission = GLASS
	glass.emission_energy_multiplier = 0.6
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	for side in [-1, 1]:
		for i in arch_count:
			var z := -size.z / 2.0 + (i + 0.5) * size.z / arch_count
			var pane := MeshInstance3D.new()
			var q := QuadMesh.new()
			q.size = Vector2(size.z / arch_count * 0.8, size.y * 0.9)
			pane.mesh = q
			pane.material_override = glass
			pane.position = Vector3(side * size.x / 2.0, 0, z)
			pane.rotation.y = PI / 2.0
			root.add_child(pane)
			var rib := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.18
			cyl.bottom_radius = 0.18
			cyl.height = size.y
			rib.mesh = cyl
			rib.material_override = Grid.emissive(GLASS, 1.5)
			rib.position = Vector3(side * size.x / 2.0, 0, z - size.z / arch_count / 2.0)
			root.add_child(rib)
	# Pointed vault overhead: two tilted glass planes.
	for side in [-1, 1]:
		var roof := MeshInstance3D.new()
		var q2 := QuadMesh.new()
		q2.size = Vector2(size.x * 0.62, size.z)
		roof.mesh = q2
		roof.material_override = glass
		roof.position = Vector3(side * size.x * 0.22, size.y / 2.0 + size.x * 0.12, 0)
		roof.rotation = Vector3(-PI / 2.0, 0, side * deg_to_rad(-35))
		root.add_child(roof)
	var light := OmniLight3D.new()
	light.light_color = GOLD if kind == &"crypt" else GLASS
	light.omni_range = maxf(size.x, size.z)
	light.light_energy = 1.4
	root.add_child(light)
	var plaque := Label3D.new()
	plaque.text = label
	plaque.pixel_size = 0.025
	plaque.position = Vector3(0, size.y / 2.0 - 1.0, -size.z / 2.0 + 0.5)
	plaque.modulate = GOLD
	root.add_child(plaque)
	return root


static func build_passage(from: Vector3, to: Vector3) -> Node3D:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	var length := from.distance_to(to)
	cyl.top_radius = 0.12
	cyl.bottom_radius = 0.12
	cyl.height = length
	mi.mesh = cyl
	mi.material_override = Grid.emissive(GLASS, 2.0, 0.7)
	mi.position = (from + to) / 2.0
	var dir := (to - from).normalized()
	if absf(dir.dot(Vector3.UP)) < 0.999:
		mi.basis = Basis(Quaternion(Vector3.UP, dir))
	return mi


static func build_data_store() -> Node3D:
	var root := Node3D.new()
	var box := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.6, 1.3, 1.1)
	box.mesh = bm
	box.material_override = Grid.emissive(GOLD, 2.5)
	root.add_child(box)
	var roof := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(1.8, 0.7, 1.2)
	roof.mesh = pm
	roof.position.y = 1.0
	roof.material_override = Grid.emissive(GOLD, 3.0)
	root.add_child(roof)
	var glow := OmniLight3D.new()
	glow.light_color = GOLD
	glow.omni_range = 8
	glow.light_energy = 2.5
	root.add_child(glow)
	return root
