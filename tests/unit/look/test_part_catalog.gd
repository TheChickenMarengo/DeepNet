extends GutTest

const SHAPES := [&"box", &"sphere", &"capsule", &"cylinder", &"cone", &"prism", &"torus"]
const ROLES := [&"primary", &"accent", &"glow"]

func test_every_slot_has_choices():
	for slot in PersonaLook.SLOTS:
		assert_gte(PartCatalog.parts_for(slot).size(), 4, "parts for %s" % slot)

func test_default_parts_exist_in_their_slots():
	for slot in PersonaLook.SLOTS:
		var p := PartCatalog.get_part(PersonaLook.DEFAULT_PARTS[slot])
		assert_not_null(p, "default %s" % slot)
		assert_eq(p.slot, slot)

func test_ids_unique():
	var seen := {}
	for p in PartCatalog.all():
		assert_false(seen.has(p.id), "duplicate %s" % p.id)
		seen[p.id] = true

func test_pieces_are_valid_and_small():
	for p in PartCatalog.all():
		assert_lte(p.pieces.size(), PartDef.MAX_PIECES, "%s too many pieces" % p.id)
		assert_true(p.archetypes.has(&"humanoid"), p.id)
		for piece in p.pieces:
			assert_true(SHAPES.has(piece.shape), "%s shape %s" % [p.id, piece.shape])
			assert_true(ROLES.has(piece.role), "%s role %s" % [p.id, piece.role])
			assert_true(piece.size is Vector3)

func test_unknown_part_is_null():
	assert_null(PartCatalog.get_part(&"nope"))
