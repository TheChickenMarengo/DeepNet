class_name PersonaTrail
extends Node3D
## What the persona leaves behind as it flies: a ribbon, particles or data
## glyphs. Lives in world space and follows `target`.

const RIBBON_POINTS := 40
const RIBBON_WIDTH := 0.16
const JUMP := 3.0

var kind: StringName = &"particles"
var color := Color(0.5, 1.0, 1.0)
var target: Node3D

var _points: Array[Vector3] = []
var _mesh: ImmediateMesh
var _particles: GPUParticles3D
var _fade := 0.0


func setup(p_kind: StringName, p_color: Color, p_target: Node3D) -> void:
	kind = p_kind
	color = p_color
	target = p_target


func _ready() -> void:
	top_level = true
	if kind == &"ribbon":
		_mesh = ImmediateMesh.new()
		var mi := MeshInstance3D.new()
		mi.mesh = _mesh
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = m
		add_child(mi)
	else:
		_particles = GPUParticles3D.new()
		_particles.amount = 48 if kind == &"particles" else 24
		_particles.lifetime = 0.8 if kind == &"particles" else 1.2
		_particles.local_coords = false
		var pm := ParticleProcessMaterial.new()
		pm.gravity = Vector3.ZERO
		pm.initial_velocity_min = 0.1
		pm.initial_velocity_max = 0.4
		pm.scale_min = 0.05 if kind == &"particles" else 0.08
		pm.scale_max = 0.12 if kind == &"particles" else 0.14
		if kind == &"glyphs":
			pm.angle_min = -180.0
			pm.angle_max = 180.0
		pm.color = color
		_particles.process_material = pm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(color, 0.85)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = 2.5
		var dot: PrimitiveMesh
		if kind == &"glyphs":
			dot = BoxMesh.new()
			(dot as BoxMesh).size = Vector3(1.0, 1.4, 0.1)
		else:
			dot = SphereMesh.new()
			(dot as SphereMesh).radius = 0.5
			(dot as SphereMesh).height = 1.0
		dot.material = mat
		_particles.draw_pass_1 = dot
		add_child(_particles)


func _process(_delta: float) -> void:
	if target == null or not is_instance_valid(target) or not target.is_inside_tree():
		return
	var p := target.global_position
	if _particles:
		global_position = p
		return
	global_transform = Transform3D.IDENTITY
	if not _points.is_empty() and _points[0].distance_to(p) > JUMP:
		_points.clear()   # teleported (e.g. pushed back at a sealed door): no long streak
	if _points.is_empty() or _points[0].distance_to(p) > 0.05:
		_points.push_front(p)
		if _points.size() > RIBBON_POINTS:
			_points.pop_back()
	else:
		# Standing still: the tail shrinks away.
		_fade += _delta
		while _fade > 0.03 and _points.size() > 1:
			_fade -= 0.03
			_points.pop_back()
	if _points.size() <= 1:
		_fade = 0.0
	_draw_ribbon()


func _draw_ribbon() -> void:
	_mesh.clear_surfaces()
	if _points.size() < 2:
		return
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var n := _points.size()
	for i in n:
		var fade := 1.0 - float(i) / float(n - 1)
		var w := RIBBON_WIDTH * fade
		_mesh.surface_set_color(Color(color, 0.8 * fade))
		_mesh.surface_add_vertex(_points[i] + Vector3(0, w, 0))
		_mesh.surface_set_color(Color(color, 0.8 * fade))
		_mesh.surface_add_vertex(_points[i] - Vector3(0, w, 0))
	_mesh.surface_end()
