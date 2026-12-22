class_name RigBuilder
extends RefCounted
## Dresses the CC0 animated mannequin as a Street ghost or a Vector punk from
## a PersonaLook, adds the deck's gear touches and the sigil patch, and
## returns the rig (feet at the origin, facing +Z). Bones point along local +Y.
## On the web build every shader falls back to a plain material.

const RIG := preload("res://assets/characters/ual/ual_standard.glb")
const CROWD_BODY := preload("res://assets/characters/citizen_body.res")     # tools/build_citizen_mesh.gd
const GHOST := preload("res://shaders/persona_ghost.gdshader")
const PUNK := preload("res://shaders/persona_punk.gdshader")
const CITIZEN := preload("res://shaders/citizen.gdshader")
const OUTLINE := preload("res://shaders/persona_outline.gdshader")
const BODY_SCRIPT := preload("res://scripts/look/rig_body.gd")
const FLICKER := preload("res://scripts/look/hot_flicker.gd")
const MAX_PLATES := 6
const MAX_MESHES := 58      # 48 for the body and gear, 10 for the weapon (hidden outside fights)

var _look: PersonaLook
var _web := false
var _skel: Skeleton3D
var _materials: Array[Material] = []


static func build(look: PersonaLook, deck: DeckDef = null, web := false) -> Node3D:
	var b := RigBuilder.new()
	b._look = look.clamped()
	b._web = web
	return b._build(deck)


static func animation_player(rig: Node) -> AnimationPlayer:
	var found := rig.find_children("*", "AnimationPlayer", true, false)
	return found[0] if not found.is_empty() else null


# --- citizens: cheap bodies for crowds ------------------------------------------------

## A simple-suited body with a few pieces of gear, for the city's crowds (one
## mesh; no weapon or sigil). Colour it with dress_citizen.
static func build_citizen(kit: StringName) -> Node3D:
	var b := RigBuilder.new()
	b._look = PersonaLook.default_look()
	b._look.kit = kit
	b._look.options = PersonaLook.default_options(kit)
	b._look = b._look.clamped()
	b._web = true
	var root := Node3D.new()
	root.name = "Citizen"
	var body: Node3D = RIG.instantiate()
	body.name = "Body"
	root.add_child(body)
	b._skel = body.find_children("*", "Skeleton3D", true, false)[0]
	var suit := ShaderMaterial.new()
	suit.shader = CITIZEN
	var skin: MeshInstance3D = body.find_children("*", "MeshInstance3D", true, false)[0]
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color.WHITE
	var cloth := ShaderMaterial.new()
	cloth.shader = CITIZEN
	if kit == &"ghost":
		b._attach("DEF-head", "Visor").add_child(b._box(Vector3(0.2, 0.045, 0.06), Vector3(0, 0.09, 0.09), glow))
		var chest := b._attach("DEF-spine.003", "Coat")
		chest.add_child(b._box(Vector3(0.4, 0.42, 0.04), Vector3(0, 0, -0.15), cloth))
		chest.add_child(b._box(Vector3(0.02, 0.42, 0.045), Vector3(0, 0, -0.152), glow))
		for side in ["L", "R"]:
			b._attach("DEF-thigh.%s" % side, "Tail%s" % side).add_child(b._box(Vector3(0.2, 0.34, 0.025), Vector3(0, 0.15, 0.12), cloth, Vector3(9, 0, 0)))
	else:
		var crest := b._attach("DEF-head", "Crest")
		for i in 3:
			crest.add_child(b._cone(0.035, 0.2, Vector3(0, 0.27, 0.06 - i * 0.07), glow, Vector3(-10 - i * 12, 0, 0)))
		b._attach("DEF-spine.003", "Collar").add_child(b._torus(0.09, 0.13, Vector3(0, 0.27, 0), cloth, Vector3.ONE, 12))
		b._attach("DEF-hips", "Belt").add_child(b._torus(0.15, 0.175, Vector3(0, 0.08, 0), glow, Vector3(1, 1, 0.75), 12))
	if not _crowd_meshes.has(kit):
		_crowd_meshes[kit] = b._fuse(skin, [suit, glow, cloth])
	else:
		b._drop_gear()
	skin.mesh = _crowd_meshes[kit]
	for i in 3:
		skin.set_surface_override_material(i, [suit, glow, cloth][i])
	root.set_meta("suit", suit)
	root.set_meta("glow", glow)
	root.set_meta("cloth", cloth)
	return root


