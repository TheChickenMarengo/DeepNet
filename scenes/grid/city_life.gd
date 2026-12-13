class_name CityLife
extends Node3D
## Scale and life for the DeepNet city:
##   The megacity: hundreds of far towers with lit windows and blinking
##   beacons all round the horizon, drawn through the fog so Meridian sits
##   inside something far bigger.
##   Sky traffic: streams of glowing craft looping between the districts.
##   Data leviathans: colossal glowing creatures swimming slowly overhead,
##   visible from everywhere.
##   Crowds: avatars milling around every public node.
## The web build gets a lighter version of each.

const HORIZON_SHADER := preload("res://shaders/horizon_tower.gdshader")
const CENTER := Vector3(0, 0, -150)
const RING_MIN := 2100.0
const RING_MAX := 3400.0
const CAMERA_FAR := 6500.0
const CROWD_RANGE := 520.0     # only nearby crowds walk
const LANE_COLORS := [Color(0.3, 0.95, 1.0), Color(1.0, 0.35, 0.7), Color(1.0, 0.8, 0.3), Color(0.6, 1.0, 0.5), Color(0.75, 0.5, 1.0)]

var grid: Grid
var web := false
var _dice := Dice.new(4242)
var _t := 0.0
var lanes: Array = []          # {points: PackedVector3Array, mm: MultiMesh, speed, offsets: PackedFloat32Array, length}
var leviathans: Array = []     # {segments: Array[Node3D], radius, height, speed, phase}
var crowds: Array = []         # {mm_body, mm_head, center: Vector3, walkers: Array}
var horizon: MultiMeshInstance3D
var towers: PackedVector3Array = []     # where each horizon tower stands (its base centre)
var beacons: MultiMeshInstance3D


func setup(g: Grid) -> void:
	grid = g
	web = OS.has_feature("web")
	name = "CityLife"
	if grid.persona and grid.persona.camera:
		grid.persona.camera.far = CAMERA_FAR
	_horizon()
	_traffic()
	_leviathans()
	_crowds()


func r() -> float:
	return CityKit.rand(_dice)


# --- the megacity beyond ----------------------------------------------------------

func _horizon() -> void:
	var count := 110 if web else 320
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = BoxMesh.new()
	mm.instance_count = count
	var tops := []
	for i in count:
		var a := r() * TAU
		var d := lerpf(RING_MIN, RING_MAX, pow(r(), 0.7))
		var w := 40.0 + r() * 120.0
		# A few giants: arcology spires that make the rest look small.
		var h := (900.0 + r() * 900.0) if r() < 0.05 else (120.0 + pow(r(), 1.6) * 650.0)
		var at := CENTER + Vector3(cos(a) * d, h * 0.5 - 20.0, sin(a) * d)
		var b := Basis.from_euler(Vector3(0, r() * PI, 0)).scaled(Vector3(w, h, w * (0.6 + r() * 0.8)))
		mm.set_instance_transform(i, Transform3D(b, at))
		towers.append(Vector3(at.x, 0, at.z))
		var c: Color = LANE_COLORS[int(r() * LANE_COLORS.size()) % LANE_COLORS.size()]
		mm.set_instance_color(i, Color(c.r, c.g, c.b, r()))
		tops.append(at + Vector3(0, h * 0.5 + 4.0, 0))
	horizon = MultiMeshInstance3D.new()
	horizon.name = "Horizon"
	horizon.multimesh = mm
	horizon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = HORIZON_SHADER
	horizon.material_override = m
	add_child(horizon)
	# Red beacons blink on the tallest roofs.
	var bm := MultiMesh.new()
	bm.transform_format = MultiMesh.TRANSFORM_3D
	var sm := SphereMesh.new()
	sm.radius = 6.0
	sm.height = 12.0
	sm.radial_segments = 8
	sm.rings = 4
	bm.mesh = sm
	bm.instance_count = tops.size()
	for i in tops.size():
		bm.set_instance_transform(i, Transform3D(Basis(), tops[i]))
	beacons = MultiMeshInstance3D.new()
	beacons.name = "Beacons"
	beacons.multimesh = bm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.disable_fog = true
	mat.albedo_color = Color(1.0, 0.15, 0.15)
	beacons.material_override = mat
	add_child(beacons)


