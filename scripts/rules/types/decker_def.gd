class_name DeckerDef
extends Resource
## The decker's own skill and attributes (rules sheet §2).

@export var computer: int = 1
@export var reaction: int = 1
@export var intelligence: int = 1
@export var willpower: int = 1
## Career skills (rules sheet §10): cheaper repairs and upgrades; better
## prices and leads.
@export var electronics: int = 0
@export var data_brokerage: int = 0
