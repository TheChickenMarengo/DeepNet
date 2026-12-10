class_name DeckDef
extends Resource
## The rig and its persona (rules sheet §3).

@export var core: int = 3
@export var armor: int = 0
@export var evasion: int = 0
@export var mask: int = 0
@export var sensors: int = 0
@export var response_boost: int = 0
@export var hot: bool = false
@export var programs: Array[ProgramDef] = []


func program_rating(id: StringName) -> int:
	for p in programs:
		if p.id == id:
			return p.rating
	return 0


## How hard the host finds it to notice you.
func detection() -> int:
	return maxi(2, int(floor((mask + program_rating(&"spoof")) / 2.0)))


## Empty when legal under rules sheet §3; otherwise one message per problem.
func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if core < 3 or core > 12:
		errors.append("Core must be 3–12")
	for pair in [["Armor", armor], ["Evasion", evasion], ["Mask", mask], ["Sensors", sensors]]:
		if pair[1] < 0 or pair[1] > core:
			errors.append("%s must be 0–Core" % pair[0])
	if armor + evasion + mask + sensors > core * 3:
		errors.append("Armor + Evasion + Mask + Sensors must be at most Core × 3")
	if response_boost < 0 or response_boost > 3:
		errors.append("Response boost must be 0–3")
	if programs.size() > core:
		errors.append("A deck holds at most Core programs")
	for p in programs:
		if p.rating < 1 or p.rating > core:
			errors.append("Program %s must be rated 1–Core" % p.id)
	return errors
