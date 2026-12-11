class_name HunterPanel
extends NodePanel
## A bounty hunter has caught you: pay them off, or fight.

signal sent_home

var info := {}
var dice := Dice.new()
var _result := {}


func for_hunter(p_info: Dictionary) -> HunterPanel:
	info = p_info
	return self


## No walking away: Close and Esc are gone until it's settled, and after a
## loss the only way out is home.
func _ready() -> void:
	super._ready()
	_close_visible()


func _close_visible() -> void:
	var c := find_child("Close", true, false) as Button
	if c:
		c.visible = not _result.is_empty() and bool(_result.won)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("menu"):
		get_viewport().set_input_as_handled()
		if not _result.is_empty() and _result.won:
			closed.emit()


func _build() -> void:
	_close_visible()
	if not _result.is_empty():
		line(String(_result.text), ThemeUtil.GOLD if _result.won else Color(1.0, 0.45, 0.4), 16)
		if not _result.won:
			var b := ThemeUtil.button("Back to your server", func(): sent_home.emit())
			b.name = "Home"
			body.add_child(b)
		return
	line("%s: \"%s wants a word. Credits or pain, runner. Your call.\"" % [info.name, info.company], Color(1.0, 0.4, 0.4), 16)
	var p := Hunters.payoff(career)
	row("Pay them off: %d Credits (and %s's grudge cools a little)." % [p, info.company], "Pay", "Pay", _pay, career.can_afford(p))
	row("Fight. Hunters fight like security deckers: they attack, trace and repair. Lose and your persona crashes.", "Fight", "Fight", _fight)


func _pay() -> void:
	if Hunters.pay(career, info):
		_result = {"won": true, "text": "%s takes the Credits and walks away. For now." % info.name}
		changed.emit()
		rebuild()


func _fight() -> void:
	_result = Hunters.fight(career, info, dice)
	changed.emit()
	rebuild()
