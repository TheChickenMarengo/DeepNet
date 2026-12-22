class_name CitizenSim
extends RefCounted
## The people of one district: who they are, where they're going and what
## they're doing. No nodes and no graphics (CrowdRenderer draws `citizens`),
## and all randomness goes through one Dice, so a seed always plays out the
## same way. The mix of activities per district is data/net/city_moods.json.

enum Act { OFFLINE, WALK, LOOK, TALK, QUEUE, RIDE, INSIDE, WORK, DANCE }

const MOODS := "res://data/net/city_moods.json"
const ACT_NAMES := {"walk": Act.WALK, "look": Act.LOOK, "talk": Act.TALK, "queue": Act.QUEUE,
	"ride": Act.RIDE, "inside": Act.INSIDE, "work": Act.WORK, "dance": Act.DANCE}
const MAX_STEP := 0.1
const MAX_ADVANCE := 1.0
const FADE_TIME := 0.6
const RIDE_SPEED := 40.0
const RIDE_FADE := 30.0
const RIDE_FEET := 0.9              # riders' feet hang this far under the rail
const QUEUE_MAX := 6
const NEAR_YOU := 0.6               # this share of log-ons happen at the place nearest you
const STUCK_AFTER := 4.0
const PERSONAL := 0.8               # nobody stands closer to you than this
const FAR_AWAY := 80.0              # past this, people are stepped a quarter as often
const LONE_NEAR := 60.0
const LONE_FAR := 90.0
const LONE_SHY := 35.0


class Citizen:
	var id := 0
	var pos := Vector3.ZERO
	var yaw := 0.0
	var speed := 1.8
	var act: int = Act.OFFLINE
	var stop: StringName = &""       # the place they're at, or last passed
	var goal: StringName = &""
	var primary := Color.WHITE
	var accent := Color.WHITE
	var kit: StringName = &"ghost"
	var clip: StringName = &"Idle_Loop"
	var group := -1
	var fade := 0.0
	var cargo := false               # pushing a crate of data
	# Working state.
	var jogs := false
	var side := 2.0                  # how far right of the middle they like to walk
	var timer := 0.0
	var then: int = Act.LOOK         # what they do when they arrive
	var way: PackedVector3Array = []
	var mids: PackedVector3Array = []       # the street's middle at each point of `way`
	var names: Array[StringName] = []       # the stop at each point of `way`, or &""
	var leg := 0
	var best := INF                  # closest yet to the next point, to notice being stuck
	var stuck := 0.0
	var rail: PackedVector3Array = []
	var ride := 0.0
	var arriving := false
	var owed := 0.0                  # time not yet stepped (far away people)

	func seen() -> bool:
		return fade > 0.02


var streets: StreetMap
var citizens: Array[Citizen] = []
var queues := {}                     # gate -> Array[int] of citizen ids, front first
var groups := {}                     # id -> {centre, size, until, members: Array[int]}
var _mood := {}
var _gate_timers := {}
var _dice: Dice
var _next_group := 0
var _turn := 0
var _doors: Array[StringName] = []
var _gates: Array[StringName] = []

static var _all_moods := {}


static func mood(district: StringName) -> Dictionary:
	if _all_moods.is_empty():
		var data = JSON.parse_string(FileAccess.get_file_as_string(MOODS))
		if data is Dictionary:
			_all_moods = data
	return _all_moods.get(String(district), {})


static func create(p_streets: StreetMap, p_mood: Dictionary, count: int, seed_value: int) -> CitizenSim:
	var s := CitizenSim.new()
	s.streets = p_streets
	s._mood = p_mood
	s._dice = Dice.new(seed_value)
	for stop in p_streets.stops:
		if p_streets.door(stop) != Vector3.INF:
			s._doors.append(stop)
		if p_streets.is_gate(stop):
			s._gates.append(stop)
			s.queues[stop] = [] as Array[int]
			s._gate_timers[stop] = 5.0
	var n := 1 if p_mood.get("lone_figure", false) else roundi(count * float(p_mood.get("crowd", 1.0)))
	for i in n:
		s.citizens.append(s._person(i))
	return s


