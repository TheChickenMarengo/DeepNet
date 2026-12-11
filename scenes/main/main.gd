class_name Main
extends Node
## Game flow. Career: Title → New career (decker creator → persona look) or
## Continue/Load → the DeepNet → a job's host → Result with pay → the DeepNet.
## Quick run (milestone 1): Title → Briefing → Grid → Host run → Result → Title.

const JOB_PATH := "res://data/job_halvorsen_ledger.tres"
const DECKER_PATH := "res://data/decker_premade.tres"
const DECK_PATH := "res://data/deck_premade.tres"

var state: StringName = &"title"
var job: JobDef
var decker: DeckerDef
var deck: DeckDef
## The persona look you wear; saved by the creator.
var look: PersonaLook
var creator: PersonaCreator
var retro: RetroFX
## Distance blur and colour bleed over the 3D world (under the UI).
var distance_fx: DistanceFX
var run: RunState
var world: Node            # current 3D scene
var ui: CanvasLayer
var screen: Control        # current full-screen menu (title, briefing, result)
var hud: Hud
var ops_menu: OpsMenu
var dice_log: DiceLog
var encounter_panel: EncounterPanel
var flood: FloodLayer
var pause_menu: PanelContainer
var grid_message: Label
## DeepNet nodes you've found; kept between visits to the grid.
var net_discovered := {}
var net_map_screen: NetMapScreen
## The career you're playing, or null in a quick run.
var career: Career
## The job you've taken (career mode), or null.
var current_job: JobDef
## The job the current run is for (your taken job, or a free run).
var run_job: JobDef
var last_payout: Payout
var node_panel: NodePanel
var director: BattleDirector
var city_hud: CityHud
var hud_pay_line := ""
var grid_menu: PanelContainer
var _hurt_warned := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	job = load(JOB_PATH)
	decker = load(DECKER_PATH)
	deck = (load(DECK_PATH) as DeckDef).duplicate(true)
	look = LookStore.load_current() if LookStore.has_current() else PersonaLook.default_look()
	ui = CanvasLayer.new()
	ui.layer = 10
	add_child(ui)
	retro = RetroFX.new()
	add_child(retro)
	retro.follow_settings()
	distance_fx = DistanceFX.new()
	add_child(distance_fx)
	distance_fx.follow_settings()
	show_title()


# --- screens ---------------------------------------------------------------

func _clear() -> void:
	if screen:
		screen.queue_free()
		screen = null
	if world:
		world.queue_free()
		world = null
	if is_instance_valid(creator):
		creator.queue_free()
		creator = null
	for n in [hud, ops_menu, dice_log, encounter_panel, pause_menu, grid_message, net_map_screen, node_panel, director, city_hud, grid_menu]:
		if is_instance_valid(n):
			n.queue_free()
	if is_instance_valid(flood):
		flood.queue_free()
	run = null
	if retro:
		retro.set_freeze(0.0)
	Engine.time_scale = 1.0
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _menu_screen(title: String, subtitle: String, see_through := false) -> VBoxContainer:
	screen = Control.new()
	screen.theme = ThemeUtil.theme()
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.015, 0.02, 0.045, 0.55 if see_through else 1.0)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	box.custom_minimum_size = Vector2(460, 0)
	center.add_child(box)
	box.add_child(ThemeUtil.label(title, 48, ThemeUtil.CYAN, true))
	if subtitle != "":
		var s := ThemeUtil.label(subtitle, 16, ThemeUtil.INK)
		s.autowrap_mode = TextServer.AUTOWRAP_WORD
		box.add_child(s)
	ui.add_child(screen)
	return box


