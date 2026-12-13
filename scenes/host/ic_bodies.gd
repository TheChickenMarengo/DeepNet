class_name ICBodies
extends RefCounted
## The IC's bodies. Three forms, one per family, each dressed by the host's
## theme (palette and a motif of its own):
##   Watcher, "the Seer": a floating eye in a slowly turning cage of curved
##     ribs, a rune halo behind it and a curtain of tendrils beneath.
##   Shredder, "the Reaper": a low segmented blade-centipede on sickle legs,
##     mandibles that open and close, and a scorpion tail ending in a blade.
##   Neuroburn, "the Wraith": a towering hooded shape with a void for a face
##     and a burning core in it, a crown of thorns before a great sigil,
##     long clawed arms and a train of light along the floor.
## Smooth shapes come from ICMeshes; surfaces from the IC skin, energy and
## sigil shaders (glassy armour with crawling veins, flowing light, runes).
## Parts move via ICAvatar's motion lists (spin, wave, track, glitch).

const SKIN := preload("res://shaders/ic_skin.gdshader")
const ENERGY := preload("res://shaders/ic_energy.gdshader")
const SIGIL := preload("res://shaders/ic_sigil.gdshader")
## How big each family stands next to a persona (about 1.8 m).
const SIZE := {&"watcher": 1.3, &"shredder": 1.25, &"neuroburn": 1.2}
## Per theme: [armour, edge light, veins, energy, metal, rough].
const PALETTES := {
	&"cathedral": [Color(0.035, 0.025, 0.02), Color(1.0, 0.72, 0.28), Color(1.0, 0.18, 0.2), Color(1.0, 0.62, 0.25), 0.85, 0.18],
	&"clinic": [Color(0.78, 0.8, 0.82), Color(0.55, 0.95, 1.0), Color(1.0, 0.25, 0.55), Color(0.6, 0.95, 1.0), 0.1, 0.12],
	&"junkyard": [Color(0.07, 0.035, 0.02), Color(1.0, 0.45, 0.12), Color(1.0, 0.8, 0.2), Color(1.0, 0.55, 0.15), 0.6, 0.45],
	&"default": [Color(0.02, 0.025, 0.035), Color(0.3, 0.95, 1.0), Color(1.0, 0.2, 0.3), Color(0.35, 0.9, 1.0), 0.75, 0.2],
}

var av: ICAvatar
var theme: StringName
var web := false
var root: Node3D
var armour: Color
var edge: Color
var veins: Color
var light: Color
var metal := 0.7
var rough := 0.2
var _seed := 0.0


static func build(p_av: ICAvatar, p_theme: StringName, id: StringName) -> void:
	var b := ICBodies.new()
	b.av = p_av
	b.theme = p_theme if PALETTES.has(p_theme) else &"default"
	b.web = OS.has_feature("web")
	var pal: Array = PALETTES[b.theme]
	b.armour = pal[0]
	b.edge = pal[1]
	b.veins = pal[2]
	b.light = pal[3]
	b.metal = pal[4]
	b.rough = pal[5]
	# The avatar's own colours drive sparks, glyphs and the search cone.
	p_av.color = b.edge
	p_av.accent = b.veins
	b.root = Node3D.new()
	b.root.name = "Body"
	b.root.scale = Vector3.ONE * float(SIZE.get(id, 1.2))
	p_av.look.add_child(b.root)
	match id:
		&"watcher": b.seer()
		&"shredder": b.reaper()
		_: b.wraith()


# --- materials ------------------------------------------------------------------------

func next_seed() -> float:
	_seed += 1.37
	return _seed


