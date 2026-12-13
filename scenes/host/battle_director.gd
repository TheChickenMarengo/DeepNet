class_name BattleDirector
extends Node
## Stages a frozen encounter like an anime fight. The rules resolve at once
## (Encounter.resolved); the director then plays each event in turn: a camera
## shot, the moves, the effect, and on contact hit-stop, screen shake,
## knockback, sparks, an impact frame on big hits, layered sound, the dice
## bursting out as glyphs, and a half-second cut-in for big moments.
## Battle speed (Settings): 1 normal, 2 fast, 0 skip (results only).

const HAND := Vector3(0, 1.3, 0)

var host: HostScene
var retro: RetroFX
var ui: CanvasLayer
var settings: Node
var encounter: Encounter
var queue: Array[Dictionary] = []
var busy := false
var _shake := 0.0
var _shake_t := 0.0
var _cam_base: Transform3D
var _cutin: CanvasLayer
var _sfx_root: Node


func setup(p_host: HostScene, p_retro: RetroFX, p_ui: CanvasLayer) -> void:
	host = p_host
	retro = p_retro
	ui = p_ui
	settings = SettingsAccess.of(p_host)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_sfx_root = Node.new()
	_sfx_root.name = "Sfx"
	add_child(_sfx_root)


func begin(enc: Encounter) -> void:
	encounter = enc
	enc.resolved.connect(_on_resolved)
	queue.clear()
	busy = false
	# A security decker gets a boss entrance: name card and a line.
	for who in enc.ic:
		if who.def.family == &"decker" and who.is_engaged():
			cut_in("SECURITY DECKER: %s" % who.def.display_name.to_upper(), Color(1.0, 0.75, 0.2), speed())
			var av := _avatar(who)
			var line := SecurityDeckers.taunt(who.def.person, "start")
			if av and line != "":
				BattleFX.glyphs(host, av.global_position + Vector3(0, 2.6, 0), line, av.accent)
			break


func end() -> void:
	encounter = null
	queue.clear()
	busy = false
	Engine.time_scale = 1.0
	_shake = 0.0
	# Drop anything still scheduled from the fight (hit-stops, slow motion...).
	for c in get_children():
		if c is Timer:
			c.queue_free()


func speed() -> float:
	var s: int = settings.battle_speed if settings else 1
	if s == 0:
		return 0.0
	# Catch up if events pile up.
	return float(s) * (2.0 if queue.size() > 2 else 1.0)


func _on_resolved(ev: Dictionary) -> void:
	queue.append(ev)
	if not busy:
		_next()


func _next() -> void:
	if queue.is_empty() or host == null or not is_inside_tree():
		busy = false
		return
	busy = true
	var ev: Dictionary = queue.pop_front()
	var s := speed()
	if s <= 0.0:
		_resolve_quietly(ev)
		_next()
		return
	var seconds := play(ev, s)
	add_child(BattleFX.real_timer(seconds / s, _next))


## Skip mode: no staging, just make the world match the result.
func _resolve_quietly(ev: Dictionary) -> void:
	if ev.get("destroyed", false):
		var av := _avatar(ev.get("target"))
		if av:
			av.visible = false


func _avatar(who) -> ICAvatar:
	if who is ICInstance and host.avatars.has(who):
		return host.avatars[who]
	return null


func _me() -> Vector3:
	return host.persona.global_position


func _volume() -> float:
	var v: float = settings.sfx_volume if settings else 0.8
	return linear_to_db(maxf(v, 0.001)) - 4.0


func _sound(name: StringName, pitch := 1.0, extra_db := 0.0) -> void:
	Sfx.play(_sfx_root, name, _volume() + extra_db, pitch)


func _flashes_ok() -> bool:
	return settings == null or not settings.reduce_flashes


