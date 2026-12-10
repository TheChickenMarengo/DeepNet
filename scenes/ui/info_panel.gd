class_name InfoPanel
extends NodePanel
## An information node: something a runner left for others. Reading it can
## give you a password, a heist lead or a tip. Some parts are encrypted
## until your skill is high enough.

static var _content := {}


static func content() -> Dictionary:
	if _content.is_empty():
		var j := JSON.new()
		if j.parse(FileAccess.get_file_as_string("res://data/net/info.json")) == OK:
			_content = j.data
	return _content


func _build() -> void:
	var nid := String(get_meta("node", ""))
	var c: Dictionary = content().get(nid, {})
	if c.is_empty():
		line("Static. Whatever was here has been wiped.")
		return
	heading("From %s: %s" % [c.get("from", "?"), c.get("title", "")])
	line(String(c.get("text", "")), ThemeUtil.INK, 16)
	var gained: PackedStringArray = []
	var readable := true
	if c.has("encrypted"):
		var e: Dictionary = c.encrypted
		readable = int(career.decker.get(StringName(e.skill))) >= int(e.min)
		if readable:
			line(String(c.get("secret", "")), ThemeUtil.PHOSPHOR, 16)
		else:
			line(String(e.hint), Color(1.0, 0.5, 0.4))
	if readable and c.has("password"):
		var pw: Dictionary = c.password
		if career.add_password(pw.host, pw.op, int(pw.dice), pw.label):
			gained.append("Saved: %s (+%d dice to log on there)." % [pw.label, int(pw.dice)])
	if c.has("lead") and career.add_lead(c.lead):
		gained.append("Lead added to your heist board: %s." % c.lead.title)
	if c.has("tip") and career.add_item("tips", String(c.tip)):
		gained.append("Tip noted.")
	if career.add_item("read", nid) or not gained.is_empty():
		changed.emit()
	say(" ".join(gained) if not gained.is_empty() else ("Already read." if career.has_item("read", nid) else ""))
