class_name PersonaAnimator
extends Node
## Drives the CC0 mannequin's clips from a Runner's movement state,
## with procedural poses for moves the pack has no clip for (flip, wall run,
## dash lean, highway surfing), plus small effects (afterimage streaks,
## double-jump glyphs, speed FOV). The look's motion style changes how the
## clips blend (snappier or floatier), never the speed.

var runner: Runner
var rig: Node3D
var ap: AnimationPlayer
var _current := ""
var _flip := 0.0
var _streak_cd := 0.0
var _base_fov := 72.0
## Blend-time and playback multipliers from the look's motion style.
var blend_scale := 1.0
var _hold := 0.0          # a one-shot action is playing: locomotion waits
var _glitch := 0.0
var play_scale := 1.0


func set_motion(style: StringName) -> void:
	match style:
		&"twitchy":
			blend_scale = 0.5
			play_scale = 1.15
		&"floaty":
			blend_scale = 1.7
			play_scale = 0.9
		_:
			blend_scale = 1.0
			play_scale = 1.0


func setup(p_runner: Runner, p_rig: Node3D) -> void:
	runner = p_runner
	rig = p_rig
	runner.visual.add_child(rig)
	ap = RigBuilder.animation_player(rig)
	runner.double_jumped.connect(_on_double_jump)
	runner.landed.connect(func(h): if h > 3.0: _play("Jump_Land", 0.05))


func _play(clip: String, blend := 0.15, speed := 1.0) -> void:
	var name := clip if ap.has_animation(clip) else clip.trim_suffix("_Loop")
	if name == _current and ap.is_playing():
		ap.speed_scale = speed * play_scale
		return
	_current = name
	ap.play(name, blend * blend_scale)
	ap.speed_scale = speed * play_scale


func current_clip() -> String:
	return _current


## Encounter moves: attack (cast + beam), evade (roll), deceive (glitch), jack out (dissolve).
func play_action(action: StringName, target: Vector3) -> void:
	match action:
		&"attack":
			_play("Spell_Simple_Shoot", 0.05)
			_hold = 1.2
			_beam(target)
		&"evade":
			_play("Roll", 0.05)
			_hold = 1.0
		&"deceive":
			_play("Spell_Simple_Idle_Loop", 0.1)
			_hold = 0.8
			_glitch = 0.6
		&"jack_out":
			_play("Death01", 0.1)
			_hold = 2.0
			var tw := rig.create_tween()
			tw.tween_property(rig, "scale", rig.scale * Vector3(0.05, 1.6, 0.05), 0.9).set_delay(0.3)
	if action != &"jack_out" and runner:
		var to := target - runner.global_position
		if Vector2(to.x, to.z).length() > 0.1:
			runner.facing = Vector3(to.x, 0, to.z).normalized()


func play_hit() -> void:
	_play("Hit_Chest", 0.05)
	_hold = 0.7


## Play a clip as a one-shot move and hold it (the battle director's moves).
func perform(clip: String, hold: float, blend := 0.05, speed := 1.0) -> void:
	_play(clip, blend, speed)
	_hold = hold


## A hit reaction scaled to the damage: a flinch for Light, a stagger for
## Serious (knocked back a step), a collapse on Deadly or a crash.
func react(level: int, speed := 1.0, crashed := false) -> void:
	if rig == null:
		return
	if crashed or level >= Damage.Level.DEADLY:
		perform("Death01", 2.0 / speed, 0.05, speed)
		return
	perform("Hit_Chest", (0.5 + 0.2 * level) / speed, 0.03, speed * (1.3 if level <= Damage.Level.LIGHT else 1.0))
	if level >= Damage.Level.SERIOUS:
		var back := -rig.global_transform.basis.z * -0.6
		var home := rig.position
		var tw := rig.create_tween()
		tw.set_ignore_time_scale(true)
		tw.tween_property(rig, "position", home + rig.get_parent().global_transform.basis.inverse() * back, 0.08 / speed)
		tw.tween_property(rig, "position", home, 0.4 / speed)


func _beam(target: Vector3) -> void:
	if runner == null or runner.get_parent() == null:
		return
	var from := runner.global_position + Vector3.UP * 1.4
	var d := target - from
	if d.length() < 0.1:
		return
	var b := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.06
	cm.bottom_radius = 0.06
	cm.height = d.length()
	b.mesh = cm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.4, 1.0, 1.0, 0.9)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	b.material_override = m
	runner.get_parent().add_child(b)
	b.global_position = from + d * 0.5
	b.look_at(target, Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.RIGHT)
	b.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	var tw := b.create_tween()
	tw.tween_property(m, "albedo_color:a", 0.0, 0.5).set_delay(0.25)
	tw.tween_callback(b.queue_free)