func r() -> float:
	return CityKit.rand(_dice)


func _between(a: float, b: float) -> float:
	return lerpf(a, b, r())


func _pick(list: Array) -> Variant:
	return list[mini(int(r() * list.size()), list.size() - 1)]


func _person(id: int) -> Citizen:
	var c := Citizen.new()
	c.id = id
	c.kit = PersonaLook.KITS[id % PersonaLook.KITS.size()]
	c.jogs = r() < 0.125
	c.speed = 4.0 if c.jogs else _between(1.4, 2.2)
	# The walk cycle looks frantic past about 2.1 m/s.
	c.speed = minf(c.speed * float(_mood.get("pace", 1.0)), 4.6 if c.jogs else 2.1)
	c.side = _between(1.5, 4.0)
	c.primary = Color.from_hsv(r(), 0.8, 1.0)
	c.accent = Color.from_hsv(r(), 0.8, 1.0)
	c.timer = _between(0.0, 12.0)
	return c


# --- time ---------------------------------------------------------------------------

## Moves everyone on. Long frames are cut into short steps, and anything past
## a second is dropped, so nobody ever jumps.
func advance(delta: float, player: Vector3) -> void:
	var left := minf(delta, MAX_ADVANCE)
	while left > 0.0001:
		var dt := minf(left, MAX_STEP)
		left -= dt
		_step(dt, player)


func _step(dt: float, player: Vector3) -> void:
	if _mood.get("lone_figure", false):
		_step_lone(citizens[0], dt, player)
		return
	for gate in _gates:
		_step_queue(gate, dt)
	for g in groups.keys():
		_step_group(g, dt)
	_turn = (_turn + 1) % 4
	for c in citizens:
		c.owed += dt
		if c.owed < 0.09 and (c.id + _turn) % 4 != 0 and c.act != Act.RIDE and _flat(c.pos, player) > FAR_AWAY:
			continue
		var d := c.owed
		c.owed = 0.0
		_step_citizen(c, d, player)


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _step_citizen(c: Citizen, dt: float, player: Vector3) -> void:
	match c.act:
		Act.OFFLINE:
			c.fade = maxf(0.0, c.fade - dt / FADE_TIME)
			c.timer -= dt
			if c.timer <= 0.0 and c.fade <= 0.0:
				_log_on(c, player)
			return
		Act.INSIDE:
			c.fade = maxf(0.0, c.fade - dt / FADE_TIME)
			c.timer -= dt
			if c.timer <= 0.0 and c.fade <= 0.0:
				_come_out(c)
			return
		Act.RIDE:
			_step_ride(c, dt)
			return
	c.fade = minf(1.0, c.fade + dt / FADE_TIME)
	match c.act:
		Act.WALK:
			_step_walk(c, dt, player)
		Act.QUEUE:
			_step_in_queue(c, dt, player)
		_:
			_make_room(c, dt, player)
			if c.act == Act.TALK:
				if groups.has(c.group):
					_face(c, groups[c.group].centre - c.pos, dt)
				return           # the group decides when it breaks up
			c.timer -= dt
			if c.timer <= 0.0:
				if c.group >= 0:
					_leave_group(c)
				# Far from you they log off more often, to turn up again nearer.
				if r() < (0.06 if _flat(c.pos, player) < 150.0 else 0.35):
					_log_off(c)
				else:
					_choose(c, player)


# --- deciding -------------------------------------------------------------------------

func _choose(c: Citizen, player: Vector3) -> void:
	var weights: Dictionary = _mood.get("acts", {})
	var total := 0.0
	for k in weights:
		total += float(weights[k])
	var roll := r() * total
	var act: int = Act.WALK
	for k in weights:
		roll -= float(weights[k])
		if roll < 0.0:
			act = ACT_NAMES[k]
			break
	_begin(c, act, player)