func show_title() -> void:
	_clear()
	state = &"title"
	_title_backdrop()
	var box := _menu_screen("DeepNet", "A decker, a deck, and a network that dreams back.", true)
	career = null
	current_job = null
	var latest := SaveGame.latest()
	var cont := ThemeUtil.button("Continue", func(): load_career(latest))
	cont.name = "Continue"
	cont.visible = latest >= 0
	box.add_child(cont)
	var newc := ThemeUtil.button("New career", show_decker_creator)
	newc.name = "NewCareer"
	box.add_child(newc)
	var load_b := ThemeUtil.button("Load", show_load)
	load_b.name = "Load"
	load_b.visible = latest >= 0
	box.add_child(load_b)
	var go := ThemeUtil.button("Quick run (the Halvorsen job)", _jack_in)
	go.name = "JackIn"
	box.add_child(go)
	var edit := ThemeUtil.button("Persona", func(): show_creator(show_title))
	edit.name = "Persona"
	box.add_child(edit)
	box.add_child(SettingsPanel.new())
	box.add_child(ThemeUtil.button("Quit", func(): get_tree().quit()))
	(cont if latest >= 0 else newc).grab_focus()


# --- careers -----------------------------------------------------------------

func show_decker_creator() -> void:
	_clear()
	state = &"decker"
	var dc := DeckerCreator.new()
	dc.finished.connect(func(c: Career):
		career = c
		c.look = look.copy()      # start from the look you already have (milestone 2 saves too)
		show_creator(func():
			career.look = look
			if career.hardcore and SaveGame.first_free() >= 0:
				SaveGame.save(career, SaveGame.first_free())
			enter_deepnet()))
	dc.cancelled.connect(show_title)
	ui.add_child(dc)
	screen = dc


func show_load() -> void:
	_clear()
	state = &"load"
	_title_backdrop()
	var box := _menu_screen("Load a career", "", true)
	for i in SaveGame.SLOTS:
		var d := SaveGame.describe(i)
		var b := ThemeUtil.button("Slot %d: %s" % [i + 1, d if d != "" else "(empty)"], load_career.bind(i))
		b.name = "Slot%d" % i
		b.disabled = d == "" or d == "(unreadable)"
		box.add_child(b)
	box.add_child(ThemeUtil.button("Back", show_title))


func load_career(slot: int) -> void:
	var c := SaveGame.load_slot(slot)
	if c == null:
		show_title()
		var note := ThemeUtil.label("That save couldn't be loaded (damaged, or from a newer version).", 15, Color(1.0, 0.5, 0.4))
		note.name = "LoadError"
		(screen.get_child(-1).get_child(0) as Container).add_child(note)
		return
	if c.flags.get("in_run", false):
		# A hardcore run that was quit part-way: treat it as being dumpshocked.
		c.flags.erase("in_run")
		c.body_damage = mini(10, c.body_damage + 3)
		c.reputation = maxi(0, c.reputation + CareerRules.REP_DUMPSHOCK)
		c.flags["last_outcome"] = "dumpshocked"
		SaveGame.save(c, slot)
	career = c
	look = c.look
	enter_deepnet()


## Jack into the DeepNet with your career: your look, deck and found nodes.
func enter_deepnet() -> void:
	show_grid()


## Behind the title: a slow camera drift over the grid city.
func _title_backdrop() -> void:
	var g: Grid = preload("res://scenes/grid/grid.tscn").instantiate()
	g.setup(job)
	world = g
	add_child(g)
	g.persona.visible = false
	g.persona.input_enabled = false
	g.persona.use_player_input = false
	var cam := Camera3D.new()
	cam.name = "TitleCamera"
	cam.far = 3000.0
	g.add_child(cam)
	cam.make_current()
	cam.set_meta("drift", true)


func _drift_title_camera(delta: float) -> void:
	if state != &"title" or world == null:
		return
	var cam := world.get_node_or_null("TitleCamera") as Camera3D
	if cam == null:
		return
	var t := float(Time.get_ticks_msec()) / 1000.0 * 0.05
	cam.look_at_from_position(Vector3(sin(t) * 120.0, 60.0 + sin(t * 1.7) * 10.0, 80.0 + cos(t) * 40.0), Vector3(0, 30, -260))


func _jack_in() -> void:
	if LookStore.has_current():
		show_briefing()
	else:
		show_creator(show_briefing)


