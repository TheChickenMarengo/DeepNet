class_name Persona
extends CharacterBody3D
## The decker's persona: free 6-direction flight with a third-person spring-arm camera.
## Children are built in code so the .tscn stays trivial.

const MAX_SPEED := 14.0
const ACCEL := 30.0
const DRAG := 4.0
const CAMERA_DISTANCE := 4.0
const CAMERA_HEIGHT := 1.2

@export var mouse_sensitivity := 0.004
@export var tilt_limit := deg_to_rad(80.0)
@export var body_color := Color(0.25, 0.95, 1.0)

var input_enabled := true:
	set(v):
		input_enabled = v
		if not v:
			velocity = Vector3.ZERO

var pivot: Node3D
var spring: SpringArm3D
var camera: Camera3D
var visual: Node3D


func _ready() -> void:
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	shape.shape = capsule
	add_child(shape)
	visual = _build_body()
	add_child(visual)
	pivot = Node3D.new()
	pivot.name = "CameraPivot"
	pivot.position.y = CAMERA_HEIGHT
	add_child(pivot)
	spring = SpringArm3D.new()
	spring.spring_length = CAMERA_DISTANCE
	spring.add_excluded_object(get_rid())
	pivot.add_child(spring)
	camera = Camera3D.new()
	camera.fov = 70.0
	spring.add_child(camera)


func _build_body() -> Node3D:
	var root := Node3D.new()
	root.name = "Body"
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(body_color, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = body_color
	mat.emission_energy_multiplier = 2.5
	var parts := [
		[SphereMesh.new(), Vector3(0, 0.7, 0), Vector3.ONE * 0.38],
		[CapsuleMesh.new(), Vector3(0, 0.0, 0), Vector3(0.55, 0.6, 0.35)],
		[CapsuleMesh.new(), Vector3(-0.42, 0.05, 0), Vector3(0.14, 0.45, 0.14)],
		[CapsuleMesh.new(), Vector3(0.42, 0.05, 0), Vector3(0.14, 0.45, 0.14)],
	]
	for p in parts:
		var mi := MeshInstance3D.new()
		mi.mesh = p[0]
		mi.position = p[1]
		mi.scale = p[2]
		mi.material_override = mat
		root.add_child(mi)
	var trail := GPUParticles3D.new()
	trail.amount = 48
	trail.lifetime = 0.8
	trail.local_coords = false
	var pm := ParticleProcessMaterial.new()
	pm.gravity = Vector3.ZERO
	pm.initial_velocity_min = 0.1
	pm.initial_velocity_max = 0.4
	pm.scale_min = 0.05
	pm.scale_max = 0.12
	pm.color = body_color
	trail.process_material = pm
	var dot := SphereMesh.new()
	dot.radius = 0.5
	dot.height = 1.0
	dot.material = mat
	trail.draw_pass_1 = dot
	trail.position = Vector3(0, -0.4, 0.2)
	root.add_child(trail)
	return root


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled or pivot == null:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		pivot.rotation.x = clampf(pivot.rotation.x - event.screen_relative.y * mouse_sensitivity, -tilt_limit, tilt_limit)
		pivot.rotation.y -= event.screen_relative.x * mouse_sensitivity


## Desired direction from the move actions, in camera space.
func input_direction() -> Vector3:
	var local := Vector3(
		Input.get_axis("move_left", "move_right"),
		Input.get_axis("move_down", "move_up"),
		Input.get_axis("move_forward", "move_back"))
	if local == Vector3.ZERO:
		return Vector3.ZERO
	var b := pivot.global_transform.basis if pivot else global_transform.basis
	var dir := b.x * local.x + Vector3.UP * local.y + b.z * local.z
	return dir.normalized()


func step(delta: float, dir: Vector3) -> void:
	if not input_enabled:
		velocity = Vector3.ZERO
		return
	if dir == Vector3.ZERO:
		velocity = velocity.move_toward(Vector3.ZERO, velocity.length() * DRAG * delta + 0.01)
	else:
		velocity += dir * ACCEL * delta
		velocity = velocity.limit_length(MAX_SPEED)
	move_and_slide()
	if visual and velocity.length() > 0.5:
		var flat := Vector3(velocity.x, 0, velocity.z)
		if flat.length() > 0.1:
			visual.rotation.y = lerp_angle(visual.rotation.y, atan2(-flat.x, -flat.z), clampf(8.0 * delta, 0, 1))


func _physics_process(delta: float) -> void:
	step(delta, input_direction() if input_enabled else Vector3.ZERO)
