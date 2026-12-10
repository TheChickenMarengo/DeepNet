class_name OpResult
extends RefCounted
## Outcome of one system operation (rules sheet §5).

var op: StringName = &""
var success: bool = false
var decker_roll: RollResult
var host_roll: RollResult
var tally_added: int = 0
var duration: float = 0.0
