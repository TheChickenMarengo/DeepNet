class_name HostTheme
extends RefCounted
## How a host looks and is laid out. Each theme (cathedral, clinic, junkyard)
## builds its own rooms from the host's node graph; layouts are data (room
## positions by kind), and a theme can offer several so repeat visits differ.

const THEMES := {
	&"cathedral": "res://scenes/host/themes/cathedral/cathedral_theme.gd",
	&"clinic": "res://scenes/host/themes/clinic/clinic_theme.gd",
	&"junkyard": "res://scenes/host/themes/junkyard/junkyard_theme.gd",
}

var layout := 0


static func for_host(host: HostDef, p_layout := 0) -> HostTheme:
	var path: String = THEMES.get(host.theme, THEMES[&"cathedral"])
	var t: HostTheme = load(path).new()
	t.layout = p_layout % maxi(t.layouts().size(), 1)
	return t


## Room positions by kind, one dictionary per layout.
func layouts() -> Array:
	return [{}]


func sizes() -> Dictionary:
	return {}


func environment() -> Environment:
	return Environment.new()


func room_pos(kind: StringName, index: int) -> Vector3:
	var l: Dictionary = layouts()[layout]
	return l.get(kind, Vector3(60 + index * 30, 0, -30))


func room_size(kind: StringName) -> Vector3:
	return sizes().get(kind, Vector3(18, 14, 18))


func build_room(_kind: StringName, _label: String) -> Node3D:
	return Node3D.new()


func build_passage(a_center: Vector3, a_size: Vector3, b_center: Vector3, b_size: Vector3) -> Node3D:
	return CathedralKit.build_passage(a_center, a_size, b_center, b_size)


func build_data_store() -> Node3D:
	return CathedralKit.build_data_store()


## How far from a room's centre to its edge, heading along flat `dir`.
static func edge_distance(dir: Vector3, size: Vector3) -> float:
	var tx := size.x * 0.5 / absf(dir.x) if absf(dir.x) > 0.001 else INF
	var tz := size.z * 0.5 / absf(dir.z) if absf(dir.z) > 0.001 else INF
	return minf(tx, tz)


## A walkable deck from room edge to room edge (flush at the higher end, sunk
## a little at the lower end). Returns the deck body, already rotated; its
## local −z…+z runs along the passage, x across it.
static func passage_deck(root: Node3D, a_center: Vector3, a_size: Vector3, b_center: Vector3, b_size: Vector3,
		width: float, mat: Material) -> StaticBody3D:
	var flat := Vector3(b_center.x - a_center.x, 0, b_center.z - a_center.z)
	var dir := flat.normalized()
	var start := a_center + dir * edge_distance(dir, a_size)
	var end := b_center - dir * edge_distance(dir, b_size)
	var along := (end - start).normalized()
	if start.y <= end.y:
		start -= along * 0.6
	if end.y <= start.y:
		end += along * 0.6
	var span := end - start
	var length := span.length()
	var yaw := atan2(dir.x, dir.z)
	var pitch := -asin(clampf(span.y / maxf(length, 0.01), -1.0, 1.0))
	var mid := (start + end) * 0.5 - Vector3(0, 0.25, 0)
	var b := CathedralKit.solid(root, Vector3(width, 0.5, length), mid, mat)
	b.rotation = Vector3(pitch, yaw, 0)
	b.set_meta("length", length)
	return b


static func glow(c: Color, e: float) -> StandardMaterial3D:
	return CathedralKit._glow(c, e)


static func matte(c: Color, rough := 0.7, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


static func label3d(root: Node3D, text: String, pos: Vector3, color: Color) -> Label3D:
	var title := Label3D.new()
	title.text = text
	title.font_size = 96
	title.pixel_size = 0.02
	title.shaded = false
	title.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	title.modulate = color
	title.position = pos
	root.add_child(title)
	return title