func _begin(c: Citizen, act: int, player: Vector3) -> void:
	match act:
		Act.TALK:
			if _start_group(c):
				return
		Act.QUEUE:
			var open := _gates.filter(func(g): return queues[g].size() < QUEUE_MAX)
			if not open.is_empty():
				var gate: StringName = _nearest(open, player) if r() < NEAR_YOU else _pick(open)
				_go(c, gate, streets.queue_spot(gate, QUEUE_MAX) + _jitter(0.8), Act.QUEUE)
				return
		Act.RIDE:
			var pads := streets.pads()
			if not pads.is_empty():
				var pad: Dictionary = _pick(pads)
				_go(c, pad.stop, pad.start, Act.RIDE)
				c.rail = pad.rail
				return
		Act.INSIDE:
			if not _doors.is_empty():
				var place: StringName = _nearest(_doors, player) if r() < NEAR_YOU else _pick(_doors)
				_go(c, place, streets.door(place), Act.INSIDE)
				return
		Act.LOOK, Act.WORK, Act.DANCE:
			if c.way.is_empty():
				_go(c, c.stop, streets.gather_spot(c.stop, _dice), act)
				return
	var others := streets.stops.filter(func(s): return s != c.stop)
	var goal: StringName = _nearest(others, player) if r() < 0.35 else _pick(others)
	_go(c, goal, streets.gather_spot(goal, _dice), Act.LOOK)
	c.cargo = not c.jogs and r() < float(_mood.get("cargo", 0.0))


func _nearest(list: Array, p: Vector3) -> StringName:
	var out: StringName = list[0]
	var best := INF
	for s in list:
		var d := _flat(streets.at(s), p)
		if d < best:
			best = d
			out = s
	return out


func _jitter(m: float) -> Vector3:
	return Vector3(_between(-m, m), 0, _between(-m, m))


## Settles into an activity on the spot.
func _settle(c: Citizen, act: int) -> void:
	c.act = act
	c.way = PackedVector3Array()
	c.mids = PackedVector3Array()
	c.names.clear()
	c.cargo = false
	c.goal = c.stop
	match act:
		Act.LOOK:
			c.clip = &"Idle_Loop"
			c.timer = _between(3.0, 8.0)
		Act.WORK:
			c.clip = [&"Fixing_Kneeling", &"Fixing_Kneeling", &"Interact"][int(r() * 3.0) % 3]
			c.timer = _between(8.0, 20.0)
		Act.DANCE:
			c.clip = &"Dance_Loop"
			c.timer = _between(15.0, 40.0)
		Act.INSIDE:
			c.timer = _between(20.0, 60.0)
		Act.OFFLINE:
			c.clip = &"Idle_Loop"
			c.timer = _between(4.0, 12.0)


# --- logging on and off ---------------------------------------------------------------

func _log_on(c: Citizen, player: Vector3) -> void:
	var pads := streets.pads()
	if not pads.is_empty() and r() < 0.2:
		var pad: Dictionary = _pick(pads)
		c.stop = pad.stop
		_start_ride(c, pad.rail, true)
		return
	c.stop = _nearest(streets.stops, player) if r() < NEAR_YOU else _pick(streets.stops)
	c.pos = streets.gather_spot(c.stop, _dice)
	if _flat(c.pos, player) < 2.0:
		c.pos += (c.pos - Vector3(player.x, 0, player.z) + Vector3(0.01, 0, 0.01)).normalized() * 2.0
	c.yaw = r() * TAU
	_settle(c, Act.LOOK)
	c.timer = _between(0.8, 3.0)


func _log_off(c: Citizen) -> void:
	_settle(c, Act.OFFLINE)


func _come_out(c: Citizen) -> void:
	var door := streets.door(c.stop)
	c.pos = door if door != Vector3.INF else streets.at(c.stop)
	_go(c, c.stop, streets.gather_spot(c.stop, _dice), Act.LOOK)
	c.yaw = atan2(c.way[0].x - c.pos.x, c.way[0].z - c.pos.z)


