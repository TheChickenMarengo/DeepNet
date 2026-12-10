extends SceneTree
## Writes the persona part catalogue to data/parts/catalog.tres.
## Run: godot --headless -s tools/build_parts.gd
## Coordinates are metres from the slot's anchor; the persona faces -Z.
## Arms and legs describe the right side; mirrored parts are copied to the left.

func _init() -> void:
	var parts: Array[PartDef] = []
	# --- heads (anchor at the neck top) ---------------------------------
	parts.append(_part(&"head_orb", "Orb", &"head", false, [
		_p(&"sphere", Vector3(0.5, 0.5, 0.5)),
	]))
	parts.append(_part(&"head_visor", "Visor", &"head", false, [
		_p(&"sphere", Vector3(0.44, 0.5, 0.46)),
		_p(&"box", Vector3(0.42, 0.1, 0.12), Vector3(0, 0.03, -0.19), Vector3.ZERO, &"glow"),
	]))
	parts.append(_part(&"head_helm", "Crested helm", &"head", false, [
		_p(&"box", Vector3(0.42, 0.46, 0.44)),
		_p(&"box", Vector3(0.06, 0.16, 0.42), Vector3(0, 0.29, 0), Vector3.ZERO, &"accent"),
		_p(&"box", Vector3(0.32, 0.05, 0.05), Vector3(0, 0.04, -0.23), Vector3.ZERO, &"glow"),
	]))
	parts.append(_part(&"head_mask", "Mask", &"head", false, [
		_p(&"capsule", Vector3(0.4, 0.55, 0.4)),
		_p(&"prism", Vector3(0.34, 0.22, 0.08), Vector3(0, -0.06, -0.19), Vector3(0, 0, 180), &"accent"),
		_p(&"sphere", Vector3(0.07, 0.05, 0.05), Vector3(0.09, 0.07, -0.19), Vector3.ZERO, &"glow"),
		_p(&"sphere", Vector3(0.07, 0.05, 0.05), Vector3(-0.09, 0.07, -0.19), Vector3.ZERO, &"glow"),
	]))
	parts.append(_part(&"head_horned", "Horned", &"head", false, [
		_p(&"sphere", Vector3(0.45, 0.48, 0.45)),
		_p(&"cone", Vector3(0.08, 0.32, 0.08), Vector3(0.15, 0.29, 0), Vector3(0, 0, -22), &"accent"),
		_p(&"cone", Vector3(0.08, 0.32, 0.08), Vector3(-0.15, 0.29, 0), Vector3(0, 0, 22), &"accent"),
		_p(&"box", Vector3(0.34, 0.06, 0.08), Vector3(0, 0.03, -0.19), Vector3.ZERO, &"glow"),
	]))
	parts.append(_part(&"head_cyclops", "Cyclops", &"head", false, [
		_p(&"sphere", Vector3(0.48, 0.48, 0.48)),
		_p(&"sphere", Vector3(0.16, 0.16, 0.1), Vector3(0, 0.02, -0.2), Vector3.ZERO, &"glow"),
		_p(&"torus", Vector3(0.28, 0.1, 0.28), Vector3(0, 0.02, -0.19), Vector3(90, 0, 0), &"accent"),
	]))
	# --- torsos (anchor at the chest centre) -----------------------------
	parts.append(_part(&"torso_core", "Core", &"torso", false, [
		_p(&"capsule", Vector3(0.55, 1.2, 0.35)),
		_p(&"sphere", Vector3(0.14, 0.14, 0.1), Vector3(0, 0.15, -0.16), Vector3.ZERO, &"glow"),
	]))
	parts.append(_part(&"torso_plated", "Plated", &"torso", false, [
		_p(&"box", Vector3(0.6, 0.8, 0.34)),
		_p(&"box", Vector3(0.66, 0.16, 0.38), Vector3(0, 0.33, 0), Vector3.ZERO, &"accent"),
		_p(&"box", Vector3(0.2, 0.2, 0.05), Vector3(0, 0.1, -0.18), Vector3.ZERO, &"glow"),
	]))
	parts.append(_part(&"torso_slim", "Slim", &"torso", false, [
		_p(&"capsule", Vector3(0.4, 1.1, 0.28)),
		_p(&"cylinder", Vector3(0.44, 0.06, 0.32), Vector3(0, -0.25, 0), Vector3.ZERO, &"accent"),
	]))
	parts.append(_part(&"torso_robe", "Robe", &"torso", false, [
		_p(&"cone", Vector3(0.78, 1.3, 0.56), Vector3(0, -0.12, 0)),
		_p(&"sphere", Vector3(0.44, 0.44, 0.34), Vector3(0, 0.34, 0)),
		_p(&"box", Vector3(0.5, 0.1, 0.3), Vector3(0, 0.55, 0), Vector3.ZERO, &"accent"),
	]))
	parts.append(_part(&"torso_frame", "Frame", &"torso", false, [
		_p(&"box", Vector3(0.5, 0.8, 0.3)),
		_p(&"cylinder", Vector3(0.06, 0.95, 0.06), Vector3(0, 0, 0.17), Vector3.ZERO, &"glow"),
		_p(&"torus", Vector3(0.62, 0.12, 0.42), Vector3(0, -0.3, 0), Vector3.ZERO, &"accent"),
	]))
	# --- arms (right arm; anchor at the shoulder) ------------------------
	parts.append(_part(&"arms_line", "Line", &"arms", true, [
		_p(&"capsule", Vector3(0.14, 0.9, 0.14), Vector3(0, -0.05, 0)),
	]))
	parts.append(_part(&"arms_heavy", "Gauntlets", &"arms", true, [
		_p(&"capsule", Vector3(0.2, 0.6, 0.2), Vector3(0.02, 0.08, 0)),
		_p(&"box", Vector3(0.24, 0.3, 0.24), Vector3(0.03, -0.35, 0), Vector3.ZERO, &"accent"),
	]))
	parts.append(_part(&"arms_blade", "Blades", &"arms", true, [
		_p(&"capsule", Vector3(0.12, 0.7, 0.12), Vector3(0, 0.02, 0)),
		_p(&"prism", Vector3(0.06, 0.7, 0.14), Vector3(0.05, -0.55, 0), Vector3(0, 0, 180), &"glow"),
	]))
	parts.append(_part(&"arms_ring", "Ringed", &"arms", true, [
		_p(&"capsule", Vector3(0.13, 0.85, 0.13), Vector3(0, -0.04, 0)),
		_p(&"torus", Vector3(0.22, 0.1, 0.22), Vector3(0, -0.2, 0), Vector3.ZERO, &"accent"),
		_p(&"sphere", Vector3(0.16, 0.16, 0.16), Vector3(0, -0.5, 0), Vector3.ZERO, &"glow"),
	]))
	parts.append(_part(&"arms_pauldron", "Pauldrons", &"arms", true, [
		_p(&"sphere", Vector3(0.28, 0.22, 0.28), Vector3(0, 0.12, 0), Vector3.ZERO, &"accent"),
		_p(&"capsule", Vector3(0.14, 0.8, 0.14), Vector3(0, -0.12, 0)),
	]))
	# --- legs (right leg; anchor at the hip) -----------------------------
	parts.append(_part(&"legs_wisp", "Wisp", &"legs", false, [
		_p(&"cone", Vector3(0.36, 0.8, 0.3), Vector3(0, -0.2, 0), Vector3(180, 0, 0)),
	]))
	parts.append(_part(&"legs_strider", "Strider", &"legs", true, [
		_p(&"capsule", Vector3(0.17, 0.9, 0.17), Vector3(0, -0.35, 0)),
		_p(&"box", Vector3(0.18, 0.08, 0.3), Vector3(0, -0.82, -0.06), Vector3.ZERO, &"accent"),
	]))
	parts.append(_part(&"legs_hound", "Hound", &"legs", true, [
		_p(&"capsule", Vector3(0.18, 0.5, 0.18), Vector3(0, -0.15, -0.03), Vector3(-20, 0, 0)),
		_p(&"capsule", Vector3(0.13, 0.5, 0.13), Vector3(0, -0.55, 0.06), Vector3(25, 0, 0)),
		_p(&"box", Vector3(0.16, 0.07, 0.26), Vector3(0, -0.82, -0.02), Vector3.ZERO, &"accent"),
	]))
	parts.append(_part(&"legs_armored", "Armoured", &"legs", true, [
		_p(&"box", Vector3(0.22, 0.85, 0.24), Vector3(0, -0.35, 0)),
		_p(&"box", Vector3(0.24, 0.14, 0.1), Vector3(0, -0.35, -0.13), Vector3.ZERO, &"accent"),
		_p(&"cylinder", Vector3(0.04, 0.7, 0.04), Vector3(0.11, -0.35, 0), Vector3.ZERO, &"glow"),
	]))
	parts.append(_part(&"legs_flame", "Flame", &"legs", false, [
		_p(&"cone", Vector3(0.22, 0.7, 0.22), Vector3(0, -0.25, 0), Vector3(180, 0, 0), &"glow"),
		_p(&"cone", Vector3(0.14, 0.55, 0.14), Vector3(0.14, -0.2, 0.02), Vector3(180, 0, -14), &"glow"),
		_p(&"cone", Vector3(0.14, 0.55, 0.14), Vector3(-0.14, -0.2, 0.02), Vector3(180, 0, 14), &"glow"),
		_p(&"torus", Vector3(0.4, 0.1, 0.3), Vector3(0, 0.05, 0), Vector3.ZERO, &"accent"),
	]))
	# --- back (anchor between the shoulder blades) -----------------------
	parts.append(_part(&"back_none", "Nothing", &"back", false, []))
	parts.append(_part(&"back_pack", "Deck pack", &"back", false, [
		_p(&"box", Vector3(0.45, 0.5, 0.2), Vector3(0, 0, 0.06), Vector3.ZERO, &"accent"),
		_p(&"cylinder", Vector3(0.08, 0.3, 0.08), Vector3(0.13, 0.05, 0.18), Vector3.ZERO, &"glow"),
		_p(&"cylinder", Vector3(0.08, 0.3, 0.08), Vector3(-0.13, 0.05, 0.18), Vector3.ZERO, &"glow"),
	]))
	parts.append(_part(&"back_spines", "Spines", &"back", false, [
		_p(&"cone", Vector3(0.09, 0.4, 0.09), Vector3(0, 0.2, 0.1), Vector3(-40, 0, 0), &"accent"),
		_p(&"cone", Vector3(0.09, 0.4, 0.09), Vector3(0, -0.05, 0.12), Vector3(-55, 0, 0), &"accent"),
		_p(&"cone", Vector3(0.09, 0.36, 0.09), Vector3(0, -0.3, 0.12), Vector3(-65, 0, 0), &"accent"),
	]))
	parts.append(_part(&"back_cape", "Cape", &"back", false, [
		_p(&"box", Vector3(0.62, 1.25, 0.04), Vector3(0, -0.45, 0.06), Vector3(10, 0, 0)),
		_p(&"box", Vector3(0.66, 0.06, 0.08), Vector3(0, 0.15, 0.02), Vector3.ZERO, &"accent"),
	]))
	parts.append(_part(&"back_rings", "Halo rings", &"back", false, [
		_p(&"torus", Vector3(0.9, 0.08, 0.9), Vector3(0, 0, 0.18), Vector3(90, 0, 0), &"glow"),
		_p(&"torus", Vector3(0.6, 0.08, 0.6), Vector3(0, 0, 0.22), Vector3(90, 0, 25), &"accent"),
	]))
	var list := PartList.new()
	list.parts = parts
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://data/parts"))
	var err := ResourceSaver.save(list, "res://data/parts/catalog.tres")
	if err != OK:
		push_error("Could not save the part catalogue: %s" % err)
		quit(1)
		return
	print("part catalogue written: %d parts" % parts.size())
	quit(0)


func _part(id: StringName, label: String, slot: StringName, mirrored: bool, pieces: Array) -> PartDef:
	var p := PartDef.new()
	p.id = id
	p.label = label
	p.slot = slot
	p.mirrored = mirrored
	var typed: Array[Dictionary] = []
	for piece in pieces:
		typed.append(piece)
	p.pieces = typed
	return p


func _p(shape: StringName, size: Vector3, offset := Vector3.ZERO, rotation := Vector3.ZERO, role := &"primary") -> Dictionary:
	return {"shape": shape, "size": size, "offset": offset, "rotation": rotation, "role": role}
