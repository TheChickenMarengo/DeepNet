class_name PersonaLook
extends Resource
## Everything the player picks for their persona's look (v2): a style kit on
## the animated human body, that kit's options, and the shared choices
## (colours, glow, trail, sigil, motion, gear). Plain data; RigBuilder turns
## it into a body. Mostly cosmetic: it never changes the rules or speed.

const VERSION := 2
const KITS: Array[StringName] = [&"ghost", &"punk"]
const KIT_NAMES := {&"ghost": "Street ghost", &"punk": "Vector punk"}
const PULSES: Array[StringName] = [&"steady", &"breathe", &"heartbeat", &"glitch"]
const MOTIONS: Array[StringName] = [&"smooth", &"twitchy", &"floaty"]
const TRAILS: Array[StringName] = [&"none", &"ribbon", &"particles", &"glyphs"]
const SIGIL_SHAPES: Array[StringName] = [&"none", &"ring", &"triangle", &"square", &"diamond", &"bar", &"dot"]
const HEIGHT_MIN := 0.9
const HEIGHT_MAX := 1.1
const GLOW_MAX := 4.0

## Each kit's options: enums list their values (first = default), floats have a range.
const KIT_OPTIONS := {
	&"ghost": {
		&"coat": {type = "enum", values = [&"long", &"short", &"none"], label = "Coat"},
		&"visor": {type = "enum", values = [&"band", &"slit", &"none"], label = "Visor"},
		&"hood": {type = "bool", default = true, label = "Hood"},
		&"collar": {type = "bool", default = true, label = "High collar"},
		&"back": {type = "enum", values = [&"blade", &"deck", &"none"], label = "On your back"},
		&"circuit": {type = "enum", values = [&"grid", &"dense", &"sparse"], label = "Circuit lines"},
	},
	&"punk": {
		&"crest": {type = "enum", values = [&"mohawk", &"spikes", &"none"], label = "Crest"},
		&"crest_height": {type = "float", min = 0.6, max = 1.6, default = 1.0, label = "Crest height"},
		&"jacket": {type = "enum", values = [&"studded", &"vest", &"none"], label = "Jacket"},
		&"shoulder_spikes": {type = "bool", default = true, label = "Shoulder spikes"},
		&"edge_width": {type = "float", min = 0.5, max = 2.0, default = 1.0, label = "Edge glow width"},
		&"scan_bands": {type = "bool", default = true, label = "Scan bands"},
	},
}

@export var version: int = VERSION
## Only &"humanoid" for now; kept so other body types can come later.
@export var archetype: StringName = &"humanoid"
@export var kit: StringName = &"ghost"
@export var options: Dictionary = {}
@export var height: float = 1.0
@export var primary: Color = Color(0.25, 0.95, 1.0)
@export var accent: Color = Color(1.0, 0.3, 0.75)
@export var glow: Color = Color(0.5, 1.0, 1.0)
@export var glow_strength: float = 2.5
@export var pulse: StringName = &"steady"
@export var trail: StringName = &"particles"
## Three layers: {shape, rotation (degrees), color}. Worn as a back patch.
@export var sigil: Array[Dictionary] = []
@export var motion: StringName = &"smooth"
## Armour plating, the Mask shimmer and the hot flicker. Owner asked for a way to hide them.
@export var show_gear: bool = true


static func default_look() -> PersonaLook:
	var l := PersonaLook.new()
	l.options = default_options(&"ghost")
	l.sigil = [
		{"shape": &"ring", "rotation": 0.0, "color": Color(1.0, 0.8, 0.3)},
		{"shape": &"diamond", "rotation": 0.0, "color": Color(0.25, 0.95, 1.0)},
		{"shape": &"none", "rotation": 0.0, "color": Color(1.0, 0.3, 0.6)},
	]
	return l


static func default_options(k: StringName) -> Dictionary:
	var out := {}
	for name in KIT_OPTIONS[k]:
		var spec: Dictionary = KIT_OPTIONS[k][name]
		out[name] = spec.values[0] if spec.type == "enum" else spec.default
	return out


func copy() -> PersonaLook:
	return PersonaLook._from_dict_raw(to_dict())


## Avatar licences (lore: your persona shows your status). What each level
## lets your persona actually show in the DeepNet: [name, glow cap, trails, pulses].
const LICENCES := [
	["Street", 2.5, [&"none", &"ribbon", &"particles"], [&"steady", &"breathe"]],
	["Licensed", 3.2, [&"none", &"ribbon", &"particles", &"glyphs"], [&"steady", &"breathe", &"heartbeat"]],
	["Charter", GLOW_MAX, TRAILS, PULSES],
]


