class_name IndoorCrowd
extends Node3D
## The people in a room, all busy: dancing, watching, playing, browsing,
## sitting and talking. A room gives a list of spots (best first: the web
## build only fills the first few):
##   {pos, face, act}; browsers also get {stops: places to look, gaps: the x
##   of each way through between the rows}.

const MOST := 14
const MOST_WEB := 5
const CLIPS := {&"dance": &"Dance_Loop", &"watch": &"Idle_Loop", &"sit": &"Sitting_Idle_Loop",
	&"sit_talk": &"Sitting_Talking_Loop", &"talk": &"Idle_Talking_Loop", &"play": &"Idle_Loop", &"browse": &"Idle_Loop"}
## Sitting down puts the hips this far behind the feet.
const SIT_BACK := 0.33
const WALK := 1.3

var people: Array[Dictionary] = []      # {rig, ap, act, home, yaw, wait, cheer, way, hop}
var _dice: Dice


static func add(s: Node3D, spots: Array[Dictionary], seed_value: int) -> IndoorCrowd:
	var c := IndoorCrowd.new()
	c.name = "IndoorCrowd"
	c._dice = Dice.new(seed_value)
	s.add_child(c)
	for i in mini(spots.size(), MOST_WEB if OS.has_feature("web") else MOST):
		c._join(spots[i], i)
	return c


## Seats along a sofa placed with InteriorRooms._sofa(pos, rot_y), as spots.
static func seats(pos: Vector3, rot_y: float, offsets: Array, act: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var fwd := Vector3(sin(rot_y), 0, cos(rot_y))
	var along := Vector3(cos(rot_y), 0, -sin(rot_y))
	for o in offsets:
		var p := pos + along * float(o) + fwd * (SIT_BACK - 0.05)
		out.append({"pos": p, "face": p + fwd, "act": act})
	return out


## People in a ring, facing its middle.
static func ring(centre: Vector3, radius: float, degrees: Array, act: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for d in degrees:
		var a := deg_to_rad(float(d))
		out.append({"pos": centre + Vector3(cos(a), 0, sin(a)) * radius, "face": centre, "act": act})
	return out


func r() -> float:
	return CityKit.rand(_dice)


func _join(spot: Dictionary, i: int) -> void:
	var rig := RigBuilder.build_citizen(PersonaLook.KITS[i % PersonaLook.KITS.size()])
	for mi in rig.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	RigBuilder.dress_citizen(rig, Color.from_hsv(r(), 0.75, 1.0), Color.from_hsv(r(), 0.75, 1.0))
	rig.name = "Guest%d" % i
	add_child(rig)
	rig.position = spot.pos
	var to: Vector3 = spot.face - spot.pos
	var yaw := atan2(to.x, to.z)
	rig.rotation.y = yaw
	var ap := RigBuilder.animation_player(rig)
	Clips.play(ap, CLIPS[spot.act], 0.0)
	# Dancers stay on the beat; everyone else is out of step.
	var start := (0.5 if r() < 0.5 else 0.0) if spot.act == &"dance" else r()
	ap.seek(start * ap.current_animation_length, true)
	people.append({"rig": rig, "ap": ap, "act": spot.act, "home": spot.pos, "yaw": yaw, "wait": 1.0 + r() * 6.0, "cheer": -1.0,
		"hop": -1.0, "back": 0.0, "way": PackedVector3Array(), "stops": spot.get("stops", []), "gaps": spot.get("gaps", []),
		"showy": r() < 0.2})


## Something good happened: most of the watchers jump or throw their arms up.
func cheer() -> void:
	for p in people:
		if p.act == &"watch" and p.back <= 0.0 and r() < 0.6:
			p.cheer = r() * 0.6


func _process(delta: float) -> void:
	for p in people:
		var ap: AnimationPlayer = p.ap
		if p.cheer >= 0.0:
			p.cheer -= delta
			if p.cheer < 0.0:
				if r() < 0.6:
					p.hop = 0.0
					p.back = 1.3
					Clips.play(ap, &"Jump_Loop", 0.1)
				else:
					p.back = 1.6
					Clips.play(ap, &"Spell_Simple_Shoot", 0.1)
		if p.hop >= 0.0:
			# Two quick hops.
			p.hop += delta
			var k: float = p.hop / 0.5
			(p.rig as Node3D).position.y = p.home.y + (absf(sin(PI * k)) * 0.45 if k < 2.0 else 0.0)
			if k >= 2.0:
				p.hop = -1.0
		if p.back > 0.0:
			p.back -= delta
			if p.back <= 0.0:
				Clips.play(ap, CLIPS[p.act], 0.3)
			continue
		p.wait -= delta
		if p.act == &"browse":
			_browse(p, delta)
		elif p.wait <= 0.0:
			p.wait = 3.0 + r() * 6.0
			if p.act == &"play":
				Clips.play(ap, &"Interact", 0.2)
				p.back = 2.0
			elif p.act == &"watch" and p.showy:
				Clips.play(ap, &"Spell_Simple_Shoot", 0.2)
				p.back = 1.4


## Stall to stall: along the aisle, through a gap if it's in the next one.
func _browse(p: Dictionary, delta: float) -> void:
	var rig: Node3D = p.rig
	var way: PackedVector3Array = p.way
	if way.is_empty():
		if p.wait > 0.0 or p.stops.is_empty():
			return
		var stop: Dictionary = p.stops[mini(int(r() * p.stops.size()), p.stops.size() - 1)]
		var to: Vector3 = stop.pos + Vector3((r() - 0.5) * 1.0, 0, (r() - 0.5) * 0.5)
		if rig.position.distance_to(to) < 2.0:
			return
		if absf(to.z - rig.position.z) > 2.0 and not p.gaps.is_empty():
			var gap: float = p.gaps[0]
			for g in p.gaps:
				if absf(g - rig.position.x) + absf(g - to.x) < absf(gap - rig.position.x) + absf(gap - to.x):
					gap = g
			gap += (r() - 0.5) * 2.0
			way.append(Vector3(gap, 0, rig.position.z))
			way.append(Vector3(gap, 0, to.z))
		way.append(to)
		p.way = way
		p.yaw = atan2(stop.face.x - to.x, stop.face.z - to.z)
		Clips.play(p.ap, &"Walk_Loop")
		p.ap.speed_scale = WALK / float(CrowdRenderer.STRIDES[&"Walk_Loop"])
		return
	var next := way[0]
	var off := next - rig.position
	if off.length() < 0.1:
		way.remove_at(0)
		p.way = way
		if way.is_empty():
			p.wait = 4.0 + r() * 6.0
			p.ap.speed_scale = 1.0
			Clips.play(p.ap, &"Interact" if r() < 0.4 else &"Idle_Loop", 0.3)
			rig.create_tween().tween_property(rig, "rotation:y", rig.rotation.y + angle_difference(rig.rotation.y, p.yaw), 0.4)
		return
	rig.position = rig.position.move_toward(next, WALK * delta)
	rig.rotation.y = lerp_angle(rig.rotation.y, atan2(off.x, off.z), minf(1.0, delta * 8.0))
