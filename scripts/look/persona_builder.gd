class_name PersonaBuilder
extends RefCounted
## Turns a PersonaLook (plus the deck, for gear touches) into a body of
## primitive meshes. Pure: the same inputs always give the same tree.
## The body faces -Z; its origin is the persona's centre.

const MAX_MESHES := 64
const MAX_PLATES := 6
const BODY_SCRIPT := preload("res://scripts/look/persona_body.gd")
const FLICKER_SCRIPT := preload("res://scripts/look/hot_flicker.gd")
const WIRE_SHADER := preload("res://shaders/persona_wire.gdshader")
const SMOKE_SHADER := preload("res://shaders/persona_smoke.gdshader")

## Unit mesh for each shape, and the size it has before scaling.
const BASE_SIZE := {
	&"box": Vector3.ONE, &"sphere": Vector3.ONE, &"capsule": Vector3(1, 2, 1),
	&"cylinder": Vector3.ONE, &"cone": Vector3.ONE, &"prism": Vector3.ONE,
	&"torus": Vector3(1, 0.15, 1),
}

var _look: PersonaLook
var _web := false
var _meshes := {}
var _materials := {}


static func build(look: PersonaLook, deck: DeckDef = null, web := false) -> Node3D:
	var b := PersonaBuilder.new()
	b._look = look.clamped()
	b._web = web
	return b._build(deck)


## The sigil on its own (also used as the grid marker). Faces -Z.
static func build_sigil(look: PersonaLook, size := 1.0) -> Node3D:
	var b := PersonaBuilder.new()
	b._look = look.clamped()
	var sig := b._sigil(size)
	_name_unnamed(sig)
	return sig


func _build(deck: DeckDef) -> Node3D:
	var body := Node3D.new()
	body.name = "Body"
	body.set_script(BODY_SCRIPT)
	body.scale = Vector3.ONE * _look.height
	var torso_s: Vector3 = _look.scale[&"torso"]
	# Anchors follow the torso's size so arms, head and legs stay attached.
	var anchors := {
		&"torso": Vector3(0, 0.05, 0),
		&"head": Vector3(0, 0.05 + 0.67 * torso_s.y, 0),
		&"arms": Vector3(0.42 * torso_s.x, 0.05 + 0.05 * torso_s.y, 0),
		&"legs": Vector3(0.16 * torso_s.x, 0.05 - 0.55 * torso_s.y, 0),
		&"back": Vector3(0, 0.05 + 0.2 * torso_s.y, 0.18 * torso_s.z),
	}
	for slot in PersonaLook.SLOTS:
		body.add_child(_slot(slot, anchors[slot]))
	var sig := _sigil(1.0)
	sig.position = Vector3(0, 0.12, -0.2)
	sig.scale = Vector3.ONE / torso_s   # keep the sigil's shape whatever the torso size
	body.get_node("Torso").add_child(sig)
	body.add_child(_extras(anchors))
	if deck != null and _look.show_gear:
		var gear := _gear(deck, torso_s)
		if gear.get_child_count() > 0:
			body.add_child(gear)
	var trail := Node3D.new()
	trail.name = "TrailAnchor"
	trail.position = Vector3(0, anchors[&"legs"].y * 0.5, 0.15)
	body.add_child(trail)
	_name_unnamed(body)
	body.set("materials", _materials.values())
	body.set("pulse", _look.pulse)
	return body


