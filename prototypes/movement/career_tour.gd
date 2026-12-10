extends SceneTree
## Records a career in the real game, on autopilot:
## new decker → look → DeepNet map → a dead drop → the Static Bar chat →
## a job kiosk → follow the compass to Redline Clinic → the run (operations
## and staged fights) → paid → buy a program at the Exchange → save.
## godot --path . --fixed-fps 30 --write-movie out.avi -s prototypes/movement/career_tour.gd
## SEED picks the run's dice; DEBUG=1 prints progress.

var main: Main
var t := 0.0
var step_t := 0.0
var steps: Array = []
var debug := OS.get_environment("DEBUG") == "1"
var seed_value := int(OS.get_environment("SEED")) if OS.get_environment("SEED") != "" else 3
var _ready_done := false
var _fight_t := 0.0
var _stuck_t := 0.0
var _last_pos := Vector3.ZERO
var _route: Array = []
var _caption: Label


func _process(delta: float) -> bool:
	if not _ready_done:
		_ready_done = true
		_setup()
		return false
	t += delta
	step_t += delta
	var p := _p()
	if p:
		p.use_player_input = false
	if main.run and main.run.encounter != null:
		_stop()
		_fight_t += delta
		if _fight_t > 1.8 and not (main.director and main.director.busy):
			_fight_t = 0.0
			main.encounter_panel.act_pressed(&"attack")
		return false
	_fight_t = 0.0
	if steps.is_empty() or t > 260.0:
		var c := main.career
		print("END state=%s t=%.1f credits=%d rep=%d blink=%d runs=%d saved=%s" % [main.state, t, c.credits if c else -1,
			c.reputation if c else -1, c.owned.get(&"blink", 0) if c else 0, c.runs if c else 0, SaveGame.describe(0)])
		quit()
		return false
	if steps[0].call():
		steps.pop_front()
		step_t = 0.0
		if debug:
			print("t=%.1f steps_left=%d state=%s" % [t, steps.size(), main.state])
	return false


func _setup() -> void:
	SaveGame.dir = "user://tour_saves"
	for i in SaveGame.SLOTS:
		SaveGame.delete(i)
	LookStore.dir = "user://tour_looks"
	LookStore.clear_all()
	main = load("res://scenes/main/main.tscn").instantiate()
	get_root().add_child(main)
	var cl := CanvasLayer.new()
	cl.layer = 30
	get_root().add_child(cl)
	_caption = ThemeUtil.label("", 24, ThemeUtil.CYAN, true)
	_caption.position = Vector2(40, 650)
	_caption.add_theme_constant_override("outline_size", 8)
	_caption.add_theme_color_override("font_outline_color", Color.BLACK)
	cl.add_child(_caption)
	steps = [
		_say("A NEW CAREER"),
		_wait(2.0),
		func(): main.show_decker_creator(); return true,
		_wait(1.0),
		func():
			var dc: DeckerCreator = main.screen
			dc.name_edit.text = "Vex"
			dc.deck_buttons[&"ghost"].pressed.emit()
			dc.deck_buttons[&"ghost"].button_pressed = true
			return true,
		_say("Name, points, a starting deck (Ghost: hard to notice)"),
		_wait(3.0),
		func(): (main.screen as DeckerCreator).next_button.pressed.emit(); return true,
		_say("Your look"),
		_wait(1.5),
		func():
			var c := main.screen as PersonaCreator
			var l := c.look.copy()
			l.kit = &"punk"
			l.primary = Color(1.0, 0.25, 0.6)
			l.accent = Color(0.3, 1.0, 0.9)
			c.look = l
			c.preview.show_look(l, main.career.deck)
			return true,
		_wait(2.0),
		func():
			(main.screen.find_child("Done", true, false) as BaseButton).pressed.emit()
			for id in NetMap.load_default().nodes:
				main.career.discovered[id] = true      # (found earlier, for the tour)
			main.enter_deepnet()
			return true,
		_say("Jacked in: the Uplink Plaza"),
		_wait(2.5),
		_say("M: the network map"),
		func(): main.open_map(); main.net_map_screen.select(&"sprawl_info"); return true,
		_wait(2.5),
		_travel(&"sprawl_info", "A dead drop on Noodle Row"),
		_panel(&"sprawl_info", 4.0),
		_travel(&"sprawl_chat", "The Static Bar: runners chatting"),
		_panel(&"sprawl_chat", 2.5),
		func(): (main.node_panel.find_child("Ask_ask_first_job", true, false) as BaseButton).pressed.emit(); return true,
		_wait(3.5),
		func(): main.close_node_panel(); return true,
		_travel(&"core_jobs", "A job kiosk: what's on offer"),
		_panel(&"core_jobs", 3.0),
		func(): (main.node_panel.find_child("Take_0", true, false) as BaseButton).pressed.emit(); return true,
		_wait(2.0),
		func(): main.close_node_panel(); return true,
		_say("Job taken. The compass points to Redline Clinic"),
		func():
			main.open_map()
			main.net_map_screen.select(&"gate_redline")
			return true,
		_wait(1.5),
		_travel(&"gate_redline", "Redline Clinic's gate"),
		_wait(1.0),
		func():
			(main.world as Grid).set_near("Redline Clinic")
			(main.world as Grid).try_interact()
			return true,
		_wait(1.0),
		func():
			main.run.dice = Dice.new(seed_value)
			if debug:
				main.run.dice_log.connect(func(l): print("  [%.1f] %s" % [t, l]))
			_caption.text = "Inside Redline Clinic"
			return true,
		_until(&"log_on"),
		_until(&"locate"),
		_walk_route(),
		_until(&"decrypt"),
		_until(&"download"),
		_log_off(),
		_say("Paid"),
		_wait(4.0),
		func():
			if main.state == &"result" and main.career:
				main.enter_deepnet()
			return true,
		_travel(&"harbour_market", "The Harbour Exchange: spend it"),
		_panel(&"harbour_market", 2.0),
		func():
			var b := main.node_panel.find_child("Buy_blink", true, false) as BaseButton
			if b and not b.disabled:
				b.pressed.emit()
			return true,
		_wait(2.5),
		func(): main.close_node_panel(); return true,
		_travel(&"sprawl_safehouse", "Home: the safe house"),
		_panel(&"sprawl_safehouse", 1.5),
		func(): (main.node_panel.find_child("Save0", true, false) as BaseButton).pressed.emit(); return true,
		_say("Saved. Next job?"),
		_wait(3.0),
	]


