class_name Home
extends RefCounted
## Your server as a home you build up: bigger server tiers (a bigger room and
## more storage), furniture and decorations, a colour theme, and a pet daemon
## that follows you around the city. Kept in career.flags:
## home_tier (0..2), home_items [id], home_theme (id), pet (id or "").

const TIERS := [
	{"name": "Starter rack", "size": Vector3(20, 7, 18), "space": 0, "price": 0,
		"text": "One shared rack in a Tangle hosting block. It's a start."},
	{"name": "Shared blade", "size": Vector3(26, 8, 22), "space": 10, "price": 3000,
		"text": "Your own blade server: a bigger room and 10 more storage slots."},
	{"name": "Private cluster", "size": Vector3(34, 10, 28), "space": 25, "price": 9000,
		"text": "A private cluster: a loft-sized room and 25 more storage slots. Runners will talk."},
]
const THEMES := {
	"ember": {"name": "Ember", "colour": Color(1.0, 0.65, 0.3)},
	"neon": {"name": "Neon pink", "colour": Color(1.0, 0.3, 0.75)},
	"ice": {"name": "Ice", "colour": Color(0.45, 0.85, 1.0)},
	"toxic": {"name": "Toxic", "colour": Color(0.5, 1.0, 0.4)},
	"gold": {"name": "Gold-floor", "colour": Color(1.0, 0.84, 0.42)},
	"violet": {"name": "Violet", "colour": Color(0.7, 0.45, 1.0)},
}
## Furniture and decorations. `at` is where it goes, as fractions of the
## room (x, z from -0.5 to 0.5), so it fits every tier.
const ITEMS := {
	"neon_sofa": {"name": "Neon sofa set", "price": 300, "at": [0.25, 0.2], "text": "Two sofas and a glowing table."},
	"koi_tank": {"name": "Hologram koi tank", "price": 650, "at": [-0.3, 0.32], "text": "Data koi swim in a column of light."},
	"tree_grove": {"name": "Hologram grove", "price": 450, "at": [0.38, 0.38], "text": "Three neon hologram trees."},
	"news_wall": {"name": "Feed wall", "price": 500, "at": [-0.2, -0.49], "text": "A big screen showing your feed: news, prices, your own headlines."},
	"name_sign": {"name": "Your name in neon", "price": 350, "at": [0.0, 0.49], "text": "Your handle in lights over the door."},
	"arcade_cab": {"name": "ICEBREAKER cabinet", "price": 800, "at": [-0.15, -0.05], "text": "Your own arcade cabinet (it plays)."},
	"floor_glow": {"name": "Circuit rug", "price": 250, "at": [0.0, 0.05], "text": "A glowing circuit pattern on the floor."},
	"orb_lamps": {"name": "Floating orb lamps", "price": 200, "at": [0.0, 0.0], "text": "Lamps that drift slowly round the ceiling."},
	"stack_window": {"name": "High Stack window", "price": 1200, "at": [0.49, -0.2], "text": "A window with a view of the High Stack, gold against the void."},
}
const PETS := {
	"cat": {"name": "Daemon cat", "price": 700, "colour": Color(1.0, 0.55, 0.85)},
	"fox": {"name": "Daemon fox", "price": 700, "colour": Color(1.0, 0.6, 0.25)},
	"orb": {"name": "Daemon orb", "price": 500, "colour": Color(0.4, 0.95, 1.0)},
}


static func tier(c: Career) -> int:
	return clampi(int(c.flags.get("home_tier", 0)), 0, TIERS.size() - 1) if c else 0


static func extra_space(c: Career) -> int:
	return int(TIERS[tier(c)].space)


static func size(c: Career) -> Vector3:
	return TIERS[tier(c)].size


static func theme_colour(c: Career) -> Color:
	return THEMES.get(String(c.flags.get("home_theme", "ember")) if c else "ember", THEMES["ember"]).colour


static func owns(c: Career, item: String) -> bool:
	return c != null and (c.flags.get("home_items", []) as Array).has(item)


static func pet(c: Career) -> String:
	return String(c.flags.get("pet", "")) if c else ""


static func upgrade(c: Career) -> bool:
	var next := tier(c) + 1
	if next >= TIERS.size() or not c.spend(int(TIERS[next].price)):
		return false
	c.flags["home_tier"] = next
	return true


static func buy(c: Career, item: String) -> bool:
	if not ITEMS.has(item) or owns(c, item) or not c.spend(int(ITEMS[item].price)):
		return false
	var a: Array = c.flags.get("home_items", [])
	a.append(item)
	c.flags["home_items"] = a
	return true


static func set_theme(c: Career, theme: String) -> bool:
	if not THEMES.has(theme):
		return false
	c.flags["home_theme"] = theme
	return true


## Pets are bought once each; you can swap between the ones you own for free.
static func owns_pet(c: Career, id: String) -> bool:
	return c.has_item("pets", id)


static func get_pet(c: Career, id: String) -> bool:
	if not PETS.has(id):
		return false
	if not owns_pet(c, id):
		if not c.spend(int(PETS[id].price)):
			return false
		c.add_item("pets", id)
	c.flags["pet"] = id
	return true


static func dismiss_pet(c: Career) -> void:
	c.flags["pet"] = ""


## What's on your trophy wall: relics and the security deckers you've beaten.
static func trophies(c: Career) -> Array:
	var out := []
	for r in c.flags.get("relics", []):
		out.append("RELIC // %s" % Relics.ALL.get(r, {}).get("name", r))
	for p in c.flags.get("deckers_beaten", []):
		out.append("BADGE // %s" % String(Lore.person(p).get("name", p)).get_slice(" (", 0))
	for g in c.flags.get("trophies", []):
		out.append("SIGIL // %s" % NetMap.load_default().node(StringName(g)).get("label", g))
	return out
