class_name NetMapScreen
extends Control
## The DeepNet map (M): districts as glowing regions, nodes joined by links,
## highways between districts drawn thick. Nodes you haven't found show as
## static and can't be picked. Pick a found node, then Travel to ride there.

signal travel_requested(node_id: StringName)
signal closed

const MARGIN := 70.0
const KIND_COLOURS := {&"plaza": Color(1, 1, 1), &"gate": Color(1.0, 0.8, 0.3), &"jobs": Color(0.4, 1.0, 0.55),
	&"info": Color(0.6, 0.9, 1.0), &"chat": Color(1.0, 0.45, 0.85), &"safehouse": Color(1.0, 0.65, 0.3),
	&"market": Color(0.3, 1.0, 0.9), &"broker": Color(0.85, 0.6, 1.0), &"bazaar": Color(1.0, 0.9, 0.5), &"shrine": Color(1.0, 0.72, 0.3), &"arena": Color(1.0, 0.4, 0.3),
	&"casino": Color(0.75, 0.3, 1.0), &"arcade": Color(0.4, 1.0, 1.0)}

var map: NetMap
var discovered := {}
var here := Vector3.ZERO
var selected: StringName = &""
var buttons := {}             # node id -> Button
var info_label: Label
var travel_button: Button
var _area := Rect2()
var _t := 0.0
var _min := Vector2.ZERO
var _max := Vector2.ONE
var _ring := 120.0          # a district's radius on screen (schematic, bigger than to scale)


func setup(p_map: NetMap, p_discovered: Dictionary, p_here: Vector3) -> void:
	map = p_map
	discovered = p_discovered
	here = p_here


func _ready() -> void:
	theme = ThemeUtil.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var title := ThemeUtil.label("DEEPNET // NETWORK MAP", 26, ThemeUtil.CYAN, true)
	title.position = Vector2(28, 18)
	add_child(title)
	var hint := ThemeUtil.label("Pick a node you have found, then Travel. M or Esc closes.", 14, ThemeUtil.DIM)
	hint.position = Vector2(30, 56)
	add_child(hint)
	var panel := PanelContainer.new()
	panel.name = "Info"
	ThemeUtil.place(panel, Control.PRESET_BOTTOM_RIGHT, Vector2(-380, -200))
	panel.custom_minimum_size = Vector2(350, 170)
	add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	info_label = ThemeUtil.label("", 15, ThemeUtil.INK)
	info_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	info_label.custom_minimum_size = Vector2(330, 110)
	box.add_child(info_label)
	travel_button = ThemeUtil.button("Travel", _on_travel)
	travel_button.name = "Travel"
	travel_button.disabled = true
	box.add_child(travel_button)
	_bounds()
	for nid in map.nodes:
		var b := Button.new()
		b.name = "Node_" + String(nid)
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(22, 22)
		b.size = Vector2(22, 22)
		b.tooltip_text = _title(nid)
		b.pressed.connect(select.bind(nid))
		add_child(b)
		buttons[nid] = b
	resized.connect(_layout)
	_layout()
	select(map.nearest_node(here, 60.0))


func _bounds() -> void:
	var first := true
	for did in map.districts:
		var d: Dictionary = map.district(did)
		var lo := Vector2(d.center.x - d.radius, d.center.z - d.radius)
		var hi := Vector2(d.center.x + d.radius, d.center.z + d.radius)
		_min = lo if first else _min.min(lo)
		_max = hi if first else _max.max(hi)
		first = false


func _layout() -> void:
	_area = Rect2(Vector2(MARGIN, 90), size - Vector2(MARGIN * 2.0 + 360.0, 120))
	# Districts sit where they are; each is drawn as big as the gaps allow, so
	# its nodes spread out and can be read.
	var closest := INF
	var ids := map.districts.keys()
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			closest = minf(closest, _geo(map.district(ids[i]).center).distance_to(_geo(map.district(ids[j]).center)))
	_ring = clampf(closest * 0.46, 60.0, _area.size.y * 0.3)
	for nid in buttons:
		buttons[nid].position = to_screen(map.node(nid).pos) - Vector2(11, 11)
	queue_redraw()


## World x/z to screen; north (−z) is up. Positions inside a district are
## scaled up around its centre (schematic, like a metro map).
func to_screen(p: Vector3) -> Vector2:
	var did := map.district_at(p)
	if did == &"":
		return _geo(p)
	var d := map.district(did)
	var c := _geo(d.center)
	var off := Vector2(p.x - d.center.x, p.z - d.center.z) / float(d.radius)
	return c + off * _ring


