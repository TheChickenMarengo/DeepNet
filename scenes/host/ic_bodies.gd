class_name ICBodies
extends RefCounted
## The IC's bodies: one design per host theme and family, built from many
## small parts that move on their own (see ICAvatar's motion lists):
## spinning blades and halos, chains and cables that wave like tentacles,
## orbiting satellites, pulsing cores, glitching shells and particle auras.
## Each family keeps a silhouette you can read at a glance:
##   Watchers: floating sentries covered in eyes and scanners.
##   Shredders: low, fast, all blades.
##   Neuroburn: tall, wrong, with a burning core and too many limbs.

var av: ICAvatar
var web := false
var color: Color
var accent: Color
var body: StandardMaterial3D
var dark: StandardMaterial3D
var metal: StandardMaterial3D
var eye: StandardMaterial3D
var hot: StandardMaterial3D
var root: Node3D
## How big each family stands next to a persona (about 1.8 m).
const SIZE := {&"watcher": 1.35, &"shredder": 1.3, &"neuroburn": 1.25}


static func build(p_av: ICAvatar, theme: StringName, id: StringName) -> void:
	var b := ICBodies.new()
	b.av = p_av
	b.web = OS.has_feature("web")
	b.color = p_av.color
	b.accent = p_av.accent
	b.body = ICAvatar._matte(b.color, 0.35, 0.65 if theme != &"clinic" else 0.1)
	b.dark = ICAvatar._matte(Color(0.05, 0.045, 0.055), 0.6, 0.5)
	b.metal = ICAvatar._matte(Color(0.55, 0.57, 0.6), 0.25, 0.9)
	b.eye = p_av._glow(b.accent, 4.0)
	b.hot = p_av._glow(b.accent.lerp(Color.WHITE, 0.35), 6.0)
	b.root = Node3D.new()
	b.root.name = "Body"
	b.root.scale = Vector3.ONE * float(SIZE.get(id, 1.2))
	p_av.look.add_child(b.root)
	var key := "%s_%s" % [theme, id]
	if b.has_method(key):
		b.call(key)
	else:
		b.call("default_%s" % (id if id in [&"watcher", &"shredder"] else &"neuroburn"))


# --- parts --------------------------------------------------------------------------

func part(parent: Node3D, m: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, scale := Vector3.ONE) -> MeshInstance3D:
	var mi := av._part(parent, m, mat, pos, rot)
	mi.scale = scale
	return mi


