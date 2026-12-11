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
## Career fields (rules sheet §10). Zero / -1 mean "use the formula".
@export var id: StringName = &""
@export var objective: StringName = &"steal"   # steal (others come with new hosts)
@export var pay: int = 0
@export var karma: int = -1
@export var min_reputation: int = -1
@export_multiline var complication: String = ""
@export var anonymous: bool = false
@export var story: bool = false
## Your own heist (from a lead): no client pays; the data goes to the fence.
@export var heist: bool = false
## A run with no client at all: just paydata (free runs at any host gate).
@export var free: bool = false
## A complication with real effects: clean (half pay if noticed), rival (the
## host starts on edge, pays 25% more), moved (the file isn't in the vault).
@export var complication_id: StringName = &""
## Which of the host theme's layouts this job's host uses (repeat visits differ).
@export var layout: int = 0
@export var buyer: String = ""
## An intel job: the client wants dirt on this person (a lore person id).
## Success is digging up any secret about them; locate/download don't apply.
@export var dirt_on: String = ""
## A Dead Zone ruin: no client; rich paydata and a relic program in the vault.
@export var ruin: bool = false