## The persona creator; `then` runs after Done.
func show_creator(then: Callable) -> void:
	_clear()
	state = &"creator"
	creator = PersonaCreator.new()
	creator.setup(look, deck, Dice.new())
	creator.licence = career.licence() if career else -1
	creator.finished.connect(func(l: PersonaLook):
		look = l
		then.call())
	ui.add_child(creator)
	screen = creator


## Your look as your avatar licence lets you wear it in the DeepNet.
func _worn_look() -> PersonaLook:
	return look.licensed(career.licence()) if career else look


func show_briefing() -> void:
	_clear()
	state = &"briefing"
	var box := _menu_screen(job.title, job.briefing)
	box.add_child(ThemeUtil.label("Target: %s (grade %d)" % [job.host.display_name, job.host.grade], 14, ThemeUtil.GOLD))
	var hot := CheckButton.new()
	hot.name = "Hot"
	hot.text = "Hot connection (faster, but lethal IC and dumpshock hit harder)"
	hot.button_pressed = deck.hot
	hot.toggled.connect(func(on): deck.hot = on)
	box.add_child(hot)
	var go := ThemeUtil.button("Go", show_grid)
	go.name = "Go"
	box.add_child(go)
	box.add_child(ThemeUtil.button("Back", show_title))
	go.grab_focus()


func show_grid() -> void:
	_clear()
	state = &"grid"
	var g: Grid = preload("res://scenes/grid/grid.tscn").instantiate()
	if career:
		g.setup(current_job, career.discovered)
		g.career = career
	else:
		g.setup(job, net_discovered)
	g.free_run.connect(func(h: HostDef):
		if career and (career.body_damage >= 7 or career.persona_damage >= 7) and not _hurt_warned:
			_hurt_warned = true
			grid_message.text = "You're badly hurt. Heal on your server, or press E again to go in anyway."
			return
		_hurt_warned = false
		start_run(JobBoard.free_job(h)))
	g.host_chosen.connect(func(_h):
		# Badly hurt? Warn once; pressing E again goes in anyway.
		if career and (career.body_damage >= 7 or career.persona_damage >= 7) and not _hurt_warned:
			_hurt_warned = true
			grid_message.text = "You're badly hurt (body %d/10, persona %d/10). Heal on your server, or press E again to go in anyway." % [career.body_damage, career.persona_damage]
			return
		_hurt_warned = false
		start_run())
	world = g
	add_child(g)
	g.persona.apply_look(_worn_look(), career.deck if career else deck)
	# Your mark floats above you on the grid.
	var mark := RigBuilder.sigil(look, 2.2)
	mark.name = "GridSigil"
	# On the camera pivot, so it always faces the camera as you look around.
	mark.position = Vector3(0, 1.1, 0.6)
	mark.rotation_degrees.y = 180.0
	g.persona.pivot.add_child(mark)
	_hook_career_grid(g)
	if career:
		_add_pet(g, g.persona)
	var hint := "M opens the DeepNet map. Kessler-Mori's gold ziggurat is straight ahead: press E at its gate. Jump up at a launch pad to ride a highway to another district."
	if career:
		hint = "M opens the map · E uses what you're standing at · %s" % ("follow the compass to your job's gate" if current_job else "find a job kiosk")
	grid_message = ThemeUtil.label(hint, 16, ThemeUtil.INK)
	grid_message.position = Vector2(24, 20)
	grid_message.theme = ThemeUtil.theme()
	ui.add_child(grid_message)
	g.message.connect(func(t): grid_message.text = t)
	g.district_entered.connect(func(did):
		var d: Dictionary = g.map.district(did)
		grid_message.text = "%s. %s" % [d.label, d.blurb])
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Career-only: public nodes open their windows; couriers and caches report.
func _hook_career_grid(g: Grid) -> void:
	if career == null:
		return
	city_hud = CityHud.new()
	city_hud.setup(career, g)
	city_hud.job = current_job
	ui.add_child(city_hud)
	g.node_used.connect(open_node_panel)
	g.talk_used.connect(open_talk)
	g.hunters.caught.connect(_on_hunter_caught)
	g.career_changed.connect(_refresh_grid_hint)
	g.courier_tick.connect(func(left, target):
		if is_instance_valid(grid_message):
			grid_message.text = "Courier: %s in %d s" % [target, int(left)])


