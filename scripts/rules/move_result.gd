class_name MoveResult
extends RefCounted
## Outcome of running a movement program (rules sheet §3a).

var program: StringName = &""
var ran: bool = false          # false when it fizzled or isn't loaded
var tally_added: int = 0
var roll: RollResult           # null when nothing was rolled
var rating: int = 0
