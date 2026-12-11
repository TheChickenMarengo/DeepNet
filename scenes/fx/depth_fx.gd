class_name DepthFX
extends MeshInstance3D
## Distance blur and colour bleed over the 3D world (not the UI): far things
## go soft and smear sideways. Follows whichever camera is active.

const SHADER := preload("res://shaders/depth_blur.gdshader")

var mat: ShaderMaterial


func _init() -> void:
	name = "DepthFX"
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	mesh = q
	mat = ShaderMaterial.new()
	mat.shader = SHADER
	material_override = mat
	extra_cull_margin = 16384.0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d() if get_viewport() else null
	if cam:
		global_transform = cam.global_transform.translated_local(Vector3(0, 0, -1.0))


func configure(enabled: bool, strength: float) -> void:
	visible = enabled and strength > 0.0
	mat.set_shader_parameter("strength", strength)
