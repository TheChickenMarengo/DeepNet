class_name RunState
extends RefCounted
## One run into one host, in real time. Scenes read this and send intents; they never roll dice.

signal node_entered(node_id: StringName)
signal operation_started(op: StringName, duration: float)
signal operation_finished(result: OpResult)
signal tally_changed(value: int)
signal tally_event(event: TallyEvent)
signal ic_spawned(ic: ICInstance)
signal ic_moved(ic: ICInstance)
signal encounter_started(enc: Encounter)
signal encounter_ended(outcome: StringName)
signal shutdown_countdown(seconds_left: float)
signal run_ended(outcome: StringName, has_file: bool)   # &"success", &"failed", &"dumpshocked", &"flatlined"
signal dice_log(text: String)
signal move_program_ran(program: StringName, result: MoveResult)

const IC_STEP_SECONDS := 4.0
const DETECTION_INTERVAL := 2.0
const LOST_TRACK_SECONDS := 10.0
## Loud moves (rules sheet §7): detection radius doubles for this long.
const LOUD_SECONDS := 1.5

## Paydata in side rooms (node id -> units), and how much you've grabbed.
var paydata := {}
var paydata_units := 0
## Dirt in rooms (node id -> lore fact id, see Intel.host_dirt), and what you dug up.
var dirt := {}
var dug: Array[String] = []
## Extra dice for an operation this run (a password found in the DeepNet), op -> dice.
var bonus_dice := {}
## Security deckers: who traced you (lore person id) and who you beat.
var traced_by := ""
## Relic Old Root: security deckers' traces are this much harder.
var trace_shield := 0
var deckers_beaten: Array[String] = []
var _decker_ratings := {}    # ICDef -> rating

var job: JobDef
var host: HostDef
var decker: DeckerDef
var deck: DeckDef
var dice: Dice

var current_node: StringName
var logged_on := false
var analyzed := false
var file_located := false
var file_decrypted := false
var has_file := false
var tally: SecurityTally
var persona := ConditionTrack.new(10)
var body := ConditionTrack.new(10)
var ic: Array[ICInstance] = []
var encounter: Encounter = null
var paused := false
var ended := false
var elapsed := 0.0
var loud_until := -1.0

var operation: StringName = &""
var operation_time_left := 0.0
var shutdown_left := -1.0

var _pending: OpResult
var _visited := {}
var _move_timers := {}      # ICInstance -> float
var _detect_timers := {}    # ICInstance -> float
var _in_radius := {}        # ICInstance -> bool


func _init(p_job: JobDef, p_decker: DeckerDef, p_deck: DeckDef, p_dice: Dice) -> void:
	job = p_job
	host = p_job.host
	decker = p_decker
	deck = p_deck
	dice = p_dice
	tally = SecurityTally.new(host.tally_sheet)
	tally.event_fired.connect(_on_tally_event)
	current_node = host.entry_node
	_place_paydata()


## Side rooms (dead ends that aren't the entry or the file's room) may hold
## paydata. Seeded from the job, so it doesn't use the run's dice.
func _place_paydata() -> void:
	var d := Dice.new(absi(hash(String(job.id) + String(host.id))) % 100000 + 1)
	var linked := {}
	for n in host.nodes:
		for l in n.links:
			linked[l] = linked.get(l, 0) + 1
			linked[n.id] = linked.get(n.id, 0) + 1
	for n in host.nodes:
		var id: StringName = n.id
		if id == host.entry_node or id == job.file_node or int(linked.get(id, 0)) > 1:
			continue
		if job.ruin:
			paydata[id] = 2       # ruins are rich: nobody's emptied them in twenty years
		elif d.d6() >= 3:
			paydata[id] = 1 + (1 if d.d6() >= 5 else 0)


## A security decker joins the alarm ladder at `at` (see SecurityDeckers).
func add_security_decker(def: ICDef, at: int, rating: int) -> void:
	var e := TallyEvent.new()
	e.at = at
	e.kind = &"launch_ic"
	e.ic = def
	_decker_ratings[def] = rating
	tally.insert(e)


func detection_radius() -> float:
	var r := maxf(4.0, 12.0 - deck.sensors)
	return r * 2.0 if is_loud() else r


func is_loud() -> bool:
	return elapsed < loud_until


## A loud move (dash, blink, highway riding, a hard landing): IC hear it.
## Radius doubles for a moment, and IC that have you in range roll at once.
func make_noise() -> void:
	if ended:
		return
	loud_until = elapsed + LOUD_SECONDS
	for who in ic:
		if _in_radius.get(who, false):
			_detect_timers[who] = DETECTION_INTERVAL


