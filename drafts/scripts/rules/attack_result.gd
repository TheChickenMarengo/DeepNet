class_name AttackResult
extends RefCounted
## Outcome of one attack or dumpshock (rules sheet §6).

var hit: bool = false
var final_level: int = 0   # Damage.Level
var boxes: int = 0
var attack_roll: RollResult
var evasion_roll: RollResult
var resist_roll: RollResult
