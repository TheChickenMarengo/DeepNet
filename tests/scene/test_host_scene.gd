extends GutTest

var rs: RunState
var dice: Dice
var hs: HostScene

func before_each():
	dice = Dice.new(1)
	rs = RunState.new(load("res://data/job_halvorsen_ledger.tres"), load("res://data/decker_premade.tres"), load("res://data/deck_premade.tres"), dice)
	hs = preload("res://scenes/host/host_scene.tscn").instantiate()
	add_child_autofree(hs)
	hs.setup(rs)

func _log_on():
	var vals: Array[int] = []
	for i in 5:
		vals.append_array([6, 1] as Array[int])
	for i in 8:
		vals.append(1)
	dice.force_next(vals)
	rs.start_operation(&"log_on", 0)
	rs.tick(3.0)

func test_one_room_per_node():
	assert_eq(hs.rooms.size(), 5)
	assert_eq(hs.room_areas.size(), 5)

func test_entering_room_moves_run():
	_log_on()
	dice.force_next([1, 1, 1, 1] as Array[int])
	hs.on_persona_entered_node(&"nave")
	assert_eq(rs.current_node, &"nave")

func test_refused_move_emits_and_pushes_back():
	watch_signals(hs)
	hs.on_persona_entered_node(&"nave")   # not logged on
	assert_signal_emitted(hs, "move_refused")
	assert_eq(rs.current_node, &"entry")

func test_ic_spawn_creates_avatar_in_entry_room():
	_log_on()
	rs.tally.add(5)
	assert_eq(hs.avatars.size(), 1)
	var av: ICAvatar = hs.avatars.values()[0]
	assert_lt(av.position.distance_to(hs.room_center(&"entry")), 6.0)

func test_data_store_in_file_room():
	var store := hs.get_node("DataStore") as Node3D
	assert_eq(store.position, hs.room_center(&"vault"))

func test_hunting_ic_closes_in_within_your_room():
	_log_on()
	rs.tally.add(5)   # Watcher spawns hunting in the entry room, where you are
	var who: ICInstance = rs.ic[0]
	var av: ICAvatar = hs.avatars[who]
	hs.persona.global_position = hs.room_center(&"entry") + Vector3(10, 0, 10)
	var start := av.global_position.distance_to(hs.persona.global_position)
	for i in 120:
		hs._physics_process(1.0 / 60.0)
		av._process(1.0 / 60.0)
	assert_lt(av.global_position.distance_to(hs.persona.global_position), minf(start, rs.detection_radius()))
