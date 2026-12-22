class_name CrowdRenderer
extends Node3D
## Draws a CitizenSim two ways. The nearest people borrow animated bodies
## from a fixed pool; everyone else is a cheap figure in one batch. There is a
## gap between the distance where you get a body and where you lose it, so
## nobody flips back and forth, and a short shimmer covers the swap.

const NEAR := 32.0
const FAR := 40.0
const SWAP_TIME := 0.3
## Bodies past these distances update their pose every 2nd and 3rd frame, and
## those behind you every 6th: posing skeletons is most of what a crowd costs.
const HALF_RATE := 9.0
const THIRD_RATE := 18.0
## Metres a second each walk cycle covers when played at normal speed.
const STRIDES := {&"Walk_Loop": 1.05, &"Walk_Formal_Loop": 1.05, &"Jog_Fwd_Loop": 5.0, &"Push_Loop": 0.8}
## INSTANCE_CUSTOM: solidity, how much they're walking, step phase, step rate.
const BODY_SHADER := """shader_type spatial;
render_mode unshaded;
varying vec3 lp;
varying float solid;
uniform bool plain = false;
void vertex() {
	solid = INSTANCE_CUSTOM.r;
	lp = VERTEX;
	// UV2 says which limb this is: x is its side (0 for the trunk), y its pivot height.
	if (UV2.x != 0.0) {
		float a = sin(TIME * INSTANCE_CUSTOM.a + INSTANCE_CUSTOM.b) * 0.5 * INSTANCE_CUSTOM.g * UV2.x;
		float y = VERTEX.y - UV2.y;
		VERTEX.y = UV2.y + y * cos(a) - VERTEX.z * sin(a);
		VERTEX.z = y * sin(a) + VERTEX.z * cos(a);
	}
}
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	// Logging on or off, or changing to a full body: scanlines eat the figure.
	float cut = plain ? h(floor(FRAGCOORD.xy)) : fract(lp.y * 6.0 + h(vec2(floor(lp.y * 6.0), 3.0)));
	if (cut >= solid) { discard; }
	float seam = step(0.93, fract(lp.y * 3.4)) * 0.5;
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
	ALBEDO = vec3(0.012, 0.012, 0.018) + COLOR.rgb * (0.06 + seam + rim * 1.4);
}
"""
const HEAD_SHADER := """shader_type spatial;
render_mode unshaded;
varying vec3 lp;
void vertex() { lp = VERTEX; VERTEX *= step(0.5, INSTANCE_CUSTOM.r); }
void fragment() {
	float visor = step(0.03, lp.z) * step(abs(lp.y - 0.02), 0.03);
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
	ALBEDO = vec3(0.012, 0.012, 0.018) + COLOR.rgb * (visor * 4.0 + rim * 1.4 + 0.06);
}
"""
const CRATE_SHADER := """shader_type spatial;
render_mode unshaded;
varying vec3 lp;
void vertex() { lp = VERTEX; VERTEX *= INSTANCE_CUSTOM.r; }
void fragment() {
	vec3 a = step(vec3(0.41), abs(lp));
	float edge = step(1.5, a.x + a.y + a.z);
	float rows = step(0.7, fract(lp.y * 9.0)) * step(0.4, fract(sin(floor(lp.y * 9.0) * 91.7 + floor(TIME * 3.0)) * 437.5));
	ALBEDO = vec3(0.012, 0.012, 0.018) + COLOR.rgb * (edge * 3.0 + rows * 0.5);
}
"""

var pool: Array[Node3D] = []
var plain := false:                 # reduce flashes: fade instead of shimmer
	set(v):
		plain = v
		if _body_mat:
			_body_mat.set_shader_parameter("plain", v)
var _sim: CitizenSim
var _players: Array[AnimationPlayer] = []
var _kits: Array[StringName] = []
var _wearer: PackedInt32Array = []  # pool index -> citizen id, or -1
var _rig_of := {}                   # citizen id -> pool index
var _swap: PackedFloat32Array = []  # citizen id -> 0 far figure .. 1 full body
var _bodies: MultiMesh
var _heads: MultiMesh
var _crates: MultiMesh
var _body_mat: ShaderMaterial
var _t := 0.0
var _frame := 0
var _owed: PackedFloat32Array = []  # pool index -> animation time not yet played
var _count := 0                     # figures and crates in the batches this frame
var _crate_count := 0


