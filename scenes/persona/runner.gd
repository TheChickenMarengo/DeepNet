class_name Runner
extends CharacterBody3D
## On-foot persona movement, anime style: run, sprint, slide, jump, double
## jump, air dash, wall run, vault, ride data highways, plus movement
## programs (rules sheet §3a). Replaces free flight (owner decision 2026-12-10).
## The origin is at the feet. Forward is -Z of the camera pivot's yaw.
## Tests and autopilots drive `intent` directly and call step().

signal noise                                   # a loud move: IC hear it
signal landed(fall_height: float)
signal program_used(id: StringName, ran: bool)
signal double_jumped

const RAIL_GROUP := &"deep_rail"
const ANCHOR_GROUP := &"deep_anchor"

const RUN_SPEED := 9.0
const SPRINT_SPEED := 14.0
const GROUND_ACCEL := 70.0
const GROUND_FRICTION := 55.0
const AIR_ACCEL := 24.0
const GRAVITY := 32.0
const FALL_GRAVITY := 44.0
const JUMP_VELOCITY := 11.6           # about 2.1 m
const DOUBLE_JUMP_VELOCITY := 10.5
const COYOTE_TIME := 0.12
const JUMP_BUFFER := 0.12
const DASH_SPEED := 26.0
const DASH_TIME := 0.18
const DASH_COOLDOWN := 0.7
const SLIDE_BOOST := 17.0
const SLIDE_TIME := 0.75
const SLIDE_FRICTION := 7.0
const WALLRUN_MIN_SPEED := 5.0
const WALLRUN_TIME := 1.1
const WALLRUN_GRAVITY := 5.0
const WALLRUN_MAX_FALL := 2.5
const WALLRUN_CLIMB := 7.0
const WALLJUMP_UP := 10.5
const WALLJUMP_OUT := 8.0
const VAULT_HEIGHT := 1.3
const VAULT_VELOCITY := 10.0
const VAULT_TIME := 0.3
const HARD_LANDING := 6.0
const RIDE_SPEED := 24.0              # the speed you merge in at
const STREAM_SPEED := 62.0            # full speed once merged with a data stream
const MERGE_TIME := 0.32              # seconds to slide onto the stream and reach full speed
const STREAM_EXIT_SPEED := 26.0       # thrown out forward at no more than this
const RAIL_CATCH := 1.6
const TETHER_SPEED := 34.0
const HANG_TIME := 1.5
const BODY_CENTER := 0.9


class Intent:
	var move := Vector2.ZERO           # x right, y forward
	var jump_pressed := false
	var jump_held := false
	var sprint := false
	var slide_pressed := false
	var dash_pressed := false
	var program_pressed := -1          # slot 0..3, or -1


var intent := Intent.new()
var use_player_input := true
var with_camera := true
var input_enabled := true:
	set(v):
		input_enabled = v
		if not v:
			intent = Intent.new()
			velocity = Vector3.ZERO

## &"ground", &"air", &"slide", &"dash", &"wallrun", &"ride", &"zip", &"hang"
var move_state: StringName = &"ground"
var jumps_used := 0
var air_dashes := 0
var wall_normal := Vector3.ZERO
var facing := Vector3.FORWARD

## Movement programs: [{id, rating}] in key order 1–4.
var programs: Array[Dictionary] = []
## Returns a MoveResult (RunState.run_move_program in a run). Unset = always runs.
var program_handler: Callable

var pivot: Node3D
var spring: SpringArm3D
var camera: Camera3D
var visual: Node3D

