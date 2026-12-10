extends GutTest
## The CC0 Universal Animation Library (Standard) we build personas from.

const CLIPS := ["Idle", "Walk", "Jog_Fwd", "Sprint", "Jump_Start", "Jump", "Jump_Land", "Roll",
	"Crouch_Fwd", "Crouch_Idle", "Spell_Simple_Shoot", "Punch_Cross", "Hit_Chest", "Death01"]

func test_mannequin_and_clips_load():
	var s: Node3D = autofree(load("res://assets/characters/ual/ual_standard.glb").instantiate())
	var skel: Skeleton3D = s.find_children("*", "Skeleton3D", true, false)[0]
	assert_gt(skel.find_bone("DEF-head"), -1)
	assert_gt(skel.find_bone("DEF-spine.003"), -1)
	assert_gt(skel.find_bone("DEF-thigh.L"), -1)
	var ap: AnimationPlayer = s.find_children("*", "AnimationPlayer", true, false)[0]
	for c in CLIPS:
		assert_true(ap.has_animation(c), c)

func test_licence_is_cc0():
	var f := FileAccess.open("res://assets/characters/ual/LICENSE.txt", FileAccess.READ)
	assert_not_null(f)
	assert_string_contains(f.get_as_text(), "CC0 1.0")