## Plays one event. Returns how long it takes at speed 1.
func play(ev: Dictionary, s: float) -> float:
	var actor = ev.get("actor")
	if actor is StringName:
		match ev.get("action"):
			&"attack": return _attack(ev, s)
			&"evade": return _evade(ev, s)
			&"deceive": return _deceive(ev, s)
			&"jack_out": return _jack_out(s)
		return 0.3
	var av := _avatar(actor)
	if av == null:
		return 0.2
	match ev.get("action"):
		&"scan": return _scan(av, ev, s)
		&"trace": return _trace(av, ev, s)
		&"repair": return _repair(av, ev, s)
		&"lockout": return _scan(av, ev, s)
		&"strike": return _strike(av, ev, s)
		&"lethal": return _lance(av, ev, s)
	return 0.3


# --- your moves ---------------------------------------------------------------------

## Your attack is physical: draw your weapon, crouch, leap in an arc at the
## IC, swing through it with a glowing trail on the blade, then hop back to
## where you stood and put the weapon away. One tween drives the whole move
## (ignoring hit-stop), so it always finishes, even if the fight ends mid-swing.
const LEAP_STOP := 1.5          # how far short of the IC you land (sword reach)
const LEAP_HEIGHT := 1.1
const SWING_SEEK := 0.5         # skip Sword_Attack's slow wind-up
const SWING_SPEED := 1.7        # contact lands ~0.25 s after the swing starts


func _attack(ev: Dictionary, s: float) -> float:
	var av := _avatar(ev.get("target"))
	var target := av.global_position + Vector3(0, 0.8, 0) if av else _me() + Vector3(0, 1, -5)
	var col: Color = host.persona.look.accent if host.persona.look else Color(0.4, 1.0, 1.0)
	var me := _me()
	var flat := Vector3(target.x - me.x, 0, target.z - me.z)
	var dir := flat.normalized() if flat.length() > 0.1 else Vector3(0, 0, -1)
	host.persona.facing = dir
	var land := dir * maxf(0.0, flat.length() - LEAP_STOP)
	_shot_side(me, target, s)
	var vis: Node3D = host.persona.visual
	var anim: PersonaAnimator = host.persona.animator
	var rig: Node3D = anim.rig if anim else null
	var weapon: Node3D = rig.find_child("Weapon", true, false) if rig else null
	var back: Node3D = rig.find_child("Blade", true, false) if rig else null
	var trail: WeakRef = weakref(null)     # the trail frees itself once it fades
	if weapon:
		weapon.visible = true
		trail = weakref(WeaponTrail.follow(host, weapon.find_child("TrailBase", true, false), weapon.find_child("TrailTip", true, false), col))
		BattleFX.sparks(host, weapon.global_position, col, 14, 3.0)
	if back:
		back.visible = false
	_sound(&"whoosh", 1.4, -4.0)
	if anim:
		anim.perform("Sword_Idle", 2.0 / s, 0.06, s)
	var tw := vis.create_tween()
	tw.set_ignore_time_scale(true)
	# 1. Crouch: the anticipation.
	tw.tween_property(vis, "position", Vector3(0, -0.2, 0), 0.12 / s).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	# 2. The leap: an arc that lands just in reach.
	tw.tween_callback(func():
		_sound(&"slash", 0.8, -2.0)
		if rig:
			BattleFX.afterimages(host, rig, col, 3, 0.06))
	tw.tween_method(func(t: float): vis.position = land * t + Vector3(0, sin(PI * t) * LEAP_HEIGHT - 0.2 * (1.0 - t), 0),
		0.0, 1.0, 0.28 / s).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# 3. The swing starts on landing; the trail runs through the cut.
	tw.parallel().tween_callback(func():
		if anim:
			anim.perform("Sword_Attack", 0.75 / s, 0.04, SWING_SPEED * s)
			if anim.ap and anim.ap.current_animation == "Sword_Attack":
				anim.ap.seek(SWING_SEEK, true)
		if trail.get_ref():
			trail.get_ref().emitting = true).set_delay(0.16 / s)
	tw.tween_interval(0.22 / s)
	tw.tween_callback(func():
		_sound(&"slash", 1.1)
		BattleFX.slash(host, target, dir, col)
		_impact(ev, av, target, col, s))
	tw.tween_interval(0.12 / s)
	tw.tween_callback(func():
		if trail.get_ref():
			trail.get_ref().finish())
	tw.tween_interval(0.18 / s)
	# 4. Hop back to where you stood.
	tw.tween_callback(func():
		if anim:
			anim.perform("Sword_Idle", 0.5 / s, 0.1, s))
	tw.tween_method(func(t: float): vis.position = land * (1.0 - t) + Vector3(0, sin(PI * t) * 0.6, 0),
		0.0, 1.0, 0.3 / s).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# 5. Sheathe.
	tw.tween_interval(0.15 / s)
	tw.tween_callback(func():
		vis.position = Vector3.ZERO
		if weapon:
			weapon.visible = false
		if back:
			back.visible = true
		if trail.get_ref():
			trail.get_ref().finish())
	return 1.4 + (0.4 if ev.get("destroyed", false) else 0.0)


