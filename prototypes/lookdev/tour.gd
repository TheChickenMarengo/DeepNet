extends SceneTree
## Look-test video: run with --write-movie and --fixed-fps 30.
## Shot 1: the two persona styles animating. Shot 2: flying through the grid city.
## Shot 3: walking the data cathedral under a Watcher.

const FONT := preload("res://assets/fonts/chakra-petch-latin-700-normal.woff2")
const RETRO := preload("res://prototypes/lookdev/retro_screen.gdshader")

var t := 0.0
var world: Node3D
var cam: Camera3D
var caption: Label
var sub: Label
var shot := 0
var ghost: Node3D
var punk: Node3D
var hero: Node3D
var fired := {}


func _initialize() -> void:
	var cap_layer := CanvasLayer.new()
	cap_layer.layer = 1
	get_root().add_child(cap_layer)
	caption = Label.new()
	caption.add_theme_font_override("font", FONT)
	caption.add_theme_font_size_override("font_size", 34)
	caption.add_theme_color_override("font_color", Color(1.0, 0.85, 0.5))
	caption.position = Vector2(70, 40)
	cap_layer.add_child(caption)
	sub = Label.new()
	sub.add_theme_font_override("font", FONT)
	sub.add_theme_font_size_override("font_size", 20)
	sub.add_theme_color_override("font_color", Color(0.6, 0.95, 1.0))
	sub.position = Vector2(72, 86)
	cap_layer.add_child(sub)
	var fx_layer := CanvasLayer.new()
	fx_layer.layer = 2
	get_root().add_child(fx_layer)
	var r := ColorRect.new()
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var sm := ShaderMaterial.new()
	sm.shader = RETRO
	r.material = sm
	fx_layer.add_child(r)
	_shot_studio()


func _once(key: String) -> bool:
	if fired.has(key):
		return false
	fired[key] = true
	return true


func _new_world() -> void:
	if world:
		world.queue_free()
	world = Node3D.new()
	get_root().add_child(world)
	cam = Camera3D.new()
	cam.fov = 55
	cam.far = 4000
	world.add_child(cam)
	cam.make_current()


# --- shot 1: studio -------------------------------------------------------------

func _shot_studio() -> void:
	shot = 1
	_new_world()
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.015, 0.012, 0.03)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.35, 0.3, 0.45)
	e.ambient_light_energy = 0.5
	e.glow_enabled = true
	e.glow_intensity = 0.8
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = e
	world.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35, 30, 0)
	key.light_color = Color(1.0, 0.7, 0.45)
	key.light_energy = 0.8
	world.add_child(key)
	var rim := OmniLight3D.new()
	rim.position = Vector3(0, 2.5, -2.5)
	rim.light_color = Color(0.3, 0.8, 1.0)
	rim.light_energy = 3.0
	rim.omni_range = 8
	world.add_child(rim)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(30, 30)
	fl.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.03, 0.03, 0.045)
	fm.roughness = 0.12
	fm.metallic = 0.6
	fl.material_override = fm
	world.add_child(fl)
	var rim2 := OmniLight3D.new()
	rim2.position = Vector3(-2.5, 2.2, -1.5)
	rim2.light_color = Color(1.0, 0.3, 0.7)
	rim2.light_energy = 2.5
	rim2.omni_range = 7
	world.add_child(rim2)
	ghost = LookdevKits.make(&"ghost")
	ghost.position = Vector3(-0.85, 0, 0)
	world.add_child(ghost)
	punk = LookdevKits.make(&"punk", Color(0.36, 1.0, 0.45), Color(1.0, 0.18, 0.35))
	punk.position = Vector3(0.85, 0, 0)
	world.add_child(punk)
	LookdevKits.play(ghost, "Idle_Loop", 0.0)
	LookdevKits.play(punk, "Idle_Loop", 0.0)
	caption.text = "STREET GHOST  ·  VECTOR PUNK"
	sub.text = "Real animated bodies: idle, cast, strike, roll, take a hit"


