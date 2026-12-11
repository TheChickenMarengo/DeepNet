class_name ArcadePanel
extends NodePanel
## An arcade cabinet: ICEBREAKER, a memory game. A sequence of glyphs flashes
## up; memorise it, hide it, and key it back in. Each level adds a glyph.
## Prizes (Credits) for your first two wins each run; beating level 6 once a
## run earns a point of karma.

const GLYPHS := ["◆", "▲", "●", "■", "✚", "★"]
const START := 4
const PRIZE_PER_GLYPH := 15
const PRIZES_PER_RUN := 2

var level := START
var sequence: Array = []
var entered: Array = []
var showing := true
var _log := ""


func _build() -> void:
	line("CABINET: \"ICEBREAKER // INSERT CREDITS // JUST KIDDING, IT'S FREE\"", ThemeUtil.PHOSPHOR, 14)
	if _log != "":
		line(_log, ThemeUtil.INK, 14)
	if sequence.is_empty():
		_new_sequence()
	heading("Level %d" % (level - START + 1))
	if showing:
		var l := line("  ".join(sequence), ThemeUtil.GOLD, 40)
		l.name = "Sequence"
		var b := ThemeUtil.button("Memorised: hide it", func(): showing = false; rebuild())
		b.name = "Hide"
		body.add_child(b)
	else:
		line("Entered: " + "  ".join(entered) + "  " + "_  ".repeat(sequence.size() - entered.size()), ThemeUtil.GOLD, 28)
		var row_box := HBoxContainer.new()
		for g in GLYPHS:
			var b2 := ThemeUtil.button(g, _press.bind(g))
			b2.name = "Glyph%d" % GLYPHS.find(g)
			b2.custom_minimum_size = Vector2(70, 50)
			row_box.add_child(b2)
		body.add_child(row_box)
	line("Prizes left this run: %d." % prizes_left(), ThemeUtil.DIM, 12)


func prizes_left() -> int:
	return PRIZES_PER_RUN - int((career.flags.get("arcade_prizes", {}) as Dictionary).get(str(career.runs), 0))


func _new_sequence() -> void:
	sequence.clear()
	entered.clear()
	showing = true
	var d := Dice.new()
	for i in level:
		sequence.append(GLYPHS[d.d6() - 1])


func _press(g: String) -> void:
	entered.append(g)
	if entered[entered.size() - 1] != sequence[entered.size() - 1]:
		_log = "Wrong: it was %s. Back to level 1." % "  ".join(sequence)
		level = START
		_new_sequence()
	elif entered.size() == sequence.size():
		_win()
		level += 1
		_new_sequence()
	rebuild()
	say(_log)


func _win() -> void:
	_log = "Cleared level %d!" % (level - START + 1)
	if prizes_left() > 0:
		var p: Dictionary = career.flags.get("arcade_prizes", {})
		p[str(career.runs)] = int(p.get(str(career.runs), 0)) + 1
		career.flags["arcade_prizes"] = p
		career.credits += level * PRIZE_PER_GLYPH
		_log += " Prize: %d Credits." % (level * PRIZE_PER_GLYPH)
		changed.emit()
	if level >= START + 5 and career.add_item("arcade_karma", str(career.runs)):
		career.karma += 1
		_log += " High score! +1 karma."
		changed.emit()