## Body and gear as one skinned mesh per kit (three surfaces: suit, glow,
## cloth), so a person is three draws instead of a dozen nodes.
static var _crowd_meshes := {}


func _drop_gear() -> void:
	for at in _skel.find_children("*", "BoneAttachment3D", false, false):
		_skel.remove_child(at)
		at.free()


func _fuse(skin: MeshInstance3D, mats: Array) -> ArrayMesh:
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, CROWD_BODY.surface_get_arrays(0))
	var binds := {}
	for i in skin.skin.get_bind_count():
		var n := String(skin.skin.get_bind_name(i))
		binds[n if n != "" else _skel.get_bone_name(skin.skin.get_bind_bone(i))] = i
	for mat in mats.slice(1):
		var v := PackedVector3Array()
		var nrm := PackedVector3Array()
		var bones := PackedInt32Array()
		var weights := PackedFloat32Array()
		var idx := PackedInt32Array()
		for at in _skel.find_children("*", "BoneAttachment3D", false, false):
			var bind: int = binds[at.bone_name]
			# Where the bone is when the mesh is unposed.
			var rest: Transform3D = skin.skin.get_bind_pose(bind).affine_inverse()
			for mi in at.get_children():
				if not (mi is MeshInstance3D) or mi.material_override != mat:
					continue
				var x: Transform3D = rest * mi.transform
				var a: Array = mi.mesh.surface_get_arrays(0)
				var first := v.size()
				for p in a[Mesh.ARRAY_VERTEX]:
					v.append(x * p)
					bones.append_array([bind, 0, 0, 0])
					weights.append_array([1.0, 0.0, 0.0, 0.0])
				for q in a[Mesh.ARRAY_NORMAL]:
					nrm.append((x.basis * q).normalized())
				for i in a[Mesh.ARRAY_INDEX]:
					idx.append(first + i)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_NORMAL] = nrm
		arrays[Mesh.ARRAY_BONES] = bones
		arrays[Mesh.ARRAY_WEIGHTS] = weights
		arrays[Mesh.ARRAY_INDEX] = idx
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	out.custom_aabb = CROWD_BODY.custom_aabb
	_drop_gear()
	return out


## Recolours a citizen's body for whoever is wearing it now.
static func dress_citizen(rig: Node3D, primary: Color, accent: Color) -> void:
	(rig.get_meta("suit") as ShaderMaterial).set_shader_parameter("color", primary)
	(rig.get_meta("glow") as StandardMaterial3D).albedo_color = accent.lightened(0.25)
	(rig.get_meta("cloth") as ShaderMaterial).set_shader_parameter("color", accent.darkened(0.4))


func _build(deck: DeckDef) -> Node3D:
	var root := Node3D.new()
	root.name = "Rig"
	root.set_script(BODY_SCRIPT)
	root.scale = Vector3.ONE * _look.height
	var body: Node3D = RIG.instantiate()
	body.name = "Body"
	root.add_child(body)
	_skel = body.find_children("*", "Skeleton3D", true, false)[0]
	var mesh: MeshInstance3D = body.find_children("*", "MeshInstance3D", true, false)[0]
	mesh.material_override = _suit()
	if _look.kit == &"ghost":
		_ghost_gear()
	else:
		_punk_gear()
	_sigil_patch()
	_weapon()
	if deck != null and _look.show_gear:
		_gear_touches(deck)
	root.set("materials", _materials)
	root.set("pulse", _look.pulse)
	return root


# --- materials ----------------------------------------------------------------------