var _coyote := 0.0
var _buffer := 0.0
var _dash_t := 0.0
var _dash_cd := 0.0
var _slide_t := 0.0
var _wall_t := 0.0
var _wall_cd := 0.0
var _off_wall := 0.0
var _rail: Path3D
var _rail_offset := 0.0
var _rail_dir := 1.0
var _rail_cd := 0.0
var _left_rail_cd := 0.0
var _left_rail: Path3D            # the rail you just left can't catch you again for a moment
var _ride_noise := 0.0
## Seconds since you merged with the stream you're on (the animator uses it).
var ride_time := 0.0
var _merge_offset := Vector3.ZERO
var _zip_target := Vector3.ZERO
var _hang_t := 0.0
var _air_peak := 0.0
var _was_on_floor := true
var _pre_flat := Vector3.ZERO     # horizontal velocity before the last slide
var _spent_wall := Vector3.ZERO
var _vault_t := 0.0
var _vault_push := Vector3.ZERO   # a wall you ran out on can't be caught again until you land
var _cooldowns := {}
var _active := {}
var _flags := {}                  # short-lived animation cues: name -> seconds left


func _ready() -> void:
	motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	floor_snap_length = 0.3
	floor_max_angle = deg_to_rad(50)
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	shape.shape = capsule
	shape.position.y = BODY_CENTER
	add_child(shape)
	visual = Node3D.new()
	visual.name = "Visual"
	add_child(visual)
	pivot = Node3D.new()
	pivot.name = "CameraPivot"
	pivot.position.y = 1.5
	add_child(pivot)
	if with_camera:
		spring = SpringArm3D.new()
		spring.spring_length = 4.2
		spring.add_excluded_object(get_rid())
		pivot.add_child(spring)
		camera = Camera3D.new()
		camera.fov = 72.0
		spring.add_child(camera)
	_air_peak = global_position.y


# --- programs -------------------------------------------------------------------

func load_program(id: StringName, rating: int) -> void:
	programs.append({"id": id, "rating": rating})


func cooldown_left(id: StringName) -> float:
	return _cooldowns.get(id, 0.0)


func active_left(id: StringName) -> float:
	return _active.get(id, 0.0)


func is_active(id: StringName) -> bool:
	return active_left(id) > 0.0


func _rating(id: StringName) -> int:
	for p in programs:
		if p.id == id:
			return p.rating
	return 0


func _use_program(slot: int) -> void:
	if slot < 0 or slot >= programs.size():
		return
	var id: StringName = programs[slot].id
	var rating: int = programs[slot].rating
	if cooldown_left(id) > 0.0:
		return
	# Refused before the roll when it could do nothing: no wasted tally.
	if id == &"tether" and _nearest_anchor(MovePrograms.tether_range(rating)) == null:
		return
	if id == &"blink" and (move_state == &"ride" or move_state == &"zip"):
		return
	var ran := true
	if program_handler.is_valid():
		var r: MoveResult = program_handler.call(id)
		ran = r != null and r.ran
	_cooldowns[id] = MovePrograms.cooldown(id)
	program_used.emit(id, ran)
	if not ran:
		return
	# With a handler the run raises the noise itself (RunState.run_move_program).
	if MovePrograms.is_loud(id) and not program_handler.is_valid():
		noise.emit()
	match id:
		&"blink":
			var dir := _wish_dir()
			if dir == Vector3.ZERO:
				dir = _camera_forward()
			var hop := dir * MovePrograms.blink_distance(rating)
			var hit := move_and_collide(hop, true)   # stop at walls, never inside them
			global_position += hit.get_travel() if hit else hop
			_flags[&"blink"] = 0.25
		&"tether":
			var a := _nearest_anchor(MovePrograms.tether_range(rating))
			if a != null:
				_zip_target = a.global_position - Vector3.UP * BODY_CENTER
				move_state = &"zip"
		_:
			_active[id] = MovePrograms.duration(id, rating)


func _nearest_anchor(reach: float) -> Node3D:
	var best: Node3D = null
	var best_d := reach
	var c := global_position + Vector3.UP * BODY_CENTER
	for n in get_tree().get_nodes_in_group(ANCHOR_GROUP):
		var d := c.distance_to((n as Node3D).global_position)
		if d <= best_d:
			best_d = d
			best = n
	return best


# --- input ------------------------------------------------------------------------

