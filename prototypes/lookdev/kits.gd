class_name LookdevKits
extends RefCounted
## Look-test only: dresses the CC0 mannequin as a Street ghost or a Vector punk.
## Bones in this rig point along their local +Y.

const RIG := preload("res://assets/characters/ual/ual_standard.glb")
const GHOST := preload("res://prototypes/lookdev/ghost_suit.gdshader")
const PUNK := preload("res://prototypes/lookdev/punk_body.gdshader")
const OUTLINE := preload("res://prototypes/lookdev/outline.gdshader")


static func make(kit: StringName, primary := Color(0.2, 0.95, 1.0), accent := Color(1.0, 0.25, 0.7)) -> Node3D:
	var root: Node3D = RIG.instantiate()
	root.name = "Persona_%s" % kit
	var skel: Skeleton3D = root.find_children("*", "Skeleton3D", true, false)[0]
	var mesh: MeshInstance3D = root.find_children("*", "MeshInstance3D", true, false)[0]
	if kit == &"ghost":
		var m := ShaderMaterial.new()
		m.shader = GHOST
		m.set_shader_parameter("trace_color", primary)
		m.set_shader_parameter("rim_color", accent)
		mesh.material_override = m
		_ghost_gear(skel, primary, accent)
	else:
		var m := ShaderMaterial.new()
		m.shader = PUNK
		m.set_shader_parameter("edge_color", primary)
		m.set_shader_parameter("band_color", accent)
		var o := ShaderMaterial.new()
		o.shader = OUTLINE
		o.set_shader_parameter("color", primary)
		m.next_pass = o
		mesh.material_override = m
		_punk_gear(skel, primary, accent)
	# A soft personal light so the figure reads against dark scenes.
	var fill := OmniLight3D.new()
	fill.name = "Fill"
	fill.position = Vector3(0, 1.4, 1.2)
	fill.light_color = primary.lerp(Color.WHITE, 0.5)
	fill.light_energy = 1.2
	fill.omni_range = 4.0
	root.add_child(fill)
	return root


static func player(root: Node3D) -> AnimationPlayer:
	return root.find_children("*", "AnimationPlayer", true, false)[0]


## Godot strips "_Loop" from looping clip names on import, so match either form.
static func play(root: Node3D, anim: String, blend := 0.25, speed := 1.0) -> void:
	var ap := player(root)
	var name := anim
	if not ap.has_animation(name):
		name = anim.trim_suffix("_Loop")
	ap.play(name, blend, speed)


# --- gear -----------------------------------------------------------------------

static func _attach(skel: Skeleton3D, bone: String) -> BoneAttachment3D:
	var b := BoneAttachment3D.new()
	b.bone_name = bone
	skel.add_child(b)
	return b


