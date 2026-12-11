class_name Graffiti
extends RefCounted
## Street art in the DeepNet: spray-painted tags (letters with outlines and
## drips) and "sprays", little pixel images people stick on walls, the way
## you'd spray a picture in an old shooter. All designs are original pixel
## art defined here. Quads, not decals, so they work in every renderer.

## 16x16 designs: each row a string; letters index the palette, "." is clear.
const DESIGNS := {
	"smiley": {"name": "Smiley", "pal": {"y": "#ffd23c", "k": "#101010"}, "rows": [
		"....yyyyyyyy....", "..yyyyyyyyyyyy..", ".yyyyyyyyyyyyyy.", ".yyyykkyyykkyyy.", "yyyyykkyyykkyyyy", "yyyyykkyyykkyyyy",
		"yyyyyyyyyyyyyyyy", "yyyyyyyyyyyyyyyy", "yykyyyyyyyyyykyy", "yyykyyyyyyyykyyy", ".yyykkyyyykkyyy.", ".yyyyykkkkyyyyy.",
		"..yyyyyyyyyyyy..", "....yyyyyyyy....", "................", "................"]},
	"cat": {"name": "Pixel cat", "pal": {"w": "#f0f0f0", "k": "#101010", "p": "#ff7ab8"}, "rows": [
		".w..........w...", ".ww........ww...", ".www......www...", ".wwwwwwwwwwww...", "wwwwwwwwwwwwww..", "wwwkkwwwwkkwww..",
		"wwwkkwwwwkkwww..", "wwwwwwppwwwwww..", "wkwwwwwwwwwwkw..", "wwkkwwwwwwkkww..", ".wwwwwwwwwwww...", "..wwwwwwwwww....",
		"..ww......ww....", "................", "................", "................"]},
	"eye": {"name": "The Eye", "pal": {"c": "#4cf2ff", "w": "#e8ffff", "k": "#000000"}, "rows": [
		"................", "................", ".....cccccc.....", "...cc......cc...", "..c..wwwwww..c..", ".c..wwwkkwww..c.",
		"c..wwwkkkkwww..c", "c..wwkkkkkkww..c", "c..wwwkkkkwww..c", ".c..wwwkkwww..c.", "..c..wwwwww..c..", "...cc......cc...",
		".....cccccc.....", "................", "................", "................"]},
	"bolt": {"name": "Bolt", "pal": {"y": "#ffe14a", "o": "#ff8a2a"}, "rows": [
		"........yyyy....", ".......yyyo.....", "......yyyo......", ".....yyyo.......", "....yyyo........", "...yyyyyyyyy....",
		"........yyyo....", ".......yyyo.....", "......yyyo......", ".....yyyo.......", "....yyo.........", "...yo...........",
		"..y.............", "................", "................", "................"]},
	"heart": {"name": "Glitch heart", "pal": {"r": "#ff2d6e", "p": "#ff9ac0", "c": "#4cf2ff"}, "rows": [
		"................", "..rrr....rrr....", ".rrrrr..rrrrr...", "rrpprrrrrrrrrr..", "rrprrrrrrrrrrr..", "rrrrrrrrcrrrrr..",
		".rrrrrrrrrrrr...", "..rrrrcrrrrr....", "...rrrrrrrr.....", "....rrrrrr......", ".....rrrr.......", "......rr........",
		"................", "................", "................", "................"]},
	"ghost": {"name": "Ghost", "pal": {"g": "#b6ff6a", "k": "#0a1a0a"}, "rows": [
		".....gggggg.....", "...gggggggggg...", "..gggggggggggg..", ".gggkkggggkkggg.", ".gggkkggggkkggg.", ".gggggggggggggg.",
		".gggggggggggggg.", ".gggggkkkkggggg.", ".gggggggggggggg.", ".gggggggggggggg.", ".gggggggggggggg.", ".gg.ggg..ggg.gg.",
		".g...g....g...g.", "................", "................", "................"]},
	"404": {"name": "404", "pal": {"w": "#ffffff", "r": "#ff3040"}, "rows": [
		"................", "................", "w...w.www.w...w.", "w...w.w.w.w...w.", "w...w.w.w.w...w.", "wwwww.w.w.wwwww.",
		"....w.w.w.....w.", "....w.www.....w.", "................", "rrrrrrrrrrrrrrr.", "................", ".r.r.r.r.r.r.r..",
		"................", "................", "................", "................"]},
	"duck": {"name": "Rubber duck", "pal": {"y": "#ffd23c", "o": "#ff8a2a", "k": "#101010"}, "rows": [
		"................", ".....yyyy.......", "....yyyyyy......", "....yykyyy......", "....yyyyyyoo....", ".....yyyyooo....",
		"......yyy.......", "..yyyyyyyyyyy...", ".yyyyyyyyyyyyy..", ".yyyyyyyyyyyyy..", ".yyyyyyyyyyyyy..", "..yyyyyyyyyyy...",
		"....yyyyyyy.....", "................", "................", "................"]},
	"alien": {"name": "Invader", "pal": {"m": "#c25cff", "k": "#000000"}, "rows": [
		"................", "...m.......m....", "....m.....m.....", "...mmmmmmmmm....", "..mmkmmmmmkmm...", ".mmmmmmmmmmmmm..",
		".m.mmmmmmmmm.m..", ".m.m.......m.m..", "....mm...mm.....", "................", "................", "................",
		"................", "................", "................", "................"]},
	"crown": {"name": "Crown", "pal": {"g": "#ffc74d", "r": "#ff3040", "c": "#4cf2ff"}, "rows": [
		"................", "................", "g......g......g.", "gg....ggg....gg.", "ggg..ggggg..ggg.", "gggggggggggggggg",
		"ggrggggcggggrggg", "gggggggggggggggg", "gggggggggggggggg", "................", "................", "................",
		"................", "................", "................", "................"]},
}
const TAGS := ["MARY", "VOLTA", "N00DLE", "ROM", "RUSTJAW", "GH0STS", "NO CORPS", "FREE THE SAINT", "WAKE UP", "OLD NET LIVES",
	"404", "SPARKPLUG", "BOARD ROW", "MIRROR", "LOG OFF", "WHO OWNS THE ROAD?"]