## Side-on, wide enough to see the leap from you to the IC.
func _shot_side(me: Vector3, target: Vector3, s: float) -> void:
	var to := target - me
	to.y = 0
	var dir := to.normalized() if to.length() > 0.1 else Vector3(0, 0, -1)
	var side := Vector3(-dir.z, 0, dir.x)
	var mid := (me + Vector3(0, 1.1, 0) + target) * 0.5
	var span := maxf(to.length(), 3.0)
	_move_cam(mid + side * (span * 0.6 + 2.0) - dir * 0.8 + Vector3(0, 0.9, 0), mid, s)


## Contact: everything that makes a hit feel heavy.
func _impact(ev: Dictionary, av: ICAvatar, at: Vector3, col: Color, s: float) -> void:
	var level: int = ev.get("level", 0)
	var roll: RollResult = ev.get("roll")
	var dice_text := _dice(roll)
	if not ev.get("hit", false):
		_sound(&"whoosh", 1.3)
		if av:
			var tw := av.create_tween()
			tw.set_ignore_time_scale(true)
			tw.tween_property(av.look, "position:x", av.look.position.x + 0.6, 0.08 / s)
			tw.tween_property(av.look, "position:x", av.look.position.x, 0.25 / s)
		BattleFX.glyphs(host, at + Vector3(0, 0.6, 0), "%s  MISS" % dice_text, Color(0.7, 0.75, 0.85))
		return
	_hitstop(0.035 + 0.03 * level, s)
	_shake_now(0.08 + 0.07 * level)
	if level >= Damage.Level.SERIOUS and _flashes_ok() and retro:
		retro.flash_impact(0.05)
	BattleFX.sparks(host, at, col, 30 + level * 20, 6.0 + level * 2.0)
	if level >= Damage.Level.SERIOUS:
		BattleFX.rings(host, at, col, 1, 3.0, false)
	_sound(&"thud" if level >= Damage.Level.SERIOUS else &"hit", 1.0 - 0.08 * level, 2.0 if level >= Damage.Level.SERIOUS else 0.0)
	if av:
		av.hurt(_me(), level, s)
	BattleFX.glyphs(host, at + Vector3(0, 0.6, 0), "%s  %s" % [dice_text, String(ev.get("text", "")).to_upper()], col, level >= Damage.Level.SERIOUS)
	if ev.get("destroyed", false) and av:
		_later(0.25 / s, func():
			av.die(s)
			_sound(&"shatter", 1.0, 2.0))
		cut_in("IC DESTROYED", col, s)
	elif ev.get("crit", false):
		cut_in("CRITICAL // SPIKE", col, s)


func _evade(ev: Dictionary, s: float) -> float:
	var col: Color = host.persona.look.accent if host.persona.look else Color(0.4, 1.0, 1.0)
	var av := _avatar(ev.get("target"))
	if av:
		_shot_over_shoulder(av.global_position, s)
	if host.persona.animator:
		host.persona.animator.perform("Roll", 0.9 / s, 0.05, s)
	_sound(&"whoosh", 1.0)
	if ev.get("hit", false):
		BattleFX.afterimages(host, host.persona.rig, col, 4, 0.06 / s)
		_slowmo(0.3, 0.45, s)
		BattleFX.glyphs(host, _me() + Vector3(0, 2.0, 0), "%s  EVADED" % _dice(ev.get("roll")), col, true)
	else:
		BattleFX.glyphs(host, _me() + Vector3(0, 2.0, 0), "%s  CAUGHT" % _dice(ev.get("roll")), Color(1.0, 0.5, 0.4))
	return 1.0