# --- sky traffic ------------------------------------------------------------------

func _traffic() -> void:
	var centers := []
	for did in grid.map.districts:
		if did != &"deadzone":
			centers.append(grid.map.district(did).center)
	var lane_count := 4 if web else 9
	var per_lane := 14 if web else 48
	var craft := BoxMesh.new()
	craft.size = Vector3(2.6, 0.9, 10.0)
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nrender_mode unshaded;\nvoid fragment() { ALBEDO = COLOR.rgb * 4.5; }\n"
	mat.shader = sh
	for l in lane_count:
		var h := 40.0 + r() * 160.0
		var pts := PackedVector3Array()
		var start := int(r() * centers.size())
		for k in 3 + int(r() * 2.0):
			var c: Vector3 = centers[(start + k * (1 + l % 2)) % centers.size()]
			pts.append(c + Vector3((r() - 0.5) * 300.0, h + (r() - 0.5) * 40.0, (r() - 0.5) * 300.0))
		pts.append(pts[0])
		var length := 0.0
		for k in pts.size() - 1:
			length += pts[k].distance_to(pts[k + 1])
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = craft
		mm.instance_count = per_lane
		var col: Color = LANE_COLORS[l % LANE_COLORS.size()]
		var offsets := PackedFloat32Array()
		for i in per_lane:
			offsets.append(r() * length)
			mm.set_instance_color(i, col.lerp(Color.WHITE, r() * 0.4))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Lane%d" % l
		mmi.multimesh = mm
		mmi.material_override = mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
		lanes.append({"points": pts, "mm": mm, "speed": 45.0 + r() * 50.0, "offsets": offsets, "length": length,
			"dir": 1.0 if l % 2 == 0 else -1.0})


## A point and heading `dist` metres along a closed lane.
static func along(pts: PackedVector3Array, dist: float) -> Array:
	var left := dist
	for k in pts.size() - 1:
		var seg := pts[k].distance_to(pts[k + 1])
		if left <= seg or k == pts.size() - 2:
			var f := clampf(left / maxf(seg, 0.001), 0.0, 1.0)
			return [pts[k].lerp(pts[k + 1], f), (pts[k + 1] - pts[k]).normalized()]
		left -= seg
	return [pts[0], Vector3.FORWARD]


func _tick_traffic(delta: float) -> void:
	for lane in lanes:
		var mm: MultiMesh = lane.mm
		var offs: PackedFloat32Array = lane.offsets
		for i in mm.instance_count:
			offs[i] = fposmod(offs[i] + float(lane.speed) * float(lane.dir) * delta, float(lane.length))
			var p: Array = along(lane.points, offs[i])
			var fwd: Vector3 = p[1] * float(lane.dir)
			var b := Basis.looking_at(fwd, Vector3.UP) if absf(fwd.y) < 0.99 else Basis()
			mm.set_instance_transform(i, Transform3D(b, p[0] + Vector3(0, sin(_t * 2.0 + i) * 0.6, 0)))
		lane.offsets = offs


# --- data leviathans --------------------------------------------------------------------