func _studio(lt: float) -> void:
	var a := 0.5 + lt * 0.12
	cam.look_at_from_position(Vector3(sin(a) * 3.3, 1.35, cos(a) * 3.3), Vector3(0, 0.95, 0))
	if lt > 2.5 and _once("s1"):
		LookdevKits.play(ghost, "Spell_Simple_Shoot")
		LookdevKits.play(punk, "Punch_Cross")
	if lt > 4.6 and _once("s2"):
		LookdevKits.play(ghost, "Roll")
		LookdevKits.play(punk, "Roll")
	if lt > 6.4 and _once("s3"):
		LookdevKits.play(ghost, "Idle_Loop")
		LookdevKits.play(punk, "Spell_Simple_Shoot")
	if lt > 8.2 and _once("s4"):
		LookdevKits.play(ghost, "Hit_Chest")
		LookdevKits.play(punk, "Idle_Loop")
	if lt > 9.2 and _once("s5"):
		LookdevKits.play(ghost, "Idle_Loop")


# --- shot 2: the grid city ---------------------------------------------------------

func _shot_city() -> void:
	shot = 2
	_new_world()
	world.add_child(LookdevCity.new())
	hero = LookdevKits.make(&"ghost")
	world.add_child(hero)
	(hero.get_node("Fill") as OmniLight3D).light_energy = 3.5
	LookdevKits.play(hero, "Swim_Fwd_Loop", 0.0, 1.2)
	caption.text = "THE GRID"
	sub.text = "A smog-lit city of corporate hosts. Kessler-Mori's gold ziggurat ahead"


func _city(lt: float) -> void:
	if lt < 10.0:
		var z := 40.0 - lt * 22.0
		var x := sin(lt * 0.6) * 6.0
		var y := 34.0 + sin(lt * 0.45) * 4.0
		hero.position = Vector3(x, y, z)
		var vx := cos(lt * 0.6) * 3.6
		hero.rotation = Vector3(0, PI, -vx * 0.08)
		var target := hero.position + Vector3(0, 0.6, 0)
		var campos := hero.position + Vector3(0.9 - vx * 0.15, 1.3, 3.4)
		cam.look_at_from_position(campos, target + Vector3(0, 0.6, -30))
	else:
		var k := lt - 10.0
		cam.look_at_from_position(Vector3(-160 + k * 14.0, 120, 120), Vector3(0, 50, -380))


# --- shot 3: the data cathedral ---------------------------------------------------------

func _shot_nave() -> void:
	shot = 3
	_new_world()
	world.add_child(LookdevNave.new())
	hero = LookdevKits.make(&"punk", Color(0.36, 1.0, 0.45), Color(1.0, 0.18, 0.35))
	hero.rotation_degrees.y = 180
	world.add_child(hero)
	LookdevKits.play(hero, "Jog_Fwd_Loop", 0.0)
	caption.text = "INSIDE A HOST"
	sub.text = "Kessler-Mori's data cathedral. A Watcher sweeps the nave"


func _nave(lt: float) -> void:
	var walk_end := 7.0
	var z := -4.0 - minf(lt, walk_end) * 3.0
	hero.position = Vector3(0, 0, z)
	if lt < walk_end:
		cam.look_at_from_position(Vector3(-2.0, 2.1, z + 4.2), Vector3(0.4, 4.0, z - 20))
	else:
		if _once("n1"):
			hero.rotation_degrees.y = 165
			LookdevKits.play(hero, "Spell_Simple_Shoot")
		if lt > walk_end + 2.0 and _once("n2"):
			LookdevKits.play(hero, "Idle_Loop")
		var k := lt - walk_end
		cam.look_at_from_position(Vector3(-4.5 + k * 0.15, 1.3, z + 3.5), Vector3(1.4, 5.0, z - 7.0))


func _process(delta: float) -> bool:
	t += delta
	if shot == 1:
		_studio(t)
		if t > 11.0:
			_shot_city()
	elif shot == 2:
		_city(t - 11.0)
		if t > 26.0:
			_shot_nave()
	elif shot == 3:
		_nave(t - 26.0)
		if t > 39.0:
			quit()
	return false