func _geo(p: Vector3) -> Vector2:
	var span := _max - _min
	var s := minf(_area.size.x / span.x, _area.size.y / span.y)
	var used := span * s
	var origin := _area.position + (_area.size - used) * 0.5
	return origin + Vector2(p.x - _min.x, p.z - _min.y) * s


func _title(nid: StringName) -> String:
	if not discovered.has(nid):
		return "Unknown signal"
	var n := map.node(nid)
	return "%s (%s)" % [n.label, NetMap.KIND_NAMES.get(n.kind, "")]


func select(nid: StringName) -> void:
	selected = nid
	if nid == &"" or not map.nodes.has(nid):
		info_label.text = "Nothing selected."
		travel_button.disabled = true
		queue_redraw()
		return
	var n := map.node(nid)
	var d := map.district(n.district)
	if discovered.has(nid):
		info_label.text = "%s\n%s · %s\n\n%s" % [n.label, NetMap.KIND_NAMES.get(n.kind, ""), d.label, d.blurb]
		travel_button.disabled = false
	else:
		info_label.text = "Unknown signal in %s.\nGo there to find out what it is." % d.label
		travel_button.disabled = true
	queue_redraw()


func _on_travel() -> void:
	if selected != &"" and discovered.has(selected):
		travel_requested.emit(selected)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("map") or event.is_action_pressed("menu"):
		closed.emit()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.015, 0.035, 0.94))
	# Faint grid.
	for i in 40:
		var x := size.x * i / 40.0
		draw_line(Vector2(x, 0), Vector2(x, size.y), Color(0.2, 0.4, 0.6, 0.06))
		var y := size.y * i / 40.0
		draw_line(Vector2(0, y), Vector2(size.x, y), Color(0.2, 0.4, 0.6, 0.06))
	var font := get_theme_default_font()
	for did in map.districts:
		var d: Dictionary = map.district(did)
		var c := _geo(d.center)
		var rr := _ring
		var col: Color = d.color
		draw_circle(c, rr, Color(col, 0.07))
		draw_arc(c, rr, 0, TAU, 64, Color(col, 0.6), 2.0)
		draw_string(font, c + Vector2(-rr, -rr - 8), String(d.label).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(col, 0.9))
	for nid in map.nodes:
		var a := to_screen(map.node(nid).pos)
		for l in map.node(nid).links:
			if String(nid) >= String(l):
				continue
			var b := to_screen(map.node(l).pos)
			var known := discovered.has(nid) and discovered.has(l)
			var hw := map.is_highway(nid, l)
			var col := Color(0.5, 0.9, 1.0, 0.8 if known else 0.2)
			draw_line(a, b, col, 4.0 if hw else 1.5, true)
			if hw and known:
				var k := fmod(_t * 0.25, 1.0)
				draw_circle(a.lerp(b, k), 3.5, Color(1, 1, 1, 0.9))
	for nid in map.nodes:
		var p := to_screen(map.node(nid).pos)
		var known := discovered.has(nid)
		var col: Color = KIND_COLOURS.get(map.node(nid).kind, Color.WHITE)
		if known:
			draw_circle(p, 7.0, col)
			draw_string(font, p + Vector2(11, 5), map.node(nid).label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(col, 0.95))
		else:
			# Static: a flickering grey blob.
			for k in 5:
				var j := Vector2(sin(_t * 23.0 + k * 1.7), cos(_t * 19.0 + k * 2.3)) * 4.0
				draw_circle(p + j, 2.0, Color(0.7, 0.7, 0.7, 0.35))
		if nid == selected:
			draw_arc(p, 13.0, 0, TAU, 32, Color(1, 1, 1, 0.9), 2.0)
	# You are here.
	var me := to_screen(here)
	var pulse := 8.0 + sin(_t * 5.0) * 3.0
	draw_arc(me, pulse, 0, TAU, 24, Color(1.0, 0.3, 0.3), 2.5)
	draw_string(font, me + Vector2(-14, -16), "YOU", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.4, 0.4))
	# Legend.
	var y := size.y - 30.0
	var x := 30.0
	for kind in KIND_COLOURS:
		draw_circle(Vector2(x, y), 5.0, KIND_COLOURS[kind])
		draw_string(font, Vector2(x + 9, y + 5), NetMap.KIND_NAMES[kind], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ThemeUtil.DIM)
		x += 112.0
