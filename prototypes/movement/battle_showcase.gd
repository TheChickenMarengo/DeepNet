extends SceneTree
## Video of the new IC and battle staging:
## godot --path . --write-movie battle.avi --fixed-fps 30 -s prototypes/movement/battle_showcase.gd
## The three IC families dressed for each host, a staged fight in the
## clinic, then ability effects.

var hs: HostScene
var rs: RunState
var dir: BattleDirector
var ui: CanvasLayer
var retro: RetroFX
var caption: Label
var steps: Array = []
var step_t := 0.0
var t := 0.0
var started := false
var cam: Camera3D
var lineup: Array[ICAvatar] = []
var _orbit := 0.0
var _orbit_center := Vector3.ZERO
var _orbiting := false


func _process(delta: float) -> bool:
	if not started:
		started = true
		_setup()
		return false
	t += delta
	step_t += delta
	if _orbiting and cam and is_instance_valid(cam):
		_orbit += delta * 0.35
		cam.look_at_from_position(_orbit_center + Vector3(sin(_orbit) * 7.5, 2.4, cos(_orbit) * 7.5), _orbit_center + Vector3(0, 0.9, 0))
	if steps.is_empty() or t > 120.0:
		quit()
		return false
	if steps[0].call():
		steps.pop_front()
		step_t = 0.0
	return false


func _setup() -> void:
	ui = CanvasLayer.new()
	ui.layer = 20
	root.add_child(ui)
	retro = RetroFX.new()
	root.add_child(retro)
	retro.configure(true, 1.0, false, false)
	caption = ThemeUtil.label("", 26, ThemeUtil.CYAN, true)
	caption.position = Vector2(40, 630)
	caption.add_theme_constant_override("outline_size", 8)
	caption.add_theme_color_override("font_outline_color", Color.BLACK)
	ui.add_child(caption)
	steps = [
		_lineup("res://data/host_kessler_mori.tres", "DATA CATHEDRAL // Saint sentinel · Censer · The Confessor"),
		_wait(5.0),
		_lineup("res://data/host_redline.tres", "REDLINE CLINIC // Orderly cam · Gurney-hound · The Surgeon"),
		_wait(5.0),
		_lineup("res://data/host_rustjaw.tres", "RUSTJAW // Headlight crow · Scrap dog · Scrap golem"),
		_wait(5.0),
		_fight_setup(),
		_say("THE TELL // the Gurney-hound's eyes flare, then it lunges"),
		_ev(1, {"action": &"strike", "hit": true, "level": 2, "boxes": 3, "text": "Moderate"}, 1.6),
		_say("YOUR SPIKE // a miss reads as a miss"),
		_ev(0, {"action": &"attack", "hit": false, "level": 0, "text": "none"}, 1.3),
		_say("A HEAVY HIT // hit-stop, shake, knockback, impact frame"),
		_ev(0, {"action": &"attack", "hit": true, "level": 3, "boxes": 6, "crit": true, "text": "Serious"}, 1.6),
		_say("EVADE // slow motion and afterimages"),
		_ev(0, {"action": &"evade", "hit": true, "text": "EVADED"}, 1.4),
		_say("THE SURGEON // its lamp turns red: a neural lance"),
		_ev(2, {"action": &"lethal", "hit": true, "level": 1, "boxes": 1, "text": "Light"}, 2.0),
		_say("THE ORDERLY CAM // a scan beam paints you; the tally climbs"),
		_ev(0, {"action": &"scan", "hit": true, "text": "+2 TALLY"}, 1.4, true),
		_say("FINISHER // IC destroyed, with a cut-in"),
		_ev(1, {"action": &"attack", "hit": true, "level": 4, "boxes": 10, "destroyed": true, "crit": true, "text": "Deadly"}, 2.2),
		_say("ABILITIES // Probe scans the host"),
		_ability(func(): dir.on_operation(&"analyze", 2.0), 1.6),
		_say("Breach cracks a lock of glyphs"),
		_ability(func(): dir.on_operation(&"decrypt", 2.0), 1.4),
		_say("Blink tears through space · Overclock runs hot"),
		_ability(func():
			hs.persona.load_program(&"blink", 3)
			dir.on_program(&"blink", true)
			hs.persona.global_position += Vector3(0, 0, -5)
			dir.on_program(&"overclock", true), 2.2),
		_say("Next: the heist board, shop and HUD polish, then builds."),
		_wait(2.5),
	]