func _read_player_input() -> void:
	if not use_player_input:
		return
	if not input_enabled:
		intent = Intent.new()
		return
	intent.move = Vector2(Input.get_axis("move_left", "move_right"), Input.get_axis("move_back", "move_forward"))
	intent.jump_pressed = Input.is_action_just_pressed("jump")
	intent.jump_held = Input.is_action_pressed("jump")
	intent.sprint = Input.is_action_pressed("sprint")
	intent.slide_pressed = Input.is_action_just_pressed("slide")
	intent.dash_pressed = Input.is_action_just_pressed("dash")
	intent.program_pressed = -1
	for i in 4:
		if Input.is_action_just_pressed("program_%d" % (i + 1)):
			intent.program_pressed = i


func _unhandled_input(event: InputEvent) -> void:
	if not use_player_input or not input_enabled or pivot == null:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		pivot.rotation.x = clampf(pivot.rotation.x - event.screen_relative.y * 0.004, deg_to_rad(-70), deg_to_rad(50))
		pivot.rotation.y -= event.screen_relative.x * 0.004


func _camera_forward() -> Vector3:
	var yaw := pivot.rotation.y if pivot else 0.0
	return Vector3(-sin(yaw), 0, -cos(yaw))


func _wish_dir() -> Vector3:
	if intent.move == Vector2.ZERO:
		return Vector3.ZERO
	var fwd := _camera_forward()
	var right := Vector3(-fwd.z, 0, fwd.x)
	return (right * intent.move.x + fwd * intent.move.y).normalized() * minf(intent.move.length(), 1.0)


func _physics_process(delta: float) -> void:
	_read_player_input()
	if not input_enabled:
		return   # frozen (encounters): no drift, no falls, timers held
	step(delta)


## Puts the runner somewhere without it counting as a fall or a landing.
func teleport(to: Vector3) -> void:
	global_position = to
	velocity = Vector3.ZERO
	move_state = &"air"
	_air_peak = to.y
	_was_on_floor = false


# --- the step ---------------------------------------------------------------------

func step(delta: float) -> void:
	_step(delta)
	# Presses are one-shot: consume them so a press is never seen twice.
	intent.jump_pressed = false
	intent.dash_pressed = false
	intent.slide_pressed = false
	intent.program_pressed = -1


func _step(delta: float) -> void:
	_tick_timers(delta)
	if intent.program_pressed >= 0:
		_use_program(intent.program_pressed)
	if intent.jump_pressed:
		_buffer = JUMP_BUFFER
	match move_state:
		&"dash":
			_dash_step(delta)
		&"ride":
			_ride_step(delta)
			return
		&"zip":
			_zip_step(delta)
			return
		&"hang":
			_hang_step(delta)
			return
		_:
			_normal_step(delta)
	_pre_flat = Vector3(velocity.x, 0, velocity.z)
	move_and_slide()
	_after_move(delta)


func _tick_timers(delta: float) -> void:
	for d in [_cooldowns, _active, _flags]:
		for k in d.keys():
			d[k] = maxf(0.0, d[k] - delta)
	_dash_cd = maxf(0.0, _dash_cd - delta * (2.0 if is_active(&"overclock") else 1.0))
	_buffer = maxf(0.0, _buffer - delta)
	_wall_cd = maxf(0.0, _wall_cd - delta)
	_rail_cd = maxf(0.0, _rail_cd - delta)
	_left_rail_cd = maxf(0.0, _left_rail_cd - delta)
	_vault_t = maxf(0.0, _vault_t - delta)


func _speed_mult() -> float:
	return MovePrograms.speed_multiplier(_rating(&"overclock")) if is_active(&"overclock") else 1.0


func _jump_mult() -> float:
	return MovePrograms.jump_multiplier(_rating(&"gravity")) if is_active(&"gravity") else 1.0


func _max_jumps() -> int:
	return 3 if is_active(&"gravity") else 2