func _leviathans() -> void:
	var count := 1 if web else 3
	var segs := 14 if web else 26
	var cols := [Color(0.3, 0.95, 1.0), Color(1.0, 0.4, 0.8), Color(1.0, 0.8, 0.35)]
	for k in count:
		var col: Color = cols[k % cols.size()]
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.disable_fog = true
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.albedo_color = Color(col.r, col.g, col.b, 0.85)
		var core := mat.duplicate() as StandardMaterial3D
		core.albedo_color = Color(col.r, col.g, col.b, 0.28)
		var root := Node3D.new()
		root.name = "Leviathan%d" % k
		add_child(root)
		var segments: Array[Node3D] = []
		for i in segs:
			var f := float(i) / segs
			var size := lerpf(42.0, 7.0, f) * (1.0 + 0.3 * sin(f * PI))
			var seg := Node3D.new()
			root.add_child(seg)
			var ring := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = size * 0.86
			tm.outer_radius = size
			tm.rings = 24
			tm.ring_segments = 6
			ring.mesh = tm
			ring.rotation_degrees.x = 90
			ring.material_override = mat
			seg.add_child(ring)
			var body := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = size * 0.7
			sm.height = size * 1.6
			sm.radial_segments = 12
			sm.rings = 6
			body.mesh = sm
			body.rotation_degrees.x = 90
			body.material_override = core
			seg.add_child(body)
			if i % 5 == 2 and i < segs - 3:
				for s in [-1.0, 1.0]:
					var fin := MeshInstance3D.new()
					var fm := PrismMesh.new()
					fm.size = Vector3(size * 3.0, size * 0.2, size * 1.2)
					fin.mesh = fm
					fin.position = Vector3(s * size * 1.8, 0, 0)
					fin.rotation_degrees = Vector3(0, 0, s * -10)
					fin.material_override = mat
					fin.name = "Fin"
					seg.add_child(fin)
			if i == 0:
				for s in [-1.0, 1.0]:
					var eye := MeshInstance3D.new()
					var em := SphereMesh.new()
					em.radius = 5.0
					em.height = 10.0
					eye.mesh = em
					eye.position = Vector3(s * 17.0, 9.0, -18.0)
					var emat := StandardMaterial3D.new()
					emat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
					emat.disable_fog = true
					emat.albedo_color = Color(1, 1, 1)
					eye.material_override = emat
					seg.add_child(eye)
			segments.append(seg)
		leviathans.append({"segments": segments, "radius": 1000.0 + k * 420.0 + r() * 150.0, "height": 280.0 + k * 60.0,
			"speed": (0.02 + r() * 0.01) * (1.0 if k % 2 == 0 else -1.0), "phase": r() * TAU, "spacing": 58.0})


func _tick_leviathans() -> void:
	for lv in leviathans:
		var segs: Array = lv.segments
		var rad: float = lv.radius
		var head_a: float = lv.phase + _t * float(lv.speed)
		var dir := signf(lv.speed)
		for i in segs.size():
			var a := head_a - dir * i * float(lv.spacing) / rad
			var wave := sin(_t * 0.7 - i * 0.35)
			var p := CENTER + Vector3(cos(a) * (rad + wave * 18.0), float(lv.height) + sin(_t * 0.5 - i * 0.28) * 22.0, sin(a) * (rad + wave * 18.0))
			var seg: Node3D = segs[i]
			if i > 0:
				var ahead: Node3D = segs[i - 1]
				var to := ahead.global_position - p
				if to.length() > 0.1:
					seg.global_transform = Transform3D(Basis.looking_at(to.normalized(), Vector3.UP), p)
					continue
			var tangent := Vector3(-sin(a), 0, cos(a)) * dir
			seg.global_transform = Transform3D(Basis.looking_at(tangent, Vector3.UP), p)
			for c in seg.get_children():
				if c.name.begins_with("Fin"):
					c.rotation.z = sin(_t * 1.4 + i) * 0.3


# --- crowds ---------------------------------------------------------------------------

