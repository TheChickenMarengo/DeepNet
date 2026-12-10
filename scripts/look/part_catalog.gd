class_name PartCatalog
extends RefCounted
## Looks up body parts from data/parts/catalog.tres.

const PATH := "res://data/parts/catalog.tres"

static var _list: PartList


static func all() -> Array[PartDef]:
	if _list == null:
		_list = load(PATH)
	return _list.parts


static func parts_for(slot: StringName) -> Array[PartDef]:
	var out: Array[PartDef] = []
	for p in all():
		if p.slot == slot:
			out.append(p)
	return out


static func get_part(id: StringName) -> PartDef:
	for p in all():
		if p.id == id:
			return p
	return null
