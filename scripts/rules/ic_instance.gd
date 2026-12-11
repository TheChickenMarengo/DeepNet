class_name ICInstance
extends RefCounted
## One live piece of IC inside a host.

var def: ICDef
var rating: int
var track: ConditionTrack
var node: StringName
## &"patrol", &"hunting", &"engaged", &"lost_track", &"deceived", &"destroyed"
var state: StringName = &"patrol"
var lost_track_until: float = 0.0
## Security deckers only: trace progress, repairs left, actions taken.
var trace := 0
var repairs := 1
var acts := 0


func _init(p_def: ICDef, p_rating: int, p_node: StringName = &"") -> void:
	def = p_def
	rating = p_rating
	node = p_node
	track = ConditionTrack.new(p_def.condition_boxes)


func is_active() -> bool:
	return state != &"destroyed" and state != &"deceived"


func is_engaged() -> bool:
	return state == &"engaged"