# --- walking ----------------------------------------------------------------------------

## Sets off for `end` at stop `goal`, by the streets, keeping to the right.
func _go(c: Citizen, goal: StringName, end: Vector3, then: int) -> void:
	var mids := PackedVector3Array()
	var names: Array[StringName] = []
	var room := PackedFloat32Array()
	# Changed their mind halfway? Back to the last stop first.
	for i in range(mini(c.leg, c.mids.size()) - 1, -1, -1):
		mids.append(c.mids[i])
		names.append(&"")
		room.append(1.0)
		if c.names[i] == c.stop:
			break
	var line := streets.path(c.stop, goal)
	if line.is_empty():
		line = PackedVector3Array([streets.at(c.stop)])
	for i in line.size():
		mids.append(line[i])
		names.append(&"")
		for s in streets.stops:
			if streets.at(s) == line[i]:
				names[-1] = s
	room.append_array(streets.path_room(c.stop, goal))
	var way := PackedVector3Array()
	for i in mids.size():
		var dir := Vector3.ZERO
		var wide := c.side
		if i > 0:
			dir += (mids[i] - mids[i - 1]).normalized()
			wide = minf(wide, maxf(0.0, room[i - 1] - 0.5))
		if i < mids.size() - 1:
			dir += (mids[i + 1] - mids[i]).normalized()
			wide = minf(wide, maxf(0.0, room[i] - 0.5))
		if names[i] != &"":
			wide = minf(wide, 1.5)
		way.append(mids[i] + dir.normalized().cross(Vector3.UP) * wide)
	way.append(Vector3(end.x, 0, end.z))
	mids.append(mids[-1])
	names.append(&"")
	# Moving about within one place: no need to go by its middle, unless it's
	# a doorway or a gate you'd otherwise cut across.
	if c.stop == goal and c.way.is_empty() and way.size() == 2 and then != Act.INSIDE:
		way.remove_at(0)
		mids.remove_at(0)
		names.remove_at(0)
	c.act = Act.WALK
	c.then = then
	c.goal = goal
	c.way = way
	c.mids = mids
	c.names = names
	c.leg = 0
	c.best = INF
	c.stuck = 0.0
	c.cargo = false


func _step_walk(c: Citizen, dt: float, player: Vector3) -> void:
	c.clip = &"Push_Loop" if c.cargo else (&"Jog_Fwd_Loop" if c.jogs else StringName(_mood.get("walk_clip", "Walk_Loop")))
	var last := c.leg >= c.way.size() - 1
	var d := _walk_to(c, c.way[c.leg], dt, player, c.speed * (0.65 if c.cargo else 1.0))
	if d < (0.3 if last else 0.6):
		if c.names[c.leg] != &"":
			c.stop = c.names[c.leg]
		c.leg += 1
		c.best = INF
		c.stuck = 0.0
		if c.leg >= c.way.size():
			_arrive(c, player)
		return
	if d < c.best - 0.15:
		c.best = d
		c.stuck = 0.0
	else:
		c.stuck += dt
		if c.stuck > STUCK_AFTER:
			c.stuck = 0.0
			if c.group >= 0:
				_leave_group(c)
			if last and c.goal == c.stop:
				_settle(c, Act.LOOK)      # as near as they'll get: look about, then do something else
			else:
				_choose(c, player)


## One step toward a point, round you and anything solid. Returns the distance left.
func _walk_to(c: Citizen, to: Vector3, dt: float, player: Vector3, speed: float) -> float:
	var off := Vector3(to.x - c.pos.x, 0, to.z - c.pos.z)
	var d := off.length()
	if d < 0.02:
		return d
	var dir := off / d
	dir = _steer(dir, c.pos, player, 2.2, d)
	var post := streets.obstacle(c.stop)
	if post != Vector3.INF:
		dir = _steer(dir, c.pos, post, 2.2, d)
	c.pos += dir * minf(speed * dt, d)
	c.pos.y = 0.0
	_keep_off(c, player, PERSONAL)
	_face(c, dir, dt)
	return _flat(c.pos, to)


