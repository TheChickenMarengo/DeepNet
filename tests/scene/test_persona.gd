extends GutTest
## The persona: Runner movement wearing a PersonaLook.

var persona: Persona

func before_each():
	persona = preload("res://scenes/persona/persona.tscn").instantiate()
	persona.use_player_input = false
	add_child_autofree(persona)

func test_is_a_runner_with_a_camera():
	assert_true(persona is Runner)
	assert_not_null(persona.camera)

func test_starts_with_the_default_look():
	assert_not_null(persona.rig)
	assert_eq(persona.look.kit, &"ghost")
	assert_not_null(RigBuilder.animation_player(persona.rig))

func test_apply_look_replaces_the_rig():
	var old := persona.rig
	var l := PersonaLook.default_look()
	l.kit = &"punk"
	persona.apply_look(l)
	assert_ne(persona.rig, old)
	assert_not_null(persona.rig.find_child("Crest", true, false))

func test_gear_follows_the_deck():
	var d: DeckDef = (load("res://data/deck_premade.tres") as DeckDef).duplicate(true)
	d.armor = 2
	persona.apply_look(PersonaLook.default_look(), d)
	assert_eq(persona.rig.find_child("Plating", true, false).get_child_count(), 2)

func test_motion_style_changes_blending_not_speed():
	var l := PersonaLook.default_look()
	l.motion = &"twitchy"
	persona.apply_look(l)
	assert_lt(persona.animator.blend_scale, 1.0)
	assert_eq(Runner.RUN_SPEED, 9.0)

func test_trail_only_when_chosen():
	var l := PersonaLook.default_look()
	l.trail = &"none"
	persona.apply_look(l)
	assert_null(persona.trail)
	l.trail = &"ribbon"
	persona.apply_look(l)
	assert_not_null(persona.trail)
	assert_eq(persona.trail.kind, &"ribbon")

func test_encounter_actions_play_moves():
	persona.animator.play_action(&"evade", Vector3(0, 1, -5))
	assert_eq(persona.animator.current_clip(), "Roll")
	persona.animator.play_action(&"attack", Vector3(0, 1, -5))
	assert_eq(persona.animator.current_clip(), "Spell_Simple_Shoot")
	persona.animator.play_hit()
	assert_eq(persona.animator.current_clip(), "Hit_Chest")
