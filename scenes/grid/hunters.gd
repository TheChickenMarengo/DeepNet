class_name Hunters
extends Node3D
## Bounty hunters. When a company has a bounty on you (heat 8+), freelance
## hunters come looking for you in the city: a named avatar, a red tracking
## line to you, faster than you run but slower than you sprint. Sprint,
## dash, ride a highway or duck into a building to lose them. If one
## catches you, Main asks how you want to deal with it (HunterPanel).

signal caught(info: Dictionary)
signal note(text: String)

const NAMES := ["TRIPWIRE", "MAGPIE", "COLDSTART", "SNARE", "BLACKLIST", "HALFLIFE", "REPO", "LONGTAIL", "DEADBOLT", "CHAFF"]
const SPEED := 11.5           # between your run (9) and your sprint (14)
const CATCH_RANGE := 2.3
const CATCH_SECONDS := 0.8
const LOSE_RANGE := 140.0
const LOSE_SECONDS := 6.0
const FIRST_AFTER := 20.0
const EVERY_MIN := 70.0
const EVERY_MAX := 110.0
const SPAWN_DIST := 45.0

var grid: Grid
var hunter: Node3D = null
var info := {}
var _wait := FIRST_AFTER
var _close_t := 0.0
var _far_t := 0.0
var _line: MeshInstance3D
var _n := 0


func setup(g: Grid) -> void:
	grid = g


## The companies that want you, worst first.
func bounties() -> Array:
	var out := []
	if grid == null or grid.career == null:
		return out
	var h: Dictionary = grid.career.flags.get("heat", {})
	for e in h:
		if Intel.has_bounty(grid.career, e):
			out.append(e)
	out.sort_custom(func(a, b): return int(h[a]) > int(h[b]))
	return out


func active() -> bool:
	return is_instance_valid(hunter)


func _process(delta: float) -> void:
	if grid == null or grid.persona == null:
		return
	if not grid.persona.input_enabled:
		return         # you're in a menu, a shop or the map: the world waits
	if not active():
		if bounties().is_empty() or grid.courier_active():
			return
		_wait -= delta
		if _wait <= 0.0:
			spawn(bounties()[0])
		return
	_chase(delta)


## Sends a hunter after you for `entity`, somewhere behind you.
func spawn(entity: String) -> Node3D:
	if active():
		hunter.queue_free()
	var p := grid.persona.global_position
	var back := grid.persona.pivot.global_basis.z
	back.y = 0
	back = back.normalized() if back.length() > 0.1 else Vector3.BACK
	var at := p + back * SPAWN_DIST
	at.y = p.y
	var hname: String = NAMES[(_n + absi(hash(entity))) % NAMES.size()]
	_n += 1
	# Street gangs send cheap hunters; Charter corps send elites you'd rather pay or outrun.
	var rank := String(Lore.entity(entity).get("rank", "street"))
	var tier: Array = {"street": [4, 6], "licensed": [5, 7], "charter": [6, 5]}.get(rank, [4, 6])
	info = {"name": hname, "entity": entity, "company": String(Lore.entity(entity).get("name", entity)), "rating": tier[0], "boxes": tier[1]}
	hunter = Node3D.new()
	hunter.name = "Hunter"
	var l := PersonaLook.default_look()
	l.kit = &"punk" if _n % 2 == 0 else &"ghost"
	l.primary = Color(0.9, 0.12, 0.18)
	l.accent = Color(1.0, 0.85, 0.2)
	l.glow_strength = 4.0
	var rig := RigBuilder.build(l.clamped(), null, OS.has_feature("web"))
	rig.name = "Rig"
	hunter.add_child(rig)
	var ap := RigBuilder.animation_player(rig)
	if ap and ap.has_animation("Sprint"):
		ap.play("Sprint")
	var tag := Label3D.new()
	tag.name = "Tag"
	tag.text = "BOUNTY HUNTER // %s\nfor %s" % [hname, info.company]
	tag.font_size = 64
	tag.pixel_size = 0.009
	tag.fixed_size = false
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.modulate = Color(1.0, 0.3, 0.3)
	tag.outline_size = 10
	tag.position = Vector3(0, 2.4, 0)
	hunter.add_child(tag)
	add_child(hunter)
	hunter.global_position = at
	_line = MeshInstance3D.new()
	_line.name = "TrackingLine"
	var bm := BoxMesh.new()
	bm.size = Vector3(0.09, 0.09, 1.0)
	_line.mesh = bm
	_line.material_override = CityKit.emissive(Color(1.0, 0.15, 0.2), 6.0, 0.8)
	add_child(_line)
	_close_t = 0.0
	_far_t = 0.0
	Sfx.play(self, &"lance", -10.0, 0.6)
	note.emit("A bounty hunter is on your trail: %s, for %s. Sprint, dash, ride a highway or duck into a building." % [hname, info.company])
	return hunter


