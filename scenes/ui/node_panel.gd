class_name NodePanel
extends PanelContainer
## Base for the windows public nodes open in the DeepNet (your server, gig
## kiosk, market, broker, information nodes, chat rooms). A title, a body
## you fill in `_build()`, a status line, and Close (Esc closes too).

signal closed
signal changed     # the career changed (credits, programs, job...)
signal job_taken(job: JobDef)
signal courier_requested
signal intel_requested

var career: Career
var body: VBoxContainer
var status: Label
var _title := ""


func setup(p_title: String, p_career: Career) -> NodePanel:
	_title = p_title
	career = p_career
	return self


func _ready() -> void:
	theme = ThemeUtil.theme()
	ThemeUtil.place(self, Control.PRESET_CENTER, Vector2(-420, -310))
	custom_minimum_size = Vector2(840, 620)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	add_child(box)
	var head := HBoxContainer.new()
	var t := ThemeUtil.label(_title, 26, ThemeUtil.CYAN, true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	if career:
		var wallet := ThemeUtil.label("", 15, ThemeUtil.GOLD)
		wallet.name = "Wallet"
		head.add_child(wallet)
	box.add_child(head)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	status = ThemeUtil.label("", 15, ThemeUtil.GOLD)
	status.name = "Status"
	status.autowrap_mode = TextServer.AUTOWRAP_WORD
	box.add_child(status)
	var close := ThemeUtil.button("Close", func(): closed.emit())
	close.name = "Close"
	box.add_child(close)
	rebuild()


func rebuild() -> void:
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()
	_build()
	var w := find_child("Wallet", true, false) as Label
	if w and career:
		w.text = "%d Credits · %d karma · rep %d" % [career.credits, career.karma, career.reputation]


func _build() -> void:
	pass


func say(text: String) -> void:
	status.text = text


func heading(text: String) -> void:
	body.add_child(ThemeUtil.label(text, 18, ThemeUtil.INK, true))


func line(text: String, color := ThemeUtil.DIM, size := 14) -> Label:
	var l := ThemeUtil.label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.custom_minimum_size = Vector2(780, 0)
	body.add_child(l)
	return l


## A row: a description and a button.
func row(text: String, button_text: String, node_name: String, action: Callable, enabled := true) -> Button:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 12)
	var l := ThemeUtil.label(text, 15)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.custom_minimum_size = Vector2(540, 0)
	r.add_child(l)
	var b := ThemeUtil.button(button_text, action)
	b.name = node_name
	b.disabled = not enabled
	b.custom_minimum_size = Vector2(220, 0)
	r.add_child(b)
	body.add_child(r)
	return b


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("menu"):
		closed.emit()
		get_viewport().set_input_as_handled()
