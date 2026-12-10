extends SceneTree
## Autopilot tour of the living DeepNet for a video:
## godot --path . --write-movie city.avi --fixed-fps 30 -s prototypes/movement/city_tour.gd
## Plaza and news → highway ride → the map → Harbour (packet convoy) →
## Dead Zone tile-jumping → the Sprawl in a data storm.

var grid: Grid
var caption: Label
var steps: Array = []
var t := 0.0
var step_t := 0.0
var _dt := 1.0 / 30.0
var _started := false
var _map: NetMapScreen
var _tiles: Array = []
var _tile_i := 1
var _ui: CanvasLayer


func _process(delta: float) -> bool:
	if not _started:
		_started = true
		_setup()
		return false
	_dt = delta
	t += delta
	step_t += delta
	if steps.is_empty() or t > 150.0:
		quit()
		return false
	if steps[0].call():
		steps.pop_front()
		step_t = 0.0
	return false


func _setup() -> void:
	var look := PersonaLook.default_look()
	look.kit = &"punk"
	look.primary = Color(1.0, 0.25, 0.6)
	look.accent = Color(0.3, 1.0, 0.9)
	grid = load("res://scenes/grid/grid.tscn").instantiate()
	var disc := {}
	for id in NetMap.load_default().nodes:
		disc[id] = true
	grid.setup(load("res://data/job_halvorsen_ledger.tres"), disc)
	root.add_child(grid)
	grid.persona.apply_look(look, load("res://data/deck_premade.tres"))
	grid.persona.use_player_input = false
	var fx := RetroFX.new()
	root.add_child(fx)
	fx.configure(true, 1.0, false, false)
	_ui = CanvasLayer.new()
	_ui.layer = 20
	root.add_child(_ui)
	caption = ThemeUtil.label("", 26, ThemeUtil.CYAN, true)
	caption.position = Vector2(40, 620)
	caption.add_theme_constant_override("outline_size", 8)
	caption.add_theme_color_override("font_outline_color", Color.BLACK)
	_ui.add_child(caption)
	grid.set_host_alert(&"gate_kessler", 2)
	grid.post_news("BREAKING // Kessler-Mori on alert after a vault breach")
	steps = [
		_say("THE DEEPNET // Uplink Plaza, Corporate Core"),
		_look(0.0, 3.0),
		_say("News on the boards. Kessler-Mori pulses red: it's on alert."),
		_look(-0.5, 3.0),
		_say("Highways leave the plaza for every district."),
		_run_to(Vector3(-16, 0, 30), 0.0),
		_jump_on_rail(),
		_ride(9.0),
		_say("M opens the network map. Pick a node you've found and travel."),
		_open_map(&"harbour_market"),
		_wait(2.5),
		_travel(&"harbour_market", "DATA HARBOUR // container data blocks and cranes"),
		_convoy(),
		_run_dir(Vector3(1, 0, -0.4), 5.0),
		_look(2.6, 2.0),
		_open_map(&"dead_landing"),
		_wait(1.5),
		_travel(&"dead_landing", "DEAD ZONE // broken grid over the void"),
		_look(0.0, 1.5),
		_hop_tiles(16.0),
		_open_map(&"sprawl_safehouse"),
		_wait(1.2),
		_travel(&"sprawl_safehouse", "THE SPRAWL // rooftops, rails and neon"),
		_storm(),
		_run_dir(Vector3(-0.6, 0, -1), 4.0),
		_look(1.2, 3.0),
		_say("Next: jobs, info nodes, chat rooms and your own heists."),
		_wait(3.0),
	]


func _say(text: String) -> Callable:
	return func():
		caption.text = text
		return true


func _wait(s: float) -> Callable:
	return func():
		_stop()
		return step_t >= s


func _p() -> Persona:
	return grid.persona


func _stop() -> void:
	_p().intent.move = Vector2.ZERO
	_p().intent.sprint = false


