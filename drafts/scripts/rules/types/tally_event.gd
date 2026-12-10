class_name TallyEvent
extends Resource
## One row of a host's tally sheet (rules sheet §5).

@export var at: int = 0
## &"launch_ic", &"passive_alert", &"active_alert" or &"shutdown"
@export var kind: StringName = &"launch_ic"
## Only for &"launch_ic".
@export var ic: ICDef
