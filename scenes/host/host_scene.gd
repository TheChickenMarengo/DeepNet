class_name HostScene
extends Node3D
## Builds a host from its HostDef in its own theme (HostTheme) and links it to a RunState.

signal move_refused(node_id: StringName)

var run: RunState
var theme: HostTheme
var persona: Persona
var rooms := {}            # StringName -> Node3D (room root)
var room_areas := {}       # StringName -> Area3D
const HUNT_STANDOFF := 2.5

var avatars := {}          # ICInstance -> ICAvatar
var _last_good_position := Vector3.ZERO
var freeze_camera: Camera3D
var _kinds := {}             # node id -> room kind
var _lowest := 0.0
const FALL_LIMIT := 25.0     # metres below the lowest floor before you're put back


func setup(p_run: RunState) -> void:
	run = p_run
	_build()
	run.ic_spawned.connect(_on_ic_spawned)
	run.ic_moved.connect(_on_ic_moved)
	for who in run.ic:
		_on_ic_spawned(who)


func room_center(id: StringName) -> Vector3:
	return rooms[id].position if rooms.has(id) else Vector3.ZERO


func _build() -> void:
	theme = HostTheme.for_host(run.host, run.job.layout if run.job else 0)
	var we := WorldEnvironment.new()
	we.environment = theme.environment()
	add_child(we)
	var placed := 0
	for n in run.host.nodes:
		var kind: StringName = n.kind
		var pos: Vector3 = theme.room_pos(kind, placed)
		placed += 1
		var room := theme.build_room(kind, n.label)
		room.name = "Room_%s" % n.id
		room.position = pos
		add_child(room)
		rooms[n.id] = room
		_kinds[n.id] = kind
		_lowest = minf(_lowest, pos.y)
		var size := theme.room_size(kind)
		var area := Area3D.new()
		area.name = "Area_%s" % n.id
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		cs.shape = box
		area.add_child(cs)
		area.position = pos + Vector3(0, size.y * 0.5 - 0.5, 0)
		var id: StringName = n.id
		area.body_entered.connect(func(b): if b is Persona: on_persona_entered_node(id))
		add_child(area)
		room_areas[n.id] = area
	for n in run.host.nodes:
		for l in n.links:
			add_child(theme.build_passage(room_center(n.id), theme.room_size(_kinds[n.id]),
				room_center(l), theme.room_size(_kinds[l])))
	var store := theme.build_data_store()
	store.name = "DataStore"
	store.position = room_center(run.job.file_node)
	add_child(store)
	_paydata_markers()
	persona = preload("res://scenes/persona/persona.tscn").instantiate()
	persona.position = room_center(run.host.entry_node) + Vector3(0, 0.1, 6)
	add_child(persona)
	_last_good_position = persona.position
	# Movement programs on the deck, rolled against the host; loud moves alert IC.
	for p in run.deck.programs:
		if MovePrograms.is_movement(p.id):
			persona.load_program(p.id, p.rating)
	persona.program_handler = run.run_move_program
	persona.noise.connect(run.make_noise)


var paydata_markers := {}   # node id -> Node3D


## Glowing data shards in side rooms that hold paydata; gone once grabbed.
func _paydata_markers() -> void:
	for id in run.paydata:
		var root := Node3D.new()
		root.name = "Paydata_%s" % id
		root.position = room_center(id) + Vector3(0, 0, 4)   # clear of the props in every side room
		for k in int(run.paydata[id]):
			var shard := MeshInstance3D.new()
			var pm := PrismMesh.new()
			pm.size = Vector3(0.5, 0.9, 0.5)
			shard.mesh = pm
			shard.position = Vector3(k * 0.8, 0.9, 0)
			shard.material_override = CathedralKit._glow(Color(0.5, 1.0, 0.6), 4.0)
			root.add_child(shard)
		var l := Label3D.new()
		l.text = "PAYDATA"
		l.position.y = 2.2
		l.pixel_size = 0.01
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.modulate = Color(0.5, 1.0, 0.6)
		root.add_child(l)
		add_child(root)
		paydata_markers[id] = root
	run.operation_finished.connect(func(r: OpResult):
		if r.op == &"paydata" and r.success:
			for id in paydata_markers.keys():
				if not run.paydata.has(id):
					paydata_markers[id].queue_free()
					paydata_markers.erase(id))


## Called when the persona runs into a room. Refused moves push the persona back.
func on_persona_entered_node(id: StringName) -> void:
	if id == run.current_node:
		return
	if run.move_to(id):
		return
	move_refused.emit(id)
	if persona:
		persona.teleport(_last_good_position)


func _physics_process(_delta: float) -> void:
	if run == null or persona == null:
		return
	var here: Area3D = room_areas.get(run.current_node)
	if here and here.overlaps_body(persona) and persona.is_on_floor():
		_last_good_position = persona.global_position
	if persona.global_position.y < _lowest - FALL_LIMIT:
		persona.teleport(_last_good_position)   # fell off: back to safe ground
	var radius := run.detection_radius()
	for who in avatars:
		var av: ICAvatar = avatars[who]
		if who.state == &"hunting" and who.node == run.current_node:
			# Inside your room it heads for you, stopping just short.
			var to_av := av.global_position - persona.global_position
			av.move_to_point(persona.global_position + to_av.normalized() * HUNT_STANDOFF)
		av.set_detection_radius(radius)
		av.look_target = persona.global_position + Vector3(0, 1.2, 0) if who.is_active() and (who.state == &"hunting" or who.state == &"engaged") else Vector3.INF
		run.report_proximity(who, who.is_active() and av.global_position.distance_to(persona.global_position) <= radius)


## The encounter freeze: a camera framing you against the IC, persona facing it.
func begin_freeze(fighters: Array) -> void:
	if persona == null:
		return
	var focus := persona.global_position + Vector3.UP * 1.2
	var other := focus + Vector3(0, 0.5, -6)
	for who in fighters:
		if avatars.has(who):
			other = (avatars[who] as Node3D).global_position
			break
	var to := other - focus
	var flat := Vector3(to.x, 0, to.z)
	if flat.length() < 0.5:
		flat = Vector3(0, 0, -1)
	persona.facing = flat.normalized()
	var side := Vector3(-flat.z, 0, flat.x).normalized()
	if freeze_camera == null:
		freeze_camera = Camera3D.new()
		freeze_camera.name = "FreezeCamera"
		freeze_camera.fov = 55.0
		add_child(freeze_camera)
	var mid := (focus + other) * 0.5
	var cam_pos := focus - flat.normalized() * 3.5 + side * 3.0 + Vector3.UP * 1.0
	freeze_camera.look_at_from_position(cam_pos, mid)
	freeze_camera.make_current()


func end_freeze() -> void:
	if persona and persona.camera:
		persona.camera.make_current()


func ic_position(who: ICInstance) -> Vector3:
	return (avatars[who] as Node3D).global_position if avatars.has(who) else persona.global_position + Vector3(0, 1, -5)


func _on_ic_spawned(who: ICInstance) -> void:
	var av := ICAvatar.new()
	av.name = "IC_%s_%d" % [who.def.id, avatars.size()]
	add_child(av)
	var spread := float(avatars.size()) * 2.4
	av.setup(who, room_center(who.node) + Vector3(cos(spread) * 3.0, 3, sin(spread) * 3.0), run.host.theme)
	avatars[who] = av


func _on_ic_moved(who: ICInstance) -> void:
	if avatars.has(who):
		avatars[who].move_to_point(room_center(who.node) + Vector3(0, 3, 0))