func _suit() -> Material:
	var o := _look.options
	if _web:
		var m := _std(Color(0.06, 0.065, 0.09) if _look.kit == &"ghost" else Color(0.03, 0.06, 0.04), 0.35, 0.3)
		m.rim_enabled = true
		m.rim = 1.0
		m.emission_enabled = true
		m.emission = _look.primary
		m.emission_energy_multiplier = 0.25 * _look.glow_strength
		_track(m, m.emission_energy_multiplier)
		return m
	var s := ShaderMaterial.new()
	if _look.kit == &"ghost":
		s.shader = GHOST
		s.set_shader_parameter("trace_color", _look.primary)
		s.set_shader_parameter("rim_color", _look.accent)
		var density := {&"grid": 1.0, &"dense": 1.6, &"sparse": 0.6}
		s.set_shader_parameter("density", density.get(o[&"circuit"], 1.0))
	else:
		s.shader = PUNK
		s.set_shader_parameter("edge_color", _look.primary)
		s.set_shader_parameter("band_color", _look.accent)
		s.set_shader_parameter("bands", 1.0 if o[&"scan_bands"] else 0.0)
		var outline := ShaderMaterial.new()
		outline.shader = OUTLINE
		outline.set_shader_parameter("color", _look.primary)
		outline.set_shader_parameter("width", 0.012 * float(o[&"edge_width"]))
		s.next_pass = outline
	s.set_shader_parameter("energy", _look.glow_strength * 2.0)
	_track(s, _look.glow_strength * 2.0)
	return s


func _track(m: Material, base: float) -> void:
	m.set_meta("base_energy", base)
	_materials.append(m)


