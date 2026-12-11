class_name IntelWeb
extends Control
## The relationship web on the intel screen: the people you have dirt on,
## grouped around their companies, with the lines you know about (who reports
## to whom, who's sleeping with whom). Drawn, not scene nodes.

const TIER_COLORS := {"public": Color(0.5, 0.85, 0.93), "private": Color(0.36, 1.0, 0.56),
	"damaging": Color(1.0, 0.69, 0.18), "explosive": Color(1.0, 0.24, 0.55)}

var career: Career
var _pos := {}        # person id -> Vector2
var _hub := {}        # entity id -> Vector2
var _worst := {}      # person id -> worst tier you hold on them


func setup(c: Career) -> IntelWeb:
	career = c
	custom_minimum_size = Vector2(780, 380)
	return self


func _ready() -> void:
	_layout()


## People you hold at least one fact on, per company.
func known_people() -> Dictionary:
	var by_entity := {}
	_worst = {}
	for fid in Intel.dossier(career):
		var s := Intel.subject(fid)
		var pid: String = s.person if s.person != "" else String(Lore.entity(s.entity).get("leader", ""))
		if pid == "" or Lore.person(pid).is_empty():
			continue
		var e := String(Lore.person(pid).entity)
		if not by_entity.has(e):
			by_entity[e] = []
		if not (by_entity[e] as Array).has(pid):
			by_entity[e].append(pid)
		var t := Intel.tier(fid)
		if not _worst.has(pid) or Intel.TIER_VALUE[t] > Intel.TIER_VALUE[_worst[pid]]:
			_worst[pid] = t
	return by_entity


func _layout() -> void:
	_pos.clear()
	_hub.clear()
	var by_entity := known_people()
	var ents := by_entity.keys()
	ents.sort()
	var c := custom_minimum_size / 2.0
	var r := Vector2(c.x - 90, c.y - 60)
	for i in ents.size():
		var a := TAU * i / maxf(ents.size(), 1) - PI / 2
		var hub := c + Vector2(cos(a) * r.x, sin(a) * r.y) * (0.0 if ents.size() == 1 else 1.0)
		_hub[ents[i]] = hub
		var ps: Array = by_entity[ents[i]]
		for j in ps.size():
			var b := TAU * j / maxf(ps.size(), 1) + a
			var rr := 0.0 if ps.size() == 1 else 34.0 + 6.0 * ps.size()
			_pos[ps[j]] = hub + Vector2(cos(b), sin(b)) * rr
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, custom_minimum_size), Color(0.02, 0.03, 0.08, 0.9))
	var font := get_theme_default_font()
	if _pos.is_empty():
		draw_string(font, Vector2(20, 40), "No one yet. Dig up dirt in hosts, buy it from the Broker, or listen in chat rooms.",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.5, 0.85, 0.93))
		return
	for e in _hub:
		draw_string(font, _hub[e] + Vector2(-60, -48), String(Lore.entity(e).get("name", e)), HORIZONTAL_ALIGNMENT_CENTER, 120, 12,
			Color(0.5, 0.85, 0.93, 0.7))
	for pid in _pos:
		var p := Lore.person(pid)
		if p.get("reports_to") != null and _pos.has(p.reports_to):
			draw_line(_pos[pid], _pos[p.reports_to], Color(0.4, 0.6, 0.8, 0.5), 1.5)
		for rel in p.get("relations", []):
			if _pos.has(rel.to):
				draw_dashed_line(_pos[pid], _pos[rel.to], Color(1.0, 0.84, 0.42, 0.7), 1.5, 6.0)
	for pid in _pos:
		var col: Color = TIER_COLORS.get(_worst.get(pid, "public"), Color.WHITE)
		if Intel.is_fired(career, pid):
			col = col.darkened(0.6)
		draw_circle(_pos[pid], 7.0, col)
		var name := String(Lore.person(pid).name).get_slice(" (", 0)
		draw_string(font, _pos[pid] + Vector2(-70, 20), name, HORIZONTAL_ALIGNMENT_CENTER, 140, 12, Color(0.85, 0.96, 1.0))
