class_name ArenaFight
extends Node3D
## The hologram fight in the Arena's pit: a runner and an IC trade a blow
## every few seconds, and the crowd cheers each one.

signal blow

const REACH := 2.5

var fighter: Node3D
var ic: ICAvatar
var crowd: IndoorCrowd
var _wait := 3.0
var _turn := 0
var _dice := Dice.new(303)


static func add(s: Node3D, centre: Vector3, look: PersonaLook) -> ArenaFight:
	var f := ArenaFight.new()
	f.name = "ArenaFight"
	f.position = centre
	s.add_child(f)
	f.fighter = RigBuilder.build(look.clamped(), null, true)
	f.fighter.position = Vector3(-REACH, 0, 0)
	f.fighter.rotation.y = PI * 0.5
	f.add_child(f.fighter)
	(f.fighter.find_child("Weapon", true, false) as Node3D).visible = true
	Clips.play(RigBuilder.animation_player(f.fighter), &"Sword_Idle", 0.0)
	f.ic = ICAvatar.new()
	f.add_child(f.ic)
	f.ic.setup(ICInstance.new(load("res://data/ic_shredder.tres"), 5, &"arena"), Vector3(REACH, 0.6, 0))
	f.ic.ic.state = &"hunting"
	f.ic.cone.queue_free()
	f.ic.cone = null
	f.ic.face(f.fighter.global_position)
	return f


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = 5.0 + CityKit.rand(_dice) * 4.0
		strike()


func strike() -> void:
	_turn += 1
	var ap := RigBuilder.animation_player(fighter)
	var home := Vector3(-REACH, 0, 0)
	if _turn % 2 == 1:
		Clips.play(ap, &"Sword_Attack", 0.1)
		ap.seek(0.5, true)
		var tw := fighter.create_tween()
		tw.tween_property(fighter, "position", Vector3(REACH - 1.6, 0, 0), 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_callback(_land.bind(true))
		tw.tween_interval(0.35)
		tw.tween_property(fighter, "position", home, 0.4).set_trans(Tween.TRANS_SINE)
		tw.tween_callback(func(): Clips.play(ap, &"Sword_Idle"))
	else:
		ic.attack(fighter.global_position)
		var tw := fighter.create_tween()
		tw.tween_interval(0.25)
		tw.tween_callback(func():
			_land(false)
			Clips.play(ap, &"Hit_Chest", 0.05))
		tw.tween_property(fighter, "position", home + Vector3(-0.7, 0, 0), 0.08)
		tw.tween_property(fighter, "position", home, 0.6)
		tw.tween_callback(func(): Clips.play(ap, &"Sword_Idle"))


func _land(on_ic: bool) -> void:
	var at := to_global(Vector3(REACH - 0.6, 1.0, 0) if on_ic else Vector3(-REACH, 1.2, 0))
	BattleFX.sparks(self, at, Color(0.3, 0.95, 1.0) if on_ic else Color(1.0, 0.25, 0.3), 30, 6.0)
	if on_ic:
		ic.hurt(fighter.global_position, 1)
	blow.emit()
	if is_instance_valid(crowd):
		crowd.cheer()
