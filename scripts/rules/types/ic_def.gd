class_name ICDef
extends Resource
## A kind of intrusion countermeasure (rules sheet §7).

@export var id: StringName = &""
@export var display_name: String = ""
## &"nuisance", &"harmful", &"lethal" or &"decker" (a person: SecurityDeckers)
@export var family: StringName = &"nuisance"
@export var condition_boxes: int = 4
## For security deckers: the lore person behind the persona.
@export var person: String = ""
