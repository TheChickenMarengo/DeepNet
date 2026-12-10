class_name ConditionTrack
extends RefCounted
## A row of damage boxes (rules sheet §6).

var boxes: int
var filled: int = 0


func _init(p_boxes: int) -> void:
	boxes = p_boxes


func apply(n: int) -> void:
	filled = clampi(filled + n, 0, boxes)


func is_full() -> bool:
	return filled >= boxes


func wound_penalty() -> int:
	return int(floor(filled / 3.0))
