class_name HostScene
extends Node3D
## Builds a host from its HostDef in the cathedral theme and links it to a RunState.

signal move_refused(node_id: StringName)

var run: RunState
var persona: Persona
var rooms := {}            # StringName -> Node3D (room root)
var room_areas := {}       # StringName -> Area3D
const HUNT_STANDOFF := 2.5

var avatars := {}          # ICInstance -> ICAvatar
var _last_good_position := Vector3.ZERO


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
	var we := WorldEnvironment.new()
	we.environment = CathedralKit.environment()
	add_child(we)
	var placed := 0
	for n in run.host.nodes:
		var kind: StringName = n.kind
		var pos: Vector3 = CathedralKit.LAYOUT.get(kind, Vector3(60 + placed * 30, 0, -30))
		placed += 1
		var room := CathedralKit.build_room(kind, n.label)
		room.name = "Room_%s" % n.id
		room.position = pos
		add_child(room)
		rooms[n.id] = room
		var area := Area3D.new()
		area.name = "Area_%s" % n.id
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = CathedralKit.room_size(kind)
		cs.shape = box
		area.add_child(cs)
		area.position = pos
		var id: StringName = n.id
		area.body_entered.connect(func(b): if b is Persona: on_persona_entered_node(id))
		add_child(area)
		room_areas[n.id] = area
	for n in run.host.nodes:
		for l in n.links:
			add_child(CathedralKit.build_passage(room_center(n.id), room_center(l)))
	var store := CathedralKit.build_data_store()
	store.name = "DataStore"
	store.position = room_center(run.job.file_node)
	add_child(store)
	persona = preload("res://scenes/persona/persona.tscn").instantiate()
	persona.position = room_center(run.host.entry_node) + Vector3(0, 0, 6)
	add_child(persona)
	_last_good_position = persona.position


## Called when the persona flies into a room. Refused moves push the persona back.
func on_persona_entered_node(id: StringName) -> void:
	if id == run.current_node:
		return
	if run.move_to(id):
		return
	move_refused.emit(id)
	if persona:
		persona.velocity = Vector3.ZERO
		persona.global_position = _last_good_position


func _physics_process(_delta: float) -> void:
	if run == null or persona == null:
		return
	var here: Area3D = room_areas.get(run.current_node)
	if here and here.overlaps_body(persona):
		_last_good_position = persona.global_position
	var radius := run.detection_radius()
	for who in avatars:
		var av: ICAvatar = avatars[who]
		if who.state == &"hunting" and who.node == run.current_node:
			# Inside your room it heads for you, stopping just short.
			var to_av := av.global_position - persona.global_position
			av.move_to_point(persona.global_position + to_av.normalized() * HUNT_STANDOFF)
		run.report_proximity(who, who.is_active() and av.global_position.distance_to(persona.global_position) <= radius)


func _on_ic_spawned(who: ICInstance) -> void:
	var av := ICAvatar.new()
	av.name = "IC_%s_%d" % [who.def.id, avatars.size()]
	add_child(av)
	var spread := float(avatars.size()) * 2.4
	av.setup(who, room_center(who.node) + Vector3(cos(spread) * 3.0, 2, sin(spread) * 3.0))
	avatars[who] = av


func _on_ic_moved(who: ICInstance) -> void:
	if avatars.has(who):
		avatars[who].move_to_point(room_center(who.node) + Vector3(0, 2, 0))