## Bends a heading round something in the way.
static func _steer(dir: Vector3, from: Vector3, what: Vector3, reach: float, left: float) -> Vector3:
	var to := Vector3(what.x - from.x, 0, what.z - from.z)
	var d := to.length()
	if d > reach or d < 0.01 or d > left + 0.5:
		return dir
	var ahead := dir.dot(to / d)
	if ahead < 0.2:
		return dir
	var side := dir.cross(Vector3.UP)
	if side.dot(to) > 0.0:
		side = -side
	return (dir * (1.0 - ahead * 0.7) + side * ahead * (1.6 - d / reach)).normalized()


func _keep_off(c: Citizen, what: Vector3, gap: float) -> void:
	if absf(what.y - c.pos.y) > 2.0:
		return          # you're overhead
	var off := Vector3(c.pos.x - what.x, 0, c.pos.z - what.z)
	var d := off.length()
	if d < gap:
		var out := off / d if d > 0.01 else Vector3(cos(c.id), 0, sin(c.id))
		c.pos += out * minf(gap - d, 0.35)


## People standing about shuffle out of your way.
func _make_room(c: Citizen, dt: float, player: Vector3) -> void:
	if _flat(c.pos, player) < PERSONAL:
		_keep_off(c, player, PERSONAL)
		_face(c, player - c.pos, dt)


func _face(c: Citizen, dir: Vector3, dt: float) -> void:
	if Vector2(dir.x, dir.z).length_squared() > 0.0001:
		c.yaw = lerp_angle(c.yaw, atan2(dir.x, dir.z), minf(1.0, dt * 8.0))


func _arrive(c: Citizen, player: Vector3) -> void:
	c.stop = c.goal
	match c.then:
		Act.QUEUE:
			var q: Array[int] = queues[c.goal]
			if q.size() < QUEUE_MAX:
				q.append(c.id)
				_settle(c, Act.QUEUE)
			else:
				_settle(c, Act.LOOK)
		Act.RIDE:
			_start_ride(c, c.rail, false)
		Act.TALK:
			_settle(c, Act.LOOK)       # wait for the others
			c.timer = 12.0
			_group_check(c.group)
		_:
			_settle(c, c.then)


# --- riding the streams -------------------------------------------------------------------

func _start_ride(c: Citizen, rail: PackedVector3Array, arriving: bool) -> void:
	_settle(c, Act.RIDE)
	c.clip = &"Jump_Loop"
	c.rail = rail
	c.arriving = arriving
	c.ride = StreetMap.RIDE_LENGTH if arriving else 0.0
	c.fade = 0.0 if arriving else c.fade
	c.pos = _on_rail(c)


## Up from the pad onto the rail over the first few metres.
func _on_rail(c: Citizen) -> Vector3:
	var at := c.ride / StreetMap.RAIL_STEP
	var i := clampi(int(at), 0, c.rail.size() - 2)
	var p := c.rail[i].lerp(c.rail[i + 1], clampf(at - i, 0.0, 1.0))
	p.y = maxf(0.0, p.y - RIDE_FEET) * smoothstep(0.0, 8.0, c.ride)
	return p


func _step_ride(c: Citizen, dt: float) -> void:
	c.ride += RIDE_SPEED * dt * (-1.0 if c.arriving else 1.0)
	var done := c.ride <= 0.0 if c.arriving else c.ride >= StreetMap.RIDE_LENGTH
	c.ride = clampf(c.ride, 0.0, StreetMap.RIDE_LENGTH)
	var before := c.pos
	c.pos = _on_rail(c)
	_face(c, c.pos - before, dt)
	var room := clampf((StreetMap.RIDE_LENGTH - c.ride) / RIDE_FADE, 0.0, 1.0)
	c.fade = room if c.arriving else minf(room, c.fade + dt / FADE_TIME)
	if done:
		if c.arriving:
			c.pos.y = 0.0
			_go(c, c.stop, streets.gather_spot(c.stop, _dice), Act.LOOK)
		else:
			_log_off(c)


