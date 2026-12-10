class_name JobDef
extends Resource
## A contract: get a file out of a host (rules sheet §9).

@export var title: String = ""
@export_multiline var briefing: String = ""
@export var host: HostDef
@export var file_id: StringName = &""
@export var file_label: String = ""
@export var file_node: StringName = &""
@export var file_size: int = 1
@export var encrypted: bool = false