## The look as your licence lets it be worn: locked options fall back.
func licensed(level: int) -> PersonaLook:
	var l: Array = LICENCES[clampi(level, 0, LICENCES.size() - 1)]
	var c := copy()
	c.glow_strength = minf(c.glow_strength, float(l[1]))
	if not (l[2] as Array).has(c.trail):
		c.trail = &"particles"
	if not (l[3] as Array).has(c.pulse):
		c.pulse = &"breathe"
	return c


## A copy with every value inside its allowed range, and exactly the options of its kit.
func clamped() -> PersonaLook:
	var c := copy()
	c.kit = _pick(c.kit, KITS)
	var opts := default_options(c.kit)
	for name in opts:
		if not c.options.has(name):
			continue
		var spec: Dictionary = KIT_OPTIONS[c.kit][name]
		var v = c.options[name]
		match spec.type:
			"enum":
				if v is StringName and (spec.values as Array).has(v):
					opts[name] = v
			"bool":
				if v is bool:
					opts[name] = v
			"float":
				if v is float or v is int:
					opts[name] = clampf(float(v), spec.min, spec.max)
	c.options = opts
	c.height = clampf(c.height, HEIGHT_MIN, HEIGHT_MAX)
	c.glow_strength = clampf(c.glow_strength, 0.0, GLOW_MAX)
	c.pulse = _pick(c.pulse, PULSES)
	c.motion = _pick(c.motion, MOTIONS)
	c.trail = _pick(c.trail, TRAILS)
	for layer in c.sigil:
		layer["shape"] = _pick(layer.get("shape", &"none"), SIGIL_SHAPES)
		layer["rotation"] = fposmod(float(layer.get("rotation", 0.0)), 360.0)
	return c


static func _pick(v, allowed: Array[StringName]) -> StringName:
	return v if v is StringName and allowed.has(v) else allowed[0]


func to_dict() -> Dictionary:
	return {
		"version": version, "archetype": archetype, "kit": kit, "options": options.duplicate(),
		"height": height, "primary": primary, "accent": accent, "glow": glow,
		"glow_strength": glow_strength, "pulse": pulse, "trail": trail,
		"sigil": sigil.duplicate(true), "motion": motion, "show_gear": show_gear,
	}


## Builds a look from saved data, old or new. Missing keys keep defaults;
## unknown keys and wrong types are ignored. A v1 look (the old parts-based
## body) becomes a Street ghost and keeps its colours, sigil, trail, motion
## and gear switch.
static func from_dict(d: Dictionary) -> PersonaLook:
	return _from_dict_raw(d).clamped()


static func _from_dict_raw(d: Dictionary) -> PersonaLook:
	var l := default_look()
	l.archetype = _typed(d, "archetype", TYPE_STRING_NAME, l.archetype)
	var k: StringName = _typed(d, "kit", TYPE_STRING_NAME, &"ghost")
	l.kit = k if KITS.has(k) else &"ghost"
	l.options = default_options(l.kit)
	var o: Dictionary = _typed(d, "options", TYPE_DICTIONARY, {})
	for name in l.options:
		var key = _key(o, name)
		if key != null:
			l.options[name] = o[key]
	l.height = _number(d, "height", l.height)
	l.glow_strength = _number(d, "glow_strength", l.glow_strength)
	l.primary = _typed(d, "primary", TYPE_COLOR, l.primary)
	l.accent = _typed(d, "accent", TYPE_COLOR, l.accent)
	l.glow = _typed(d, "glow", TYPE_COLOR, l.glow)
	l.pulse = _typed(d, "pulse", TYPE_STRING_NAME, l.pulse)
	l.trail = _typed(d, "trail", TYPE_STRING_NAME, l.trail)
	l.motion = _typed(d, "motion", TYPE_STRING_NAME, l.motion)
	l.show_gear = _typed(d, "show_gear", TYPE_BOOL, l.show_gear)
	var sg = d.get("sigil")
	if sg is Array:
		for i in mini(sg.size(), l.sigil.size()):
			if sg[i] is Dictionary:
				for key in ["shape", "rotation", "color"]:
					if sg[i].has(key) and typeof(sg[i][key]) == typeof(l.sigil[i][key]):
						l.sigil[i][key] = sg[i][key]
	l.version = VERSION
	return l


static func _number(d: Dictionary, key: String, fallback: float) -> float:
	if d.has(key) and (typeof(d[key]) == TYPE_FLOAT or typeof(d[key]) == TYPE_INT):
		return float(d[key])
	return fallback


static func _typed(d: Dictionary, key: String, type: int, fallback):
	return d[key] if d.has(key) and typeof(d[key]) == type else fallback


static func _key(d: Dictionary, k: StringName):
	if d.has(k):
		return k
	if d.has(String(k)):
		return String(k)
	return null
