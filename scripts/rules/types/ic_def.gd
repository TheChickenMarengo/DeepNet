class_name ICDef
extends Resource
## A kind of intrusion countermeasure (rules sheet §7).

@export var id: StringName = &""
@export var display_name: String = ""
## &"nuisance", &"harmful" or &"lethal"
@export var family: StringName = &"nuisance"
@export var condition_boxes: int = 4