func _deceive(ev: Dictionary, s: float) -> float:
	var host_col := Color(1.0, 0.76, 0.3)
	var av := _avatar(ev.get("target"))
	if av:
		host_col = av.color
		_shot_over_shoulder(av.global_position, s)
	if host.persona.animator:
		host.persona.animator.perform("Spell_Simple_Idle_Loop", 0.8 / s, 0.1, s)
	_sound(&"glitch", 1.0)
	BattleFX.glitch(host.persona.rig, 0.6 / s)
	BattleFX.code_burst(host, _me() + Vector3(0, 1.2, 0), host_col, 10)
	var ok: bool = ev.get("hit", false)
	BattleFX.glyphs(host, _me() + Vector3(0, 2.0, 0), "%s  %s" % [_dice(ev.get("roll")), String(ev.get("text", ""))], host_col if ok else Color(1.0, 0.5, 0.4), ok)
	return 0.9


func _jack_out(s: float) -> float:
	_sound(&"zap", 0.6, 2.0)
	BattleFX.code_burst(host, _me() + Vector3(0, 1.2, 0), Color(0.5, 1.0, 0.6), 30)
	return 0.6


# --- their moves --------------------------------------------------------------------

func _ic_tell(av: ICAvatar, s: float) -> void:
	_shot_on_ic(av, s)
	av.face(_me())
	av.tell(s)
	_sound(&"blip", 0.7)


func _scan(av: ICAvatar, ev: Dictionary, s: float) -> float:
	_ic_tell(av, s)
	_later(0.3 / s, func():
		BattleFX.beam(host, av.global_position + Vector3(0, 0.6, 0), _me() + Vector3(0, 1.0, 0), av.accent, 0.12, 0.6 / s)
		_sound(&"scan", 1.0)
		BattleFX.glyphs(host, _me() + Vector3(0, 2.2, 0), String(ev.get("text", "")), av.accent))
	return 1.0


## A security decker reaches down the wire for you: a thin beam and a counter.
func _trace(av: ICAvatar, ev: Dictionary, s: float) -> float:
	_ic_tell(av, s)
	_later(0.3 / s, func():
		BattleFX.beam(host, av.global_position + Vector3(0, 1.0, 0), _me() + Vector3(0, 1.2, 0), Color(1.0, 0.85, 0.2), 0.06, 0.9 / s)
		_sound(&"scan", 0.6)
		BattleFX.glyphs(host, _me() + Vector3(0, 2.3, 0), String(ev.get("text", "")), Color(1.0, 0.85, 0.2), true))
	var line := SecurityDeckers.taunt(av.ic.def.person, "trace")
	if line != "":
		_later(0.6 / s, func(): BattleFX.glyphs(host, av.global_position + Vector3(0, 2.4, 0), line, av.accent))
	return 1.2


func _repair(av: ICAvatar, ev: Dictionary, s: float) -> float:
	_ic_tell(av, s)
	BattleFX.code_burst(host, av.global_position + Vector3(0, 1.0, 0), Color(0.4, 1.0, 0.6), 30)
	BattleFX.glyphs(host, av.global_position + Vector3(0, 2.4, 0), "%s  %s" % [String(ev.get("text", "")), SecurityDeckers.taunt(av.ic.def.person, "repair")],
		Color(0.4, 1.0, 0.6))
	_sound(&"blip", 1.3)
	return 1.0


func _strike(av: ICAvatar, ev: Dictionary, s: float) -> float:
	_ic_tell(av, s)
	_later(0.3 / s, func():
		av.attack(_me(), s)
		_sound(&"slash", 0.85))
	_later(0.42 / s, func(): _you_get_hit(av, ev, s, false))
	return 1.3