func _normal_step(delta: float) -> void:
	var on_floor := is_on_floor()
	var wish := _wish_dir()
	if on_floor:
		_coyote = COYOTE_TIME
		jumps_used = 0
		air_dashes = 0
		if move_state != &"slide":
			move_state = &"ground"
	else:
		_coyote = maxf(0.0, _coyote - delta)
		if move_state == &"ground" or (move_state == &"slide" and not on_floor):
			move_state = &"air"
	var flat := Vector3(velocity.x, 0, velocity.z)
	# Dash: any time on the ground, once per airtime.
	if intent.dash_pressed and _dash_cd <= 0.0 and (on_floor or air_dashes < 1):
		var dir := wish.normalized() if wish != Vector3.ZERO else (flat.normalized() if flat.length() > 0.5 else _camera_forward())
		velocity = dir * DASH_SPEED
		_dash_t = DASH_TIME
		_dash_cd = DASH_COOLDOWN
		if not on_floor:
			air_dashes += 1
			noise.emit()
		move_state = &"dash"
		return
	# Slide: only out of a sprint.
	if intent.slide_pressed and on_floor and intent.sprint and flat.length() > RUN_SPEED + 1.0 and move_state != &"slide":
		move_state = &"slide"
		_slide_t = SLIDE_TIME
		var boosted := flat.normalized() * maxf(flat.length() + 3.0, SLIDE_BOOST)
		velocity.x = boosted.x
		velocity.z = boosted.z
		flat = boosted
	# Horizontal movement.
	if _vault_t > 0.0:
		flat = _vault_push                   # the mantle keeps carrying you over
	elif move_state == &"slide":
		_slide_t -= delta
		flat = flat.move_toward(flat.normalized() * RUN_SPEED, SLIDE_FRICTION * delta)
		if _slide_t <= 0.0:
			move_state = &"ground"
	elif move_state == &"wallrun":
		flat -= wall_normal * flat.dot(wall_normal)
		flat -= wall_normal * 2.0            # keep contact with the wall
	else:
		var top := (SPRINT_SPEED if intent.sprint else RUN_SPEED) * _speed_mult()
		var target := wish * top
		var accel := GROUND_ACCEL if on_floor else AIR_ACCEL
		if on_floor and wish == Vector3.ZERO:
			accel = GROUND_FRICTION
		flat = flat.move_toward(target, accel * delta) if (on_floor or wish != Vector3.ZERO) else flat
	velocity.x = flat.x
	velocity.z = flat.z
	# Jumps.
	if _buffer > 0.0:
		if on_floor or (_coyote > 0.0 and jumps_used == 0):
			velocity.y = JUMP_VELOCITY * _jump_mult()
			jumps_used = 1
			_coyote = 0.0
			_buffer = 0.0
			if move_state == &"slide":
				move_state = &"air"
			move_state = &"air"
			_flags[&"jump"] = 0.2
		elif move_state == &"wallrun":
			velocity = wall_normal * WALLJUMP_OUT + Vector3(velocity.x, 0, velocity.z) * 0.7
			velocity.y = WALLJUMP_UP * _jump_mult()
			move_state = &"air"
			_wall_cd = 0.3
			jumps_used = 1
			_buffer = 0.0
			_flags[&"walljump"] = 0.3
		elif jumps_used < _max_jumps():
			jumps_used = maxi(jumps_used, 1) + 1
			velocity.y = DOUBLE_JUMP_VELOCITY * _jump_mult()
			_buffer = 0.0
			_flags[&"flip"] = 0.45
			double_jumped.emit()
	# Gravity.
	if move_state == &"wallrun":
		var climbing := is_active(&"wallwalker") and intent.jump_held and wish.dot(-wall_normal) > 0.3
		if climbing:
			velocity.y = WALLRUN_CLIMB
		else:
			var wg := GRAVITY if velocity.y > 0.0 else WALLRUN_GRAVITY
			velocity.y = maxf(velocity.y - wg * delta, -WALLRUN_MAX_FALL)
	elif not on_floor or velocity.y > 0.0:
		var g := GRAVITY if (velocity.y > 0.0 and (intent.jump_held or _vault_t > 0.0)) else FALL_GRAVITY
		if velocity.y < 0.0 and is_active(&"gravity") and intent.jump_held:
			g *= 0.35
		velocity.y -= g * delta


