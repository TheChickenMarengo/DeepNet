extends Node
## A scripted walkthrough for checking the web build in a browser: it plays
## itself (city, buildings, a lounge conversation, a storm, a blackout, a
## security decker fight) and prints frame rates to the console. Exported
## only for checks (make it the main scene temporarily); never shipped.

var main: Main
var log_t := 0.0
var steps: Array = []
var step_t := 0.0
var label := ""


func _ready() -> void:
	main = load("res://scenes/main/main.tscn").instantiate()
	add_child(main)
	var d: DeckerDef = load("res://data/decker_premade.tres")
	steps = [
		["boot", 3.0, func(): pass],
		["career", 4.0, func():
			var c := Career.create("Vex", d.duplicate(), &"balanced")
			c.credits = 3000
			for id in NetMap.load_default().nodes:
				c.discovered[id] = true
			main.career = c
			main.look = c.look
			main.enter_deepnet()],
		["core", 6.0, func(): main.world.persona.pivot.rotation = Vector3(0.1, 0.3, 0)],
		["tangle", 6.0, func(): main.world.travel_to(&"sprawl_safehouse")],
		["server", 5.0, func(): main.enter_interior(&"sprawl_safehouse")],
		["lounge", 5.0, func(): main.enter_interior(&"sprawl_chat")],
		["talk", 3.0, func(): main.open_talk({"room": "sprawl_chat", "handle": "VOLTA"})],
		["bazaar", 5.0, func(): main.close_node_panel(); main.enter_interior(&"harbour_bazaar")],
		["casino", 5.0, func(): main.enter_interior(&"strip_casino")],
		["strip", 6.0, func(): main.leave_interior(); main.world.travel_to(&"strip_arrivals")],
		["storm", 8.0, func(): main.world.force_event(&"storm"); main.world.weather.lightning()],
		["blackout", 8.0, func(): main.world.force_event(&"blackout")],
		["deadzone", 6.0, func(): main.world._end_event(); main.world.travel_to(&"gate_commons")],
		["decker", 10.0, func():
			Intel.add_heat(main.career, "rustjaw", 9)
			main.start_run(JobBoard.free_job(load("res://data/host_rustjaw.tres")))
			main.run.logged_on = true
			main.run.tally.add(1)],
		["done", 2.0, func(): pass],
	]
	_next()


func _next() -> void:
	if steps.is_empty():
		print("WEBTOUR END")
		return
	var s: Array = steps.pop_front()
	label = s[0]
	step_t = s[1]
	s[2].call()
	print("WEBTOUR STEP %s" % label)


func _process(delta: float) -> void:
	log_t += delta
	if log_t >= 1.0:
		log_t = 0.0
		print("WEBTOUR FPS %s %d" % [label, Engine.get_frames_per_second()])
	step_t -= delta
	if step_t <= 0.0 and label != "":
		if main.run and main.run.encounter and main.encounter_panel:
			main.encounter_panel.act_pressed(&"attack")
		_next()
