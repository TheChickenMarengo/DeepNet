extends GutTest

var rs: RunState
var hs: HostScene
var dir: BattleDirector
var ui: CanvasLayer
var retro: RetroFX

func before_each():
	rs = RunState.new(load("res://data/job_halvorsen_ledger.tres"), load("res://data/decker_premade.tres"), load("res://data/deck_premade.tres"), Dice.new(2))
	hs = preload("res://scenes/host/host_scene.tscn").instantiate()
	add_child_autofree(hs)
	hs.setup(rs)
	hs.persona.apply_look(PersonaLook.default_look(), rs.deck)
	ui = CanvasLayer.new()
	add_child_autofree(ui)
	retro = RetroFX.new()
	add_child_autofree(retro)
	dir = BattleDirector.new()
	add_child_autofree(dir)
	dir.setup(hs, retro, ui)

func after_each():
	Engine.time_scale = 1.0

func _ic() -> ICInstance:
	rs.logged_on = true
	rs.tally.add(12)        # Watcher and Shredder launched
	return rs.ic[-1]

func test_plays_every_kind_of_event_without_errors():
	var who := _ic()
	hs.begin_freeze([who])
	var roll := Dice.new(1).roll(6, 4)
	var events := [
		{"actor": &"decker", "action": &"attack", "target": who, "hit": true, "level": 3, "boxes": 6, "crit": true, "destroyed": true, "roll": roll, "text": "Serious"},
		{"actor": &"decker", "action": &"attack", "target": who, "hit": false, "level": 0, "roll": roll, "text": "none"},
		{"actor": &"decker", "action": &"evade", "target": who, "hit": true, "roll": roll, "text": "EVADED"},
		{"actor": &"decker", "action": &"deceive", "target": who, "hit": false, "roll": roll, "text": "SEEN THROUGH"},
		{"actor": who, "action": &"strike", "hit": true, "level": 2, "boxes": 3, "roll": roll, "text": "Moderate"},
		{"actor": who, "action": &"lethal", "hit": true, "level": 1, "boxes": 1, "roll": roll, "text": "Light", "crashed": true},
		{"actor": rs.ic[0], "action": &"scan", "hit": true, "roll": roll, "text": "+2 TALLY"},
		{"actor": &"decker", "action": &"jack_out", "hit": true, "text": "JACKED OUT"},
	]
	for ev in events:
		assert_gt(dir.play(ev, 1.0), 0.0)
	await wait_seconds(0.5)
	assert_almost_eq(Engine.time_scale, 1.0, 0.01, "hit-stop always lets go")

func test_cut_in_shows_and_goes():
	dir.cut_in("CRITICAL // SPIKE", Color.MAGENTA, 4.0)
	assert_not_null(ui.find_child("CutIn", true, false))
	await wait_seconds(0.4)
	assert_null(ui.find_child("CutIn", true, false))

func test_skip_mode_resolves_without_staging():
	var who := _ic()
	dir.settings = Node.new()
	dir.settings.set_script(preload("res://scripts/settings.gd"))
	dir.settings.battle_speed = 0
	add_child_autofree(dir.settings)
	dir.begin(Encounter.new(Dice.new(1), rs.decker, rs.deck, rs.host, rs.tally, rs.persona, rs.body, [who] as Array[ICInstance]))
	dir._on_resolved({"actor": &"decker", "action": &"attack", "target": who, "hit": true, "level": 4, "destroyed": true})
	assert_false(dir.busy)
	assert_false((hs.avatars[who] as ICAvatar).visible)

func test_ic_bodies_are_dressed_by_host_theme():
	var who := _ic()
	var av: ICAvatar = hs.avatars[who]
	assert_eq(av.theme, &"cathedral")
	assert_eq(av.display_name(), "Censer")
	assert_true(av.anim.has_animation("hunt"))

func test_ability_effects_play():
	dir.on_program(&"blink", true)
	dir.on_program(&"overclock", true)
	dir.on_program(&"gravity", false)
	dir.on_operation(&"analyze", 2.0)
	dir.on_operation(&"decrypt", 2.0)
	await wait_seconds(0.2)
	assert_true(true, "no errors")

func test_sounds_are_synthesised():
	for n in Sfx.NAMES:
		var w := Sfx.stream(n)
		assert_gt(w.data.size(), 1000, "%s has samples" % n)

func test_attack_leaps_swings_and_comes_home():
	var who := _ic()
	hs.begin_freeze([who])
	var rig: Node3D = hs.persona.animator.rig
	var weapon: Node3D = rig.find_child("Weapon", true, false)
	assert_not_null(weapon, "every persona carries a weapon")
	assert_false(weapon.visible, "sheathed outside a fight")
	var ev := {"actor": &"decker", "action": &"attack", "target": who, "hit": true, "level": 2, "boxes": 3, "roll": Dice.new(1).roll(6, 4), "text": "Moderate"}
	var t := dir.play(ev, 2.0)
	assert_true(weapon.visible, "drawn for the attack")
	assert_not_null(hs.find_child("WeaponTrail", true, false), "the blade leaves a trail")
	await wait_seconds(0.25)
	assert_gt(hs.persona.visual.position.length(), 0.3, "mid-leap, away from where you stood")
	await wait_seconds(t / 2.0 + 0.3)
	assert_eq(hs.persona.visual.position, Vector3.ZERO, "back where you started")
	assert_false(weapon.visible, "put away again")
