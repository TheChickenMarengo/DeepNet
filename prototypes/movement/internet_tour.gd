extends SceneTree
## Records the internet city on autopilot: your server, the Static Lounge
## (talk to the regulars), an AI assistant jailbreak, the Bazaar, a security
## decker, the Dead Zone's ruins and a Wire Saint shrine, and the Neon Strip.
## godot --path . --fixed-fps 30 --write-movie out.avi -s prototypes/movement/internet_tour.gd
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
			var d: DeckerDef = load("res://data/decker_premade.tres")
			var c := Career.create("Vex", d.duplicate(), &"balanced")
			c.look.kit = &"punk"
			c.look.primary = Color(1.0, 0.25, 0.6)
			c.look.accent = Color(0.3, 1.0, 0.9)
			c.credits = 3000
			c.reputation = 12
			for id in NetMap.load_default().nodes:
				c.discovered[id] = true
			Intel.add_fact(c, "lucien_debts", "An old tip")
			main.career = c
			main.look = c.look
			main.enter_deepnet()
			return true,
		_say("The DeepNet: today's internet, walked through as your avatar"),
		_wait(3.5),
		_say("Cookie drones tail you around the Core. The ads know your name."),
		func(): _p().pivot.rotation = Vector3(-0.05, 0.4, 0); main.world.touches._ad_t = 0.5; return true,
		_wait(4.0),
		_travel(&"sprawl_chat", "The Static Lounge: a social server, no drinks"),
		func(): _p().position += Vector3(0, 0, -14); _p().pivot.rotation = Vector3(-0.1, 0, 0); return true,
		_wait(3.5),
		func(): main.open_talk({"room": "sprawl_chat", "handle": "NOODLE_KID"}); _caption.text = "Walk up to a regular and talk"; return true,
		_wait(2.0),
		_press("Topic_kid_cousin"),
		_wait(3.5),
		func(): main.close_node_panel(); main.open_talk({"room": "sprawl_chat", "handle": "VOLTA"}); _caption.text = "Trade gossip: a secret for a secret"; return true,
		_wait(1.5),
		_press("Trade"),
		_wait(1.5),
		_press("Offer_*"),
		_wait(3.5),
		func(): main.close_node_panel(); return true,
		_travel(&"harbour_bazaar", "The Bazaar: buy low, sell high; the news moves prices"),
		_panel(&"harbour_bazaar", 3.0),
		_press("BuyGood_chrome_wings"),
		_wait(2.5),
		func(): main.close_node_panel(); return true,
		_travel(&"core_jobs", "Licensed AI assistants: try to jailbreak one"),
		func(): main.open_talk({"room": "assistant", "handle": "GIGI"}); return true,
		_wait(2.0),
		func():
			var p := main.node_panel as TalkPanel
			p.dice = Dice.new(1)
			p.dice.force_next([5, 5, 5, 5, 5, 5, 5, 5])
			return true,
		_press("Jailbreak"),
		_wait(4.0),
		func(): main.close_node_panel(); return true,
		_say("A security decker: a real person defending the host"),
		func():
			Intel.add_heat(main.career, "rustjaw", 9)
			main.start_run(JobBoard.free_job(load("res://data/host_rustjaw.tres")))
			main.run.dice = Dice.new(seed_value)
			main.run.logged_on = true
			main.run.tally.add(1)
			return true,
		_wait(2.5),
		_fight_some(14.0),
		func():
			if main.run and not main.run.ended:
				main.run.jack_out()
			return true,
		_wait(2.5),
		func():
			main.enter_deepnet()
			return true,
		_travel(&"dead_landing", "The Dead Zone: the wreck of the old internet"),
		func(): _p().pivot.rotation = Vector3(0.2, 0.0, 0); return true,
		_wait(3.5),
		_travel(&"gate_commons", "Ruins of dead sites: feral IC, old secrets, relic programs"),
		func(): _p().pivot.rotation = Vector3(0.35, -0.6, 0); return true,
		_wait(3.5),
		_travel(&"shrine_landing", "A shrine of the Wire Saint: an offering for a favour"),
		_panel(&"shrine_landing", 2.0),
		_press("OfferCredits"),
		_wait(1.5),
		_press("Cool_rustjaw"),
		_wait(3.0),
		func(): main.close_node_panel(); return true,
		_travel(&"strip_arrivals", "The Neon Strip: entertainment"),
		func(): _p().pivot.rotation = Vector3(0.1, 0.0, 0); return true,
		_wait(3.0),
		_travel(&"strip_arena", "The Arena: bet on live runner fights"),
		_panel(&"strip_arena", 2.0),
		_press("BetRunner"),
		_wait(3.5),
		func(): main.close_node_panel(); return true,
		_travel(&"strip_casino", "The Black Orchid: gamble, and listen to the rich"),
		_panel(&"strip_casino", 2.0),
		_press("Listen"),
		_wait(3.5),
		func(): main.close_node_panel(); return true,
		_say("An internet city"),
		_wait(3.0),
	]


## Let the fight play out for a while (attacks on your turn).
func _fight_some(seconds: float) -> Callable:
	return func():
		return step_t >= seconds or main.run == null or main.run.ended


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