## Turn the camera slowly while standing.
func _look(yaw: float, s: float) -> Callable:
	return func():
		_stop()
		_p().pivot.rotation.y = lerp_angle(_p().pivot.rotation.y, yaw, clampf(_dt * 1.2, 0, 1))
		_p().pivot.rotation.x = -0.12
		return step_t >= s


func _face(target: Vector3) -> float:
	var to := target - _p().global_position
	var yaw := atan2(-to.x, -to.z)
	_p().pivot.rotation.y = lerp_angle(_p().pivot.rotation.y, yaw, clampf(_dt * 5.0, 0, 1))
	_p().pivot.rotation.x = -0.15
	return absf(angle_difference(_p().pivot.rotation.y, yaw))


func _run_to(target: Vector3, _yaw: float) -> Callable:
	return func():
		var off := _face(target)
		_p().intent.move = Vector2(0, 1) if off < 0.8 else Vector2.ZERO
		_p().intent.sprint = true
		var flat := Vector2(target.x - _p().global_position.x, target.z - _p().global_position.z)
		return flat.length() < 1.5 or step_t > 8.0


func _run_dir(dir: Vector3, s: float) -> Callable:
	return func():
		_face(_p().global_position + dir * 10.0)
		_p().intent.move = Vector2(0, 1)
		_p().intent.sprint = true
		return step_t >= s


func _jump_on_rail() -> Callable:
	return func():
		_p().intent.jump_pressed = step_t < 0.05
		_p().intent.jump_held = true
		_p().intent.move = Vector2(0, 1)
		return _p().move_state == &"ride" or step_t > 1.5


func _ride(s: float) -> Callable:
	return func():
		_p().intent.move = Vector2.ZERO
		_p().pivot.rotation.x = -0.25
		var v := _p().velocity
		if v.length() > 1.0:
			_p().pivot.rotation.y = lerp_angle(_p().pivot.rotation.y, atan2(-v.x, -v.z), clampf(_dt * 3.0, 0, 1))
		return step_t >= s


func _open_map(sel: StringName) -> Callable:
	return func():
		_stop()
		_map = NetMapScreen.new()
		_map.setup(grid.map, grid.discovered, _p().global_position)
		_ui.add_child(_map)
		_map.select(sel)
		return true


func _travel(nid: StringName, text: String) -> Callable:
	return func():
		if _map:
			_map.queue_free()
			_map = null
		grid.travel_to(nid)
		caption.text = text
		var flash := ColorRect.new()
		flash.color = Color(0.7, 0.95, 1.0, 0.85)
		flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_ui.add_child(flash)
		var tw := flash.create_tween()
		tw.tween_property(flash, "color:a", 0.0, 0.5)
		tw.tween_callback(flash.queue_free)
		_p().pivot.rotation.y = 0.0
		return true


func _convoy() -> Callable:
	return func():
		grid._event_t = 0.0
		grid._dice = Dice.new(5)    # a seed whose first event is a convoy
		grid._event = &"convoy"
		grid._event_left = 20.0
		grid._convoy_path = grid.highways[4]
		grid._convoy_build()
		return true


func _storm() -> Callable:
	return func():
		grid._end_event()
		grid._event = &"storm"
		grid._event_left = 25.0
		return true


## Run and jump from tile to tile along the Dead Zone chain.
func _hop_tiles(s: float) -> Callable:
	return func():
		if _tiles.is_empty():
			var dz: DeadZoneDistrict = grid.districts.get(&"deadzone")
			if dz:
				for tl in dz.tiles:
					_tiles.append(tl.global_position)
		if _tile_i >= _tiles.size():
			_stop()
			return true
		var target: Vector3 = _tiles[_tile_i]
		_face(target)
		_p().intent.move = Vector2(0, 1)
		_p().intent.sprint = true
		_p().intent.jump_held = true
		var flat := Vector2(target.x - _p().global_position.x, target.z - _p().global_position.z).length()
		_p().intent.jump_pressed = _p().is_on_floor() and flat < 9.5 and flat > 3.0
		if flat < 2.5 and _p().is_on_floor():
			_tile_i += 1
		return step_t >= s
