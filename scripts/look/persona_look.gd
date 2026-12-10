class_name PersonaLook
extends Resource
## Everything the player picks for their persona's look. Plain data: no nodes,
## no randomness. PersonaBuilder turns it into a body.

const VERSION := 1
const SLOTS: Array[StringName] = [&"head", &"torso", &"arms", &"legs", &"back"]
const SURFACES: Array[StringName] = [&"neon", &"glass", &"wire", &"smoke", &"chrome"]
const PULSES: Array[StringName] = [&"steady", &"breathe", &"heartbeat", &"glitch"]
const MOTIONS: Array[StringName] = [&"smooth", &"twitchy", &"floaty"]
const TRAILS: Array[StringName] = [&"none", &"ribbon", &"particles", &"glyphs"]
const WINGS: Array[StringName] = [&"none", &"feather", &"blade", &"lattice"]
const HALOS: Array[StringName] = [&"none", &"ring", &"crown"]
const ORBITER_SHAPES: Array[StringName] = [&"cube", &"sphere", &"prism"]
const SIGIL_SHAPES: Array[StringName] = [&"none", &"ring", &"triangle", &"square", &"diamond", &"bar", &"dot"]
const SCALE_MIN := 0.6
const SCALE_MAX := 1.6
const HEIGHT_MIN := 0.8
const HEIGHT_MAX := 1.2
const GLOW_MAX := 4.0
const ORBITERS_MAX := 6

@export var version: int = VERSION
## Only &"humanoid" for now; kept so other body types can come later.
@export var archetype: StringName = &"humanoid"
@export var parts: Dictionary = {}       # slot -> part id
@export var scale: Dictionary = {}       # slot -> Vector3 (length, width, thickness)
@export var height: float = 1.0
@export var surfaces: Dictionary = {}    # slot -> surface id
@export var primary: Color = Color(0.25, 0.95, 1.0)
@export var accent: Color = Color(1.0, 0.8, 0.3)
@export var glow: Color = Color(0.5, 1.0, 1.0)
@export var glow_strength: float = 2.5
@export var pulse: StringName = &"steady"
## {wings, halo, orbiters (int), orbiter_shape, aura (bool)}
@export var extras: Dictionary = {}
@export var trail: StringName = &"particles"
## Three layers: {shape, rotation (degrees), color}
@export var sigil: Array[Dictionary] = []
@export var motion: StringName = &"smooth"
## Armour plates, Mask shimmer and hot flicker. The owner asked for a way to hide them.
@export var show_gear: bool = true


const DEFAULT_PARTS := {
	&"head": &"head_orb", &"torso": &"torso_core", &"arms": &"arms_line",
	&"legs": &"legs_wisp", &"back": &"back_none",
}


static func default_look() -> PersonaLook:
	var l := PersonaLook.new()
	l.parts = DEFAULT_PARTS.duplicate()
	for slot in SLOTS:
		l.scale[slot] = Vector3.ONE
		l.surfaces[slot] = &"neon"
	l.extras = {&"wings": &"none", &"halo": &"none", &"orbiters": 0, &"orbiter_shape": &"cube", &"aura": false}
	l.sigil = [
		{"shape": &"ring", "rotation": 0.0, "color": Color(1.0, 0.8, 0.3)},
		{"shape": &"diamond", "rotation": 0.0, "color": Color(0.25, 0.95, 1.0)},
		{"shape": &"none", "rotation": 0.0, "color": Color(1.0, 0.3, 0.6)},
	]
	return l


func copy() -> PersonaLook:
	return PersonaLook.from_dict(to_dict())


## A copy with every value inside its allowed range.
func clamped() -> PersonaLook:
	var c := copy()
	c.height = clampf(c.height, HEIGHT_MIN, HEIGHT_MAX)
	for slot in SLOTS:
		var part := PartCatalog.get_part(c.parts.get(slot, &""))
		if part == null or part.slot != slot:
			c.parts[slot] = DEFAULT_PARTS[slot]
	c.glow_strength = clampf(c.glow_strength, 0.0, GLOW_MAX)
	for slot in SLOTS:
		var s: Vector3 = c.scale.get(slot, Vector3.ONE)
		c.scale[slot] = s.clamp(Vector3.ONE * SCALE_MIN, Vector3.ONE * SCALE_MAX)
		if not SURFACES.has(c.surfaces.get(slot, &"")):
			c.surfaces[slot] = &"neon"
	c.pulse = _pick(c.pulse, PULSES)
	c.motion = _pick(c.motion, MOTIONS)
	c.trail = _pick(c.trail, TRAILS)
	c.extras[&"wings"] = _pick(c.extras.get(&"wings", &"none"), WINGS)
	c.extras[&"halo"] = _pick(c.extras.get(&"halo", &"none"), HALOS)
	c.extras[&"orbiter_shape"] = _pick(c.extras.get(&"orbiter_shape", &"cube"), ORBITER_SHAPES)
	c.extras[&"orbiters"] = clampi(int(c.extras.get(&"orbiters", 0)), 0, ORBITERS_MAX)
	for layer in c.sigil:
		layer["shape"] = _pick(layer.get("shape", &"none"), SIGIL_SHAPES)
		layer["rotation"] = fposmod(float(layer.get("rotation", 0.0)), 360.0)
	return c