func setup(pool_size: int) -> void:
	name = "Crowd"
	for i in pool_size:
		var kit: StringName = PersonaLook.KITS[i % PersonaLook.KITS.size()]
		var rig := RigBuilder.build_citizen(kit)
		for mi in rig.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(rig)
		pool.append(rig)
		var ap := RigBuilder.animation_player(rig)
		ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		_players.append(ap)
		_owed.append(0.0)
		_kits.append(kit)
		_wearer.append(-1)
		_hide(i)
	var head := SphereMesh.new()
	head.radius = 0.11
	head.height = 0.27
	head.radial_segments = 8
	head.rings = 5
	var crate := BoxMesh.new()
	_bodies = _batch(figure_mesh(), BODY_SHADER, "Bodies")
	_heads = _batch(head, HEAD_SHADER, "Heads")
	_crates = _batch(crate, CRATE_SHADER, "Crates")


## A simple person, feet at the origin, facing +Z: trunk, arms and legs in one
## mesh. UV2 tells the shader which parts swing, and from where.
static func figure_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# [bottom radius, top radius, bottom y, top y, x, flatness, swing side]
	for p in [[0.13, 0.12, 0.84, 1.02, 0.0, 0.75, 0.0], [0.11, 0.19, 1.02, 1.42, 0.0, 0.62, 0.0], [0.19, 0.06, 1.42, 1.5, 0.0, 0.62, 0.0],
			[0.045, 0.085, 0.04, 0.88, 0.085, 1.0, 1.0], [0.045, 0.085, 0.04, 0.88, -0.085, 1.0, -1.0],
			[0.035, 0.055, 0.8, 1.43, 0.225, 1.0, -0.8], [0.035, 0.055, 0.8, 1.43, -0.225, 1.0, 0.8]]:
		var pivot := Vector2(p[6], p[3])
		for k in 6:
			var a0 := TAU * k / 6.0
			var a1 := TAU * (k + 1) / 6.0
			var ring := func(r: float, y: float, a: float) -> Vector3: return Vector3(p[4] + cos(a) * r, y, sin(a) * r * p[5])
			var lo0: Vector3 = ring.call(p[0], p[2], a0)
			var lo1: Vector3 = ring.call(p[0], p[2], a1)
			var hi0: Vector3 = ring.call(p[1], p[3], a0)
			var hi1: Vector3 = ring.call(p[1], p[3], a1)
			for v in [[lo0, a0], [hi1, a1], [hi0, a0], [lo0, a0], [lo1, a1], [hi1, a1]]:
				st.set_normal(Vector3(cos(v[1]), 0, sin(v[1]) / p[5]).normalized())
				st.set_uv2(pivot)
				st.add_vertex(v[0])
	return st.commit()


func _batch(mesh: Mesh, code: String, p_name: String) -> MultiMesh:
	var sh := Shader.new()
	sh.code = code
	var mat := ShaderMaterial.new()
	mat.shader = sh
	if p_name == "Bodies":
		_body_mat = mat
		mat.set_shader_parameter("plain", plain)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	var mmi := MultiMeshInstance3D.new()
	mmi.name = p_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# People roam all over the district, so don't cull by where they started.
	mmi.custom_aabb = AABB(Vector3(-3000, -50, -3000), Vector3(6000, 300, 6000))
	add_child(mmi)
	return mm


## Switches to another district's people (null for nobody).
func show_sim(sim: CitizenSim) -> void:
	for i in pool.size():
		if _wearer[i] >= 0:
			_take_off(i)
	_sim = sim
	var n := sim.citizens.size() if sim else 0
	_swap.resize(n)
	_swap.fill(0.0)
	for mm in [_bodies, _heads, _crates]:
		mm.instance_count = n
		mm.visible_instance_count = 0


## The body someone is wearing, or null if they're a far figure.
func rig_for(id: int) -> Node3D:
	return pool[_rig_of[id]] if _rig_of.has(id) else null


func _hide(i: int) -> void:
	pool[i].visible = false


func _take_off(i: int) -> void:
	_rig_of.erase(_wearer[i])
	_wearer[i] = -1
	_hide(i)


func _put_on(i: int, c: CitizenSim.Citizen) -> void:
	_wearer[i] = c.id
	_rig_of[c.id] = i
	RigBuilder.dress_citizen(pool[i], c.primary, c.accent)
	_players[i].stop()
	Clips.play(_players[i], c.clip, 0.0)
	if _players[i].is_playing():
		# Not everyone in step.
		_players[i].seek(fmod(c.id * 0.37, 1.0) * _players[i].current_animation_length, true)