func _process(delta: float) -> void:
	if runner == null or not is_instance_valid(rig):
		return
	if _glitch > 0.0:
		_glitch = maxf(0.0, _glitch - delta)
		rig.visible = _glitch <= 0.0 or fmod(_glitch, 0.12) > 0.05
	if _hold > 0.0:
		_hold = maxf(0.0, _hold - delta)
		_face(delta)
		return
	if not runner.input_enabled and runner.is_on_floor():
		_play("Spell_Simple_Idle_Loop", 0.25)     # combat stance while the world is frozen
		_face(delta)
		return
	var st := runner.move_state
	var spd := runner.horizontal_speed()
	var pitch := 0.0
	var roll := 0.0
	var yaw_off := 0.0
	var drop := 0.0
	match st:
		&"ground":
			if runner.cue(&"land") > 0.12:
				_play("Jump_Land", 0.05)
			elif spd < 0.6:
				_play("Idle_Loop", 0.25)
			elif spd < 5.0:
				_play("Walk_Loop", 0.2, spd / 2.0)
			elif spd < 11.0:
				_play("Jog_Fwd_Loop", 0.15, spd / 6.0)
			else:
				_play("Sprint_Loop", 0.12, spd / 10.0)
				pitch = deg_to_rad(8)
		&"slide":
			_play("Crouch_Fwd_Loop", 0.08, 0.3)
			pitch = deg_to_rad(-22)
			drop = 0.25
		&"air":
			if runner.cue(&"vault") > 0.0:
				_play("Jump_Start", 0.05, 1.6)
				pitch = deg_to_rad(25)
			elif runner.velocity.y > 2.0 and runner.cue(&"jump") > 0.0:
				_play("Jump_Start", 0.05, 1.4)
			else:
				_play("Jump_Loop", 0.2)
				pitch = deg_to_rad(clampf(-runner.velocity.y * 1.5, -15, 20))
		&"dash":
			_play("Sprint_Loop", 0.05, 2.0)
			pitch = deg_to_rad(38)
			_streak()
		&"wallrun":
			_play("Sprint_Loop", 0.1, spd / 10.0)
			var right := Vector3(-runner.facing.z, 0, runner.facing.x)
			roll = deg_to_rad(38) * (-1.0 if runner.wall_normal.dot(right) < 0.0 else 1.0)
		&"ride":
			_play("Crouch_Idle_Loop", 0.12)
			yaw_off = deg_to_rad(70)
			roll = deg_to_rad(-8)
			_streak()
		&"zip":
			_play("Jump_Loop", 0.1)
			pitch = deg_to_rad(30)
			_streak()
		&"hang":
			_play("Spell_Simple_Idle_Loop", 0.15)
	# Double-jump front flip.
	if _flip > 0.0:
		_flip = maxf(0.0, _flip - delta)
		pitch += TAU * (1.0 - _flip / 0.45)
	_face(delta, yaw_off)
	rig.rotation.x = lerp_angle(rig.rotation.x, pitch, clampf(delta * (30.0 if _flip > 0.0 else 10.0), 0, 1))
	rig.rotation.z = lerp_angle(rig.rotation.z, roll, clampf(delta * 10.0, 0, 1))
	rig.position.y = lerpf(rig.position.y, -drop, clampf(delta * 12.0, 0, 1))
	# Speed sells it: FOV kick with speed and dashes.
	if runner.camera:
		var kick := clampf((spd - Runner.RUN_SPEED) / 12.0, 0.0, 1.0) * 14.0 + (10.0 if st == &"dash" else 0.0)
		runner.camera.fov = lerpf(runner.camera.fov, _base_fov + kick, clampf(delta * 6.0, 0, 1))
	_streak_cd = maxf(0.0, _streak_cd - delta)


func _face(delta: float, yaw_off := 0.0) -> void:
	var target_yaw := atan2(runner.facing.x, runner.facing.z) + yaw_off
	rig.rotation.y = lerp_angle(rig.rotation.y, target_yaw, clampf(delta * 14.0, 0, 1))


func _on_double_jump() -> void:
	_flip = 0.45
	# A glyph platform flashes under your feet.
	var g := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.9
	cm.bottom_radius = 0.9
	cm.height = 0.04
	cm.radial_segments = 6
	g.mesh = cm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.3, 1.0, 1.0, 0.8)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	g.material_override = m
	runner.get_parent().add_child(g)
	g.global_position = runner.global_position
	var tw := g.create_tween()
	tw.tween_property(m, "albedo_color:a", 0.0, 0.5)
	tw.parallel().tween_property(g, "scale", Vector3(2.2, 1, 2.2), 0.5)
	tw.tween_callback(g.queue_free)


func _streak() -> void:
	if _streak_cd > 0.0 or runner.get_parent() == null:
		return
	_streak_cd = 0.04
	var s := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.3
	cm.height = 1.7
	s.mesh = cm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.3, 0.8, 0.35)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	s.material_override = m
	runner.get_parent().add_child(s)
	s.global_position = runner.global_position + Vector3.UP * 0.9
	var tw := s.create_tween()
	tw.tween_property(m, "albedo_color:a", 0.0, 0.25)
	tw.tween_callback(s.queue_free)
