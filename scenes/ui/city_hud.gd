class_name CityHud
extends PanelContainer
## The DeepNet HUD (career mode, top right): who you are, Credits, karma and
## reputation, the district you're in, your job or courier run, and a compass
## arrow pointing to where it's going with the distance.

var career: Career
var grid: Grid
var job: JobDef
var stats: Label
var place: Label
var task: Label
var story: Label
var compass: Control
var target := Vector3.INF


func setup(p_career: Career, p_grid: Grid) -> void:
	career = p_career
	grid = p_grid


func _ready() -> void:
	theme = ThemeUtil.theme()
	ThemeUtil.place(self, Control.PRESET_TOP_RIGHT, Vector2(-330, 16))
	custom_minimum_size = Vector2(310, 0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	add_child(box)
	stats = ThemeUtil.label("", 15, ThemeUtil.GOLD)
	stats.name = "Stats"
	box.add_child(stats)
	place = ThemeUtil.label("", 14, ThemeUtil.CYAN)
	place.name = "Place"
	box.add_child(place)
	var row := HBoxContainer.new()
	compass = Control.new()
	compass.name = "Compass"
	compass.custom_minimum_size = Vector2(36, 36)
	compass.draw.connect(_draw_compass)
	row.add_child(compass)
	task = ThemeUtil.label("", 14, ThemeUtil.INK)
	task.name = "Task"
	task.autowrap_mode = TextServer.AUTOWRAP_WORD
	task.custom_minimum_size = Vector2(250, 0)
	row.add_child(task)
	box.add_child(row)
	story = ThemeUtil.label("", 13, Color(1.0, 0.72, 0.3))
	story.name = "Story"
	story.autowrap_mode = TextServer.AUTOWRAP_WORD
	story.custom_minimum_size = Vector2(290, 0)
	box.add_child(story)
	refresh()


func refresh() -> void:
	if career == null or grid == null or stats == null:
		return
	stats.text = "%s\n%d Credits · %d karma · rep %d" % [career.name, career.credits, career.karma, career.reputation]
	var d := grid.map.district(grid.current_district)
	place.text = String(d.get("label", "Between districts")).to_upper()
	var obj := SaintStory.objective(career)
	story.text = ("STORY: " + obj) if obj != "" else ""
	story.visible = obj != ""
	target = Vector3.INF
	if grid.courier_active():
		var n := grid.map.node(grid.courier_target)
		target = n.pos
		task.text = "Courier: %s · %d s" % [n.label, int(grid.courier_left)]
	elif job:
		var gate := gate_for(job.host)
		if gate != &"":
			target = grid.map.node(gate).pos
		task.text = "%s\n%s" % [job.title, job.host.display_name]
	else:
		task.text = "No job. Find a gig board, or plan a heist on your server."


## The city gate that opens a host.
func gate_for(h: HostDef) -> StringName:
	for nid in grid.map.nodes_of_kind(&"gate"):
		var hd := grid.map.host_def(nid)
		if hd and hd.id == h.id:
			return nid
	return &""


func _process(_delta: float) -> void:
	refresh()
	compass.queue_redraw()


func _draw_compass() -> void:
	var c := compass.size * 0.5
	compass.draw_arc(c, 16.0, 0, TAU, 24, Color(0.4, 0.8, 1.0, 0.5), 1.5)
	if target == Vector3.INF or grid.persona == null:
		return
	var p := grid.persona.global_position
	var to := target - p
	var dist := Vector2(to.x, to.z).length()
	# Angle relative to where the camera faces (−z is forward at yaw 0).
	var yaw := grid.persona.pivot.rotation.y
	var ang := atan2(to.x, -to.z) + yaw
	var tip := c + Vector2(sin(ang), -cos(ang)) * 14.0
	var left := c + Vector2(sin(ang + 2.5), -cos(ang + 2.5)) * 8.0
	var right := c + Vector2(sin(ang - 2.5), -cos(ang - 2.5)) * 8.0
	compass.draw_colored_polygon(PackedVector2Array([tip, left, c, right]), Color(1.0, 0.85, 0.3))
	compass.draw_string(ThemeUtil.theme().default_font if ThemeUtil.theme().default_font else compass.get_theme_default_font(),
		Vector2(0, compass.size.y + 12), "%dm" % int(dist), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ThemeUtil.DIM)