static func _box(size: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot
	mi.material_override = mat
	return mi


## A tapered flat panel (a four-sided cylinder squashed front to back).
static func _panel(top_w: float, bottom_w: float, h: float, depth: float, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_w * 0.7071
	cm.bottom_radius = bottom_w * 0.7071
	cm.height = h
	cm.radial_segments = 4
	cm.rings = 1
	mi.mesh = cm
	mi.position = pos
	mi.rotation_degrees = rot
	mi.scale = Vector3(1.0, 1.0, depth / maxf(top_w, bottom_w))
	mi.material_override = mat
	var holder := Node3D.new()
	holder.add_child(mi)
	mi.rotation_degrees.y += 45.0
	return mi


static func _cone(radius: float, height: float, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 6
	mi.mesh = cm
	mi.position = pos
	mi.rotation_degrees = rot
	mi.material_override = mat
	return mi


static func _glow(c: Color, e := 4.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = e
	return m


static func _leather(trim: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.07, 0.07, 0.1)
	m.roughness = 0.3
	m.metallic = 0.2
	m.rim_enabled = true
	m.rim = 0.7
	m.emission_enabled = true
	m.emission = trim
	m.emission_energy_multiplier = 0.05
	return m


static func _ghost_gear(skel: Skeleton3D, primary: Color, accent: Color) -> void:
	var coat := _leather(primary)
	var trim := _glow(primary, 3.0)
	# Visor across the eyes.
	var head := _attach(skel, "DEF-head")
	head.add_child(_box(Vector3(0.2, 0.045, 0.06), Vector3(0, 0.09, 0.09), _glow(accent, 5.0)))
	head.add_child(_box(Vector3(0.23, 0.07, 0.24), Vector3(0, 0.17, -0.01), coat))   # hood band
	# High collar and coat shoulders.
	var chest := _attach(skel, "DEF-spine.003")
	chest.add_child(_box(Vector3(0.36, 0.16, 0.06), Vector3(0, 0.22, -0.09), coat, Vector3(-12, 0, 0)))
	chest.add_child(_box(Vector3(0.42, 0.42, 0.04), Vector3(0, 0.0, -0.15), coat))            # coat back
	chest.add_child(_box(Vector3(0.015, 0.42, 0.045), Vector3(0, 0.0, -0.152), trim))         # spine trim
	for side in [-1.0, 1.0]:
		chest.add_child(_box(Vector3(0.12, 0.4, 0.03), Vector3(0.13 * side, 0.0, 0.13), coat, Vector3(0, 0, -6 * side)))   # lapels
		chest.add_child(_box(Vector3(0.012, 0.4, 0.035), Vector3(0.075 * side, 0.0, 0.142), trim, Vector3(0, 0, -6 * side)))
	# Coat tails follow each thigh, so they swing with the legs.
	for side in ["L", "R"]:
		var thigh := _attach(skel, "DEF-thigh.%s" % side)
		thigh.add_child(_box(Vector3(0.21, 0.66, 0.025), Vector3(0, 0.3, 0.12), coat, Vector3(9, 0, 0)))
		thigh.add_child(_box(Vector3(0.17, 0.6, 0.02), Vector3(0.07 if side == "L" else -0.07, 0.28, -0.1), coat, Vector3(-6, 0, 0)))
		thigh.add_child(_box(Vector3(0.21, 0.025, 0.03), Vector3(0, 0.62, 0.17), trim, Vector3(9, 0, 0)))
		var arm := _attach(skel, "DEF-upper_arm.%s" % side)
		arm.add_child(_box(Vector3(0.14, 0.12, 0.15), Vector3(0, 0.04, 0), coat))               # shoulder
	# Data blade on the back.
	var back := _attach(skel, "DEF-spine.002")
	back.add_child(_box(Vector3(0.035, 0.95, 0.012), Vector3(0.05, 0.12, -0.2), _glow(accent, 4.0), Vector3(0, 0, 32)))


static func _punk_gear(skel: Skeleton3D, primary: Color, accent: Color) -> void:
	var red := _glow(accent, 4.0)
	var stud := _glow(primary, 3.0)
	var jacket := _leather(accent)
	# Spiked crest, front to back across the skull.
	var head := _attach(skel, "DEF-head")
	for i in 6:
		var z := 0.09 - i * 0.045
		var h := 0.16 + 0.05 * sin(float(i) / 5.0 * PI)
		head.add_child(_cone(0.03, h, Vector3(0, 0.2 + h * 0.4, z), red, Vector3(-10 - i * 6, 0, 0)))
	head.add_child(_box(Vector3(0.19, 0.03, 0.05), Vector3(0, 0.08, 0.1), stud))   # eye bar
	# Studded jacket: torso shell, collar and spiked shoulders.
	var chest := _attach(skel, "DEF-spine.003")
	var collar := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.08
	tm.outer_radius = 0.11
	collar.mesh = tm
	collar.position = Vector3(0, 0.27, 0.0)
	collar.material_override = jacket
	chest.add_child(collar)
	for k in 8:
		var ang := TAU * k / 8.0
		chest.add_child(_cone(0.015, 0.06, Vector3(cos(ang) * 0.11, 0.27, sin(ang) * 0.11), stud, Vector3(0, 0, 0)))
	var hips := _attach(skel, "DEF-hips")
	var belt := MeshInstance3D.new()
	var bt := TorusMesh.new()
	bt.inner_radius = 0.15
	bt.outer_radius = 0.18
	belt.mesh = bt
	belt.position = Vector3(0, 0.08, 0)
	belt.scale = Vector3(1.0, 1.0, 0.75)
	belt.material_override = red
	hips.add_child(belt)
	for side in ["L", "R"]:
		var arm := _attach(skel, "DEF-upper_arm.%s" % side)
		arm.add_child(_box(Vector3(0.15, 0.16, 0.16), Vector3(0, 0.05, 0), jacket))
		for k in 3:
			arm.add_child(_cone(0.025, 0.12, Vector3(0.0, 0.0 + k * 0.05, 0.0), stud, Vector3(0, 0, 90 if side == "R" else -90)))
		var shin := _attach(skel, "DEF-shin.%s" % side)
		shin.add_child(_box(Vector3(0.13, 0.12, 0.14), Vector3(0, 0.38, 0.01), jacket))   # boot cuffs