func _lance(av: ICAvatar, ev: Dictionary, s: float) -> float:
	_ic_tell(av, s)
	_later(0.3 / s, func(): av.attack(_me(), s))
	_later(0.6 / s, func():
		BattleFX.beam(host, av.global_position + Vector3(0, 1.4, 0), _me() + Vector3(0, 1.2, 0), Color(1.0, 0.15, 0.25), 0.3, 0.7 / s)
		_sound(&"lance", 1.0, 2.0)
		if _flashes_ok():
			_screen_flood(Color(1.0, 0.1, 0.15), s)
		_you_get_hit(av, ev, s, true))
	return 1.6


func _you_get_hit(av: ICAvatar, ev: Dictionary, s: float, lethal: bool) -> void:
	var at := _me() + Vector3(0, 1.1, 0)
	var level: int = ev.get("level", 0)
	if not ev.get("hit", false):
		if host.persona.animator:
			host.persona.animator.perform("Roll", 0.6 / s, 0.05, s * 1.3)
		BattleFX.glyphs(host, at + Vector3(0, 0.8, 0), "%s  MISSED YOU" % _dice(ev.get("roll")), Color(0.7, 0.75, 0.85))
		_sound(&"whoosh", 1.2)
		return
	_hitstop(0.04 + 0.03 * level, s)
	_shake_now(0.12 + 0.09 * level)
	if level >= Damage.Level.SERIOUS and _flashes_ok() and retro:
		retro.flash_impact(0.06)
	if host.persona.animator:
		host.persona.animator.react(level, s, ev.get("crashed", false))
	BattleFX.sparks(host, at, av.accent, 25 + level * 15, 7.0)
	_sound(&"thud" if level >= Damage.Level.SERIOUS else &"hit", 0.9, 2.0 if level >= Damage.Level.SERIOUS else 0.0)
	var what := "BODY" if lethal else "PERSONA"
	BattleFX.glyphs(host, at + Vector3(0, 0.8, 0), "%s  %s -%d" % [String(ev.get("text", "")).to_upper(), what, int(ev.get("boxes", 0))],
		Color(1.0, 0.35, 0.3), level >= Damage.Level.SERIOUS)
	if ev.get("crashed", false):
		BattleFX.code_burst(host, at, Color(1.0, 0.3, 0.3), 30)
		cut_in("PERSONA CRASH" if not lethal else "FLATLINE", Color(1.0, 0.25, 0.3), s)


# --- camera, time and screen ----------------------------------------------------------

func _cam() -> Camera3D:
	return host.freeze_camera


func _move_cam(pos: Vector3, look_at: Vector3, s: float) -> void:
	var cam := _cam()
	if cam == null:
		return
	var target := Transform3D(Basis.looking_at((look_at - pos).normalized(), Vector3.UP), pos)
	var tw := cam.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(cam, "global_transform", target, 0.25 / s).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## Behind your shoulder, framing the target.
func _shot_over_shoulder(target: Vector3, s: float) -> void:
	var me := _me() + Vector3(0, 1.4, 0)
	var to := target - me
	to.y = 0
	var dir := to.normalized() if to.length() > 0.1 else Vector3(0, 0, -1)
	var side := Vector3(-dir.z, 0, dir.x)
	_move_cam(me - dir * 3.2 + side * 1.4 + Vector3(0, 0.6, 0), (me + target) * 0.5, s)


## Close on the IC for its tell.
func _shot_on_ic(av: ICAvatar, s: float) -> void:
	var at := av.global_position + Vector3(0, 0.8, 0)
	var to := _me() - at
	to.y = 0
	var dir := to.normalized() if to.length() > 0.1 else Vector3(0, 0, 1)
	var side := Vector3(-dir.z, 0, dir.x)
	_move_cam(at + dir * 3.5 + side * 1.8 + Vector3(0, 0.4, 0), at, s)


## Hold everything for a moment on contact (real time).
func _hitstop(seconds: float, s: float) -> void:
	if encounter == null:
		return
	Engine.time_scale = 0.05
	get_tree().create_timer(seconds / s, true, false, true).timeout.connect(func():
		if Engine.time_scale < 0.5:
			Engine.time_scale = 1.0)


func _slowmo(scale: float, seconds: float, s: float) -> void:
	if encounter == null:
		return
	Engine.time_scale = scale
	get_tree().create_timer(seconds / s, true, false, true).timeout.connect(func(): Engine.time_scale = 1.0)


