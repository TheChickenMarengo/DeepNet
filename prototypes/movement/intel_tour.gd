extends SceneTree
## Records the lore and intel features on autopilot: the High Stack and corp
## staff, gossip in the Static Bar, a secret from the Broker, an intel job
## (dig for dirt in a host), the intel files (connection, sell to a rival,
## blackmail that pays, blackmail that backfires, a leak).
## godot --path . --fixed-fps 30 --write-movie out.avi -s prototypes/movement/intel_tour.gd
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
	if steps.is_empty() or t > 240.0:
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
	LookStore.dir = "user://tour_looks"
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
		func():
			var d := DeckerDef.new()
			d.computer = 5
			d.intelligence = 4
			d.data_brokerage = 3
			var c := Career.create("Vex", d, &"ghost")
			c.look.kit = &"punk"
			c.look.primary = Color(1.0, 0.25, 0.6)
			c.look.accent = Color(0.3, 1.0, 0.9)
			c.credits = 4000
			c.reputation = 20
			for id in NetMap.load_default().nodes:
				c.discovered[id] = true
			Intel.add_fact(c, "isolde_thursdays", "An old tip")    # half of a pair, from before the tour
			main.career = c
			main.look = c.look
			main.enter_deepnet()
			return true,
		_say("Meridian, 2061. Above the Core: the High Stack"),
		func(): _p().pivot.rotation = Vector3(0.7, 0.0, 0); return true,
		_wait(4.0),
		_travel(&"gate_kessler", "Kessler-Mori's staff, by their door"),
		func(): _p().pivot.rotation = Vector3(-0.1, PI, 0); _p().position += Vector3(0, 0, 14); return true,
		_wait(3.5),
		_travel(&"sprawl_chat", "The Static Bar: any gossip?"),
		_panel(&"sprawl_chat", 2.0),
		func(): (main.node_panel.find_child("Gossip", true, false) as BaseButton).pressed.emit(); return true,
		_wait(4.0),
		func(): main.close_node_panel(); return true,
		_travel(&"harbour_broker", "The Broker sells secrets"),
		_panel(&"harbour_broker", 2.5),
		func():
			for b in main.node_panel.find_children("Dirt_*", "Button", true, false):
				if not b.disabled:
					b.pressed.emit()
					break
			return true,
		_wait(4.0),
		func(): main.close_node_panel(); return true,
		_travel(&"core_jobs", "A client wants dirt on someone"),
		_panel(&"core_jobs", 2.0),
		func():
			var offers := JobBoard.offers(main.career)
			for i in offers.size():
				if offers[i].dirt_on != "":
					(main.node_panel.find_child("Take_%d" % i, true, false) as BaseButton).pressed.emit()
			return true,
		_wait(3.0),
		func():
			main.close_node_panel()
			main.start_run(main.current_job)
			main.run.dice = Dice.new(seed_value)
			_caption.text = "Inside %s: log on" % main.run.host.display_name
			return true,
		_until(&"log_on"),
		func(): _caption.text = "Find the room where the dirt is"; return true,
		_walk_route(),
		func(): _caption.text = "Dig for dirt"; return true,
		_dig(),
		_wait(3.0),
		_log_off(),
		_say("Paid, and the secret is in your files"),
		_wait(4.0),
		func():
			if main.state == &"result" and main.career:
				main.enter_deepnet()
			return true,
		_travel(&"sprawl_safehouse", "Home: the intel files"),
		func():
			Intel.add_fact(main.career, "mbeki_hotel", "Gossip")     # the other half
			main.open_intel()
			return true,
		_wait(3.0),
		_say("Two facts fit together: an affair"),
		_scroll_to("Use_affair_proof"),
		_wait(3.0),
		_use("haruto_bond_loss", "Sell Kessler-Mori's hidden loss to its rival"),
		_wait(2.5),
		_press("Sell_*"),
		_wait(3.0),
		_use("affair_proof", "Blackmail the CFO"),
		_wait(2.5),
		_force_blackmail("affair_proof", true),
		_press("Demand_credits"),
		_wait(3.5),
		_use("rasmussen_routes", "Lean on Halberd's patrol chief..."),
		_wait(2.5),
		_force_blackmail("rasmussen_routes", false),
		_press("Demand_tribute"),
		_wait(3.5),
		_say("...and Halberd hits back: a bounty"),
		_scroll_to("Web"),
		_wait(4.0),
		_use("lucien_debts", "Leak the CEO's debts to the news"),
		_wait(2.0),
		_press("Leak"),
		_wait(3.0),
		func(): main.close_node_panel(); return true,
		_say("The tickers run it"),
		func(): (main.world as Grid).post_news(String(main.career.news()[0])); _p().pivot.rotation = Vector3(0.25, 0, 0); return true,
		_wait(5.0),
	]


func _dig() -> Callable:
	return func() -> bool:
		var r: RunState = main.run
		if r == null or r.ended or r.has_file:
			return true
		if r.encounter == null and not r.is_operating() and r.dirt.has(r.current_node):
			r.start_operation(&"dig", r.hacking_pool())
		return false


func _use(fid: String, text: String) -> Callable:
	return func():
		var p := main.node_panel as IntelPanel
		if not Intel.has_fact(main.career, fid):
			Intel.add_fact(main.career, fid, "Dug up earlier")
		p._select(fid)
		_caption.text = text
		(p.find_children("*", "ScrollContainer", true, false)[0] as ScrollContainer).scroll_vertical = 0
		return true


func _press(pattern: String) -> Callable:
	return func():
		var b := main.node_panel.find_child(pattern, true, false) as BaseButton
		if b:
			b.pressed.emit()
		return true


func _scroll_to(child: String) -> Callable:
	return func():
		var c := main.node_panel.find_child(child, true, false) as Control
		if c:
			(main.node_panel.find_children("*", "ScrollContainer", true, false)[0] as ScrollContainer).ensure_control_visible(c)
		return true


## The tour shows both outcomes, so it loads the dice.
func _force_blackmail(fid: String, pays: bool) -> Callable:
	return func():
		var p := main.node_panel as IntelPanel
		var faces: Array[int] = []
		for i in Intel.pressure_pool(main.career, fid):
			faces.append(5 if pays else 1)
		for i in 8:
			faces.append(1 if pays else 5)
		p.dice = Dice.new(1)
		p.dice.force_next(faces)
		return true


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