func _refresh_grid_hint() -> void:
	if career == null or not is_instance_valid(grid_message):
		return
	grid_message.text = ("Job taken: %s. Follow the compass to %s's gate and press E." % [current_job.title, current_job.host.display_name]) \
		if current_job else "M opens the map · E uses what you're standing at"


func open_node_panel(nid: StringName) -> void:
	if not _in_city() or career == null or is_instance_valid(node_panel):
		return
	var n := NetMap.load_default().node(nid) if not (world is Grid) else (world as Grid).map.node(nid)
	if state == &"grid" and InteriorScene.enterable(n.kind):
		enter_interior(nid)      # buildings: walk inside first
		return
	_show_node_panel(NodePanels.make(n.kind, n, career))


## True while you're walking around the DeepNet (outside, or inside a building).
func _in_city() -> bool:
	return (state == &"grid" and world is Grid) or (state == &"interior" and world is InteriorScene)


var interior_node: StringName = &""


## A bounty hunter caught you: pay, or fight. Losing wakes you up on your server.
func _on_hunter_caught(info: Dictionary) -> void:
	if not _in_city() or career == null:
		return
	if is_instance_valid(node_panel):
		close_node_panel()
	close_grid_menu()
	if is_instance_valid(net_map_screen):
		close_map()
	var p := HunterPanel.new().for_hunter(info)
	p.setup("Caught: %s" % info.name, career)
	_show_node_panel(p)
	p.sent_home.connect(func():
		close_node_panel()
		enter_interior(&"sprawl_safehouse"))
	p.flatlined.connect(_hunter_flatline)


## A bounty hunter's feedback killed you: the same ending as flatlining in a run.
func _hunter_flatline() -> void:
	if career and career.hardcore and career.slot >= 0:
		SaveGame.delete(career.slot)
	var hardcore := career != null and career.hardcore
	_clear()
	state = &"result"
	var box := _menu_screen("Flatlined", "A bounty hunter's feedback found your body through the wire.")
	var outcome_label: Label = box.get_child(0)
	outcome_label.name = "Outcome"
	box.add_child(ThemeUtil.label("Hardcore: this career is over." if hardcore else "Load your last save to carry on.", 16, Color(1.0, 0.45, 0.4)))
	career = null
	box.add_child(ThemeUtil.button("Back to title", show_title))


## After decorating: the pet you just called (or dismissed) appears at once.
func _refresh_pet() -> void:
	if not _in_city():
		return
	var old := world.get_node_or_null("Pet")
	var want := Home.pet(career) if career else ""
	if old and (old as PetDaemon).kind == want:
		return
	if old:
		world.remove_child(old)
		old.queue_free()
	_add_pet(world, world.persona)


## Your pet daemon follows your persona (Home).
func _add_pet(where: Node3D, who: Node3D) -> void:
	if career and Home.pet(career) != "":
		where.add_child(PetDaemon.make(Home.pet(career), who))