func _dash_step(delta: float) -> void:
	_dash_t -= delta
	velocity.y = 0.0
	if _dash_t <= 0.0:
		# Keep most of the burst: dashes should flow into the next move.
		var flat := Vector3(velocity.x, 0, velocity.z)
		flat = flat.normalized() * maxf(flat.length() * 0.6, RUN_SPEED)
		velocity.x = flat.x
		velocity.z = flat.z
		move_state = &"ground" if is_on_floor() else &"air"


func _after_move(delta: float) -> void:
	var on_floor := is_on_floor()
	# Landing.
	if not on_floor:
		_air_peak = maxf(_air_peak, global_position.y)
	elif not _was_on_floor:
		var fall := _air_peak - global_position.y
		landed.emit(fall)
		_flags[&"land"] = 0.18 if fall < 3.0 else 0.32
		if fall > HARD_LANDING:
			noise.emit()
		if move_state == &"wallrun":
			move_state = &"ground"
	if on_floor:
		_air_peak = global_position.y
		_spent_wall = Vector3.ZERO
	_was_on_floor = on_floor
	var flat := Vector3(velocity.x, 0, velocity.z)
	# Wall run: catch a wall while airborne and moving fast enough.
	if move_state == &"wallrun":
		if is_on_wall():
			_off_wall = 0.0
			wall_normal = get_wall_normal()
		else:
			_off_wall += delta
		if not is_active(&"wallwalker"):
			_wall_t -= delta
		if _wall_t <= 0.0 or _off_wall > 0.12 or on_floor:
			move_state = &"ground" if on_floor else &"air"
			_wall_cd = 0.3
			_spent_wall = wall_normal
	elif move_state == &"air" and not on_floor and is_on_wall() and _wall_cd <= 0.0:
		var n := get_wall_normal()
		var along := absf(_pre_flat.normalized().dot(n)) < 0.75    # running along the wall, not into it
		if absf(n.y) < 0.3 and along and _vault_t <= 0.0 and _pre_flat.length() > WALLRUN_MIN_SPEED \
				and velocity.y > -8.0 and n.dot(_spent_wall) < 0.9:
			move_state = &"wallrun"
			wall_normal = n
			_wall_t = WALLRUN_TIME
			_off_wall = 0.0
			velocity.y = clampf(velocity.y, 1.0, 3.5)   # a short lift, then a slow slide
	# Vault: running into something low.
	if on_floor and is_on_wall() and move_state in [&"ground", &"slide"] and _pre_flat.length() > 3.0:
		var n := get_wall_normal()
		var into := _wish_dir().dot(-n)
		if absf(n.y) < 0.3 and into > 0.4:
			var up := global_transform.translated(Vector3.UP * VAULT_HEIGHT)
			if not test_move(up, -n * 0.8):
				velocity.y = VAULT_VELOCITY
				_vault_push = -n * maxf(_pre_flat.length() * 0.8, 6.0)
				velocity.x = _vault_push.x
				velocity.z = _vault_push.z
				_vault_t = VAULT_TIME
				move_state = &"air"
				_flags[&"vault"] = 0.45
	# Data highways.
	if not on_floor and move_state in [&"air", &"dash", &"wallrun"] and _rail_cd <= 0.0:
		_try_catch_rail()
	if flat.length() > 0.5:
		facing = flat.normalized()


