class_name WeaponTrail
extends MeshInstance3D
## A glowing ribbon left behind by a weapon's edge: every frame it records
## where the blade's base and tip are, and draws a strip through the last few
## positions that fades from bright at the blade to nothing at the tail.
## Turn it on for the swing with `emitting`; it fades out and frees itself
## with `finish()`.

const LIFE := 0.16          # seconds a point stays in the ribbon
const MAX_POINTS := 24

var base: Node3D
var tip: Node3D
var color := Color(0.4, 1.0, 1.0)
var emitting := false
var _points: Array = []     # [base: Vector3, tip: Vector3, age: float]
var _im := ImmediateMesh.new()
var _finishing := false


static func follow(parent: Node, p_base: Node3D, p_tip: Node3D, p_color: Color) -> WeaponTrail:
	var t := WeaponTrail.new()
	t.base = p_base
	t.tip = p_tip
	t.color = p_color
	t.name = "WeaponTrail"
	parent.add_child(t)
	return t


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	mesh = _im
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	material_override = m


func finish() -> void:
	emitting = false
	_finishing = true


func _process(delta: float) -> void:
	# Real time, so hit-stop and slow motion don't freeze the trail.
	var dt := delta / maxf(Engine.time_scale, 0.05)
	for p in _points:
		p[2] += dt
	_points = _points.filter(func(p): return p[2] < LIFE)
	if emitting and is_instance_valid(base) and is_instance_valid(tip):
		_points.push_front([base.global_position, tip.global_position, 0.0])
		if _points.size() > MAX_POINTS:
			_points.resize(MAX_POINTS)
	_im.clear_surfaces()
	if _points.size() >= 2:
		_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for p in _points:
			var a := clampf(1.0 - float(p[2]) / LIFE, 0.0, 1.0)
			_im.surface_set_color(Color(color.r, color.g, color.b, a * 0.15))
			_im.surface_add_vertex(p[0])
			_im.surface_set_color(Color(color.r * 1.6, color.g * 1.6, color.b * 1.6, a * 0.95))
			_im.surface_add_vertex(p[1])
		_im.surface_end()
	if _finishing and _points.is_empty():
		queue_free()