## Walk into a building (lounge, market, your server...). Inside, E uses
## things and talks to people; the door brings you back out.
func enter_interior(nid: StringName) -> void:
	var m := NetMap.load_default()
	var n := m.node(nid)
	_clear()
	state = &"interior"
	interior_node = nid
	var s := InteriorScene.new().setup(n, career, m.district(n.district).color)
	s.name = "Interior"
	world = s
	add_child(s)
	s.persona.apply_look(_worn_look(), career.deck)
	s.panel_used.connect(func(kind: StringName, at: StringName):
		if is_instance_valid(node_panel):
			return
		var pn := m.node(at)
		if pn.is_empty():
			pn = n
		_show_node_panel(NodePanels.make(kind, {"id": at, "label": pn.get("label", "")}, career)))
	s.talk_used.connect(open_talk)
	s.exit_requested.connect(leave_interior)
	_add_pet(s, s.persona)
	grid_message = ThemeUtil.label("%s · walk up to people and things and press E · the glowing door leads out" % n.label, 16, ThemeUtil.INK)
	grid_message.position = Vector2(24, 20)
	grid_message.theme = ThemeUtil.theme()
	ui.add_child(grid_message)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func leave_interior() -> void:
	var nid := interior_node
	interior_node = &""
	enter_deepnet()
	if world is Grid and nid != &"":
		var g: Grid = world
		g.persona.global_position = g.map.node(nid).pos + Vector3(0, 0.1, 6.0)
		g.persona.velocity = Vector3.ZERO
		g._update_streaming(true)


## Talk to someone in a lounge, or an AI assistant at a kiosk.
func open_talk(info: Dictionary) -> void:
	if not _in_city() or career == null or is_instance_valid(node_panel):
		return
	var p := TalkPanel.new().open_talk(String(info.room), String(info.handle))
	p.setup(String(info.handle), career)
	_show_node_panel(p)


## Your intel files, from your server or the Esc menu.
func open_intel() -> void:
	close_grid_menu()
	close_node_panel()
	if not _in_city() or career == null:
		return
	_show_node_panel(NodePanels.make(&"intel", {"id": &"intel", "label": "Intel files"}, career))


func _show_node_panel(panel: NodePanel) -> void:
	var g = world
	node_panel = panel
	if node_panel == null:
		return
	ui.add_child(node_panel)
	g.persona.input_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	node_panel.closed.connect(close_node_panel)
	node_panel.changed.connect(func():
		g.persona.apply_look(_worn_look(), career.deck)
		_refresh_pet()
		if career.hardcore and career.slot >= 0:
			SaveGame.save(career, career.slot)      # hardcore keeps every purchase
		_refresh_grid_hint())
	node_panel.job_taken.connect(func(j: JobDef):
		current_job = j
		if g is Grid:
			g.job = j
		if city_hud:
			city_hud.job = j
		_refresh_grid_hint())
	node_panel.intel_requested.connect(open_intel.call_deferred)
	node_panel.courier_requested.connect(func():
		close_node_panel()
		if g is Grid:
			g.start_courier())