func draw(player: Vector3, delta: float) -> void:
	if _sim == null:
		return
	_t += delta
	var wanting: Array = []
	for c in _sim.citizens:
		var d := c.pos.distance_to(player)
		if _rig_of.has(c.id):
			if d > FAR or not c.seen():
				_take_off(_rig_of[c.id])
				if not c.seen():
					_swap[c.id] = 0.0
		elif d < NEAR and c.seen():
			wanting.append([d, c])
	if not wanting.is_empty():
		_hand_out(wanting, player)
	_frame += 1
	_count = 0
	_crate_count = 0
	var cam := get_viewport().get_camera_3d()
	for c in _sim.citizens:
		_draw_one(c, delta, player, cam)
	_bodies.visible_instance_count = _count
	_heads.visible_instance_count = _count
	_crates.visible_instance_count = _crate_count


## Bodies go to the nearest first. When they run out, someone clearly nearer
## takes the body of someone further off.
func _hand_out(wanting: Array, player: Vector3) -> void:
	wanting.sort_custom(func(a, b): return a[0] < b[0])
	for w in wanting:
		var c: CitizenSim.Citizen = w[1]
		var pick := -1
		var far := float(w[0]) + 6.0
		for i in pool.size():
			if _kits[i] != c.kit:
				continue
			if _wearer[i] < 0:
				pick = i
				break
			var d := _sim.citizens[_wearer[i]].pos.distance_to(player)
			if d > far:
				far = d
				pick = i
		if pick >= 0:
			if _wearer[pick] >= 0:
				_take_off(pick)
			_put_on(pick, c)


func _draw_one(c: CitizenSim.Citizen, delta: float, player: Vector3, cam: Camera3D) -> void:
	var rigged := _rig_of.has(c.id)
	_swap[c.id] = move_toward(_swap[c.id], 1.0 if rigged else 0.0, delta / SWAP_TIME)
	var k := _swap[c.id]
	if rigged:
		var i: int = _rig_of[c.id]
		var rig := pool[i]
		rig.visible = true
		# Bodies stream in from a thin line of light.
		var wide := maxf(0.04, smoothstep(0.0, 1.0, c.fade * k))
		rig.transform = Transform3D(Basis(Vector3.UP, c.yaw).scaled_local(Vector3(wide, 1.0, wide)), c.pos)
		Clips.play(_players[i], c.clip)
		_players[i].speed_scale = clampf(c.speed * (0.65 if c.cargo else 1.0) / float(STRIDES[c.clip]), 0.6, 2.1) if STRIDES.has(c.clip) else 1.0
		_owed[i] += delta
		var d := c.pos.distance_to(player)
		var every := 1 if d < HALF_RATE else (2 if d < THIRD_RATE else 3)
		if cam and d > 3.0 and not cam.is_position_in_frustum(c.pos + Vector3.UP):
			every = 6
		if (_frame + i) % every == 0:
			_players[i].advance(_owed[i])
			_owed[i] = 0.0
	var solid := c.fade * (1.0 - k)
	if solid > 0.01:
		var b := Basis(Vector3.UP, c.yaw)
		var moving := c.act == CitizenSim.Act.WALK or c.act == CitizenSim.Act.DANCE
		var bob := absf(sin(_t * 7.0 + c.id)) * 0.05 if moving else 0.0
		_bodies.set_instance_transform(_count, Transform3D(b, c.pos + Vector3(0, bob, 0)))
		_heads.set_instance_transform(_count, Transform3D(b, c.pos + Vector3(0, 1.62 + bob, 0)))
		_bodies.set_instance_color(_count, c.primary)
		_heads.set_instance_color(_count, c.accent)
		_bodies.set_instance_custom_data(_count, Color(solid, 1.0 if moving else 0.0, c.id * 1.7, TAU * c.speed / 1.4))
		_heads.set_instance_custom_data(_count, Color(solid, 0, 0))
		_count += 1
	if c.cargo and c.seen():
		var fwd := Vector3(sin(c.yaw), 0, cos(c.yaw))
		_crates.set_instance_transform(_crate_count, Transform3D(Basis(Vector3.UP, c.yaw), c.pos + fwd * 1.0 + Vector3(0, 0.5, 0)))
		_crates.set_instance_color(_crate_count, c.accent)
		_crates.set_instance_custom_data(_crate_count, Color(c.fade, 0, 0))
		_crate_count += 1