func _chase(delta: float) -> void:
	var me := grid.persona.global_position
	var at := hunter.global_position
	var to := me - at
	var flat := Vector3(to.x, 0, to.z)
	var d := flat.length()
	if d > 0.1:
		var step := minf(SPEED * delta, d)
		at += flat.normalized() * step
		at.y = move_toward(at.y, me.y, SPEED * delta)       # they climb and drop with you
		hunter.global_position = at
		hunter.rotation.y = atan2(flat.x, flat.z)
	# The red tracking line from the hunter to you.
	var mid := (at + Vector3(0, 1.2, 0) + me + Vector3(0, 1.0, 0)) * 0.5
	var len := (me - at).length()
	_line.global_position = mid
	var flat_len := Vector2(me.x - at.x, me.z - at.z).length()
	if len > 0.2:
		_line.look_at(me + Vector3(0, 1.0, 0), Vector3.UP if flat_len > len * 0.05 else Vector3.FORWARD)
	_line.scale = Vector3(1, 1, len)
	if d < CATCH_RANGE:
		_close_t += delta
		if _close_t >= CATCH_SECONDS:
			var got := info.duplicate()
			call_off()
			caught.emit(got)
			return
	else:
		_close_t = 0.0
	if d > LOSE_RANGE or grid.persona.move_state == &"ride":
		_far_t += delta
		if _far_t >= LOSE_SECONDS:
			note.emit("%s lost your trail." % info.name)
			call_off()
	else:
		_far_t = 0.0


func call_off() -> void:
	if is_instance_valid(hunter):
		hunter.queue_free()
	if is_instance_valid(_line):
		_line.queue_free()
	hunter = null
	_wait = randf_range(EVERY_MIN, EVERY_MAX)


# --- what happens when one catches you ----------------------------------------

## Their price to let you go: a cut of your Credits.
static func payoff(c: Career) -> int:
	return maxi(300, int(c.credits * 0.15))


## What losing costs: they rob you (every file and all the paydata you're
## carrying, plus LOSS_CUT of your Credits) and the feedback hurts your real
## body. Paying them off is always the cheaper way out.
const LOSS_CUT := 0.3
const LOSS_BODY := 3          # body damage from the feedback (+1 from elite hunters)


## Fight it out with the real fight rules (you attack every turn). Returns
## {won, text, flatlined}. Losing crashes your persona, robs you and burns your
## body; if your body track fills, you flatline.
static func fight(c: Career, info: Dictionary, d: Dice) -> Dictionary:
	var def := ICDef.new()
	def.id = &"decker"
	def.family = &"decker"
	def.display_name = String(info.name)
	def.condition_boxes = int(info.get("boxes", 7))
	var who := ICInstance.new(def, int(info.rating), &"street")
	var host: HostDef = load("res://data/host_rustjaw.tres")
	var persona := ConditionTrack.new(10)
	persona.filled = c.persona_damage
	var body := ConditionTrack.new(10)
	body.filled = c.body_damage
	var f: Array[ICInstance] = [who]
	var e := Encounter.new(d, c.decker, c.deck, host, SecurityTally.new([]), persona, body, f)
	if Relics.has(c, "old_root"):
		e.trace_shield = Relics.TRACE_SHIELD
	e.start()
	var guard := 0
	while not e.is_over() and guard < 200:
		guard += 1
		e.player_action(&"attack", who, e.pool_remaining())
	var won := e.outcome == &"cleared"
	c.persona_damage = persona.filled if not persona.is_full() else 10
	c.body_damage = body.filled
	if won:
		Intel.add_heat(c, String(info.entity), -2)
		c.reputation += 1
		c.karma += 1
		Intel.message(c, String(info.name), "Nothing personal. Next time it'll be someone better.")
		return {"won": true, "flatlined": false, "text": "You throw %s offline. %s's grudge cools a little (heat -2). Reputation +1, karma +1." % [info.name, info.company]}
	return lose(c, info, e.outcome == &"flatlined")


## The price of losing to a hunter (see LOSS_CUT and LOSS_BODY).
static func lose(c: Career, info: Dictionary, already_dead := false) -> Dictionary:
	var cut := int(c.credits * LOSS_CUT)
	c.credits -= cut
	var taken: Array = c.loot()
	c.flags["loot"] = []
	var hurt := LOSS_BODY + (1 if int(info.get("rating", 4)) >= 6 else 0)
	c.body_damage = mini(10, c.body_damage + hurt)
	c.persona_damage = 10
	var dead := already_dead or c.body_damage >= 10
	var robbed := "%d Credits" % cut
	if not taken.is_empty():
		robbed = "%d file%s and %s" % [taken.size(), "s" if taken.size() != 1 else "", robbed]
	var text := "%s crashes your persona and takes %s for %s. " % [info.name, robbed, info.company]
	if dead:
		text += "The feedback goes down the wire and stops your heart."
	else:
		text += "The feedback burns through your rig into your skull: body damage %d/10. You come to on your server." % c.body_damage
	return {"won": false, "flatlined": dead, "text": text}


static func pay(c: Career, info: Dictionary) -> bool:
	var p := payoff(c)
	if c.credits < p:
		return false
	c.credits -= p
	Intel.add_heat(c, String(info.entity), -1)
	return true
