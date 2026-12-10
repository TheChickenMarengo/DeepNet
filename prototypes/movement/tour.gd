extends SceneTree
## Movement look test: an autopilot runs the rooftop course with real rules
## (RunState: program rolls, tally, loud moves, Watcher detection).
## Record: godot --path . --fixed-fps 30 --write-movie run.avi -s prototypes/movement/tour.gd
## SEED env var picks the dice. DEBUG=1 prints positions and states.

const FONT := preload("res://assets/fonts/chakra-petch-latin-700-normal.woff2")
const RETRO := preload("res://prototypes/lookdev/retro_screen.gdshader")

var course: MovementCourse
var runner: Runner
var anim: RunnerAnimator
var run: RunState
var watcher: ICInstance
var t := 0.0
var stage := 0
var stage_t := 0.0
var xbias := 0.0
var going := true
var debug := OS.get_environment("DEBUG") == "1"
var hud_programs: Label
var hud_tally: Label
var hud_log: Label
var hud_move: Label
var hud_banner: Label
var _log: Array[String] = []
var _move_text := ""
var _move_t := 0.0
var _last_state: StringName = &""
var _end_t := -1.0
var _last_ground_y := 20.0


var _ready_done := false


func _initialize() -> void:
	pass


func _setup() -> void:
	var seed_value := int(OS.get_environment("SEED")) if OS.get_environment("SEED") != "" else 5
	var job: JobDef = load("res://data/job_halvorsen_ledger.tres")
	var deck: DeckDef = (load("res://data/deck_premade.tres") as DeckDef).duplicate(true)
	var keep: Array[ProgramDef] = []
	for p in deck.programs:
		if p.id in [&"probe", &"spoof"]:
			keep.append(p)
	for pair in [[&"blink", 4], [&"gravity", 4], [&"railrider", 4], [&"tether", 4]]:
		var p := ProgramDef.new()
		p.id = pair[0]
		p.rating = pair[1]
		keep.append(p)
	deck.programs = keep
	run = RunState.new(job, load("res://data/decker_premade.tres"), deck, Dice.new(seed_value))
	run.dice_log.connect(_add_log)
	run.tally_changed.connect(func(_v): pass)
	watcher = ICInstance.new(load("res://data/ic_watcher.tres"), job.host.ic_rating(), &"entry")
	watcher.state = &"hunting"
	run.ic.append(watcher)
	run.encounter_started.connect(func(_e): _banner("DETECTED · ENCOUNTER"))

	course = MovementCourse.new()
	get_root().add_child(course)
	runner = Runner.new()
	runner.use_player_input = false
	course.add_child(runner)
	runner.position = Vector3(0, 20.1, 0)
	runner.pivot.rotation.x = -0.2
	for p in deck.programs:
		if MovePrograms.is_movement(p.id):
			runner.load_program(p.id, p.rating)
	runner.program_handler = func(id: StringName) -> MoveResult: return run.run_move_program(id)
	runner.noise.connect(run.make_noise)
	runner.program_used.connect(func(id, ran): _say(MovePrograms.label(id).to_upper() + ("" if ran else " · FIZZLED")))
	var rig := LookdevKits.make(&"ghost", Color(0.25, 0.95, 1.0), Color(1.0, 0.3, 0.75))
	(rig.get_node("Fill") as OmniLight3D).light_energy = 3.0
	anim = RunnerAnimator.new()
	get_root().add_child(anim)
	anim.setup(runner, rig)
	_build_hud()


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 1
	get_root().add_child(layer)
	hud_programs = _label(layer, Vector2(40, 34), 18, Color(0.6, 0.95, 1.0))
	hud_tally = _label(layer, Vector2(960, 34), 18, Color(1.0, 0.75, 0.4))
	hud_log = _label(layer, Vector2(40, 560), 15, Color(0.4, 1.0, 0.5))
	hud_move = _label(layer, Vector2(0, 470), 40, Color(1.0, 0.9, 0.6))
	hud_move.size = Vector2(1280, 60)
	hud_move.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_banner = _label(layer, Vector2(0, 300), 52, Color(1.0, 0.25, 0.35))
	hud_banner.size = Vector2(1280, 80)
	hud_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var fx := CanvasLayer.new()
	fx.layer = 2
	get_root().add_child(fx)
	var r := ColorRect.new()
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var sm := ShaderMaterial.new()
	sm.shader = RETRO
	sm.set_shader_parameter("pixel_size", 2.0)
	r.material = sm
	fx.add_child(r)


func _label(parent: Node, pos: Vector2, size: int, col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 6)
	l.position = pos
	parent.add_child(l)
	return l


func _add_log(text: String) -> void:
	if debug: print("LOG ", text)
	_log.append(text)
	while _log.size() > 5:
		_log.pop_front()


func _say(text: String) -> void:
	_move_text = text
	_move_t = 1.2


func _banner(text: String) -> void:
	hud_banner.text = text
	going = false
	_end_t = t


func _press(what: String) -> void:
	match what:
		"jump": runner.intent.jump_pressed = true
		"dash": runner.intent.dash_pressed = true
		"slide": runner.intent.slide_pressed = true
		_: runner.intent.program_pressed = int(what)