## Runs a loaded movement program (rules sheet §3a). The scene applies the
## effect when `ran` is true; cooldowns are the scene's job.
func run_move_program(id: StringName) -> MoveResult:
	if ended or paused or encounter != null:
		var none := MoveResult.new()
		none.program = id
		return none
	var r := MovePrograms.resolve(id, dice, deck, host, wound_penalty(), tally.alert_modifier())
	if r.roll != null:
		dice_log.emit("%s: %s%s" % [MovePrograms.label(id), r.roll.describe(),
			"" if r.tally_added == 0 else " (the host noticed)"])
		_add_tally(r.tally_added)
		if r.ran and MovePrograms.is_loud(id):
			make_noise()
		move_program_ran.emit(id, r)
	return r


func hacking_pool() -> int:
	return Operations.hacking_pool(decker, deck)


func wound_penalty() -> int:
	return persona.wound_penalty() + body.wound_penalty()


func is_operating() -> bool:
	return operation != &""


## Operations that may be started right now, in menu order.
func available_operations() -> Array[StringName]:
	var out: Array[StringName] = []
	for op in Operations.DEFS.keys():
		if _can_start(op):
			out.append(op)
	return out


func move_to(node_id: StringName) -> bool:
	if ended or paused or not logged_on or is_operating() or encounter != null:
		return false
	if node_id == current_node:
		return true
	if not host.node_links(current_node).has(node_id):
		return false
	current_node = node_id
	if not _visited.has(node_id):
		_visited[node_id] = true
		var r := Operations.node_entry_roll(dice, deck, host)
		dice_log.emit("Entering %s: host rolls %s" % [node_id, r.describe()])
		_add_tally(r.successes)
	node_entered.emit(node_id)
	return true


func start_operation(op: StringName, pool_spent: int) -> bool:
	if not _can_start(op):
		return false
	var size := job.file_size if op == &"download" else (int(paydata.get(current_node, 1)) if op == &"paydata" else 1)
	var r := Operations.resolve(op, dice, decker, deck, host, pool_spent, wound_penalty(),
		tally.alert_modifier(), size, int(bonus_dice.get(op, 0)))
	dice_log.emit("%s: you roll %s; host rolls %s" % [Operations.DEFS[op].label, r.decker_roll.describe(), r.host_roll.describe()])
	operation = op
	operation_time_left = r.duration
	_pending = r
	operation_started.emit(op, r.duration)
	_add_tally(r.tally_added)
	return true


func jack_out() -> void:
	if ended:
		return
	if encounter != null:
		encounter.player_action(&"jack_out", null, 0)
		return
	_cancel_operation()
	_end_run(&"success" if has_file or job.free else &"failed")


## Scenes call this every physics frame per IC with real distance checks.
func report_proximity(who: ICInstance, within_radius: bool) -> void:
	var was: bool = _in_radius.get(who, false)
	_in_radius[who] = within_radius
	if not within_radius:
		_detect_timers[who] = 0.0
	elif not was and is_loud():
		# Heard you inside the doubled loud radius: rolls at once (rules sheet §7).
		_detect_timers[who] = DETECTION_INTERVAL


func tick(delta: float) -> void:
	if ended or paused or encounter != null or delta <= 0.0:
		return
	elapsed += delta
	_tick_operation(delta)
	if ended:
		return
	_tick_ic(delta)
	if ended or encounter != null:
		return
	_tick_detection(delta)
	if ended or encounter != null:
		return
	_tick_shutdown(delta)


# --- internals -------------------------------------------------------------

func _can_start(op: StringName) -> bool:
	if ended or paused or is_operating() or encounter != null or not Operations.DEFS.has(op):
		return false
	var in_file_node := current_node == job.file_node
	if job.dirt_on != "" and op in [&"locate", &"decrypt", &"download"]:
		return false
	match op:
		&"log_on":
			return not logged_on and current_node == host.entry_node
		&"analyze":
			return logged_on and not analyzed
		&"locate":
			return logged_on and not file_located
		&"decrypt":
			return logged_on and file_located and in_file_node and job.encrypted and not file_decrypted
		&"download":
			return logged_on and file_located and in_file_node and not has_file \
				and (file_decrypted or not job.encrypted)
		&"log_off":
			return logged_on
		&"paydata":
			return logged_on and paydata.has(current_node)
		&"dig":
			return logged_on and dirt.has(current_node)
	return false


func _add_tally(points: int) -> void:
	if points <= 0:
		return
	tally.add(points)
	tally_changed.emit(tally.value)


func _cancel_operation() -> void:
	operation = &""
	operation_time_left = 0.0
	_pending = null