func node(parent: Node3D, pos := Vector3.ZERO, rot := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees = rot
	parent.add_child(n)
	return n


func box(x: float, y: float, z: float) -> BoxMesh:
	return av._box(x, y, z)


func ball(r: float) -> SphereMesh:
	return av._sphere(r)


func cyl(top: float, bottom: float, h: float, sides := 10) -> CylinderMesh:
	return av._cyl(top, bottom, h, sides)


func cone(r: float, h: float, sides := 6) -> CylinderMesh:
	return av._cyl(0.0, r, h, sides)


func ring(inner: float, outer: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = 24
	t.ring_segments = 8
	return t


func glow(c: Color, e: float) -> StandardMaterial3D:
	return av._glow(c, e)


## A chain of `segs` segments hanging from `pos` (pointing down its local -Y,
## tilted by `rot`), each joint waving a little more than the last: cables,
## chains, tentacles, surgical arms. Returns the tip joint.
func tentacle(parent: Node3D, pos: Vector3, rot: Vector3, segs: int, seg_len: float, r0: float, r1: float,
		mat: Material, amp := 0.35, freq := 1.6, tip: Material = null, tip_size := 0.0, joint: Material = null) -> Node3D:
	if web:
		segs = maxi(2, segs / 2)
		seg_len *= 1.6
	var cur := node(parent, pos, rot)
	var seed := float(absi(hash(pos)) % 100) * 0.13
	av.wave(cur, Vector3(1, 0, 0.6).normalized(), amp * 0.4, freq, seed)
	for i in segs:
		var f := float(i) / maxf(1.0, segs - 1.0)
		var r := lerpf(r0, r1, f)
		part(cur, cyl(r * 0.85, r, seg_len, 6), mat, Vector3(0, -seg_len * 0.5, 0))
		var nxt := node(cur, Vector3(0, -seg_len, 0))
		if joint and i < segs - 1:
			part(nxt, ball(r * 1.7), joint)
		av.wave(nxt, Vector3(1, 0, 0.4 * (1 if i % 2 == 0 else -1)).normalized(), amp * (0.5 + f), freq, seed + i * 0.7)
		cur = nxt
	if tip:
		part(cur, ball(tip_size if tip_size > 0.0 else r1 * 2.0), tip)
	return cur


## `count` copies of a mesh in a ring that spins (wings, vanes, satellites).
func orbit(parent: Node3D, pos: Vector3, radius: float, count: int, m: Mesh, mat: Material, speed: float,
		axis := Vector3.UP, tilt := Vector3.ZERO, face_out := true) -> Node3D:
	var holder := node(parent, pos, tilt)
	for k in count:
		var a := TAU * k / count
		var at := Vector3(cos(a) * radius, 0, sin(a) * radius)
		var mi := part(holder, m, mat, at)
		if face_out:
			mi.rotation.y = -a
	av.spin(holder, axis, speed)
	return holder


## Floating motes, embers or code bits around the body.
func aura(pos: Vector3, c: Color, amount := 24, spread := 1.0, up := 0.6, size := 0.05) -> void:
	if web:
		amount = amount / 3
	var p := CPUParticles3D.new()
	p.amount = maxi(4, amount)
	p.lifetime = 1.6
	p.position = pos
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = spread
	p.direction = Vector3.UP
	p.spread = 30.0
	p.gravity = Vector3(0, up, 0)
	p.initial_velocity_min = 0.1
	p.initial_velocity_max = 0.5
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	p.mesh = q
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


## A see-through copy of a shape that jitters and blinks: the IC glitching.
func glitch_shell(parent: Node3D, m: Mesh, pos: Vector3, c: Color, rot := Vector3.ZERO, scale := Vector3.ONE) -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(c.r, c.g, c.b, 0.35)
	var mi := part(parent, m, mat, pos, rot, scale * 1.06)
	av.glitch(mi)


## An eye: a dark socket, a glowing iris and a hot pupil that tracks you.
func eyeball(parent: Node3D, pos: Vector3, r: float, rot := Vector3.ZERO) -> Node3D:
	var e := node(parent, pos, rot)
	part(e, ball(r), dark)
	part(e, cyl(r * 0.75, r * 0.75, r * 0.12, 16), eye, Vector3(0, 0, r * 0.9), Vector3(90, 0, 0))
	part(e, ball(r * 0.28), hot, Vector3(0, 0, r * 0.98))
	av.track(e)
	return e


func spikes(parent: Node3D, center: Vector3, r: float, count: int, length: float, mat: Material) -> void:
	for k in count:
		# Fibonacci sphere: spikes spread evenly all over.
		var y := 1.0 - 2.0 * (k + 0.5) / count
		var rr := sqrt(1.0 - y * y)
		var a := k * 2.39996
		var d := Vector3(cos(a) * rr, y, sin(a) * rr)
		var sp := part(parent, cone(length * 0.18, length, 5), mat, center + d * (r + length * 0.4))
		sp.look_at_from_position(sp.position, center + d * 10.0, Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT)
		sp.rotate_object_local(Vector3.RIGHT, -PI * 0.5)


# --- cathedral: gilded, holy-corporate, all halos and reliquaries --------------------

func cathedral_watcher() -> void:
	# A floating gilded head with one great eye, three halos on three axes,
	# a fan of blade-wings and censers swinging on chains beneath.
	var head := node(root, Vector3(0, 0.9, 0))
	part(head, ball(0.38), body, Vector3.ZERO, Vector3.ZERO, Vector3(1, 1.2, 0.9))
	part(head, cone(0.3, 0.5, 8), body, Vector3(0, 0.55, 0))
	eyeball(head, Vector3(0, 0.02, 0.26), 0.2)
	for k in 3:
		var h := orbit(head, Vector3.ZERO, 0.0, 1, ring(0.6 + k * 0.14, 0.66 + k * 0.14), glow(color, 3.0 + k), 0.6 + k * 0.5,
			[Vector3.UP, Vector3.RIGHT, Vector3(0, 0, 1)][k], Vector3(70 * k, 30 * k, 0), false)
		h.name = "Halo%d" % k
	var wings := node(head, Vector3(0, 0, -0.2))
	for s in [-1.0, 1.0]:
		for k in 5:
			var w := part(wings, box(0.04, 0.9 - k * 0.1, 0.12), glow(color.lerp(accent, k * 0.1), 1.5),
				Vector3(s * (0.4 + k * 0.17), 0.1 + k * 0.08, 0), Vector3(0, 0, s * (-30 - k * 15)))
			av.wave(w, Vector3(0, 0, 1), 0.12, 2.0, k * 0.4 + (0.0 if s > 0 else PI))
	for k in 3:
		var a := TAU * k / 3.0
		tentacle(root, Vector3(cos(a) * 0.3, 0.45, sin(a) * 0.3), Vector3(0, 0, 0), 5, 0.18, 0.025, 0.02, metal, 0.4, 1.3,
			glow(accent, 3.0), 0.09)
	aura(Vector3(0, 0.9, 0), color, 30, 0.9, 0.3)


func cathedral_shredder() -> void:
	# A spiked censer swinging on a long chain, a burning core showing through
	# its slits, and a ring of razor vanes whipping round it.
	var chain_top := node(root, Vector3(0, 2.6, 0))
	var swing := node(chain_top)
	av.wave(swing, Vector3(1, 0, 0), 0.35, 1.4, 0.0)
	for k in 8:
		part(swing, ring(0.05, 0.08), glow(color, 2.0) if k % 2 == 0 else metal, Vector3(0, -0.15 - k * 0.2, 0), Vector3(90, 90 * (k % 2), 0))
	var censer := node(swing, Vector3(0, -2.4, 0))
	part(censer, ball(0.5), body, Vector3.ZERO, Vector3.ZERO, Vector3(1, 0.85, 1))
	for k in 6:
		part(censer, box(0.06, 0.5, 0.04), hot, Vector3(cos(k * PI / 3) * 0.47, 0, sin(k * PI / 3) * 0.47), Vector3(0, -k * 60, 0))
	part(censer, ball(0.36), hot)
	spikes(censer, Vector3.ZERO, 0.45, 18, 0.32, body)
	var vanes := orbit(censer, Vector3.ZERO, 0.95, 6, box(0.5, 0.03, 0.12), glow(accent, 3.0), 5.0)
	vanes.name = "Vanes"
	orbit(censer, Vector3.ZERO, 1.3, 10, box(0.18, 0.02, 0.05), glow(color, 2.0), -3.0, Vector3.UP, Vector3(15, 0, 0))
	aura(Vector3(0, 0.2, 0), Color(1.0, 0.35, 0.15), 40, 0.5, 1.4, 0.09)


func cathedral_neuroburn() -> void:
	# The Confessor: a tall reliquary whose doors keep opening on a burning,
	# turning sigil; red light-chains coil out of its crown, and glyph plates
	# orbit it like pages.
	part(root, box(1.1, 2.8, 0.8), dark, Vector3(0, 0.8, -0.05))
	for s in [-1.0, 1.0]:
		var hinge := node(root, Vector3(s * 0.55, 0.8, 0.5))
		part(hinge, box(0.55, 2.6, 0.06), body, Vector3(-s * 0.275, 0, 0))
		part(hinge, box(0.04, 2.4, 0.07), glow(color, 3.0), Vector3(-s * 0.5, 0, 0.01))
		av.wave(hinge, Vector3.UP, 0.55, 0.7, 0.0 if s > 0 else PI, Vector3(0, s * 0.6, 0))
	part(root, box(0.9, 2.4, 0.1), glow(accent.darkened(0.6), 1.2), Vector3(0, 0.8, 0.36))
	for k in 5:
		part(root, box(0.8, 0.03, 0.04), glow(color, 2.5), Vector3(0, -0.2 + k * 0.5, 0.42))
	var core := node(root, Vector3(0, 1.05, 0.46))
	part(core, box(0.6, 0.6, 0.04), eye, Vector3.ZERO, Vector3(0, 0, 45))
	part(core, ring(0.38, 0.45), hot, Vector3.ZERO, Vector3(90, 0, 0))
	av.spin(core, Vector3(0, 0, 1), 1.6)
	av.pulse(eye, 4.0, 2.5, 3.0)
	part(root, cone(0.7, 0.8, 4), body, Vector3(0, 2.6, 0), Vector3(0, 45, 0))
	for k in 7:
		var a := TAU * k / 7.0
		part(root, cone(0.05, 0.6, 4), glow(accent, 3.0), Vector3(cos(a) * 0.45, 3.0, sin(a) * 0.45), Vector3(cos(a) * 25, 0, -sin(a) * 25))
	for k in 6:
		var a := TAU * k / 6.0
		tentacle(root, Vector3(cos(a) * 0.35, 2.7, sin(a) * 0.35), Vector3(180 + cos(a) * 40, 0, sin(a) * 40), 7, 0.22, 0.05, 0.015,
			glow(accent, 3.5), 0.5, 1.1)
	orbit(root, Vector3(0, 1.4, 0), 1.6, 8, box(0.3, 0.42, 0.02), glow(color, 1.8), 0.4)
	glitch_shell(root, box(1.1, 2.8, 0.8), Vector3(0, 0.8, -0.05), accent)
	aura(Vector3(0, 1.2, 0), accent, 40, 1.2, 0.8)


# --- clinic: white, sterile, too many instruments ------------------------------------

func clinic_watcher() -> void:
	# A spider-cam: a white pod with a cluster of lenses, six jointed legs and
	# a scanner ring sweeping round it.
	var pod := node(root, Vector3(0, 0.75, 0))
	part(pod, ball(0.42), body, Vector3.ZERO, Vector3.ZERO, Vector3(1.2, 0.8, 1.2))
	part(pod, ball(0.3), dark, Vector3(0, 0.25, 0), Vector3.ZERO, Vector3(1, 0.5, 1))
	part(pod, cyl(0.02, 0.02, 0.5, 4), metal, Vector3(0.1, 0.5, 0))
	part(pod, ball(0.05), glow(accent, 5.0), Vector3(0.1, 0.76, 0))
	part(pod, cyl(0.5, 0.5, 0.06, 24), metal, Vector3(0, -0.05, 0))
	for k in 5:
		var a := (k - 2) * 0.35
		eyeball(pod, Vector3(sin(a) * 0.36, 0.08 + (0.1 if k % 2 == 0 else -0.06), cos(a) * 0.36), 0.08 + (0.05 if k == 2 else 0.0))
	for k in 6:
		var a := TAU * k / 6.0
		var hip := node(pod, Vector3(cos(a) * 0.45, 0, sin(a) * 0.45), Vector3(0, -rad_to_deg(a), 0))
		var upper := node(hip, Vector3.ZERO, Vector3(0, 0, -55))
		part(upper, cyl(0.035, 0.035, 0.6, 6), metal, Vector3(0, 0.3, 0))
		var knee := node(upper, Vector3(0, 0.6, 0), Vector3(0, 0, -107))
		part(knee, ball(0.06), glow(accent, 3.0))
		part(knee, cyl(0.03, 0.008, 1.3, 6), body, Vector3(0, 0.65, 0))
		av.wave(upper, Vector3(0, 0, 1), 0.2, 3.0, k * 1.1)
	var scan := orbit(pod, Vector3(0, 0.15, 0), 0.0, 1, ring(0.62, 0.66), glow(Color(0.3, 0.95, 1.0), 4.0), 2.0, Vector3(1, 0, 0), Vector3.ZERO, false)
	scan.name = "Scanner"
	aura(Vector3(0, 0.7, 0), Color(0.6, 0.95, 1.0), 16, 0.6, 0.2)


func clinic_shredder() -> void:
	# A gurney-hound: a stretcher running on six scuttling legs, two spinning
	# bone-saws for a mouth and IV lines whipping behind it.
	part(root, box(1.9, 0.12, 0.75), body, Vector3(0, 0.05, 0))
	part(root, box(1.7, 0.05, 0.65), dark, Vector3(0, 0.14, 0))
	for k in 3:
		for s in [-1.0, 1.0]:
			var hip := node(root, Vector3(-0.7 + k * 0.7, 0.0, s * 0.33))
			part(hip, cyl(0.03, 0.02, 0.85, 6), metal, Vector3(0, -0.42, s * 0.12), Vector3(s * -15, 0, 0))
			part(hip, ball(0.05), metal, Vector3(0, -0.86, s * 0.24))
			av.wave(hip, Vector3(0, 0, 1), 0.5, 6.0, k * 2.1 + (PI if s > 0 else 0.0))
	var head := node(root, Vector3(1.0, 0.1, 0))
	for s in [-1.0, 1.0]:
		var saw := node(head, Vector3(0.15, 0, s * 0.2), Vector3(90, 0, 0))
		part(saw, cyl(0.3, 0.3, 0.02, 20), metal)
		part(saw, ring(0.26, 0.3), glow(accent, 1.5), Vector3.ZERO)
		for t in 10:
			var a := TAU * t / 10.0
			part(saw, cone(0.04, 0.1, 3), hot, Vector3(cos(a) * 0.33, 0, sin(a) * 0.33), Vector3(0, 0, 0)).rotation = Vector3(0, -a, PI * 0.5)
		av.spin(saw, Vector3.UP, 14.0 * s)
	eyeball(head, Vector3(-0.05, 0.25, 0), 0.1, Vector3(0, 90, 0))
	for k in 3:
		tentacle(root, Vector3(-0.95, 0.5 + k * 0.1, -0.2 + k * 0.2), Vector3(0, 0, -70), 6, 0.2, 0.02, 0.015,
			glow(Color(0.85, 0.95, 1.0), 1.2), 0.6, 2.4)
	part(root, cyl(0.02, 0.02, 0.8, 6), metal, Vector3(-0.9, 0.5, 0))
	part(root, box(0.22, 0.32, 0.08), glow(Color(1.0, 0.5, 0.7), 1.5), Vector3(-0.9, 0.95, 0))
	aura(Vector3(1.0, 0.1, 0), accent, 20, 0.3, -1.0)


func clinic_neuroburn() -> void:
	# The Surgeon: a turning operating lamp with eight jointed arms, each ending
	# in a glowing instrument, and a heart-monitor ring that spikes.
	part(root, cyl(0.05, 0.05, 2.0, 6), dark, Vector3(0, 3.0, 0))
	var lamp := node(root, Vector3(0, 2.0, 0))
	av.spin(lamp, Vector3.UP, 0.5)
	part(lamp, cyl(0.75, 0.4, 0.35, 16), body)
	part(lamp, cyl(0.62, 0.62, 0.05, 16), glow(Color(1.0, 0.97, 0.9), 3.5), Vector3(0, -0.19, 0))
	for k in 6:
		var a := TAU * k / 6.0
		part(lamp, ball(0.1), glow(Color(1.0, 1.0, 0.95), 5.0), Vector3(cos(a) * 0.42, -0.22, sin(a) * 0.42))
	for k in 8:
		var a := TAU * k / 8.0
		var tool: Material = glow(accent, 3.0) if k % 2 == 0 else glow(Color(0.7, 1.0, 1.0), 3.0)
		var tip := tentacle(lamp, Vector3(cos(a) * 0.7, -0.1, sin(a) * 0.7), Vector3(sin(a) * 55, 0, -cos(a) * 55), 4, 0.42, 0.06, 0.04,
			metal, 0.45, 1.3, null, 0.0, glow(Color(0.7, 1.0, 1.0), 2.0))
		part(tip, box(0.04, 0.45, 0.12), tool, Vector3(0, -0.2, 0))
	# Under the lamp, in a glass jar: what it's operating on.
	var jar := node(root, Vector3(0, 0.9, 0))
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.7, 0.9, 1.0, 0.18)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.metallic = 0.4
	glass.roughness = 0.05
	part(jar, cyl(0.42, 0.42, 1.0, 18), glass)
	part(jar, cyl(0.45, 0.45, 0.08, 18), metal, Vector3(0, -0.52, 0))
	part(jar, cyl(0.45, 0.45, 0.08, 18), metal, Vector3(0, 0.52, 0))
	var brain := node(jar, Vector3(0, 0.05, 0))
	var pink := glow(Color(1.0, 0.45, 0.65), 1.6)
	for k in 9:
		var a := k * 2.4
		part(brain, ball(0.13), pink, Vector3(cos(a) * 0.12, sin(k * 1.7) * 0.07, sin(a) * 0.1))
	av.spin(brain, Vector3.UP, 0.6)
	av.wave(brain, Vector3(1, 0, 0), 0.15, 1.0)
	for k in 4:
		tentacle(jar, Vector3(cos(k * 1.57) * 0.1, -0.05, sin(k * 1.57) * 0.1), Vector3(0, 0, 0), 4, 0.1, 0.012, 0.008, glow(accent, 2.5), 0.5, 2.0)
	var mon := node(root, Vector3(0, 1.0, 0))
	for k in 24:
		var a := TAU * k / 24.0
		var h := 0.05 + (0.5 if k % 6 == 0 else 0.0)
		part(mon, box(0.04, h, 0.04), eye, Vector3(cos(a) * 1.3, 0, sin(a) * 1.3))
	av.spin(mon, Vector3.UP, -1.2)
	av.pulse(eye, 4.0, 3.0, 4.0)
	aura(Vector3(0, 1.4, 0), Color(0.9, 1.0, 1.0), 24, 1.0, -0.4)


# --- junkyard: scrap, sparks and headlights --------------------------------------------

func junkyard_watcher() -> void:
	# A headlight crow: a car-bonnet body, number-plate wings that flap,
	# headlight eyes and a tail of torn cables.
	var b := node(root, Vector3(0, 0.7, 0))
	part(b, box(1.0, 0.45, 0.6), body, Vector3.ZERO, Vector3(0, 0, -8))
	part(b, box(0.5, 0.35, 0.45), dark, Vector3(0.6, 0.18, 0), Vector3(0, 0, 10))
	part(b, cone(0.12, 0.5, 4), metal, Vector3(0.98, 0.15, 0), Vector3(0, 0, -90))
	for s in [-1.0, 1.0]:
		eyeball(b, Vector3(0.78, 0.25, s * 0.17), 0.09, Vector3(0, 90, 0))
		var w := node(b, Vector3(0, 0.2, s * 0.3))
		for k in 4:
			part(w, box(0.6 - k * 0.08, 0.03, 0.3), [body, metal, dark, body][k], Vector3(-0.12 * k, 0, s * (0.2 + k * 0.28)), Vector3(s * (10 + k * 8), 0, 0))
			part(w, box(0.6 - k * 0.08, 0.035, 0.03), glow(accent, 2.5), Vector3(-0.12 * k, 0.01, s * (0.2 + k * 0.28 + 0.14)), Vector3(s * (10 + k * 8), 0, 0))
		av.wave(w, Vector3(1, 0, 0), 0.6, 4.0, 0.0 if s > 0 else PI)
	for k in 4:
		tentacle(b, Vector3(-0.5, 0.05, -0.15 + k * 0.1), Vector3(0, 0, 70), 5, 0.16, 0.02, 0.012,
			[glow(accent, 2.0), dark, glow(Color(0.3, 0.8, 1.0), 2.0), dark][k], 0.5, 2.6)
	for s in [-1.0, 1.0]:
		part(root, cyl(0.03, 0.02, 0.6, 6), metal, Vector3(0.1, 0.25, s * 0.15))
	aura(Vector3(0, 0.7, 0), Color(1.0, 0.75, 0.3), 14, 0.5, -1.5, 0.04)


func junkyard_shredder() -> void:
	# A scrap dog: exhaust-pipe ribs, a buzz-saw jaw, a chain for a tail,
	# spikes along its spine and smoke pouring out.
	part(root, box(1.6, 0.5, 0.6), body)
	for k in 5:
		part(root, cyl(0.05, 0.05, 0.75, 6), metal, Vector3(-0.6 + k * 0.3, 0.15, 0), Vector3(90, 0, 0))
		part(root, cone(0.07, 0.35, 4), glow(accent, 2.5), Vector3(-0.6 + k * 0.3, 0.42, 0))
	var head := node(root, Vector3(0.95, 0.15, 0))
	av.wave(head, Vector3(0, 0, 1), 0.15, 5.0, 0.0)
	part(head, box(0.55, 0.38, 0.6), dark)
	var saw := node(head, Vector3(0.35, -0.1, 0), Vector3(90, 0, 0))
	part(saw, cyl(0.32, 0.32, 0.03, 18), metal)
	for t in 12:
		var a := TAU * t / 12.0
		part(saw, cone(0.04, 0.1, 3), hot, Vector3(cos(a) * 0.36, 0, sin(a) * 0.36)).rotation = Vector3(0, -a, PI * 0.5)
	av.spin(saw, Vector3.UP, 16.0)
	for s in [-1.0, 1.0]:
		part(head, ball(0.07), hot, Vector3(0.2, 0.12, s * 0.2))
	for k in 2:
		for s in [-1.0, 1.0]:
			var hip := node(root, Vector3(-0.55 + k * 1.1, -0.2, s * 0.27))
			part(hip, cyl(0.07, 0.04, 0.7, 6), dark, Vector3(0, -0.35, 0))
			av.wave(hip, Vector3(0, 0, 1), 0.6, 7.0, k * PI + (0.0 if s > 0 else PI * 0.5))
	tentacle(root, Vector3(-0.85, 0.15, 0), Vector3(0, 0, 60), 7, 0.13, 0.04, 0.03, metal, 0.6, 3.0, glow(accent, 3.0), 0.08)
	aura(Vector3(-0.8, 0.3, 0), Color(0.35, 0.3, 0.28), 30, 0.2, 1.8, 0.14)
	aura(Vector3(0.6, -0.1, 0), Color(1.0, 0.8, 0.3), 16, 0.3, -2.0, 0.03)


func junkyard_neuroburn() -> void:
	# A scrap golem: a giant welded from wrecks with a flickering TV for a head,
	# spinning wheel fists, crane-hook cables and a halo of orbiting debris.
	part(root, box(1.5, 1.6, 0.9), body, Vector3(0, 0.6, 0))
	part(root, box(1.2, 0.3, 0.95), metal, Vector3(0, 0.2, 0))
	for k in 4:
		part(root, box(0.8, 0.06, 0.05), glow(accent, 4.0), Vector3(0, 0.55 + k * 0.14, 0.46))
	av.pulse(glow(accent, 4.0), 4.0, 2.0, 2.0)
	for k in 3:
		part(root, cyl(0.07, 0.07, 0.9, 8), metal, Vector3(-0.45 + k * 0.45, 1.0, -0.5), Vector3(20, 0, 0))
	aura(Vector3(0, 1.6, -0.6), Color(0.3, 0.28, 0.27), 24, 0.25, 2.0, 0.16)
	for s2 in [-1.0, 1.0]:
		for k in 3:
			part(root, cone(0.08, 0.4, 4), dark, Vector3(s2 * (0.8 + k * 0.08), 1.45 + k * 0.05, -0.2 + k * 0.2), Vector3(0, 0, -s2 * 30))
	var tv := node(root, Vector3(0, 1.8, 0))
	part(tv, box(0.95, 0.75, 0.6), dark)
	var screen := part(tv, box(0.75, 0.55, 0.02), glow(Color(1.0, 0.2, 0.25), 3.0), Vector3(0, 0, 0.31))
	av.glitch(screen)
	part(tv, cyl(0.01, 0.01, 0.6, 4), metal, Vector3(0.2, 0.6, 0), Vector3(0, 0, -25))
	part(tv, cyl(0.01, 0.01, 0.6, 4), metal, Vector3(-0.2, 0.6, 0), Vector3(0, 0, 25))
	eyeball(tv, Vector3(0, 0, 0.34), 0.14)
	for s in [-1.0, 1.0]:
		var sh := node(root, Vector3(s * 0.95, 1.2, 0))
		av.wave(sh, Vector3(1, 0, 0), 0.3, 1.0, 0.0 if s > 0 else PI)
		part(sh, box(0.45, 1.4, 0.45), body, Vector3(0, -0.7, 0))
		var fist := node(sh, Vector3(0, -1.5, 0), Vector3(0, 0, 90))
		part(fist, cyl(0.35, 0.35, 0.3, 14), dark)
		part(fist, ring(0.25, 0.36), glow(accent, 2.5), Vector3.ZERO)
		av.spin(fist, Vector3.UP, 6.0 * s)
		part(root, box(0.5, 1.0, 0.5), dark, Vector3(s * 0.4, -0.7, 0))
	for k in 3:
		tentacle(root, Vector3(-0.5 + k * 0.5, 1.45, -0.4), Vector3(-160, 0, 0), 5, 0.25, 0.03, 0.03, metal, 0.35, 1.5,
			glow(accent, 2.5), 0.12)
	var debris := orbit(root, Vector3(0, 1.3, 0), 1.9, 9, box(0.25, 0.18, 0.3), body, 0.7, Vector3.UP, Vector3(12, 0, 0))
	debris.name = "Debris"
	aura(Vector3(0, 1.0, 0), Color(1.0, 0.7, 0.25), 30, 1.0, -2.0, 0.04)


# --- the default dress (hosts without a theme of their own) --------------------------

func default_watcher() -> void:
	var e := node(root, Vector3(0, 0.8, 0))
	eyeball(e, Vector3.ZERO, 0.42)
	for k in 3:
		orbit(e, Vector3.ZERO, 0.0, 1, ring(0.6 + k * 0.12, 0.64 + k * 0.12), glow(color, 3.0), 0.8 + k * 0.7,
			[Vector3.UP, Vector3.RIGHT, Vector3(0, 0, 1)][k], Vector3(60 * k, 40 * k, 0), false)
	for k in 3:
		var a := TAU * k / 3.0
		tentacle(e, Vector3(cos(a) * 0.25, -0.3, sin(a) * 0.25), Vector3(sin(a) * 15, 0, -cos(a) * 15), 6, 0.25, 0.04, 0.015, body, 0.3, 1.5)
	aura(Vector3(0, 0.8, 0), color, 20, 0.7, 0.3)


func default_shredder() -> void:
	# A blade-snake: a head full of teeth and a segmented body that whips,
	# every segment carrying a pair of glowing blades.
	var head := node(root, Vector3(0.7, 0.1, 0))
	part(head, box(0.5, 0.3, 0.4), dark)
	eyeball(head, Vector3(0.2, 0.12, 0.12), 0.08, Vector3(0, 90, 0))
	eyeball(head, Vector3(0.2, 0.12, -0.12), 0.08, Vector3(0, 90, 0))
	for k in 6:
		part(head, cone(0.03, 0.15, 3), hot, Vector3(0.27, -0.12, -0.15 + k * 0.06), Vector3(180, 0, 0))
	var cur := node(root, Vector3(0.45, 0.1, 0))
	for k in 7:
		var seg := node(cur, Vector3(-0.22, 0, 0))
		av.wave(seg, Vector3.UP, 0.35, 3.5, k * 0.8)
		part(seg, box(0.2, 0.22 - k * 0.015, 0.3 - k * 0.02), dark)
		for s2 in [-1.0, 1.0]:
			part(seg, box(0.05, 0.04, 0.45 - k * 0.03), glow(accent, 3.0), Vector3(0, 0.1, s2 * 0.2), Vector3(0, 0, s2 * 30))
		cur = seg
	var blades := orbit(head, Vector3(0.2, 0, 0), 0.35, 3, box(0.04, 0.04, 0.5), glow(color, 3.0), 8.0, Vector3(1, 0, 0), Vector3(0, 0, 90))
	blades.name = "Blades"
	aura(Vector3.ZERO, accent, 20, 0.6, -0.5)


func default_neuroburn() -> void:
	part(root, box(0.5, 2.4, 0.35), dark, Vector3(0, 0.6, 0))
	var core := node(root, Vector3(0, 2.0, 0))
	part(core, ring(0.32, 0.4), glow(Color(1.0, 0.2, 0.3), 4.0), Vector3.ZERO, Vector3(90, 0, 0))
	part(core, ball(0.2), hot)
	av.spin(core, Vector3(0, 0, 1), 2.0)
	for k in 6:
		var a := TAU * k / 6.0
		tentacle(root, Vector3(cos(a) * 0.25, 1.7, sin(a) * 0.25), Vector3(sin(a) * 30, 0, -cos(a) * 30), 7, 0.28, 0.06, 0.015,
			dark, 0.5, 1.2, glow(Color(1.0, 0.2, 0.3), 3.0), 0.05)
	for k in 5:
		part(root, box(0.6, 0.04, 0.4), glow(color, 2.0), Vector3(0, -0.3 + k * 0.45, 0))
	for s2 in [-1.0, 1.0]:
		tentacle(root, Vector3(s2 * 0.3, 1.5, 0), Vector3(0, 0, s2 * -100), 8, 0.22, 0.07, 0.02, dark, 0.5, 1.0, glow(color, 3.0), 0.08, glow(accent, 2.0))
	orbit(root, Vector3(0, 2.0, 0), 0.8, 6, ball(0.07), hot, 2.0, Vector3.UP, Vector3(25, 0, 0))
	glitch_shell(root, box(0.5, 2.4, 0.35), Vector3(0, 0.6, 0), accent)
	aura(Vector3(0, 1.2, 0), accent, 30, 1.0, 0.8)