func _shake_now(amount: float) -> void:
	_shake = maxf(_shake, amount)


func _screen_flood(c: Color, s: float) -> void:
	if ui == null:
		return
	var r := ColorRect.new()
	r.color = Color(c, 0.45)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(r)
	var tw := r.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(r, "color:a", 0.0, 0.7 / s)
	tw.tween_callback(r.queue_free)


## A half-second anime cut-in: a diagonal band with the moment's name.
func cut_in(text: String, col: Color, s: float) -> void:
	if ui == null or (settings and settings.reduce_flashes):
		return
	var band := Control.new()
	band.name = "CutIn"
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var vp := ui.get_viewport().get_visible_rect().size if ui.get_viewport() else Vector2(1280, 720)
	var outer := ColorRect.new()
	outer.color = col
	outer.size = Vector2(vp.x * 1.6, 150)
	outer.position = Vector2(-vp.x * 0.3, vp.y * 0.5 - 75)
	outer.pivot_offset = outer.size * 0.5
	outer.rotation = deg_to_rad(-6)
	band.add_child(outer)
	var inner := ColorRect.new()
	inner.color = Color(0.03, 0.02, 0.06)
	inner.size = Vector2(outer.size.x, 120)
	inner.position = Vector2(0, 15)
	outer.add_child(inner)
	var l := ThemeUtil.label(text, 64, Color.WHITE, true)
	l.position = Vector2(vp.x * 0.3 + 60, 20)
	inner.add_child(l)
	ui.add_child(band)
	band.position.x = -vp.x
	var tw := band.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(band, "position:x", 0.0, 0.12 / s).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.45 / s)
	tw.tween_property(band, "position:x", vp.x, 0.12 / s).set_ease(Tween.EASE_IN)
	tw.tween_callback(band.queue_free)


# --- abilities outside fights ----------------------------------------------------------

var _aura: Node3D
var _aura_left := 0.0
var _foot_t := 0.0
var _spark_t := 0.0


## A movement program ran (or fizzled): its own look and sound.
func on_program(id: StringName, ran: bool) -> void:
	var p := host.persona
	if not ran:
		_sound(&"glitch", 1.4, -4.0)
		BattleFX.glyphs(host, p.global_position + Vector3(0, 2.0, 0), "FIZZLE", Color(0.6, 0.6, 0.7))
		return
	var rating := maxi(p._rating(id), 1)
	match id:
		&"blink":
			var start := p.global_position
			BattleFX.tear(host, start, Color(0.78, 0.55, 1.0))
			_sound(&"zap", 1.6)
			_later(0.02, func(): BattleFX.tear(host, p.global_position, Color(0.78, 0.55, 1.0)))
		&"overclock":
			_aura_on(Color(1.0, 0.55, 0.15), MovePrograms.duration(id, rating), Vector3(0, 0, 4), 0.2)
			_sound(&"whoosh", 1.6)
		&"gravity":
			_aura_on(Color(0.6, 0.75, 0.9), MovePrograms.duration(id, rating), Vector3(0, 1.5, 0), 0.0)
			_sound(&"scan", 0.6)
		&"wallwalker":
			_sound(&"blip", 1.3)
			BattleFX.rings(host, p.global_position + Vector3(0, 0.1, 0), Color(0.5, 1.0, 0.55), 1, 2.5)
		&"tether":
			_sound(&"zap", 0.9)
			_later(0.02, func():
				if "_zip_target" in p:
					BattleFX.beam(host, p.global_position + Vector3(0, 1.0, 0), p._zip_target + Vector3(0, 1.0, 0), Color(1.0, 0.9, 0.3), 0.05, 0.6))
		&"railrider":
			_sound(&"zap", 1.3)
			BattleFX.sparks(host, p.global_position, Color(1.0, 0.8, 0.3), 30, 5.0)