func _crowds() -> void:
	var per_node := 3 if web else 9
	var body := CapsuleMesh.new()
	body.radius = 0.26
	body.height = 1.6
	body.radial_segments = 6
	body.rings = 2
	var head := SphereMesh.new()
	head.radius = 0.17
	head.height = 0.34
	head.radial_segments = 8
	head.rings = 4
	# Bodies: dark suits whose seams glow in each avatar's colour.
	var bsh := Shader.new()
	bsh.code = """shader_type spatial;
varying vec3 lp;
void vertex() { lp = VERTEX; }
void fragment() {
	ALBEDO = vec3(0.05, 0.05, 0.07);
	ROUGHNESS = 0.4;
	float seam = step(0.9, fract(lp.y * 3.0)) + step(0.92, fract(atan(lp.x, lp.z) * 0.95));
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
	EMISSION = COLOR.rgb * (seam * 2.5 + rim * 1.6);
}
"""
	var bmat := ShaderMaterial.new()
	bmat.shader = bsh
	var hsh := Shader.new()
	hsh.code = "shader_type spatial;\nrender_mode unshaded;\nvoid fragment() { ALBEDO = COLOR.rgb * 3.0; }\n"
	var hmat := ShaderMaterial.new()
	hmat.shader = hsh
	for did in grid.map.districts:
		if did == &"deadzone":
			continue           # nobody strolls in the ruins
		var walkers := []
		for nid in grid.map.nodes_in(did):
			var n: Dictionary = grid.map.node(nid)
			if n.kind == &"gate" or (n.pos as Vector3).y > 1.0:
				continue
			# Walk-in buildings stand behind their node: there, people pace along the front.
			var front := InteriorScene.enterable(n.kind)
			for k in per_node:
				walkers.append({"c": n.pos, "r": 9.0 + r() * 10.0, "s": r() * TAU, "w": (0.08 + r() * 0.1) * (1.0 if r() < 0.5 else -1.0),
					"arc": [PI * 0.12, PI * 0.88] if front else [], "col": Color.from_hsv(r(), 0.7, 1.0), "a": 0.0})
		if walkers.is_empty():
			continue
		var mb := MultiMesh.new()
		mb.transform_format = MultiMesh.TRANSFORM_3D
		mb.use_colors = true
		mb.mesh = body
		mb.instance_count = walkers.size()
		var mh := MultiMesh.new()
		mh.transform_format = MultiMesh.TRANSFORM_3D
		mh.use_colors = true
		mh.mesh = head
		mh.instance_count = walkers.size()
		for i in walkers.size():
			mb.set_instance_color(i, walkers[i].col)
			mh.set_instance_color(i, walkers[i].col)
		for pair in [[mb, bmat, "Bodies"], [mh, hmat, "Heads"]]:
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "Crowd_%s_%s" % [did, pair[2]]
			mmi.multimesh = pair[0]
			mmi.material_override = pair[1]
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mmi)
		var c := {"mb": mb, "mh": mh, "center": grid.map.district(did).center, "walkers": walkers}
		crowds.append(c)
		_place_crowd(c, 0.0)


func _place_crowd(c: Dictionary, delta: float) -> void:
	var mb: MultiMesh = c.mb
	var mh: MultiMesh = c.mh
	var walkers: Array = c.walkers
	for i in walkers.size():
		var w: Dictionary = walkers[i]
		w.s = float(w.s) + float(w.w) * delta
		var heading := signf(w.w)
		if (w.arc as Array).is_empty():
			w.a = w.s
		else:
			# Back and forth along the arc (s is a phase; the walker turns at each end).
			var span: float = w.arc[1] - w.arc[0]
			var k := 0.5 + 0.5 * sin(float(w.s) * 2.0)
			w.a = float(w.arc[0]) + span * k
			heading *= signf(cos(float(w.s) * 2.0)) if absf(cos(float(w.s) * 2.0)) > 0.01 else 1.0
		var p: Vector3 = w.c + Vector3(cos(w.a) * w.r, 0, sin(w.a) * w.r)
		var tangent := Vector3(-sin(w.a), 0, cos(w.a)) * heading
		var b := Basis.looking_at(tangent, Vector3.UP)
		var bob := absf(sin(_t * 7.0 + i)) * 0.06
		mb.set_instance_transform(i, Transform3D(b, p + Vector3(0, 0.8 + bob, 0)))
		mh.set_instance_transform(i, Transform3D(b, p + Vector3(0, 1.78 + bob, 0)))


func _tick_crowds(delta: float) -> void:
	if grid.persona == null:
		return
	var me := grid.persona.global_position
	for c in crowds:
		if Vector2(me.x - c.center.x, me.z - c.center.z).length() < CROWD_RANGE:
			_place_crowd(c, delta)


func _process(delta: float) -> void:
	_t += delta
	_tick_traffic(delta)
	_tick_leviathans()
	_tick_crowds(delta)
	if beacons:
		beacons.visible = fmod(_t, 1.6) < 0.8