const TAG_COLOURS := [Color(1.0, 0.25, 0.55), Color(0.3, 1.0, 0.6), Color(0.3, 0.85, 1.0), Color(1.0, 0.85, 0.2), Color(0.8, 0.4, 1.0), Color(1.0, 0.5, 0.2)]
const PLAYER_LIMIT := 15

static var _textures := {}


static func texture(design: String) -> ImageTexture:
	if _textures.has(design):
		return _textures[design]
	var d: Dictionary = DESIGNS.get(design, DESIGNS["smiley"])
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rows: Array = d.rows
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var ch := row[x]
			if ch != "." and d.pal.has(ch):
				img.set_pixel(x, y, Color(String(d.pal[ch])))
	var tex := ImageTexture.create_from_image(img)
	_textures[design] = tex
	return tex


## A spray on a wall: a pixel image facing along `normal`. Positions are local to `parent`.
static func spray(parent: Node3D, pos: Vector3, normal: Vector3, design: String, size := 2.0) -> MeshInstance3D:
	var q := MeshInstance3D.new()
	q.name = "Spray"
	var qm := QuadMesh.new()
	qm.size = Vector2(size, size)
	q.mesh = qm
	var m := StandardMaterial3D.new()
	m.albedo_texture = texture(design)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.emission_enabled = true
	m.emission_texture = m.albedo_texture
	m.emission_energy_multiplier = 0.8
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material_override = m
	parent.add_child(q)
	q.position = pos + normal.normalized() * 0.04
	_face(q, normal)
	q.add_to_group(&"sprays")
	return q


