class_name StoryPanel
extends NodePanel
## A story scene that finds you in the city: Agent Benali stepping out of the
## static in the Dead Zone (SaintStory). Trust him, or turn him away.

var _after := ""


func _build() -> void:
	if _after != "":
		line(_after, ThemeUtil.INK, 16)
		return
	for i in SaintStory.BENALI_LINES.size():
		line(SaintStory.BENALI_LINES[i], ThemeUtil.DIM if i == 0 else Color(0.75, 0.8, 0.9), 13 if i == 0 else 16)
	heading("Do you trust him?")
	row("He'll get himself taken off the raid, and tell you what Vale has signed. A rookie will lead it instead.", "Trust him", "Trust", _pick.bind(true))
	row("He's a Warden. Whatever he says, he's still hunting the Saint.", "Turn him away", "Refuse", _pick.bind(false))


func _pick(trust: bool) -> void:
	_after = SaintStory.benali(career, trust)
	changed.emit()
	rebuild()
	say("New story job on every gig board: The raid.")