func skin(vein_amount := 0.6, breathe := 0.0, sway := 0.0, rim_energy := 2.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SKIN
	m.set_shader_parameter("body", armour)
	m.set_shader_parameter("rim", edge)
	m.set_shader_parameter("vein", veins)
	m.set_shader_parameter("vein_amount", vein_amount)
	m.set_shader_parameter("breathe", breathe)
	m.set_shader_parameter("sway", sway)
	m.set_shader_parameter("rim_energy", rim_energy)
	m.set_shader_parameter("metal", metal)
	m.set_shader_parameter("rough", rough)
	m.set_shader_parameter("seed", next_seed())
	av.register_shader(m)
	return m


func energy(c: Color, e := 2.0, sway := 0.0, flow := 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = ENERGY
	m.set_shader_parameter("color", c)
	m.set_shader_parameter("energy", e)
	m.set_shader_parameter("sway", sway)
	m.set_shader_parameter("flow", flow)
	m.set_shader_parameter("seed", next_seed())
	av.register_shader(m)
	return m


func sigil(c: Color, e := 2.0, spin := 0.25, spokes := 12.0, points := 7.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SIGIL
	m.set_shader_parameter("color", c)
	m.set_shader_parameter("energy", e)
	m.set_shader_parameter("spin", spin)
	m.set_shader_parameter("spokes", spokes)
	m.set_shader_parameter("points", points)
	m.set_shader_parameter("seed", next_seed())
	av.register_shader(m)
	return m


func hot(c: Color, e := 6.0) -> StandardMaterial3D:
	return av._glow(c, e)


# --- parts ----------------------------------------------------------------------------

func node(parent: Node3D, pos := Vector3.ZERO, rot := Vector3.ZERO) -> Node3D:
	var nd := Node3D.new()
	nd.position = pos
	nd.rotation_degrees = rot
	parent.add_child(nd)
	return nd


func part(parent: Node3D, m: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, scale := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	mi.scale = scale
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## A rune circle on a flat disc, facing +Z unless turned.
func rune(parent: Node3D, pos: Vector3, size: float, c: Color, e := 2.0, spin := 0.25, rot := Vector3.ZERO) -> MeshInstance3D:
	var spokes := 8.0 + float(int(_seed * 7.0) % 3) * 4.0
	var points := 5.0 + float(int(_seed * 3.0) % 3)
	return part(parent, ICMeshes.quad(size), sigil(c, e, spin, spokes, points), pos, rot)


## An eye: a glassy ball, a rune iris and a burning pupil. Turns to face you.
func eye(parent: Node3D, pos: Vector3, r: float, rot := Vector3.ZERO) -> Node3D:
	var e := node(parent, pos, rot)
	part(e, ICMeshes.sphere(r, 20), skin(0.15, 0.0, 0.0, 3.0))
	part(e, ICMeshes.quad(r * 1.7), sigil(veins, 3.0, 1.2, 16.0, 6.0), Vector3(0, 0, r * 0.93))
	part(e, ICMeshes.sphere(r * 0.22, 10), hot(veins.lerp(Color.WHITE, 0.5), 8.0), Vector3(0, 0, r * 0.97))
	av.track(e)
	return e


func aura(pos: Vector3, c: Color, amount := 24, spread := 1.0, up := 0.6, size := 0.05) -> void:
	if web:
		amount = amount / 3
	var p := CPUParticles3D.new()
	p.amount = maxi(4, amount)
	p.lifetime = 1.8
	p.position = pos
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = spread
	p.direction = Vector3.UP
	p.spread = 40.0
	p.gravity = Vector3(0, up, 0)
	p.initial_velocity_min = 0.05
	p.initial_velocity_max = 0.4
	p.mesh = ICMeshes.quad(size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = c
	p.material_override = m
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = fade
	root.add_child(p)


## Fewer of everything on the web build.
func n(count: int) -> int:
	return maxi(2, count / 2) if web else count


# --- the Seer (Watcher) -----------------------------------------------------------------

func seer() -> void:
	var core := node(root, Vector3(0, 1.0, 0))
	av.wave(core, Vector3(1, 0, 0.3).normalized(), 0.08, 0.7)
	# The great eye, half sunk in a lumpy, breathing body.
	part(core, ICMeshes.sphere(0.42, 28), skin(0.9, 0.09, 0.0, 2.5), Vector3(0, 0, -0.12), Vector3.ZERO, Vector3(1.0, 1.05, 0.95))
	eye(core, Vector3(0, 0.02, 0.12), 0.3)
	# A cage of curved ribs, slowly turning the other way to the halo.
	var cage := node(core)
	av.spin(cage, Vector3.UP, -0.35)
	var ribs := n(9)
	for k in ribs:
		# Each rib curls from above the eye, out and round, to a hook beneath.
		var rib := node(cage, Vector3.ZERO, Vector3(0, 360.0 * k / ribs, 0))
		part(rib, ICMeshes.arc_tube(0.72, deg_to_rad(80), deg_to_rad(-95), 0.05, 0.012, 6, 22), skin(0.35, 0.0, 0.0, 1.1))
		part(rib, ICMeshes.tube(0.25, 0.02, 0.0, 0.08, 4, 5), skin(0.2, 0.0, 0.0, 4.0), Vector3(-0.06, -0.72, 0), Vector3(0, 0, -30))
	# Smaller eyes orbiting it.
	var sats := node(core)
	av.spin(sats, Vector3(0.2, 1, 0).normalized(), 0.8)
	for k in n(5):
		var a := TAU * k / 5.0
		eye(sats, Vector3(cos(a) * 1.05, sin(a * 2.0) * 0.25, sin(a) * 1.05), 0.07)
	# The halo behind: two rune circles turning against each other.
	rune(core, Vector3(0, 0.1, -0.55), 3.0, edge, 1.6, 0.15)
	rune(core, Vector3(0, 0.1, -0.6), 2.1, veins, 1.2, -0.4)
	# A curtain of tendrils below, rippling.
	for k in n(14):
		var a := TAU * k / 14.0
		var len := 1.3 + fmod(k * 0.37, 1.0) * 1.3
		var mat: Material = energy(light, 2.2, 0.35, 1.2) if k % 2 == 0 else skin(0.3, 0.0, 0.35, 2.0)
		part(core, ICMeshes.tube(len, 0.035, 0.004, 0.0, 6, 16), mat, Vector3(cos(a) * 0.3, -0.25, sin(a) * 0.3 - 0.1))
	match theme:
		&"cathedral":
			# Wings of light blades fanning out behind.
			for s in [-1.0, 1.0]:
				for k in n(6):
					var w := part(core, ICMeshes.tube(1.2 + k * 0.18, 0.05, 0.0, 0.25, 4, 8), energy(edge, 2.4, 0.08, 0.5),
						Vector3(s * 0.35, 0.2, -0.35), Vector3(0, 0, s * (60 + k * 16)))
					av.wave(w, Vector3(0, 0, 1), 0.06, 1.4, k * 0.5)
		&"clinic":
			# Lens rings stacked in front of the eye, turning like a focus.
			for k in 3:
				var lens := part(core, ICMeshes.quad(0.9 - k * 0.18), sigil(light, 1.6, 0.8 * (1 - 2 * (k % 2)), 24.0, 6.0), Vector3(0, 0.02, 0.5 + k * 0.16))
				lens.name = "Lens%d" % k
		&"junkyard":
			# Torn cables and a smoke trail.
			for k in n(5):
				part(core, ICMeshes.tube(1.0 + k * 0.2, 0.03, 0.02, 0.2, 6, 12), skin(0.6, 0.0, 0.5, 1.2), Vector3(-0.35 + k * 0.17, 0.3, -0.35), Vector3(150, 0, 0))
			aura(Vector3(0, 1.4, -0.3), Color(0.3, 0.27, 0.25), 20, 0.3, 1.2, 0.18)
	aura(Vector3(0, 1.0, 0), light, 30, 1.0, 0.2, 0.04)


# --- the Reaper (Shredder) --------------------------------------------------------------

func reaper() -> void:
	var body := node(root, Vector3(0, 0.62, 0))
	# The head, facing +X: a long skull, three eyes, mandibles that snap.
	var head := node(body, Vector3(0.75, 0.05, 0))
	av.wave(head, Vector3(0, 1, 0), 0.12, 2.2)
	var skull := PackedVector2Array([Vector2(0.0, -0.45), Vector2(0.12, -0.36), Vector2(0.2, -0.15), Vector2(0.22, 0.1), Vector2(0.17, 0.3), Vector2(0.0, 0.42)])
	part(head, ICMeshes.lathe(skull, 14), skin(0.7, 0.02, 0.0, 2.6), Vector3(0.15, 0, 0), Vector3(0, 0, -90), Vector3(1, 1, 0.8))
	for k in 3:
		eye(head, Vector3(0.3, 0.12, -0.11 + k * 0.11), 0.05, Vector3(0, 90, 0))
	for s in [-1.0, 1.0]:
		var jaw := node(head, Vector3(0.42, -0.06, s * 0.1))
		part(jaw, ICMeshes.sickle(0.5, 2.2, 0.13, 0.035), skin(0.3, 0.0, 0.0, 4.0), Vector3(0.18, 0, s * 0.12), Vector3(90, 0, s * -40))
		av.wave(jaw, Vector3(0, 1, 0), 0.35, 4.0, 0.0 if s > 0 else PI, Vector3(0, s * 0.3, 0))
	# The segmented carapace, tapering back, each segment slithering.
	var cur := body
	var segs := n(7)
	var shell := PackedVector2Array([Vector2(0.0, -0.18), Vector2(0.2, -0.14), Vector2(0.28, 0.0), Vector2(0.24, 0.12), Vector2(0.12, 0.2), Vector2(0.0, 0.22)])
	for k in segs:
		var seg := node(cur, Vector3(-0.32 if k > 0 else 0.3, 0, 0))
		av.wave(seg, Vector3.UP, 0.16, 3.0, k * 0.7)
		var sz := 1.0 - k * 0.09
		part(seg, ICMeshes.lathe(shell, 14), skin(0.8, 0.02, 0.0, 2.2), Vector3.ZERO, Vector3(0, 0, 90), Vector3(sz * 1.15, sz * 1.5, sz))
		part(seg, ICMeshes.tube(0.36 * sz, 0.03, 0.005, 0.0, 4, 6), energy(light, 2.0), Vector3(0, 0.27 * sz, 0), Vector3(180, 0, -20))
		# A pair of sickle legs per segment.
		for s in [-1.0, 1.0]:
			# Spider legs: up and out to a knee, then a long blade down to the floor.
			var hip := node(seg, Vector3(0, 0.0, s * 0.22 * sz))
			av.wave(hip, Vector3(0, 1, 0), 0.3, 7.0, k * 1.3 + (PI if s > 0 else 0.0))
			var upper := node(hip, Vector3.ZERO, Vector3(s * -125, 0, 0))
			part(upper, ICMeshes.tube(0.55 * sz, 0.04, 0.03, 0.0, 6, 6), skin(0.4, 0.0, 0.0, 2.8))
			var knee := node(upper, Vector3(0, -0.55 * sz, 0), Vector3(s * 150, 0, 0))
			part(knee, ICMeshes.sphere(0.045, 8), hot(veins, 3.0))
			part(knee, ICMeshes.tube(0.95 * sz, 0.03, 0.002, 0.12, 6, 10), skin(0.3, 0.0, 0.0, 3.5))
		# Side blades on the front segments.
		if k < 3:
			for s in [-1.0, 1.0]:
				part(seg, ICMeshes.sickle(0.45, 1.6, 0.12, 0.02), energy(edge, 2.6, 0.0, 2.0), Vector3(0, 0.08, s * 0.3), Vector3(s * 70, 0, 0))
		cur = seg
	# The tail: rising in an arch over the back, a great blade at the end.
	# It rises from the rear (tilted back), then curls forward over the body.
	var t := node(cur, Vector3(-0.2, 0.1, 0), Vector3(0, 0, 25))
	for k in 8:
		var tk := node(t, Vector3.ZERO if k == 0 else Vector3(0, 0.3, 0), Vector3(0, 0, 0 if k == 0 else -22))
		av.wave(tk, Vector3(0, 0, 1), 0.07, 2.0, k * 0.5)
		var r0 := 0.12 - k * 0.01
		part(tk, ICMeshes.tube(0.32, r0, r0 - 0.01, 0.0, 10, 3), skin(0.7, 0.0, 0.0, 2.4), Vector3(0, 0.31, 0), Vector3(180, 0, 0))
		part(tk, ICMeshes.tube(0.14, 0.02, 0.0, 0.0, 4, 3), skin(0.2, 0.0, 0.0, 4.0), Vector3(-r0, 0.15, 0), Vector3(0, 0, -100))
		t = tk
	var stinger := node(t, Vector3(0, 0.3, 0))
	match theme:
		&"clinic":
			# A bone-saw spins at the tip.
			var saw := node(stinger)
			part(saw, ICMeshes.quad(0.8), sigil(light, 2.6, 0.0, 32.0, 8.0))
			av.spin(saw, Vector3(0, 0, 1), 12.0)
		&"junkyard":
			part(stinger, ICMeshes.sickle(0.5, 2.4, 0.16, 0.04), energy(edge, 3.0, 0.0, 2.0), Vector3(0.1, 0.1, 0), Vector3(0, 0, 120))
			aura(Vector3(-1.0, 0.6, 0), Color(0.3, 0.27, 0.25), 24, 0.2, 1.6, 0.16)
		_:
			part(stinger, ICMeshes.sickle(0.55, 2.2, 0.18, 0.04), energy(edge, 3.0, 0.0, 2.0), Vector3(0.12, 0.1, 0), Vector3(0, 0, 120))
	if theme == &"cathedral":
		rune(body, Vector3(-0.3, 0.55, 0), 1.0, edge, 1.6, 0.6, Vector3(-90, 0, 0))
	aura(Vector3(0, 0.2, 0), veins, 20, 0.8, -0.3, 0.03)


# --- the Wraith (Neuroburn) -------------------------------------------------------------

func wraith() -> void:
	var w := node(root, Vector3(0, -0.6, 0))
	av.wave(w, Vector3(0, 0, 1), 0.03, 0.6)
	# The robe: a hooded, flaring shape that breathes.
	# The robe: a flared hem, a narrow waist, broad shoulders.
	var robe := PackedVector2Array([Vector2(0.0, 0.25), Vector2(1.0, 0.25), Vector2(0.7, 0.7), Vector2(0.44, 1.3), Vector2(0.5, 1.8),
		Vector2(0.72, 2.12), Vector2(0.6, 2.3), Vector2(0.25, 2.42), Vector2(0.0, 2.45)])
	part(w, ICMeshes.lathe(robe, 22), skin(0.9, 0.06, 0.0, 2.2), Vector3.ZERO, Vector3.ZERO, Vector3(1, 1, 0.7))
	var shell := part(w, ICMeshes.lathe(robe, 14), energy(veins, 0.7, 0.0, 0.6), Vector3(0, 0.02, 0), Vector3.ZERO, Vector3(1.08, 1.02, 0.78))
	av.glitch(shell)
	# A ragged hem: torn strips hanging from the skirt to the floor.
	for k in n(18):
		var a := TAU * k / 18.0
		var len := 0.25 + fmod(k * 0.61, 1.0) * 0.35
		part(w, ICMeshes.tube(len, 0.07, 0.005, 0.05, 5, 6), skin(0.5, 0.0, 0.12, 2.0), Vector3(cos(a) * 0.92, 0.3, sin(a) * 0.64), Vector3(0, -rad_to_deg(a), 0))
	# Pauldrons: curved horns rising off each shoulder.
	for s in [-1.0, 1.0]:
		var p := node(w, Vector3(s * 0.62, 2.12, 0), Vector3(0, 90 if s > 0 else -90, 0))
		for k in 3:
			part(p, ICMeshes.arc_tube(0.35 + k * 0.12, deg_to_rad(-20), deg_to_rad(100), 0.06, 0.0, 6, 14), skin(0.4, 0.0, 0.0, 3.0),
				Vector3(0, 0, -0.12 + k * 0.12), Vector3.ZERO)
	# The hood: tall, pointed, drooping forward over the face.
	var hood := node(w, Vector3(0, 2.25, -0.05), Vector3(22, 0, 0))
	var hood_shape := PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.44, 0.02), Vector2(0.46, 0.35), Vector2(0.36, 0.75), Vector2(0.18, 1.1), Vector2(0.0, 1.35)])
	part(hood, ICMeshes.lathe(hood_shape, 18), skin(0.6, 0.03, 0.0, 2.6), Vector3.ZERO, Vector3.ZERO, Vector3(1, 1, 1.15))
	# The face: a deep void, a burning core in it, a slit of light.
	var face := node(w, Vector3(0, 2.52, 0.5))
	part(face, ICMeshes.sphere(0.3, 18), ICAvatar._matte(Color(0, 0, 0), 1.0, 0.0), Vector3(0, 0, -0.02), Vector3.ZERO, Vector3(1, 1.35, 0.45))
	var core := part(face, ICMeshes.sphere(0.09, 12), hot(veins.lerp(Color.WHITE, 0.3), 9.0), Vector3(0, 0.02, 0.06))
	av.pulse(core.material_override as StandardMaterial3D, 9.0, 4.0, 3.0)
	part(face, ICMeshes.tube(0.4, 0.012, 0.012, 0.0, 4, 2), energy(veins, 4.0), Vector3(0, 0.22, 0.1))
	for s2 in [-1.0, 1.0]:
		part(face, ICMeshes.sphere(0.035, 8), hot(Color(1.0, 0.95, 0.85), 10.0), Vector3(s2 * 0.09, 0.1, 0.1), Vector3.ZERO, Vector3(1.6, 0.6, 1))
	av.track(face)
	# A crown of thorns before a great turning sigil.
	var crown := node(w, Vector3(0, 3.05, -0.25))
	for k in n(11):
		var a := -75.0 + 150.0 * k / 10.0
		var len := 0.6 + 0.5 * (1.0 - absf(a) / 75.0)
		part(crown, ICMeshes.tube(len, 0.035, 0.0, 0.1, 5, 6), skin(0.5, 0.0, 0.0, 3.5), Vector3.ZERO, Vector3(-15, 0, 180 + a))
	rune(w, Vector3(0, 2.8, -0.6), 3.8, edge, 1.5, 0.12)
	rune(w, Vector3(0, 2.8, -0.65), 2.5, veins, 1.2, -0.3)
	# Long arms from the shoulders, swaying, ending in claws.
	for k in n(6):
		var s := -1.0 if k % 2 == 0 else 1.0
		var row := k / 2
		var sh := node(w, Vector3(s * 0.62, 2.05 - row * 0.32, 0.1), Vector3(-20, 0, s * (35 + row * 20)))
		av.wave(sh, Vector3(1, 0, 0.4 * s).normalized(), 0.18, 0.8, k * 0.9)
		var len := 1.6 - row * 0.2
		part(sh, ICMeshes.tube(len, 0.06, 0.03, 0.0, 8, 14), skin(0.5, 0.0, 0.18, 2.4))
		var hand := node(sh, Vector3(0, -len, 0))
		for c in 4:
			part(hand, ICMeshes.tube(0.55, 0.03, 0.0, 0.22, 5, 10), skin(0.2, 0.0, 0.0, 4.0), Vector3.ZERO, Vector3((c - 1.5) * 18, c * 8, 0))
	# A train of light along the floor, and a rune circle under it.
	for k in n(12):
		var a := PI * 0.6 + PI * 0.8 * k / 11.0
		part(w, ICMeshes.tube(1.4, 0.03, 0.002, 0.0, 5, 12), energy(light, 2.0, 0.4, 0.8),
			Vector3(cos(a) * 0.8, 0.05, sin(a) * 0.8 - 0.1), Vector3(-85, rad_to_deg(-a) + 90, 0))
	rune(w, Vector3(0, 0.03, 0), 4.0, veins, 1.0, 0.1, Vector3(-90, 0, 0))
	# Shards orbiting it.
	var shards := node(w, Vector3(0, 1.8, 0))
	av.spin(shards, Vector3.UP, 0.4)
	for k in n(8):
		var a := TAU * k / 8.0
		part(shards, ICMeshes.sickle(0.25, 1.4, 0.08, 0.02), energy(edge, 2.4), Vector3(cos(a) * 1.5, sin(a * 3.0) * 0.3, sin(a) * 1.5), Vector3(0, -rad_to_deg(a), 90))
	match theme:
		&"junkyard":
			aura(Vector3(0, 3.2, 0), Color(0.3, 0.27, 0.25), 30, 0.3, 1.5, 0.2)
			aura(Vector3(0, 2.6, 0.3), Color(1.0, 0.6, 0.2), 20, 0.15, 1.0, 0.04)
		&"clinic":
			# Extra instruments: thin arms with lit tips fanning from the back.
			for k in n(6):
				var sh := node(w, Vector3(0, 2.3, -0.3), Vector3(-60, 0, -75 + k * 30))
				av.wave(sh, Vector3(1, 0, 0), 0.12, 1.2, k)
				part(sh, ICMeshes.tube(1.2, 0.025, 0.015, 0.2, 6, 10), skin(0.2, 0.0, 0.1, 2.0))
				part(sh, ICMeshes.sphere(0.04, 8), hot(light, 6.0), Vector3(0.2, -1.2, 0))
	aura(Vector3(0, 1.6, 0), veins, 36, 1.0, 0.7, 0.04)