func _try_catch_rail() -> void:
	var reach := RAIL_CATCH * (2.0 if is_active(&"railrider") else 1.0)
	var c := global_position + Vector3.UP * BODY_CENTER
	for n in get_tree().get_nodes_in_group(RAIL_GROUP):
		var path := n as Path3D
		if path == null or path.curve == null or (path == _left_rail and _left_rail_cd > 0.0):
			continue
		var local := path.to_local(c)
		var closest := path.curve.get_closest_point(local)
		if path.to_global(closest).distance_to(c) > reach:
			continue
		_rail = path
		_rail_offset = path.curve.get_closest_offset(local)
		var ahead := path.to_global(path.curve.sample_baked(minf(_rail_offset + 1.0, path.curve.get_baked_length())))
		var tangent := (ahead - path.to_global(closest)).normalized()
		var flat := Vector3(velocity.x, 0, velocity.z)
		var heading := flat if flat.length() > 0.5 else _wish_dir()
		if heading == Vector3.ZERO:
			heading = _camera_forward()
		_rail_dir = 1.0 if heading.dot(tangent) >= 0.0 else -1.0
		# You merge: from where you caught it, ease onto the stream's centre.
		_merge_offset = global_position - path.to_global(closest)
		ride_time = 0.0
		move_state = &"ride"
		_ride_noise = 0.0
		noise.emit()
		return


func _ride_step(delta: float) -> void:
	var curve := _rail.curve
	var length := curve.get_baked_length()
	ride_time += delta
	var k := smoothstep(0.0, MERGE_TIME, ride_time)
	var speed := lerpf(RIDE_SPEED, STREAM_SPEED, k) * (1.3 if is_active(&"railrider") else 1.0)
	_rail_offset += _rail_dir * speed * delta
	var p := _rail.to_global(curve.sample_baked(clampf(_rail_offset, 0.0, length)))
	var ahead := _rail.to_global(curve.sample_baked(clampf(_rail_offset + _rail_dir, 0.0, length)))
	var behind := _rail.to_global(curve.sample_baked(clampf(_rail_offset - _rail_dir, 0.0, length)))
	var tangent := (ahead - behind).normalized()   # still valid at the very end of the rail
	global_position = p + _merge_offset * (1.0 - k)
	velocity = tangent * speed
	_ride_noise += delta
	if _ride_noise >= 1.0:
		_ride_noise = 0.0
		noise.emit()
	var off_end := _rail_offset <= 0.0 or _rail_offset >= length
	if _buffer > 0.0 or off_end:
		_buffer = 0.0
		velocity = tangent * minf(speed * 0.8, STREAM_EXIT_SPEED)
		velocity.y = JUMP_VELOCITY * 0.8
		move_state = &"air"
		jumps_used = 1
		air_dashes = 0
		_rail_cd = 0.25
		_left_rail_cd = 1.2
		_left_rail = _rail
		_air_peak = global_position.y
		_was_on_floor = false
	if tangent.length() > 0.1:
		facing = Vector3(tangent.x, 0, tangent.z).normalized()


func _zip_step(delta: float) -> void:
	var to := _zip_target - global_position
	var stepv := TETHER_SPEED * delta
	if to.length() <= stepv:
		global_position = _zip_target
		velocity = Vector3.ZERO
		move_state = &"hang"
		_hang_t = HANG_TIME
		jumps_used = 1
		air_dashes = 0
		return
	velocity = to.normalized() * TETHER_SPEED
	global_position += velocity * delta


func _hang_step(delta: float) -> void:
	_hang_t -= delta
	velocity = Vector3.ZERO
	if _buffer > 0.0:
		_buffer = 0.0
		velocity = _camera_forward() * 6.0 + Vector3.UP * JUMP_VELOCITY
		move_state = &"air"
		_air_peak = global_position.y
		_was_on_floor = false
	elif _hang_t <= 0.0:
		move_state = &"air"
		_air_peak = global_position.y
		_was_on_floor = false


# --- for the animator ---------------------------------------------------------------

## A short-lived cue (jump, flip, land, vault, walljump, blink), or 0.
func cue(name: StringName) -> float:
	return _flags.get(name, 0.0)


func horizontal_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()