# --- queues ---------------------------------------------------------------------------------

func _step_queue(gate: StringName, dt: float) -> void:
	var q: Array[int] = queues[gate]
	if q.is_empty():
		return
	_gate_timers[gate] -= dt
	if _gate_timers[gate] <= 0.0:
		_gate_timers[gate] = _between(4.0, 7.0)
		var c := citizens[q.pop_front()]
		c.stop = gate
		_settle(c, Act.INSIDE)


func _step_in_queue(c: Citizen, dt: float, player: Vector3) -> void:
	var i := queues[c.stop].find(c.id) as int
	if i < 0:
		_settle(c, Act.LOOK)
		return
	var spot := streets.queue_spot(c.stop, i)
	if _flat(c.pos, spot) > 0.15:
		c.clip = &"Walk_Loop"
		_walk_to(c, spot, dt, player, minf(c.speed, 1.8))
	else:
		c.clip = &"Idle_Loop"
		_make_room(c, dt, player)
		_face(c, streets.at(c.stop) - c.pos, dt)


# --- groups -----------------------------------------------------------------------------------

## Calls over people who are standing about at the same place. False if nobody's free.
func _start_group(c: Citizen) -> bool:
	var size := 2 + mini(int(r() * 3.0), 2)
	var others: Array[Citizen] = []
	for o in citizens:
		if o != c and o.act == Act.LOOK and o.group < 0 and o.stop == c.stop and _flat(o.pos, c.pos) < 30.0:
			others.append(o)
			if others.size() == size - 1:
				break
	if others.is_empty() or not c.way.is_empty():
		return false
	others.push_front(c)
	var centre := streets.gather_spot(c.stop, _dice)
	var id := _next_group
	_next_group += 1
	groups[id] = {"centre": centre, "size": others.size(), "until": 0.0, "talking": false, "members": [] as Array[int]}
	var turn := r() * TAU
	for k in others.size():
		var o := others[k]
		var a := turn + TAU * k / others.size()
		_go(o, o.stop, centre + Vector3(cos(a), 0, sin(a)) * _between(0.9, 1.3), Act.TALK)
		o.group = id
		groups[id].members.append(o.id)
	return true


## Everyone who has turned up starts talking once there are two of them.
func _group_check(id: int) -> void:
	if not groups.has(id):
		return
	var g: Dictionary = groups[id]
	var here: Array = g.members.filter(func(m): return citizens[m].act in [Act.LOOK, Act.TALK])
	if here.size() < 2:
		return
	if not g.talking:
		g.talking = true
		g.until = _between(10.0, 30.0)
	for m in here:
		var c := citizens[m]
		if c.act != Act.TALK:
			c.act = Act.TALK
			c.clip = &"Idle_Talking_Loop"
			var to: Vector3 = g.centre - c.pos
			c.yaw = atan2(to.x, to.z)


func _step_group(id: int, dt: float) -> void:
	var g: Dictionary = groups[id]
	if not g.talking:
		return
	g.until -= dt
	if g.until <= 0.0 or g.members.size() < 2:
		groups.erase(id)
		for m in g.members:
			var c := citizens[m]
			c.group = -1
			if c.act == Act.TALK:
				_settle(c, Act.LOOK)
				c.timer = _between(0.3, 2.5)


func _leave_group(c: Citizen) -> void:
	var id := c.group
	c.group = -1
	if not groups.has(id):
		return
	groups[id].members.erase(c.id)
	if groups[id].members.is_empty():
		groups.erase(id)
	elif groups[id].members.size() == 1:
		groups[id].talking = true
		groups[id].until = 0.0