## A spray-painted tag: thick letters with a contrasting outline, a slight
## tilt and drips running down from the bottom.
static func tag(parent: Node3D, pos: Vector3, normal: Vector3, text: String, col: Color, size := 1.0) -> Node3D:
	var root := Node3D.new()
	root.name = "Tag"
	parent.add_child(root)
	root.position = pos + normal.normalized() * 0.05
	_face(root, normal)
	var l := Label3D.new()
	l.text = text
	l.font_size = int(140 * size)
	l.pixel_size = 0.012
	l.outline_size = int(28 * size)
	l.outline_modulate = col.darkened(0.7)
	l.modulate = col * 1.4
	l.shaded = false
	l.double_sided = true
	l.rotation.z = (float(absi(hash(text + str(pos))) % 20) - 10.0) * 0.012
	root.add_child(l)
	var drip := CityKit.emissive(col, 1.2)
	var n := mini(text.length(), 8)
	for k in n:
		if (absi(hash(text)) >> k) % 3 != 0:
			continue
		var len := 0.25 + float((absi(hash(text + str(k))) % 7)) * 0.12
		var x := (float(k) / maxf(n - 1, 1) - 0.5) * text.length() * 0.85 * size
		CityKit.prop(root, Vector3(0.05, len, 0.01), Vector3(x, -0.45 * size - len * 0.5, 0), drip)
	root.add_to_group(&"tags")
	return root


static func _face(n: Node3D, normal: Vector3) -> void:
	var nn := normal.normalized()
	var up := Vector3.UP if absf(nn.dot(Vector3.UP)) < 0.95 else Vector3.FORWARD
	n.basis = Basis.looking_at(-nn, up)


## Street art for a wall face (local to `parent`): picked by a hash so the
## district's layout dice don't change. `face` is the wall centre, `normal`
## points out of it, `width` how much wall there is.
static func dress_wall(parent: Node3D, face: Vector3, normal: Vector3, width: float, height: float, key: int, tags := 0.35, sprays := 0.2) -> void:
	var h := absi(key)
	var side := normal.cross(Vector3.UP).normalized()
	if (h % 100) / 100.0 < tags:
		var t: String = TAGS[(h >> 3) % TAGS.size()]
		var at := face + side * ((float((h >> 5) % 100) / 100.0 - 0.5) * width * 0.5)
		at.y = minf(minf(height * 0.25, 2.2) + 1.6, height - 0.9)
		if at.y < 0.8:
			return
		tag(parent, at, normal, t, TAG_COLOURS[(h >> 7) % TAG_COLOURS.size()], 0.8 + float((h >> 9) % 5) * 0.1)
	if ((h >> 11) % 100) / 100.0 < sprays:
		var keys := DESIGNS.keys()
		var sz := minf(1.4 + float((h >> 19) % 3) * 0.4, height * 0.8)
		var at2 := face + side * ((float((h >> 13) % 100) / 100.0 - 0.5) * width * 0.6)
		at2.y = minf(2.8 + float((h >> 15) % 3), height - sz * 0.6)
		spray(parent, at2, normal, keys[(h >> 17) % keys.size()], sz)


# --- the player's sprays (saved in the career) --------------------------------

static func player_design(c: Career) -> String:
	return String(c.flags.get("spray_design", "smiley"))


static func add_player_spray(c: Career, district: StringName, pos: Vector3, normal: Vector3) -> Dictionary:
	var a: Array = c.flags.get("sprays", [])
	var s := {"d": String(district), "p": [pos.x, pos.y, pos.z], "n": [normal.x, normal.y, normal.z], "design": player_design(c)}
	a.append(s)
	while a.size() > PLAYER_LIMIT:
		a.pop_front()
	c.flags["sprays"] = a
	return s


static func player_sprays(c: Career, district: StringName) -> Array:
	return (c.flags.get("sprays", []) as Array).filter(func(s): return s.d == String(district))