## Hacking operations get their own visuals too.
func on_operation(op: StringName, _duration: float) -> void:
	var p := host.persona
	var hand := p.global_position + HAND
	var store := host.get_node_or_null("DataStore") as Node3D
	match op:
		&"analyze":
			BattleFX.rings(host, p.global_position + Vector3(0, 0.2, 0), Color(0.3, 0.95, 1.0), 3, 12.0)
			_sound(&"scan", 0.8)
		&"locate", &"download":
			var from := store.global_position + Vector3(0, 1.0, 0) if store and op == &"download" else hand + Vector3(0, 0, -6).rotated(Vector3.UP, p.pivot.rotation.y)
			BattleFX.stream(host, from, hand, Color(0.5, 1.0, 0.6), 14)
			_sound(&"blip", 1.2)
		&"decrypt":
			var at := store.global_position + Vector3(0, 1.4, 0) if store else hand + Vector3(0, 0.5, 0)
			BattleFX.lock_break(host, at, Color(1.0, 0.8, 0.3))
			_sound(&"glitch", 0.8, -2.0)
		&"log_on", &"log_off":
			BattleFX.code_burst(host, hand, Color(0.5, 1.0, 0.6), 12)
			_sound(&"blip", 0.8)


## Streaks around you while a program runs (Overclock's heat, Gravity's debris).
func _aura_on(col: Color, seconds: float, velocity: Vector3, spread_up: float) -> void:
	if _aura:
		_aura.queue_free()
	var p := CPUParticles3D.new()
	p.amount = 20 if OS.has_feature("web") else 50
	p.lifetime = 0.7
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.8
	p.direction = velocity.normalized() if velocity.length() > 0.0 else Vector3.UP
	p.initial_velocity_min = velocity.length() * 0.5
	p.initial_velocity_max = velocity.length()
	p.gravity = Vector3(0, spread_up, 0)
	var m := BoxMesh.new()
	m.size = Vector3(0.03, 0.03, 0.5) if velocity.z != 0.0 else Vector3(0.12, 0.05, 0.1)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 3.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material = mat
	p.mesh = m
	p.position = Vector3(0, 1.0, 0)
	host.persona.add_child(p)
	_aura = p
	_aura_left = seconds


func _tick_abilities(delta: float) -> void:
	if host == null or host.persona == null:
		return
	var p := host.persona
	if _aura:
		_aura_left -= delta
		if _aura_left <= 0.0:
			_aura.queue_free()
			_aura = null
	if p.is_active(&"wallwalker") and p.move_state == &"wallrun":
		_foot_t -= delta
		if _foot_t <= 0.0:
			_foot_t = 0.15
			var f := MeshInstance3D.new()
			var q := BoxMesh.new()
			q.size = Vector3(0.25, 0.05, 0.4)
			f.mesh = q
			f.material_override = BattleFX._glow(Color(0.5, 1.0, 0.55), 4.0)
			host.add_child(f)
			f.global_position = p.global_position + Vector3(0, 0.1, 0)
			BattleFX._free_after(f, 1.5)
	if p.is_active(&"railrider") and p.move_state == &"ride":
		_spark_t -= delta
		if _spark_t <= 0.0:
			_spark_t = 0.12
			BattleFX.sparks(host, p.global_position, Color(1.0, 0.8, 0.3), 8, 4.0)


## Calls `f` after real seconds; the timer is the director's child, so nothing
## fires after the fight (or the director) is gone.
func _later(seconds: float, f: Callable) -> void:
	add_child(BattleFX.real_timer(seconds, f))


static func _dice(roll: RollResult) -> String:
	if roll == null:
		return ""
	var parts: PackedStringArray = []
	for d in roll.dice:
		parts.append(str(d))
	return " ".join(parts)


func _process(delta: float) -> void:
	_tick_abilities(delta)
	var cam := _cam()
	if cam == null:
		return
	if _shake > 0.001:
		_shake_t += 0.016
		var dt := 1.0 / maxf(Engine.get_frames_per_second(), 30.0)
		cam.h_offset = sin(_shake_t * 87.0) * _shake * 0.5
		cam.v_offset = cos(_shake_t * 71.0) * _shake * 0.5
		_shake = maxf(0.0, _shake - dt * 1.6)
	elif cam.h_offset != 0.0 or cam.v_offset != 0.0:
		cam.h_offset = 0.0
		cam.v_offset = 0.0