# --- arriving in a district ---------------------------------------------------------------------

## Puts everyone in the middle of something, as if the city had been running
## all along, with most people where you are.
func seed_mid_activity(player: Vector3) -> void:
	if _mood.get("lone_figure", false):
		citizens[0].timer = _between(10.0, 40.0)
		return
	var here := _nearest(streets.stops, player)
	for c in citizens:
		c.fade = 1.0
		c.stop = here if r() < NEAR_YOU else _pick(streets.stops)
		c.pos = streets.gather_spot(c.stop, _dice)
		c.yaw = r() * TAU
		if r() < 0.12:
			_log_off(c)
			c.fade = 0.0
			c.timer *= r()
			continue
		_settle(c, Act.LOOK)
	for c in citizens:
		if c.act != Act.LOOK or c.group >= 0:
			continue
		_choose(c, player)
		if c.group >= 0:
			var id := c.group
			for m in groups[id].members:
				var o := citizens[m]
				o.pos = o.way[-1]
				_arrive(o, player)
			groups[id].until *= maxf(0.2, r())
		elif c.act == Act.WALK:
			_skip_along(c, maxf(r(), 0.8 if c.then == Act.QUEUE and r() < 0.7 else 0.0), player)


## Jumps `share` of the way along the walk they've just begun.
func _skip_along(c: Citizen, share: float, player: Vector3) -> void:
	if share > 0.75 or c.way.size() == 1:
		c.pos = c.way[-1]
		if c.then == Act.QUEUE and queues[c.goal].size() < QUEUE_MAX:
			c.pos = streets.queue_spot(c.goal, queues[c.goal].size())
		_arrive(c, player)
		if c.act == Act.RIDE:
			c.ride = r() * 100.0
			c.pos = _on_rail(c)
		elif c.act == Act.INSIDE:
			c.fade = 0.0
		c.timer *= maxf(0.15, r())
		return
	var total := c.pos.distance_to(c.way[0])
	for i in c.way.size() - 1:
		total += c.way[i].distance_to(c.way[i + 1])
	var left := total * share / 0.75
	while c.leg < c.way.size() - 1:
		var d := c.pos.distance_to(c.way[c.leg])
		if left < d:
			break
		left -= d
		c.pos = c.way[c.leg]
		if c.names[c.leg] != &"":
			c.stop = c.names[c.leg]
		c.leg += 1
	c.pos = c.pos.move_toward(c.way[c.leg], left)
	var to := c.way[c.leg] - c.pos
	c.yaw = atan2(to.x, to.z)


# --- the Dead Zone --------------------------------------------------------------------------------

## One figure, far off, that logs out if you come near.
func _step_lone(c: Citizen, dt: float, player: Vector3) -> void:
	if c.act == Act.OFFLINE:
		c.fade = maxf(0.0, c.fade - dt / FADE_TIME)
		c.timer -= dt
		if c.timer > 0.0 or c.fade > 0.0:
			return
		var spot := Vector3.INF
		if streets.perches.is_empty():
			var a := r() * TAU
			spot = Vector3(player.x, 0, player.z) + Vector3(cos(a), 0, sin(a)) * _between(LONE_NEAR, LONE_FAR)
		else:
			var fits := []
			for p in streets.perches:
				if _flat(p, player) > LONE_NEAR and _flat(p, player) < LONE_FAR:
					fits.append(p)
			if not fits.is_empty():
				spot = _pick(fits)
		if spot == Vector3.INF:
			c.timer = 5.0
			return
		c.pos = spot
		c.act = Act.LOOK
		c.clip = &"Idle_Loop"
	c.fade = minf(1.0, c.fade + dt / FADE_TIME)
	_face(c, player - c.pos, dt)
	if _flat(c.pos, player) < LONE_SHY:
		c.act = Act.OFFLINE
		c.timer = _between(60.0, 120.0)