static func _pick(v, allowed: Array[StringName]) -> StringName:
	return v if v is StringName and allowed.has(v) else allowed[0]


func to_dict() -> Dictionary:
	return {
		"version": version, "archetype": archetype, "parts": parts.duplicate(),
		"scale": scale.duplicate(), "height": height, "surfaces": surfaces.duplicate(),
		"primary": primary, "accent": accent, "glow": glow, "glow_strength": glow_strength,
		"pulse": pulse, "extras": extras.duplicate(), "trail": trail,
		"sigil": sigil.duplicate(true), "motion": motion, "show_gear": show_gear,
	}


## Builds a look from saved data. Missing keys keep their defaults; unknown
## keys and values of the wrong type are ignored, so old saves still load.
static func from_dict(d: Dictionary) -> PersonaLook:
	var l := default_look()
	l.archetype = _typed(d, "archetype", TYPE_STRING_NAME, l.archetype)
	l.height = _number(d, "height", l.height)
	l.glow_strength = _number(d, "glow_strength", l.glow_strength)
	l.primary = _typed(d, "primary", TYPE_COLOR, l.primary)
	l.accent = _typed(d, "accent", TYPE_COLOR, l.accent)
	l.glow = _typed(d, "glow", TYPE_COLOR, l.glow)
	l.pulse = _typed(d, "pulse", TYPE_STRING_NAME, l.pulse)
	l.trail = _typed(d, "trail", TYPE_STRING_NAME, l.trail)
	l.motion = _typed(d, "motion", TYPE_STRING_NAME, l.motion)
	l.show_gear = _typed(d, "show_gear", TYPE_BOOL, l.show_gear)
	var p: Dictionary = _typed(d, "parts", TYPE_DICTIONARY, {})
	var sc: Dictionary = _typed(d, "scale", TYPE_DICTIONARY, {})
	var su: Dictionary = _typed(d, "surfaces", TYPE_DICTIONARY, {})
	for slot in SLOTS:
		var key = _key(p, slot)
		if key != null and typeof(p[key]) == TYPE_STRING_NAME:
			l.parts[slot] = p[key]
		key = _key(sc, slot)
		if key != null and sc[key] is Vector3:
			l.scale[slot] = sc[key]
		key = _key(su, slot)
		if key != null and typeof(su[key]) == TYPE_STRING_NAME:
			l.surfaces[slot] = su[key]
	var ex: Dictionary = _typed(d, "extras", TYPE_DICTIONARY, {})
	for k in l.extras.keys():
		var key = _key(ex, k)
		if key != null and typeof(ex[key]) == typeof(l.extras[k]):
			l.extras[k] = ex[key]
	var sg = d.get("sigil")
	if sg is Array:
		for i in mini(sg.size(), l.sigil.size()):
			if sg[i] is Dictionary:
				for k in ["shape", "rotation", "color"]:
					if sg[i].has(k) and typeof(sg[i][k]) == typeof(l.sigil[i][k]):
						l.sigil[i][k] = sg[i][k]
	return l


## Accepts whole numbers too (a hand-edited "height: 1").
static func _number(d: Dictionary, key: String, fallback: float) -> float:
	if d.has(key) and (typeof(d[key]) == TYPE_FLOAT or typeof(d[key]) == TYPE_INT):
		return float(d[key])
	return fallback


static func _typed(d: Dictionary, key: String, type: int, fallback):
	return d[key] if d.has(key) and typeof(d[key]) == type else fallback


## Dictionaries from files may use String or StringName keys.
static func _key(d: Dictionary, k: StringName):
	if d.has(k):
		return k
	if d.has(String(k)):
		return String(k)
	return null