func _say(text: String) -> Callable:
	return func():
		caption.text = text
		return true


func _wait(s: float) -> Callable:
	return func(): return step_t >= s


func _build_host(path: String) -> void:
	if hs:
		hs.queue_free()
	if dir:
		dir.queue_free()
	var h: HostDef = load(path)
	var j := JobDef.new()
	j.host = h
	j.file_node = h.vault_node()
	rs = RunState.new(j, load("res://data/decker_premade.tres"), load("res://data/deck_premade.tres"), Dice.new(7))
	hs = load("res://scenes/host/host_scene.tscn").instantiate()
	root.add_child(hs)
	hs.setup(rs)
	var look := PersonaLook.default_look()
	look.kit = &"punk"
	look.primary = Color(1.0, 0.25, 0.6)
	look.accent = Color(0.3, 1.0, 0.9)
	hs.persona.apply_look(look, rs.deck)
	hs.persona.use_player_input = false
	dir = BattleDirector.new()
	root.add_child(dir)
	dir.setup(hs, retro, ui)


## The three families side by side in this host's dress, the camera orbiting.
func _lineup(path: String, text: String) -> Callable:
	return func():
		_build_host(path)
		caption.text = text
		hs.persona.visible = false
		var c := hs.room_center(rs.host.entry_node)
		_orbit_center = c
		_orbiting = true
		var ids := [&"watcher", &"shredder", &"neuroburn"]
		for i in 3:
			var who := ICInstance.new(load("res://data/ic_%s.tres" % ids[i]), 5, rs.host.entry_node)
			who.state = &"hunting"
			var av := ICAvatar.new()
			hs.add_child(av)
			av.setup(who, c + Vector3((i - 1) * 3.0, 0.3 if ids[i] != &"watcher" else 1.6, 0), rs.host.theme)
			av.set_detection_radius(0.01)
		cam = Camera3D.new()
		hs.add_child(cam)
		cam.make_current()
		return true


## The fight: you in the clinic ward against its three IC.
func _fight_setup() -> Callable:
	return func():
		_build_host("res://data/host_redline.tres")
		_orbiting = false
		rs.logged_on = true
		rs.tally.add(16)       # Watcher, Shredder and Neuroburn launched
		var me := hs.room_center(&"wards") + Vector3(0, 0.1, 4)
		hs.persona.teleport(me)
		var spots := [Vector3(-3, 1.6, -4), Vector3(0, 0.4, -4.5), Vector3(3, 0.6, -5)]
		for i in rs.ic.size():
			var av: ICAvatar = hs.avatars[rs.ic[i]]
			av.position = me + spots[i % 3]
			av.move_to_point(av.position)
			rs.ic[i].state = &"engaged"
		hs.begin_freeze(rs.ic)
		retro.set_freeze(0.85)
		return true


## Plays one event from IC `who_i` (or you, for your actions) through the director.
func _ev(who_i: int, ev: Dictionary, seconds: float, ic_actor := false) -> Callable:
	var started_ev := [false]
	return func():
		if not started_ev[0]:
			started_ev[0] = true
			var e := ev.duplicate()
			e["roll"] = Dice.new(int(t * 10)).roll(6, 4)
			var who: ICInstance = rs.ic[mini(who_i, rs.ic.size() - 1)]
			if e.action in [&"attack", &"evade", &"deceive"] and not ic_actor:
				e["actor"] = &"decker"
				e["target"] = who
			else:
				e["actor"] = who
			dir.play(e, 1.0)
		return step_t >= seconds


func _ability(f: Callable, seconds: float) -> Callable:
	var done := [false]
	return func():
		if not done[0]:
			done[0] = true
			retro.set_freeze(0.0)
			hs.end_freeze()
			hs.persona.pivot.rotation.y = 0.4
			f.call()
		return step_t >= seconds
