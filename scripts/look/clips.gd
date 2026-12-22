class_name Clips
extends RefCounted
## One place that knows how the animation pack's clips are named. The pack
## says "Idle_Loop"; the importer keeps only "Idle". Ask for either.


## The clip's name in this player, or &"" if it has no such clip.
static func resolve(ap: AnimationPlayer, clip: StringName) -> StringName:
	if ap.has_animation(clip):
		return clip
	var s := String(clip)
	if ap.has_animation(s + "_Loop"):
		return StringName(s + "_Loop")
	if ap.has_animation(s.trim_suffix("_Loop")):
		return StringName(s.trim_suffix("_Loop"))
	return &""


## Plays a clip unless it's already playing. Ask for a "_Loop" clip and it loops.
static func play(ap: AnimationPlayer, clip: StringName, blend := 0.25) -> void:
	var name := resolve(ap, clip)
	if name == &"" or (ap.is_playing() and ap.current_animation == name):
		return
	if String(clip).ends_with("_Loop"):
		ap.get_animation(name).loop_mode = Animation.LOOP_LINEAR
	ap.play(name, blend)