func _p() -> Persona:
	if main == null or main.world == null:
		return null
	return main.world.persona if "persona" in main.world else null


func _stop() -> void:
	var p := _p()
	if p:
		p.intent.move = Vector2.ZERO
		p.intent.sprint = false


func _say(text: String) -> Callable:
	return func():
		_caption.text = text
		return true


func _wait(s: float) -> Callable:
	return func():
		_stop()
		return step_t >= s


func _travel(nid: StringName, text: String) -> Callable:
	return func():
		if main.net_map_screen:
			main.close_map()
		if main.node_panel:
			main.close_node_panel()
		var g := main.world as Grid
		if g.travel_to(nid):
			main._route_flash("ROUTED // %s" % g.map.node(nid).label)
		g.persona.pivot.rotation.y = 0.0
		_caption.text = text
		return true


func _panel(nid: StringName, seconds: float) -> Callable:
	var opened := [false]
	return func():
		if not opened[0]:
			opened[0] = true
			main.open_node_panel(nid)
		return step_t >= seconds


func _until(op: StringName) -> Callable:
	return func() -> bool:
		var r: RunState = main.run
		if r == null or r.ended:
			return true
		var done := {&"log_on": r.logged_on, &"locate": r.file_located, &"decrypt": r.file_decrypted or not r.job.encrypted,
			&"download": r.has_file}
		if done.get(op, false):
			return true
		if r.encounter == null and not r.is_operating():
			r.start_operation(op, r.hacking_pool())
		return false


func _log_off() -> Callable:
	return func():
		if main.run == null or main.run.ended or main.state == &"result":
			return true
		if not main.run.is_operating() and main.run.encounter == null:
			main.run.start_operation(&"log_off", main.run.hacking_pool())
		return false


## Walk room to room to the file's room, jumping when blocked.
func _walk_route() -> Callable:
	return func():
		var r: RunState = main.run
		if r == null or r.ended:
			return true
		var hs := main.world as HostScene
		if _route.is_empty():
			_route = r.host.path_between(r.current_node, r.job.file_node)
			if _route.is_empty():
				return true
		var target: Vector3 = hs.room_center(_route[0])
		var p := hs.persona
		var d := target - p.global_position
		d.y = 0
		if d.length() < 2.5 and r.current_node == _route[0]:
			_route.pop_front()
			return _route.is_empty()
		var yaw := atan2(-d.x, -d.z)
		p.pivot.rotation.y = lerp_angle(p.pivot.rotation.y, yaw, 0.15)
		p.pivot.rotation.x = -0.15
		p.intent.move = Vector2(0, 1)
		p.intent.sprint = true
		p.intent.jump_held = true
		if p.global_position.distance_to(_last_pos) < 0.02:
			_stuck_t += 1.0 / 30.0
			if _stuck_t > 0.3 and p.is_on_floor():
				p.intent.jump_pressed = true
				_stuck_t = 0.0
		else:
			_stuck_t = 0.0
		_last_pos = p.global_position
		return false
