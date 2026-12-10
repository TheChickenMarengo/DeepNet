class_name OrbitPreview
extends SubViewportContainer
## A small 3D stage showing a persona body. Drag to orbit, scroll to zoom.

var viewport: SubViewport
var stage: Node3D
var camera: Camera3D
var body: Node3D
var yaw := 0.6
var pitch := -0.15
var distance := 3.4



func _init() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	add_child(viewport)
	stage = Node3D.new()
	viewport.add_child(stage)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.02, 0.03, 0.08)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.4, 0.45, 0.7)
	e.ambient_light_energy = 0.6
	e.glow_enabled = true
	e.glow_intensity = 0.9
	e.glow_bloom = 0.15
	env.environment = e
	stage.add_child(env)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-40, 30, 0)
	light.light_energy = 0.8
	stage.add_child(light)
	var floor_ring := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.9
	t.outer_radius = 0.95
	floor_ring.mesh = t
	floor_ring.position.y = -1.35
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = Color(0.25, 0.95, 1.0, 0.5)
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	floor_ring.material_override = fm
	stage.add_child(floor_ring)
	camera = Camera3D.new()
	camera.fov = 45.0
	stage.add_child(camera)
	_place_camera()


func show_look(look: PersonaLook, deck: DeckDef) -> void:
	var rot := body.rotation.y if body else 0.0
	if body:
		body.queue_free()
		stage.remove_child(body)
	body = RigBuilder.build(look, deck, OS.has_feature("web"))
	body.rotation.y = rot
	body.position.y = -1.3
	stage.add_child(body)
	_seq = []
	_play("Idle")


## A short show of the moves: jog, jump, roll, cast, back to idle.
func move_test() -> void:
	_seq = [["Jog_Fwd", 1.2], ["Jump_Start", 0.5], ["Jump", 0.4], ["Roll", 1.0], ["Spell_Simple_Shoot", 1.3], ["Idle", 0.0]]
	_seq_t = 0.0
	_play(_seq[0][0])


var _seq: Array = []
var _seq_t := 0.0


func _play(clip: String) -> void:
	var ap := RigBuilder.animation_player(body) if body else null
	if ap and ap.has_animation(clip):
		ap.play(clip, 0.2)


func _process(delta: float) -> void:
	if body == null or _seq.is_empty():
		return
	_seq_t += delta
	if _seq_t >= _seq[0][1] and _seq[0][1] > 0.0:
		_seq.pop_front()
		_seq_t = 0.0
		if not _seq.is_empty():
			_play(_seq[0][0])


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
		yaw -= event.relative.x * 0.01
		pitch = clampf(pitch - event.relative.y * 0.01, -1.2, 1.2)
		_place_camera()
		accept_event()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance = maxf(distance - 0.3, 2.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance = minf(distance + 0.3, 8.0)
		_place_camera()


func _place_camera() -> void:
	var dir := Vector3(sin(yaw) * cos(pitch), -sin(pitch), cos(yaw) * cos(pitch))
	var target := Vector3(0, -0.4, 0)
	var pos := dir * distance + target
	camera.transform = Transform3D(Basis.looking_at(target - pos), pos)