func _slot(slot: StringName, anchor: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = String(slot).capitalize()
	var part := PartCatalog.get_part(_look.parts.get(slot, &""))
	if part == null:
		part = PartCatalog.get_part(PersonaLook.DEFAULT_PARTS[slot])
	var surface: StringName = _look.surfaces[slot]
	var s: Vector3 = _look.scale[slot]
	if part.mirrored:
		n.position = Vector3(0, anchor.y, anchor.z)
		for side in [1, -1]:
			var sn := Node3D.new()
			sn.name = "Right" if side == 1 else "Left"
			sn.position = Vector3(anchor.x * side, 0, 0)
			sn.scale = s
			for piece in part.pieces:
				sn.add_child(_piece(piece, surface, side == -1))
			n.add_child(sn)
	else:
		n.position = Vector3(0, anchor.y, anchor.z)
		n.scale = s
		for piece in part.pieces:
			n.add_child(_piece(piece, surface, false))
	return n


func _piece(piece: Dictionary, surface: StringName, mirror: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var shape: StringName = piece.shape
	mi.mesh = _mesh(shape)
	var off: Vector3 = piece.offset
	var rot: Vector3 = piece.rotation
	if mirror:
		off.x = -off.x
		rot.y = -rot.y
		rot.z = -rot.z
	mi.position = off
	mi.rotation_degrees = rot
	mi.scale = (piece.size as Vector3) / (BASE_SIZE[shape] as Vector3)
	mi.material_override = _material(piece.role, surface)
	return mi


func _mesh(shape: StringName) -> Mesh:
	if _meshes.has(shape):
		return _meshes[shape]
	var m: Mesh
	match shape:
		&"box":
			m = BoxMesh.new()
		&"sphere":
			var s := SphereMesh.new()
			s.radius = 0.5
			s.height = 1.0
			s.radial_segments = 24
			s.rings = 12
			m = s
		&"capsule":
			var c := CapsuleMesh.new()
			c.radius = 0.5
			c.height = 2.0
			m = c
		&"cylinder":
			var cy := CylinderMesh.new()
			cy.top_radius = 0.5
			cy.bottom_radius = 0.5
			cy.height = 1.0
			m = cy
		&"cone":
			var co := CylinderMesh.new()
			co.top_radius = 0.0
			co.bottom_radius = 0.5
			co.height = 1.0
			m = co
		&"prism":
			m = PrismMesh.new()
		&"torus":
			var t := TorusMesh.new()
			t.inner_radius = 0.35
			t.outer_radius = 0.5
			m = t
	_meshes[shape] = m
	return m


func _color(role: StringName) -> Color:
	match role:
		&"accent": return _look.accent
		&"glow": return _look.glow
	return _look.primary


## One material per role and surface, shared by every piece that uses it.
func _material(role: StringName, surface: StringName) -> Material:
	if role == &"glow":
		surface = &"glow"
	var key := "%s/%s" % [role, surface]
	if _materials.has(key):
		return _materials[key]
	var color := _color(role)
	var energy := _look.glow_strength
	var m: Material
	match surface:
		&"glow":
			m = _standard(color, energy * 1.5, 1.0)
		&"glass":
			m = _glass(color, energy)
		&"chrome":
			var c := _standard(color.lerp(Color.WHITE, 0.6), energy * 0.25, 1.0)
			c.metallic = 1.0
			c.roughness = 0.08
			c.rim_enabled = true
			c.rim = 0.6
			m = c
		&"wire":
			if _web:
				m = _standard(color, energy, 0.5)
			else:
				m = _shader(WIRE_SHADER, color, energy)
		&"smoke":
			if _web:
				m = _glass(color, energy)
			else:
				m = _shader(SMOKE_SHADER, color, energy)
		_:
			m = _standard(color, energy, 1.0)
	# The pulse scales from what was actually built (glass and chrome are dimmer).
	m.set_meta("base_energy", m.emission_energy_multiplier if m is StandardMaterial3D else m.get_shader_parameter("energy"))
	_materials[key] = m
	return m


static func _standard(color: Color, energy: float, alpha: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color, alpha)
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


static func _glass(color: Color, energy: float) -> StandardMaterial3D:
	var g := _standard(color, energy * 0.4, 0.3)
	g.roughness = 0.05
	g.rim_enabled = true
	g.rim = 1.0
	g.cull_mode = BaseMaterial3D.CULL_DISABLED
	return g


static func _shader(shader: Shader, color: Color, energy: float) -> ShaderMaterial:
	var s := ShaderMaterial.new()
	s.shader = shader
	s.set_shader_parameter("color", color)
	s.set_shader_parameter("energy", energy)
	return s


func _flat(shape: StringName, size: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh(shape)
	mi.scale = size / (BASE_SIZE[shape] as Vector3)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	mi.material_override = m
	return mi


func _sigil(size: float) -> Node3D:
	var root := Node3D.new()
	root.name = "Sigil"
	var i := 0
	for layer in _look.sigil:
		var n := Node3D.new()
		n.name = "Layer%d" % i
		n.position.z = -0.006 * i
		n.rotation_degrees.z = layer.rotation
		n.scale = Vector3.ONE * size
		var c: Color = layer.color
		match layer.shape:
			&"ring":
				var r := _flat(&"torus", Vector3(0.22, 0.03, 0.22), c)
				r.rotation_degrees.x = 90
				n.add_child(r)
			&"triangle":
				n.add_child(_flat(&"prism", Vector3(0.2, 0.18, 0.01), c))
			&"square":
				n.add_child(_flat(&"box", Vector3(0.15, 0.15, 0.01), c))
			&"diamond":
				var d := _flat(&"box", Vector3(0.13, 0.13, 0.01), c)
				d.rotation_degrees.z = 45
				n.add_child(d)
			&"bar":
				n.add_child(_flat(&"box", Vector3(0.24, 0.04, 0.01), c))
			&"dot":
				n.add_child(_flat(&"sphere", Vector3(0.07, 0.07, 0.02), c))
		root.add_child(n)
		i += 1
	return root


func _extras(anchors: Dictionary) -> Node3D:
	var ex := Node3D.new()
	ex.name = "Extras"
	var e := _look.extras
	var glow := _material(&"glow", &"glow")
	var accent := _material(&"accent", _look.surfaces[&"back"])
	match e[&"wings"]:
		&"feather":
			ex.add_child(_wings([[Vector3(0.12, 0.9, 0.03), Vector3(0.35, 0.25, 0), 55.0],
				[Vector3(0.1, 0.75, 0.03), Vector3(0.32, 0.0, 0), 75.0],
				[Vector3(0.08, 0.6, 0.03), Vector3(0.28, -0.2, 0), 95.0]], accent, anchors))
		&"blade":
			ex.add_child(_wings([[Vector3(0.1, 1.3, 0.04), Vector3(0.45, 0.2, 0), 60.0]], glow, anchors))
		&"lattice":
			ex.add_child(_wings([[Vector3(0.7, 0.05, 0.05), Vector3(0.4, 0.25, 0), 20.0],
				[Vector3(0.6, 0.05, 0.05), Vector3(0.35, 0.0, 0), 0.0]], glow, anchors))
	var head_top: Vector3 = anchors[&"head"] + Vector3(0, 0.42 * (_look.scale[&"head"] as Vector3).y, 0)
	match e[&"halo"]:
		&"ring":
			var h := Node3D.new()
			h.name = "Halo"
			h.position = head_top
			var t := MeshInstance3D.new()
			t.mesh = _mesh(&"torus")
			t.scale = Vector3(0.55, 0.06 / 0.15, 0.55)
			t.material_override = glow
			h.add_child(t)
			ex.add_child(h)
		&"crown":
			var cr := Node3D.new()
			cr.name = "Halo"
			cr.position = head_top - Vector3(0, 0.1, 0)
			for k in 5:
				var spike := MeshInstance3D.new()
				spike.mesh = _mesh(&"cone")
				var a := TAU * k / 5.0
				spike.position = Vector3(cos(a) * 0.18, 0, sin(a) * 0.18)
				spike.scale = Vector3(0.07, 0.2, 0.07)
				spike.material_override = accent
				cr.add_child(spike)
			ex.add_child(cr)
	var count: int = e[&"orbiters"]
	if count > 0:
		var orb := Node3D.new()
		orb.name = "Orbiters"
		orb.position = Vector3(0, anchors[&"torso"].y + 0.2, 0)
		var shape: StringName = &"box" if e[&"orbiter_shape"] == &"cube" else e[&"orbiter_shape"]
		for k in count:
			var o := MeshInstance3D.new()
			o.mesh = _mesh(shape)
			var a := TAU * k / count
			o.position = Vector3(cos(a) * 0.8, sin(a * 2.0) * 0.15, sin(a) * 0.8)
			o.scale = Vector3.ONE * 0.12 / (BASE_SIZE[shape] as Vector3)
			o.material_override = glow
			orb.add_child(o)
		ex.add_child(orb)
	if e[&"aura"]:
		var aura := MeshInstance3D.new()
		aura.name = "Aura"
		aura.mesh = _mesh(&"sphere")
		aura.scale = Vector3(1.4, 2.3, 1.2)
		var am := _standard(_look.glow, _look.glow_strength * 0.3, 0.07)
		am.cull_mode = BaseMaterial3D.CULL_FRONT
		aura.material_override = am
		ex.add_child(aura)
	return ex


func _wings(feathers: Array, mat: Material, anchors: Dictionary) -> Node3D:
	var w := Node3D.new()
	w.name = "Wings"
	w.position = anchors[&"back"] + Vector3(0, 0, 0.1)
	for side in [1, -1]:
		for f in feathers:
			var mi := MeshInstance3D.new()
			mi.mesh = _mesh(&"prism" if f[0].y > f[0].x else &"box")
			mi.scale = f[0]
			var off: Vector3 = f[1]
			mi.position = Vector3(off.x * side, off.y, off.z)
			mi.rotation_degrees = Vector3(0, 0, -f[2] * side)
			mi.material_override = mat
			w.add_child(mi)
	return w


func _gear(deck: DeckDef, torso_s: Vector3) -> Node3D:
	var gear := Node3D.new()
	gear.name = "Gear"
	var plates := mini(deck.armor, MAX_PLATES)
	if plates > 0:
		var pn := Node3D.new()
		pn.name = "Plates"
		var accent := _material(&"accent", &"chrome")
		for k in plates:
			var p := MeshInstance3D.new()
			p.mesh = _mesh(&"box")
			# Alternate left and right, working down the chest.
			var side := 1.0 if k % 2 == 0 else -1.0
			var row := k / 2
			p.position = Vector3(side * 0.16 * torso_s.x, 0.3 - row * 0.18, -0.2 * torso_s.z)
			p.scale = Vector3(0.2, 0.12, 0.04)
			p.rotation_degrees.y = side * 12.0
			p.material_override = accent
			pn.add_child(p)
		gear.add_child(pn)
	if deck.mask > 0:
		var sh := MeshInstance3D.new()
		sh.name = "MaskShimmer"
		sh.mesh = _mesh(&"capsule")
		sh.scale = Vector3(1.0, 1.05, 0.8)
		var g := _glass(_look.glow, _look.glow_strength * 0.2)
		g.albedo_color.a = 0.06
		sh.material_override = g
		gear.add_child(sh)
	if deck.hot:
		var fl := Node3D.new()
		fl.name = "HotFlicker"
		fl.set_script(FLICKER_SCRIPT)
		# A few thin bands of static across the body, shown in brief bursts.
		var st := Node3D.new()
		st.name = "Static"
		st.visible = false
		var sm := _standard(Color(1.0, 0.3, 0.45), 2.5, 0.45)
		sm.cull_mode = BaseMaterial3D.CULL_DISABLED
		for band in [[0.55, 0.06], [0.05, -0.08], [-0.45, 0.04]]:
			var bar := MeshInstance3D.new()
			bar.mesh = _mesh(&"box")
			bar.position = Vector3(band[1], band[0], 0)
			bar.scale = Vector3(1.0, 0.05, 0.7)
			bar.material_override = sm
			st.add_child(bar)
		fl.add_child(st)
		gear.add_child(fl)
	return gear


## Gives auto-named nodes stable names (Piece0, Piece1, ...) so builds compare equal.
static func _name_unnamed(n: Node) -> void:
	var i := 0
	for c in n.get_children():
		if String(c.name).begins_with("@"):
			c.name = "Piece%d" % i
		i += 1
		_name_unnamed(c)
