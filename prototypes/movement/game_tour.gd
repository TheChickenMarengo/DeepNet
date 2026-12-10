extends SceneTree
## Records a playthrough of the real game with an autopilot steering the
## persona: title -> briefing -> grid (highway ride to Kessler-Mori) -> host
## (rooms, operations, fights) -> result.
## godot --path . --fixed-fps 30 --write-movie out.avi -s prototypes/movement/game_tour.gd
## SEED picks the run's dice; DEBUG=1 prints progress.

var main: Main
var t := 0.0
var step_t := 0.0
var steps: Array = []
var debug := OS.get_environment("DEBUG") == "1"
var seed_value := int(OS.get_environment("SEED")) if OS.get_environment("SEED") != "" else 3
var _fight_t := 0.0
var _end_t := -1.0
var _ready_done := false
var _stuck_t := 0.0
var _last_pos := Vector3.ZERO


func _setup() -> void:
	LookStore.dir = "user://tour_looks"
	LookStore.clear_all()
	var l := PersonaLook.default_look()
	l.kit = &"punk"
	l.primary = Color(0.36, 1.0, 0.45)
	l.accent = Color(1.0, 0.18, 0.35)
	l.trail = &"ribbon"
	LookStore.save_current(l.clamped())
	var s = get_root().get_node_or_null("Settings")
	if s:
		s.show_dice = true
	main = load("res://scenes/main/main.tscn").instantiate()
	get_root().add_child(main)
	steps = [
		_wait(3.0),
		func(): main._jack_in(); return true,
		_wait(2.5),
		func(): main.show_grid(); return true,
		_wait(1.0),
		func(): return _go(Vector3(6, 0, 6)),
		func(): _p().intent.jump_pressed = true; return true,
		_wait(0.3),
		func(): return _p().move_state != &"ride" and _p().is_on_floor(),
		func(): return _go(Vector3(0, 0, -210)),
		func(): main.world.set_near("Kessler-Mori Financial"); main.world.try_interact(); return true,
		_wait(1.0),
		func():
			main.run.dice = Dice.new(seed_value)
			if debug:
				main.run.dice_log.connect(func(l): print("  [%.1f] %s" % [t, l]))
				main.run.tally_changed.connect(func(v): print("  [%.1f] tally %d" % [t, v]))
			return true,
		_wait(1.0),
		func(): main.ops_menu.open(); return true,
		_wait(1.2),
		func(): main.ops_menu.close(); return _op(&"log_on"),
		_until(&"log_on"),
		_until(&"analyze"),
		func(): return _go(Vector3(0, 0, -6)),
		func(): return _go(Vector3(0, 0, -30)),
		func(): return _go(Vector3(0, 0, -50)),
		func(): return _go(Vector3(-12, 0, -53.5)),
		func(): return _go(Vector3(-38, 0, -53.5)),
		_until(&"locate"),
		func(): return _go(Vector3(-12, 0, -53.5)),
		func(): return _go(Vector3(0, 0, -72)),
		func(): return _go(Vector3(0, -14, -100)),
		func(): return _go(Vector3(0, -14, -104)),
		_until(&"decrypt"),
		_until(&"download"),
		_log_off,
		_wait(40.0),
	]


func _p() -> Persona:
	return main.world.persona if main.world and "persona" in main.world else null


func _wait(s: float) -> Callable:
	var left := [s]
	return func():
		left[0] -= _dt
		return left[0] <= 0.0


var _dt := 0.0


func _op(op: StringName) -> bool:
	if main.run == null or main.run.ended:
		return true
	if main.run.encounter != null or main.run.is_operating():
		return false
	main.run.start_operation(op, 2)
	return true


## Runs an operation until it succeeds, retrying failures like a player would.
func _until(op: StringName) -> Callable:
	return func() -> bool:
		var r: RunState = main.run
		if r == null or r.ended:
			return true
		var done := {&"log_on": r.logged_on, &"analyze": r.analyzed, &"locate": r.file_located,
			&"decrypt": r.file_decrypted, &"download": r.has_file}
		if done.get(op, false):
			return true
		if r.encounter == null and not r.is_operating():
			r.start_operation(op, r.hacking_pool())
		return false


func _op_done() -> bool:
	return main.run == null or main.run.ended or (not main.run.is_operating() and main.run.encounter == null)


func _log_off() -> bool:
	if main.run == null or main.run.ended or main.state == &"result":
		return true
	if not main.run.is_operating() and main.run.encounter == null:
		main.run.start_operation(&"log_off", 2)
	return false


## Steer toward a point on foot: face it, sprint, jump if blocked.
func _go(target: Vector3) -> bool:
	var p := _p()
	if p == null:
		return false
	if main.run and (main.run.encounter != null or main.run.ended):
		_stop()
		return main.run.ended
	var to := target - p.global_position
	var flat := Vector2(to.x, to.z)
	if flat.length() < 2.0:
		_stop()
		return true
	var yaw := atan2(-to.x, -to.z)
	p.pivot.rotation.y = lerp_angle(p.pivot.rotation.y, yaw, clampf(_dt * 4.0, 0, 1))
	p.pivot.rotation.x = -0.18
	p.intent.move = Vector2(0, 1) if absf(angle_difference(p.pivot.rotation.y, yaw)) < 0.8 else Vector2.ZERO
	p.intent.sprint = true
	p.intent.jump_held = true
	if p.global_position.distance_to(_last_pos) < 0.02 and p.intent.move != Vector2.ZERO:
		_stuck_t += _dt
		if _stuck_t > 0.3 and p.is_on_floor():
			p.intent.jump_pressed = true
			_stuck_t = 0.0
	else:
		_stuck_t = 0.0
	_last_pos = p.global_position
	return false


func _stop() -> void:
	var p := _p()
	if p:
		p.intent.move = Vector2.ZERO
		p.intent.sprint = false


func _process(delta: float) -> bool:
	if not _ready_done:
		_ready_done = true
		_setup()
		return false
	_dt = delta
	t += delta
	var p := _p()
	if p:
		p.use_player_input = false
	# Fights: pick Attack every 1.6 s so the panel can be read.
	if main.run and main.run.encounter != null:
		_stop()
		_fight_t += delta
		if _fight_t > 1.6:
			_fight_t = 0.0
			main.encounter_panel.act_pressed(&"attack")
		return false
	_fight_t = 0.0
	if main.state == &"result":
		if _end_t < 0.0:
			_end_t = t
			print("RESULT %s at %.1f" % [main.result_title(), t])
		if t - _end_t > 5.0:
			quit()
		return false
	if steps.is_empty() or t > 200.0:
		print("TIMEOUT step=%d t=%.1f state=%s" % [steps.size(), t, main.state])
		quit()
		return false
	if steps[0].call():
		steps.pop_front()
		if debug:
			var where := p.global_position if p else Vector3.ZERO
			print("t=%.1f steps_left=%d pos=%s node=%s tally=%s" % [t, steps.size(), where, main.run.current_node if main.run else "-", main.run.tally.value if main.run else "-"])
	return false