func _std(c: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


func _glow(c: Color, e: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = e * _look.glow_strength / 2.5
	_track(m, m.emission_energy_multiplier)
	return m


func _leather(trim: Color) -> StandardMaterial3D:
	var m := _std(Color(0.07, 0.07, 0.1), 0.3, 0.2)
	m.rim_enabled = true
	m.rim = 0.7
	m.emission_enabled = true
	m.emission = trim
	m.emission_energy_multiplier = 0.05
	return m


# --- the weapon ---------------------------------------------------------------------

## How the weapon sits in the right hand: the grip runs across the palm and
## the blade points out past the thumb (tuned against the Sword_Attack clip).
const GRIP_POS := Vector3(0.0, 0.085, 0.02)
const GRIP_ROT := Vector3(0, 0, -90)
const BLADE_LEN := {&"ghost": 0.95, &"punk": 0.78}


## The persona's weapon, held in the right hand and hidden until a fight: a
## Street ghost draws a thin glowing monoblade; a Vector punk swings a heavy
## studded cleaver. "TrailBase" and "TrailTip" mark the edge for the swing trail.
func _weapon() -> void:
	var hand := _attach("DEF-hand.R", "Weapon")
	hand.visible = false
	var grip := Node3D.new()
	grip.name = "Grip"
	grip.position = GRIP_POS
	grip.rotation_degrees = GRIP_ROT
	hand.add_child(grip)
	var len: float = BLADE_LEN[_look.kit]
	var dark := _std(Color(0.05, 0.05, 0.07), 0.35, 0.7)
	var edge := _glow(_look.accent, 6.0)
	var body := _glow(_look.primary, 2.0)
	# The handle sits in the fist: centred on the grip, a little behind it.
	grip.add_child(_box(Vector3(0.035, 0.24, 0.035), Vector3(0, -0.04, 0), dark))
	grip.add_child(_box(Vector3(0.05, 0.02, 0.05), Vector3(0, -0.16, 0), edge))
	if _look.kit == &"ghost":
		grip.add_child(_box(Vector3(0.11, 0.02, 0.05), Vector3(0, 0.09, 0), body))       # guard
		var blade := _box(Vector3(0.012, len, 0.045), Vector3(0, 0.1 + len * 0.5, 0), _std(Color(0.08, 0.1, 0.14), 0.1, 0.9))
		grip.add_child(blade)
		grip.add_child(_box(Vector3(0.016, len * 0.98, 0.008), Vector3(0, 0.1 + len * 0.5, 0.024), edge))       # the glowing edge
		grip.add_child(_cone(0.024, 0.09, Vector3(0, 0.1 + len + 0.04, 0.0), edge))
	else:
		var cleaver := _box(Vector3(0.022, len, 0.17), Vector3(0, 0.1 + len * 0.5, 0.05), _std(Color(0.12, 0.08, 0.07), 0.45, 0.6))
		grip.add_child(cleaver)
		grip.add_child(_box(Vector3(0.026, len, 0.012), Vector3(0, 0.1 + len * 0.5, 0.14), edge))       # the edge
		for k in 5:
			grip.add_child(_cone(0.018, 0.06, Vector3(0, 0.18 + k * len * 0.17, -0.05), body, Vector3(-90, 0, 0)))   # studs on the spine
		grip.add_child(_torus(0.03, 0.045, Vector3(0, 0.02, 0), body, Vector3(1, 0.6, 1)))
	var base := Node3D.new()
	base.name = "TrailBase"
	base.position = Vector3(0, 0.15, 0)
	grip.add_child(base)
	var tip := Node3D.new()
	tip.name = "TrailTip"
	tip.position = Vector3(0, 0.1 + len, 0)
	grip.add_child(tip)


# --- pieces ---------------------------------------------------------------------------

func _attach(bone: String, name: String) -> BoneAttachment3D:
	var b := BoneAttachment3D.new()
	b.name = name
	b.bone_name = bone
	_skel.add_child(b)
	return b


func _box(size: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot
	mi.material_override = mat
	return mi


func _cone(radius: float, height: float, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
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


func _torus(inner: float, outer: float, pos: Vector3, mat: Material, scale := Vector3.ONE, rings := 64) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	if rings < 64:
		tm.rings = rings
		tm.ring_segments = 6
	tm.inner_radius = inner
	tm.outer_radius = outer
	mi.mesh = tm
	mi.position = pos
	mi.scale = scale
	mi.material_override = mat
	return mi


func _ghost_gear() -> void:
	var o := _look.options
	var coat := _leather(_look.primary)
	var trim := _glow(_look.primary, 3.0)
	var accent := _glow(_look.accent, 5.0)
	if o[&"visor"] != &"none":
		var v := _attach("DEF-head", "Visor")
		var h := 0.045 if o[&"visor"] == &"band" else 0.02
		v.add_child(_box(Vector3(0.2, h, 0.06), Vector3(0, 0.09, 0.09), accent))
	if o[&"hood"]:
		var hood := _attach("DEF-head", "Hood")
		hood.add_child(_box(Vector3(0.25, 0.08, 0.26), Vector3(0, 0.18, -0.02), coat))
		hood.add_child(_box(Vector3(0.25, 0.2, 0.05), Vector3(0, 0.08, -0.13), coat))
	if o[&"collar"]:
		var c := _attach("DEF-spine.003", "Collar")
		c.add_child(_box(Vector3(0.36, 0.16, 0.06), Vector3(0, 0.22, -0.09), coat, Vector3(-12, 0, 0)))
	if o[&"coat"] != &"none":
		var chest := _attach("DEF-spine.003", "Coat")
		chest.add_child(_box(Vector3(0.42, 0.42, 0.04), Vector3(0, 0.0, -0.15), coat))
		chest.add_child(_box(Vector3(0.015, 0.42, 0.045), Vector3(0, 0.0, -0.152), trim))
		for side in [-1.0, 1.0]:
			chest.add_child(_box(Vector3(0.12, 0.4, 0.03), Vector3(0.13 * side, 0.0, 0.13), coat, Vector3(0, 0, -6 * side)))
		var long: bool = o[&"coat"] == &"long"
		for side in ["L", "R"]:
			var tail := _attach("DEF-thigh.%s" % side, "CoatTail%s" % side)
			var len := 0.66 if long else 0.32
			tail.add_child(_box(Vector3(0.21, len, 0.025), Vector3(0, len * 0.45, 0.12), coat, Vector3(9, 0, 0)))
			tail.add_child(_box(Vector3(0.21, 0.025, 0.03), Vector3(0, len * 0.92, 0.12 + len * 0.08), trim, Vector3(9, 0, 0)))
			var sh := _attach("DEF-upper_arm.%s" % side, "Shoulder%s" % side)
			sh.add_child(_box(Vector3(0.14, 0.12, 0.15), Vector3(0, 0.04, 0), coat))
	match o[&"back"]:
		&"blade":
			var b := _attach("DEF-spine.002", "Blade")
			b.add_child(_box(Vector3(0.035, 0.95, 0.012), Vector3(0.05, 0.12, -0.2), accent, Vector3(0, 0, 32)))
		&"deck":
			var d := _attach("DEF-spine.002", "DeckPack")
			d.add_child(_box(Vector3(0.3, 0.32, 0.1), Vector3(0, 0.08, -0.2), _std(Color(0.12, 0.1, 0.08), 0.5, 0.5)))
			d.add_child(_box(Vector3(0.26, 0.03, 0.105), Vector3(0, 0.16, -0.2), trim))


func _punk_gear() -> void:
	var o := _look.options
	var red := _glow(_look.accent, 4.0)
	var stud := _glow(_look.primary, 3.0)
	var jacket := _leather(_look.accent)
	if o[&"crest"] != &"none":
		var crest := _attach("DEF-head", "Crest")
		var hscale: float = o[&"crest_height"]
		if o[&"crest"] == &"mohawk":
			for i in 6:
				var h := (0.16 + 0.05 * sin(float(i) / 5.0 * PI)) * hscale
				crest.add_child(_cone(0.03, h, Vector3(0, 0.2 + h * 0.4, 0.09 - i * 0.045), red, Vector3(-10 - i * 6, 0, 0)))
		else:
			for i in 3:
				var a := -0.5 + i * 0.5
				crest.add_child(_cone(0.04, 0.22 * hscale, Vector3(sin(a) * 0.08, 0.24, cos(a) * 0.02 - 0.02), red, Vector3(0, 0, -a * 50)))
	var eye := _attach("DEF-head", "EyeBar")
	eye.add_child(_box(Vector3(0.19, 0.03, 0.05), Vector3(0, 0.08, 0.1), stud))
	if o[&"jacket"] != &"none":
		var j := _attach("DEF-spine.003", "Jacket")
		j.add_child(_torus(0.08, 0.11, Vector3(0, 0.27, 0), jacket))
		if o[&"jacket"] == &"studded":
			for k in 8:
				var ang := TAU * k / 8.0
				j.add_child(_cone(0.015, 0.06, Vector3(cos(ang) * 0.11, 0.27, sin(ang) * 0.11), stud))
		var hips := _attach("DEF-hips", "Belt")
		hips.add_child(_torus(0.15, 0.18, Vector3(0, 0.08, 0), red, Vector3(1, 1, 0.75)))
	for side in ["L", "R"]:
		var arm := _attach("DEF-upper_arm.%s" % side, "Pad%s" % side)
		arm.add_child(_box(Vector3(0.15, 0.16, 0.16), Vector3(0, 0.05, 0), jacket))
		if o[&"shoulder_spikes"]:
			for k in 3:
				arm.add_child(_cone(0.025, 0.12, Vector3(0.0, k * 0.05, 0.0), stud, Vector3(0, 0, 90 if side == "R" else -90)))
		var shin := _attach("DEF-shin.%s" % side, "Cuff%s" % side)
		shin.add_child(_box(Vector3(0.13, 0.12, 0.14), Vector3(0, 0.38, 0.01), jacket))


## The sigil on its own, `size` times patch size, facing +Z (the grid marker uses it).
static func sigil(look: PersonaLook, size := 1.0) -> Node3D:
	var b := RigBuilder.new()
	b._look = look.clamped()
	var sig := Node3D.new()
	sig.name = "Sigil"
	sig.scale = Vector3.ONE * size
	b._sigil_layers(sig)
	return sig


## The three-layer sigil worn as a patch between the shoulder blades.
func _sigil_patch() -> void:
	var a := _attach("DEF-spine.003", "SigilMount")
	var sig := Node3D.new()
	sig.name = "Sigil"
	sig.position = Vector3(0, 0.02, -0.165 if _look.kit == &"ghost" else -0.13)
	sig.rotation_degrees.y = 180
	a.add_child(sig)
	_sigil_layers(sig)


func _sigil_layers(sig: Node3D) -> void:
	var i := 0
	for layer in _look.sigil:
		var n := Node3D.new()
		n.name = "Layer%d" % i
		n.position.z = -0.004 * i
		n.rotation_degrees.z = layer.rotation
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = layer.color
		match layer.shape:
			&"ring":
				var t := _torus(0.065, 0.08, Vector3.ZERO, m)
				t.rotation_degrees.x = 90
				n.add_child(t)
			&"triangle":
				var pm := MeshInstance3D.new()
				var pr := PrismMesh.new()
				pr.size = Vector3(0.14, 0.12, 0.005)
				pm.mesh = pr
				pm.material_override = m
				n.add_child(pm)
			&"square":
				n.add_child(_box(Vector3(0.1, 0.1, 0.005), Vector3.ZERO, m))
			&"diamond":
				n.add_child(_box(Vector3(0.09, 0.09, 0.005), Vector3.ZERO, m, Vector3(0, 0, 45)))
			&"bar":
				n.add_child(_box(Vector3(0.16, 0.025, 0.005), Vector3.ZERO, m))
			&"dot":
				var d := MeshInstance3D.new()
				var sm := SphereMesh.new()
				sm.radius = 0.025
				sm.height = 0.05
				d.mesh = sm
				d.material_override = m
				n.add_child(d)
		sig.add_child(n)
		i += 1


## What the deck shows on you: armour plating, the Mask shimmer, the hot flicker.
func _gear_touches(deck: DeckDef) -> void:
	var plates := mini(deck.armor, MAX_PLATES)
	if plates > 0:
		var p := _attach("DEF-spine.003", "Plating")
		var steel := _std(_look.accent.lerp(Color.WHITE, 0.6), 0.1, 1.0)
		for k in plates:
			var side := 1.0 if k % 2 == 0 else -1.0
			var row := k / 2
			p.add_child(_box(Vector3(0.12, 0.08, 0.03), Vector3(side * 0.09, 0.12 - row * 0.09, 0.14), steel, Vector3(0, side * 12.0, 0)))
	if deck.mask > 0:
		var s := MeshInstance3D.new()
		s.name = "MaskShimmer"
		var cm := CapsuleMesh.new()
		cm.radius = 0.38
		cm.height = 1.95
		s.mesh = cm
		s.position.y = 0.95
		var m := _std(_look.glow, 0.05, 0.0)
		m.albedo_color.a = 0.05
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.rim_enabled = true
		m.rim = 1.0
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		s.material_override = m
		_skel.get_parent().add_child(s)
	if deck.hot:
		var fl := Node3D.new()
		fl.name = "HotFlicker"
		fl.set_script(FLICKER)
		var st := Node3D.new()
		st.name = "Static"
		st.visible = false
		var sm := _std(Color(1.0, 0.3, 0.45), 0.5, 0.0)
		sm.albedo_color.a = 0.45
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.emission_enabled = true
		sm.emission = Color(1.0, 0.3, 0.45)
		sm.emission_energy_multiplier = 2.5
		sm.cull_mode = BaseMaterial3D.CULL_DISABLED
		for band in [[1.45, 0.06], [0.95, -0.08], [0.45, 0.04]]:
			st.add_child(_box(Vector3(0.7, 0.04, 0.5), Vector3(band[1], band[0], 0), sm))
		fl.add_child(st)
		_skel.get_parent().add_child(fl)
