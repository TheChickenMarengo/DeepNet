class_name DistanceFX
extends CanvasLayer
## Distance blur and colour bleed for the 3D world, under the UI. Every frame
## it casts a grid of rays from the active camera to learn how far each part
## of the screen is, and hands that to the blur shader as a small texture.

const SHADER := preload("res://shaders/distance_blur.gdshader")
const FAR := 400.0

var rect: ColorRect
var mat: ShaderMaterial
var cols := 32
var rows := 18
var _img: Image
var _tex: ImageTexture
var _enabled := true
var _frame := 0


func _init() -> void:
	layer = 5          # over the world, under the HUD (10) and the retro screen (50)
	name = "DistanceFX"
	if OS.has_feature("web"):
		cols = 16
		rows = 9
	rect = ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mat = ShaderMaterial.new()
	mat.shader = SHADER
	rect.material = mat
	add_child(rect)
	_img = Image.create(cols, rows, false, Image.FORMAT_RF)
	_img.fill(Color(FAR, 0, 0))
	_tex = ImageTexture.create_from_image(_img)
	mat.set_shader_parameter("depth_map", _tex)


func configure(enabled: bool, strength: float) -> void:
	_enabled = enabled and strength > 0.0
	mat.set_shader_parameter("strength", strength)


## Reads the Settings autoload (when there is one) and keeps following it.
func follow_settings() -> void:
	var s := get_node_or_null("/root/Settings")
	if s == null:
		configure(true, 0.8)
		return
	var apply := func(): configure(s.blur_enabled, s.blur_strength)
	apply.call()
	s.changed.connect(apply)


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d() if get_viewport() else null
	rect.visible = _enabled and cam != null and cam.is_inside_tree()
	if not rect.visible:
		return
	_frame += 1
	if OS.has_feature("web") and _frame % 2 == 1:
		return       # half rate on the web
	sample(cam)


## Fills the depth map: one ray per cell.
func sample(cam: Camera3D) -> void:
	var space := cam.get_world_3d().direct_space_state
	var size := get_viewport().get_visible_rect().size
	var q := PhysicsRayQueryParameters3D.new()
	q.collide_with_areas = false
	for y in rows:
		for x in cols:
			var sp := Vector2((x + 0.5) / cols * size.x, (y + 0.5) / rows * size.y)
			var from := cam.project_ray_origin(sp)
			var dir := cam.project_ray_normal(sp)
			q.from = from
			q.to = from + dir * FAR
			var hit := space.intersect_ray(q)
			var d := FAR if hit.is_empty() else from.distance_to(hit.position)
			_img.set_pixel(x, y, Color(d, 0, 0))
	_tex.update(_img)