func close_node_panel() -> void:
	if is_instance_valid(node_panel):
		node_panel.queue_free()
	node_panel = null
	if _in_city():
		world.persona.input_enabled = true
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Esc on the grid: resume, settings, or quit to the title (confirm twice in a
## career, since anything since your last save is lost).
func toggle_grid_menu() -> void:
	if is_instance_valid(grid_menu):
		close_grid_menu()
		return
	if is_instance_valid(node_panel) or is_instance_valid(net_map_screen):
		return
	grid_menu = PanelContainer.new()
	grid_menu.name = "GridMenu"
	grid_menu.theme = ThemeUtil.theme()
	ThemeUtil.place(grid_menu, Control.PRESET_CENTER, Vector2(-170, -200))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	grid_menu.add_child(box)
	box.add_child(ThemeUtil.label("Paused", 22, ThemeUtil.INK, true))
	var resume := ThemeUtil.button("Resume", close_grid_menu)
	resume.name = "Resume"
	box.add_child(resume)
	if career:
		var intel := ThemeUtil.button("Intel files", open_intel)
		intel.name = "IntelFiles"
		box.add_child(intel)
	box.add_child(SettingsPanel.new())
	var quit := ThemeUtil.button("Quit to title", func(): pass)
	quit.name = "QuitToTitle"
	quit.pressed.connect(func():
		if career and not quit.has_meta("armed"):
			quit.set_meta("armed", true)
			quit.text = "Really quit? Anything since your last save is lost" if not career.hardcore else "Really quit? Hardcore saved after your last run"
			return
		show_title())
	box.add_child(quit)
	ui.add_child(grid_menu)
	if _in_city():
		world.persona.input_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close_grid_menu() -> void:
	if is_instance_valid(grid_menu):
		grid_menu.queue_free()
	grid_menu = null
	if _in_city():
		world.persona.input_enabled = true
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## The DeepNet map over the grid. Travel rides you to a node you've found.
func open_map() -> void:
	if state != &"grid" or world == null or is_instance_valid(net_map_screen) or is_instance_valid(node_panel):
		return
	if (world as Grid).courier_active():
		grid_message.text = "No map travel while you carry a courier packet."
		return
	var g: Grid = world
	net_map_screen = NetMapScreen.new()
	net_map_screen.setup(g.map, g.discovered, g.persona.global_position)
	ui.add_child(net_map_screen)
	g.persona.input_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	net_map_screen.closed.connect(close_map)
	net_map_screen.travel_requested.connect(func(nid):
		close_map()
		if g.travel_to(nid):
			_route_flash("ROUTED // %s" % g.map.node(nid).label))


func close_map() -> void:
	if is_instance_valid(net_map_screen):
		net_map_screen.queue_free()
	net_map_screen = null
	if _in_city():
		world.persona.input_enabled = true
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## A quick white-out with the destination, as you arrive.
func _route_flash(text: String) -> void:
	var flash := ColorRect.new()
	flash.color = Color(0.7, 0.95, 1.0, 0.85)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var l := ThemeUtil.label(text, 34, ThemeUtil.CYAN, true)
	l.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	l.position -= Vector2(260, 20)
	flash.add_child(l)
	ui.add_child(flash)
	var tw := flash.create_tween()
	tw.tween_property(flash, "color:a", 0.0, 0.5)
	tw.tween_property(l, "modulate:a", 0.0, 1.2)
	tw.tween_callback(flash.queue_free)


## Starts a run: your taken job, or `p_job` (a free run at another gate).
func start_run(p_job: JobDef = null) -> void:
	_clear()
	var decker_line := ""
	state = &"run"
	run_job = p_job if p_job else current_job
	if career:
		run = RunState.new(run_job, career.decker, career.deck, Dice.new())
		run.persona.filled = career.persona_damage
		run.body.filled = career.body_damage
		run.bonus_dice = career.bonus_dice(run_job.host.id)
		run.analyzed = career.has_intel(run_job.host.id)
		if career.hardcore and career.slot >= 0:
			# Quitting mid-run can't dodge a flatline: on load it counts as a dumpshock.
			career.flags["in_run"] = true
			SaveGame.save(career, career.slot)
		if career.host_on_alert(run_job.host.id):
			run.tally.value = Career.ALERT_START_TALLY   # still twitchy after your last heist
		run.tally.value = maxi(run.tally.value, Intel.start_tally(career, run_job.host.id))   # they hate you
		run.dirt = Intel.host_dirt(career, run_job.host, run_job)
		decker_line = SecurityDeckers.add_to(run, career)
		if Relics.has(career, "old_root"):
			run.trace_shield = Relics.TRACE_SHIELD
	hud_pay_line = ""
	if career and run_job:
		if run_job.complication_id == &"rival":
			run.tally.value = maxi(run.tally.value, CareerRules.RIVAL_START_TALLY)
		if run_job.ruin:
			hud_pay_line = "A ruin: paydata in every room, old secrets, and %s in the vault" % run_job.file_label
		elif run_job.free:
			hud_pay_line = "No client: grab paydata in the side rooms"
		elif run_job.heist:
			hud_pay_line = "Your heist: sell it to %s" % (run_job.buyer if run_job.buyer != "" else "the fence")
		else:
			hud_pay_line = "Pays %d Credits (%d clean)" % [CareerRules.job_pay(run_job, false), CareerRules.job_pay(run_job, true)]
		if run_job.complication != "":
			hud_pay_line += "\n" + run_job.complication
		if decker_line != "":
			hud_pay_line += "\n" + decker_line
	else:
		run = RunState.new(job, decker, deck, Dice.new())
	var hs: HostScene = preload("res://scenes/host/host_scene.tscn").instantiate()
	world = hs
	add_child(hs)
	hs.setup(run)
	hs.persona.apply_look(_worn_look(), career.deck if career else deck)
	flood = FloodLayer.new()
	add_child(flood)
	flood.setup(run)
	hud = Hud.new()
	ui.add_child(hud)
	hud.setup(run)
	hud.set_persona(hs.persona)
	if hud_pay_line != "":
		hud.objective_label.text += "\n" + hud_pay_line
	hs.move_refused.connect(func(_id): hud.show_message("The way is sealed. Finish what you're doing, or log on first."))
	dice_log = DiceLog.new()
	ui.add_child(dice_log)
	run.dice_log.connect(dice_log.add_line)
	ops_menu = OpsMenu.new()
	ui.add_child(ops_menu)
	ops_menu.setup(run)
	encounter_panel = EncounterPanel.new()
	ui.add_child(encounter_panel)
	encounter_panel.setup(run, hs.persona)
	# The freeze: drain the colour and frame the fight; the battle director
	# stages every action (camera, impact, effects, sound, cut-ins).
	director = BattleDirector.new()
	director.name = "BattleDirector"
	add_child(director)
	director.setup(hs, retro, ui)
	run.encounter_started.connect(func(enc: Encounter):
		retro.set_freeze(0.85)
		hs.begin_freeze(enc.ic)
		director.begin(enc))
	run.encounter_ended.connect(func(_o):
		director.end()
		retro.set_freeze(0.0)
		hs.end_freeze())
	run.operation_started.connect(director.on_operation)
	hs.persona.program_used.connect(director.on_program)
	_build_pause_menu()
	# Main runs while paused (for Esc); the world and run UI must not.
	for n in [hs, flood, hud, dice_log, ops_menu, encounter_panel]:
		n.process_mode = Node.PROCESS_MODE_PAUSABLE
	run.run_ended.connect(func(o, f): show_result(o, f))
	run.operation_finished.connect(func(r: OpResult):
		if r.op == &"locate" and r.success and run.job.file_node != run.host.vault_node():
			hud.show_message("Located: the file is in %s." % run.host.node_def(run.job.file_node).get("label", run.job.file_node))
		elif r.op == &"paydata" and r.success:
			hud.show_message("Paydata grabbed (%d units so far)." % run.paydata_units)
		elif r.op == &"dig" and r.success:
			var f := Lore.fact(run.dug[-1])
			hud.show_message("Dirt (%s): %s" % [Intel.TIER_NAMES[f.tier], f.text]))
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	hud.show_message("Press E and log on.")


func show_result(outcome: StringName, has_file: bool) -> void:
	var tally := run.tally.value if run else 0
	var persona_dmg := run.persona.filled if run else 0
	var body_dmg := run.body.filled if run else 0
	var the_job := run_job if career else job
	last_payout = null
	if career and run:
		last_payout = Payout.apply(career, run_job, run, outcome)
		if run_job == current_job:
			current_job = null
		if career.hardcore:
			if outcome == &"flatlined":
				SaveGame.delete(career.slot)
			else:
				SaveGame.save(career, maxi(career.slot, 0))
	_clear()
	state = &"result"
	var titles := {&"success": "Success", &"failed": "Job failed", &"dumpshocked": "Dumpshocked", &"flatlined": "Flatlined"}
	var lines := {
		&"success": ("You got out clean." if the_job and the_job.free else "You got out with the %s." % (the_job.file_label if the_job else "data")),
		&"failed": "You got out, but without the file.",
		&"dumpshocked": "Thrown out of the DeepNet. Your head is ringing and the file is gone.",
		&"flatlined": "The IC found your body through the wire. This career is over.",
	}
	var box := _menu_screen(titles.get(outcome, String(outcome)), lines.get(outcome, ""))
	var outcome_label: Label = box.get_child(0)
	outcome_label.name = "Outcome"
	box.add_child(ThemeUtil.label("Security tally %d · persona damage %d · body damage %d" % [tally, persona_dmg, body_dmg], 14, ThemeUtil.DIM))
	if last_payout:
		var pay := ThemeUtil.label("\n".join(last_payout.lines), 16, ThemeUtil.GOLD)
		pay.name = "Payout"
		pay.autowrap_mode = TextServer.AUTOWRAP_WORD
		box.add_child(pay)
	if career and outcome == &"flatlined":
		var over := "Hardcore: this career is over." if career.hardcore else "Load your last save to carry on."
		box.add_child(ThemeUtil.label(over, 16, Color(1.0, 0.45, 0.4)))
		career = null
		box.add_child(ThemeUtil.button("Back to title", show_title))
	elif career:
		var back := ThemeUtil.button("Back to the DeepNet", enter_deepnet)
		back.name = "BackToNet"
		box.add_child(back)
		box.add_child(ThemeUtil.button("Back to title (unsaved progress is lost)", show_title))
	else:
		box.add_child(ThemeUtil.button("Back to title", show_title))


func result_title() -> String:
	if state != &"result" or screen == null:
		return ""
	var l := screen.find_child("Outcome", true, false) as Label
	return l.text if l else ""


# --- run controls ----------------------------------------------------------

func _build_pause_menu() -> void:
	pause_menu = PanelContainer.new()
	pause_menu.theme = ThemeUtil.theme()
	ThemeUtil.place(pause_menu, Control.PRESET_CENTER, Vector2(-170, -180))
	pause_menu.process_mode = Node.PROCESS_MODE_ALWAYS
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	pause_menu.add_child(box)
	box.add_child(ThemeUtil.label("Paused", 22, ThemeUtil.INK, true))
	box.add_child(ThemeUtil.button("Resume", func(): set_paused(false)))
	box.add_child(SettingsPanel.new())
	box.add_child(ThemeUtil.button("Abandon run (jack out)", func(): set_paused(false); if run: run.jack_out()))
	pause_menu.visible = false
	ui.add_child(pause_menu)


func set_paused(on: bool) -> void:
	if run == null:
		return
	run.paused = on
	get_tree().paused = on
	if pause_menu:
		pause_menu.visible = on
	if on:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif not (ops_menu and ops_menu.visible) and run.encounter == null:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and state == &"run" and run and not run.ended:
		set_paused(true)


var _story_wait := 0.0


## Story scenes that find you in the city: Benali waits until you've been
## back in the Dead Zone for a couple of seconds with nothing else open.
func _tick_story(delta: float) -> void:
	if state != &"grid" or career == null or not (world is Grid) or is_instance_valid(node_panel):
		_story_wait = 0.0
		return
	var g: Grid = world
	if not SaintStory.benali_due(career) or g.current_district != &"deadzone" or not g.persona.input_enabled:
		_story_wait = 0.0
		return
	_story_wait += delta
	if _story_wait >= 2.0:
		_story_wait = 0.0
		var p := StoryPanel.new()
		p.setup("Agent Benali", career)
		_show_node_panel(p)


func _process(delta: float) -> void:
	_tick_story(delta)
	_drift_title_camera(delta)
	if run and not get_tree().paused:
		run.tick(delta)


func _unhandled_input(event: InputEvent) -> void:
	if state != &"run" or run == null:
		if state == &"grid" and event.is_action_pressed("map"):
			open_map()
		elif (state == &"grid" or state == &"interior") and event.is_action_pressed("menu"):
			toggle_grid_menu()
		return
	if event.is_action_pressed("menu"):
		if ops_menu.visible:
			ops_menu.close()
		else:
			set_paused(not run.paused)
	elif get_tree().paused or run.encounter != null:
		return
	elif event.is_action_pressed("interact") and not ops_menu.visible:
		ops_menu.open()
	elif event.is_action_pressed("analyze") and run.available_operations().has(&"analyze"):
		run.start_operation(&"analyze", 0)
	elif event.is_action_pressed("jack_out"):
		run.jack_out()