func _tick_operation(delta: float) -> void:
	if not is_operating():
		return
	operation_time_left -= delta
	if operation_time_left > 0.0:
		return
	var r := _pending
	var op := operation
	_cancel_operation()
	if r.success:
		match op:
			&"log_on":
				logged_on = true
				_visited[host.entry_node] = true
			&"analyze":
				analyzed = true
			&"locate":
				file_located = true
			&"decrypt":
				file_decrypted = true
			&"download":
				has_file = true
			&"paydata":
				paydata_units += int(paydata.get(current_node, 0))
				paydata.erase(current_node)
			&"dig":
				var f := String(dirt[current_node])
				dug.append(f)
				dirt.erase(current_node)
				if job.dirt_on != "" and Intel.subject(f).person == job.dirt_on:
					has_file = true      # the dirt is the job
	operation_finished.emit(r)
	if r.success and op == &"log_off":
		_end_run(&"success" if has_file or job.free else &"failed")


func _tick_ic(delta: float) -> void:
	for who in ic:
		if not who.is_active():
			continue
		if who.state == &"lost_track" and elapsed >= who.lost_track_until:
			who.state = &"hunting"
		if who.state != &"hunting":
			continue
		_move_timers[who] = _move_timers.get(who, 0.0) + delta
		while _move_timers[who] >= IC_STEP_SECONDS:
			_move_timers[who] -= IC_STEP_SECONDS
			var path := host.path_between(who.node, current_node)
			if path.is_empty():
				break
			who.node = path[0]
			ic_moved.emit(who)


func _tick_detection(delta: float) -> void:
	for who in ic:
		if not _in_radius.get(who, false):
			continue
		if not (who.state == &"hunting" or who.state == &"patrol"):
			continue
		_detect_timers[who] = _detect_timers.get(who, 0.0) + delta
		if _detect_timers[who] < DETECTION_INTERVAL:
			continue
		_detect_timers[who] -= DETECTION_INTERVAL
		var r := dice.roll(who.rating, deck.detection())
		dice_log.emit("%s looks for you: %s" % [who.def.display_name, r.describe()])
		if r.successes >= 1:
			_start_encounter(who)
			return


func _tick_shutdown(delta: float) -> void:
	if shutdown_left < 0.0:
		return
	shutdown_left -= delta
	shutdown_countdown.emit(maxf(shutdown_left, 0.0))
	if shutdown_left <= 0.0:
		dice_log.emit("The host shuts down around you.")
		_dumpshock()


func _start_encounter(trigger: ICInstance) -> void:
	var fighters: Array[ICInstance] = [trigger]
	for who in ic:
		if who != trigger and who.state == &"hunting" and _in_radius.get(who, false):
			fighters.append(who)
	encounter = Encounter.new(dice, decker, deck, host, tally, persona, body, fighters)
	encounter.trace_shield = trace_shield
	encounter.log.connect(dice_log.emit)   # a lambda here would capture self and leak the run
	encounter.ended.connect(_on_encounter_ended)
	encounter_started.emit(encounter)
	encounter.start()


func _on_encounter_ended(outcome: StringName) -> void:
	for p in encounter.deckers_beaten:
		if not deckers_beaten.has(p):
			deckers_beaten.append(p)
	if encounter.traced_by != "":
		traced_by = encounter.traced_by
	encounter = null
	for who in ic:
		if who.state == &"lost_track":
			who.lost_track_until = elapsed + LOST_TRACK_SECONDS
			_detect_timers[who] = 0.0
		elif who.state == &"engaged":
			who.state = &"hunting"
	tally_changed.emit(tally.value)
	encounter_ended.emit(outcome)
	match outcome:
		&"jacked_out":
			_cancel_operation()
			_end_run(&"success" if has_file else &"failed")
		&"persona_crashed":
			dice_log.emit("Your persona crashes.")
			_dumpshock()
		&"traced":
			dice_log.emit("Traced. They know who you are; the host throws you out.")
			_dumpshock()
		&"flatlined":
			_end_run(&"flatlined")


func _dumpshock() -> void:
	_cancel_operation()
	has_file = false
	var r := Damage.dumpshock(dice, decker.willpower, deck.hot, host.grade)
	dice_log.emit("Dumpshock: %s → %s" % [r.resist_roll.describe(), Damage.NAMES[r.final_level]])
	body.apply(r.boxes)
	_end_run(&"flatlined" if body.is_full() else &"dumpshocked")


func _end_run(outcome: StringName) -> void:
	if ended:
		return
	ended = true
	run_ended.emit(outcome, has_file and outcome == &"success")


func _on_tally_event(e: TallyEvent) -> void:
	tally_event.emit(e)
	match e.kind:
		&"launch_ic":
			var who := ICInstance.new(e.ic, int(_decker_ratings.get(e.ic, host.ic_rating())), host.entry_node)
			if e.ic.family == &"decker":
				dice_log.emit("%s logs in to defend the host." % e.ic.display_name)
			who.state = &"hunting"
			ic.append(who)
			ic_spawned.emit(who)
		&"active_alert":
			for who in ic:
				if who.state == &"patrol" or who.state == &"lost_track":
					who.state = &"hunting"
		&"shutdown":
			shutdown_left = dice.d6() * 10.0
			shutdown_countdown.emit(shutdown_left)
