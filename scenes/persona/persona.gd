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
## How the body moves for each motion style. Speed is never affected.
## bob: idle height wobble (m), bob_hz, bank: max roll (rad), turn: turn smoothing rate.
const MOTION := {
	&"smooth": {"bob": 0.05, "bob_hz": 1.5, "bank": 0.25, "turn": 8.0},
	&"twitchy": {"bob": 0.02, "bob_hz": 4.0, "bank": 0.45, "turn": 20.0},
	&"floaty": {"bob": 0.12, "bob_hz": 0.8, "bank": 0.15, "turn": 3.0},
}

var input_enabled := true:
	set(v):
		input_enabled = v
		if not v:
			velocity = Vector3.ZERO

var pivot: Node3D
var spring: SpringArm3D
var camera: Camera3D
var visual: Node3D
var look: PersonaLook
var deck: DeckDef
var trail: PersonaTrail
var _motion: Dictionary = MOTION[&"smooth"]
var _t := 0.0


func _ready() -> void:
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	shape.shape = capsule
	add_child(shape)
	if visual == null:
		apply_look(look if look else PersonaLook.default_look(), deck)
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


## Rebuilds the body (and trail) from a look. Gear touches come from `p_deck`.
func apply_look(p_look: PersonaLook, p_deck: DeckDef = null) -> void:
	look = p_look.clamped()
	deck = p_deck
	_motion = MOTION.get(look.motion, MOTION[&"smooth"])
	var facing := visual.rotation.y if visual else 0.0
	if visual:
		visual.queue_free()
		remove_child(visual)
	visual = PersonaBuilder.build(look, deck, OS.has_feature("web"))
	visual.rotation.y = facing
	add_child(visual)
	if trail:
		trail.queue_free()
		remove_child(trail)
		trail = null
	if look.trail != &"none":
		trail = PersonaTrail.new()
		trail.name = "Trail"
		trail.setup(look.trail, look.glow, visual.get_node("TrailAnchor"))
		add_child(trail)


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
			visual.rotation.y = lerp_angle(visual.rotation.y, atan2(-flat.x, -flat.z), clampf(_motion.turn * delta, 0, 1))


func _physics_process(delta: float) -> void:
	step(delta, input_direction() if input_enabled else Vector3.ZERO)


## Looks only: idle bob and banking into turns.
func _process(delta: float) -> void:
	if visual == null:
		return
	_t += delta
	visual.position.y = sin(_t * TAU * _motion.bob_hz) * _motion.bob
	var side := 0.0
	if velocity.length() > 0.5:
		side = clampf(visual.global_transform.basis.x.dot(velocity) / MAX_SPEED, -1.0, 1.0)
	visual.rotation.z = lerpf(visual.rotation.z, -side * _motion.bank, clampf(4.0 * delta, 0, 1))
