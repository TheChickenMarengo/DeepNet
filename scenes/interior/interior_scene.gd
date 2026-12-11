class_name InteriorScene
extends Node3D
## Inside a building: lounges, markets, your server, the casino, the arena,
## arcades. You walk in through the door from the city; inside, walk up to
## people and things and press E. The door takes you back out.
## Each kind of place has its own furnished room (InteriorRooms builds it).

signal panel_used(kind: StringName, node_id: StringName)
signal talk_used(info: Dictionary)
signal exit_requested

const ENTERABLE := [&"safehouse", &"chat", &"bazaar", &"market", &"broker", &"arena", &"casino", &"arcade"]

var node: Dictionary
var career: Career
var persona: Persona
var size := Vector3(30, 9, 30)
var colour := Color(0.3, 0.9, 1.0)
var _near: Dictionary = {}
var _uses: Array[Area3D] = []


static func enterable(kind: StringName) -> bool:
	return ENTERABLE.has(kind)


func setup(p_node: Dictionary, p_career: Career, district_colour: Color) -> InteriorScene:
	node = p_node
	career = p_career
	colour = district_colour
	return self


func _ready() -> void:
	InteriorRooms.build(self, node.kind, String(node.id))
	persona = preload("res://scenes/persona/persona.tscn").instantiate()
	persona.position = Vector3(0, 0.1, size.z * 0.5 - 3.0)
	add_child(persona)
	persona.pivot.rotation.x = -0.12


## Something you can use: {kind: "panel"|"talk"|"exit", ...} and a label.
func add_use(pos: Vector3, info: Dictionary, radius := 2.0) -> Area3D:
	var area := Area3D.new()
	area.name = "Use_" + String(info.get("label", "x")).replace(" ", "_").replace("?", "Q").replace("/", "_")
	area.position = pos
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = radius
	cs.shape = sh
	area.add_child(cs)
	area.set_meta("use", info)
	area.body_entered.connect(func(b): if b is Persona: _near = info)
	area.body_exited.connect(func(b): if b is Persona and _near == info: _near = {})
	add_child(area)
	_uses.append(area)
	var tag := Label3D.new()
	tag.text = "[E] %s" % info.get("label", "")
	tag.font_size = 40
	tag.pixel_size = 0.006
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.modulate = Color(0.85, 0.96, 1.0)
	tag.outline_size = 8
	tag.position = pos + Vector3(0, float(info.get("tag_y", 2.4)), 0)
	add_child(tag)
	return area


func near() -> Dictionary:
	return _near


## Test hook: stand at a use by its label.
func set_near(label: String) -> void:
	for a in _uses:
		if String(a.get_meta("use").get("label", "")) == label:
			_near = a.get_meta("use")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		try_use()
		get_viewport().set_input_as_handled()


func try_use() -> bool:
	if _near.is_empty():
		return false
	match String(_near.get("kind", "")):
		"panel":
			panel_used.emit(StringName(_near.panel), StringName(_near.get("node", node.id)))
		"talk":
			talk_used.emit(_near)
		"exit":
			exit_requested.emit()
	return true


func _physics_process(_delta: float) -> void:
	# Fell out somehow? Back to the door.
	if persona and persona.global_position.y < -10.0:
		persona.global_position = Vector3(0, 0.1, size.z * 0.5 - 3.0)
		persona.velocity = Vector3.ZERO
