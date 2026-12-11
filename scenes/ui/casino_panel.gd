class_name CasinoPanel
extends NodePanel
## The Black Orchid: a private virtual casino. Play Overflow (your two dice
## against the house's; doubles pay more), and listen to the high rollers:
## once a run you overhear something about the rich.

const STAKES := [100, 500, 1000]

var dice := Dice.new()
var _stake := 100
var _log := ""


func _build() -> void:
	line("HOSTESS: \"Welcome to the Black Orchid. Members and their guests only. Tonight, you're a guest.\"", Color(0.85, 0.6, 1.0), 14)
	if _log != "":
		line(_log, ThemeUtil.INK, 14)
	heading("Overflow")
	line("Two dice each. Beat the house: win your stake. Doubles that beat the house: win twice your stake. Ties go to the house (it always has the edge).", ThemeUtil.DIM, 13)
	var row_box := HBoxContainer.new()
	for s in STAKES:
		var b := ThemeUtil.button("Stake %d" % s, func(): _stake = s; rebuild())
		b.name = "Stake%d" % s
		b.disabled = s == _stake
		row_box.add_child(b)
	body.add_child(row_box)
	row("Stake %d Credits" % _stake, "Roll", "Roll", _roll, career.can_afford(_stake))
	heading("The high rollers")
	var key := "orchid_%d" % career.runs
	if career.has_item("gossip", key):
		line("You've listened in tonight. Any longer and they'd notice.")
	else:
		row("Drift past the private tables and listen.", "Listen", "Listen", _listen)


## One round of Overflow. Returns your winnings (negative: the stake you lost).
static func overflow(stake: int, d: Dice) -> Array:
	var a := d.d6()
	var b := d.d6()
	var h1 := d.d6()
	var h2 := d.d6()
	var mine := a + b
	var theirs := h1 + h2
	var net := -stake
	if mine > theirs:
		net = stake * (2 if a == b else 1)
	return [net, a, b, h1, h2]


func _roll() -> void:
	if not career.can_afford(_stake):
		return
	var r := overflow(_stake, dice)
	career.credits += int(r[0])
	_log = "You roll %d+%d, the house rolls %d+%d. %s" % [r[1], r[2], r[3], r[4], ("You win %d." % r[0]) if r[0] > 0 else "The house wins."]
	changed.emit()
	rebuild()
	say(_log)


func _listen() -> void:
	var key := "orchid_%d" % career.runs
	career.add_item("gossip", key)
	var pool := Intel.open_facts(career, ["valcourt", "black_orchid", "kessler_mori"], 1)
	if pool.is_empty():
		_log = "Nothing you don't already know."
	else:
		var f: String = pool[absi(hash(key)) % pool.size()]
		Intel.add_fact(career, f, "Overheard at the Black Orchid")
		_log = "You overhear: \"%s\"" % Lore.fact(f).text
		changed.emit()
	rebuild()
	say(_log)