## Each stage waits for its condition, acts, and moves on.
func _autopilot() -> void:
	var p := runner.global_position
	var st := runner.move_state
	var next := false
	# Safety: dropping below the last roof mid-gap? Use the spare jump.
	if runner.is_on_floor():
		_last_ground_y = p.y
	match stage:
		0: next = p.z < -29.0 and _do("jump")
		1: next = p.z < -59.0 and _do("jump")
		2: next = runner.velocity.y < 1.0 and _do("jump")                   # double jump over the wider gap
		3:
			if p.z < -84.0:
				xbias = 0.5
			next = p.z < -88.5 and _do("jump")                              # onto the wall
		4: next = (st == &"wallrun" and p.z < -101.0) and _do("jump")       # wall jump off it
		5:
			xbias = 0.0
			next = runner.velocity.y < 0.0 and _do("dash")                   # air dash to the next roof
		6: next = p.z < -137.0 and _do("jump")                              # catch the highway
		7: next = st == &"ride" and stage_t > 0.5 and _do("2")              # Rail Rider: faster
		8: next = p.z < -259.0 and runner.is_on_floor() and _do("3")        # Tether up to the anchor
		9: next = st == &"hang" and stage_t > 0.5 and _do("jump")
		10: next = p.z < -286.5 and runner.is_on_floor() and _do("0")       # Blink through the laser
		11: next = stage_t > 0.2 and _do("jump")
		12: next = stage_t > 0.15 and _do("dash")                           # a loud air dash near the Watcher
		13: next = p.z < -304.0 and runner.is_on_floor() and _do("1")       # Gravity Hack
		14: next = p.z < -309.0 and _do("jump")
		15: next = runner.velocity.y < 2.0 and _do("jump")
		16: next = runner.velocity.y < 2.0 and _do("jump")                  # the third jump
		17:
			if p.z < -334.0 and runner.is_on_floor():
				going = false
				_banner("")
				_say("CLEAR")
				_end_t = t
	if next:
		stage += 1
		stage_t = 0.0


func _do(what: String) -> bool:
	_press(what)
	return true


func _process(delta: float) -> bool:
	if not _ready_done:
		_ready_done = true
		_setup()
		return false
	t += delta
	stage_t += delta
	runner.intent.jump_pressed = false
	runner.intent.dash_pressed = false
	runner.intent.slide_pressed = false
	runner.intent.program_pressed = -1
	if going and t > 1.5:
		runner.intent.move = Vector2(xbias, 1)
		runner.intent.sprint = true
		runner.intent.jump_held = true
		_autopilot()
	else:
		runner.intent.move = Vector2.ZERO
		runner.intent.sprint = false
	run.tick(delta)
	# Scene side of detection: report whether the Watcher can hear you.
	var head := runner.global_position + Vector3.UP * 0.9
	run.report_proximity(watcher, head.distance_to(course.watcher_pos) <= run.detection_radius())
	course.set_detection_radius(run.detection_radius())
	if runner.move_state != _last_state:
		match runner.move_state:
			&"wallrun": _say("WALL RUN")
			&"dash": _say("AIR DASH" if not runner.is_on_floor() else "DASH")
			&"ride": _say("DATA HIGHWAY")
			&"zip": _say("TETHER")
		_last_state = runner.move_state
	if runner.cue(&"flip") > 0.4:
		_say("DOUBLE JUMP" if runner.jumps_used < 3 else "TRIPLE JUMP")
	if runner.cue(&"vault") > 0.4:
		_say("VAULT")
	_move_t = maxf(0.0, _move_t - delta)
	hud_move.text = _move_text if _move_t > 0.0 else ""
	var lines := ["DECK"]
	var i := 1
	for pr in runner.programs:
		var cd := runner.cooldown_left(pr.id)
		var act := runner.active_left(pr.id)
		var status := ("ON %.0fs" % act) if act > 0.0 else (("%.0fs" % cd) if cd > 0.0 else "READY")
		lines.append("[%d] %-13s %d   %s" % [i, MovePrograms.label(pr.id).to_upper(), pr.rating, status])
		i += 1
	hud_programs.text = "\n".join(lines)
	hud_tally.text = "SECURITY TALLY  %d / 30\n%s" % [run.tally.value, "LOUD · IC HEAR YOU" if run.is_loud() else ""]
	hud_log.text = "\n".join(_log)
	if debug and int(t * 10) % 5 == 0:
		print("t=%.1f stage=%d z=%.1f y=%.1f st=%s vy=%.1f jumps=%d" % [t, stage, runner.global_position.z, runner.global_position.y, runner.move_state, runner.velocity.y, runner.jumps_used])
	if runner.global_position.y < 5.0 and _end_t < 0.0:
		print("FELL at stage %d z=%.1f" % [stage, runner.global_position.z])
		_end_t = t
	if _end_t >= 0.0 and t - _end_t > 3.5:
		print("END stage=%d t=%.1f tally=%d enc=%s" % [stage, t, run.tally.value, run.encounter != null])
		quit()
	if t > 70.0:
		print("TIMEOUT stage=%d" % stage)
		quit()
	return false
