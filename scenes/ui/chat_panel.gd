class_name ChatPanel
extends NodePanel
## A chat room: scripted runner channels (scenery for now) that chatter, react
## to what you've done, and answer a few questions, sometimes with a tip or a
## lead. No real players: it's all written content in data/net/chat.json.

const LINE_EVERY := 2.6

static var _content := {}
var log_text: RichTextLabel
var _room: Dictionary
var _ambient_i := 0
var _t := 0.0


static func content() -> Dictionary:
	if _content.is_empty():
		var j := JSON.new()
		if j.parse(FileAccess.get_file_as_string("res://data/net/chat.json")) == OK:
			_content = j.data
	return _content


func _build() -> void:
	_room = content().get(String(get_meta("node", "")), {})
	if _room.is_empty():
		line("Nobody's here.")
		return
	line(String(_room.get("title", "")), ThemeUtil.GOLD)
	log_text = RichTextLabel.new()
	log_text.name = "Log"
	log_text.bbcode_enabled = true
	log_text.scroll_following = true
	log_text.custom_minimum_size = Vector2(780, 300)
	log_text.add_theme_font_override("normal_font", load(ThemeUtil.MONO_FONT))
	log_text.add_theme_font_size_override("normal_font_size", 15)
	body.add_child(log_text)
	for i in 4:
		_next_ambient()
	for key in _reactions():
		for l in _room.get("reactions", {}).get(key, []):
			post(l[0], String(l[1]).replace("{name}", career.name).replace("{host}", String(career.flags.get("last_heist", "someone"))))
	heading("Say something")
	var g := ThemeUtil.button("Heard any gossip?", _gossip)
	g.name = "Gossip"
	g.disabled = Intel.gossip(career, String(get_meta("node", ""))) == ""
	body.add_child(g)
	for q in _room.get("questions", []):
		var b := ThemeUtil.button(String(q.ask), _ask.bind(q))
		b.name = "Ask_" + String(q.id)
		body.add_child(b)


## Which reactions apply to you right now.
func _reactions() -> Array:
	var out := []
	if career.runs == 1:
		out.append("first_run")
	if career.flags.get("last_outcome", "") == "dumpshocked":
		out.append("dumpshocked")
	if career.credits >= 3000:
		out.append("rich")
	if career.reputation >= 10:
		out.append("rep_high")
	if career.flags.has("last_heist"):
		out.append("heist")
	return out


func post(handle: String, text: String) -> void:
	if log_text == null:
		return
	var col: String = _room.get("handles", {}).get(handle, "#d8e3f0")
	log_text.append_text("[color=%s]<%s>[/color] %s\n" % [col, handle, text])


func _next_ambient() -> void:
	var lines: Array = _room.get("ambient", [])
	if lines.is_empty():
		return
	var l: Array = lines[_ambient_i % lines.size()]
	_ambient_i += 1
	post(l[0], l[1])


func _ask(q: Dictionary) -> void:
	post(career.name, String(q.ask))
	for l in q.get("reply", []):
		post(l[0], String(l[1]).replace("{name}", career.name))
	var gained: PackedStringArray = []
	if q.has("lead") and career.add_lead(q.lead):
		gained.append("Lead added to your heist board: %s." % q.lead.title)
	if q.has("tip") and career.add_item("tips", String(q.tip)):
		gained.append("Tip noted.")
	career.add_item("asked", String(q.id))
	if not gained.is_empty():
		changed.emit()
	say(" ".join(gained))


func _gossip() -> void:
	var room := String(get_meta("node", ""))
	var fid := Intel.gossip(career, room)
	if fid == "":
		return
	career.add_item("gossip", "%s_%d" % [room, career.runs])
	post(career.name, "Heard any gossip?")
	var handles: Array = _room.get("handles", {}).keys()
	post(String(handles[absi(hash(fid)) % handles.size()]) if not handles.is_empty() else "anon", String(Lore.fact(fid).text))
	var got := Intel.add_fact(career, fid, "Gossip in %s" % _room.get("title", "a chat room"))
	say("Noted in your intel files." + (" It fits with something you had." if got.size() > 1 else ""))
	changed.emit()
	var b := find_child("Gossip", true, false) as Button
	if b:
		b.disabled = true


func _process(delta: float) -> void:
	_t += delta
	if _t >= LINE_EVERY:
		_t = 0.0
		_next_ambient()
