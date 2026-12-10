class_name RollResult
extends RefCounted
## Outcome of one pool roll against a target number.

var dice: Array[int] = []
var tn: int = 2
var successes: int = 0
var critical_failure: bool = false


func describe() -> String:
	return "%d dice vs TN %d → %s = %d success%s%s" % [
		dice.size(), tn, str(dice), successes,
		"" if successes == 1 else "es",
		" (critical failure)" if critical_failure else ""]
