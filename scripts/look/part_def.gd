class_name PartDef
extends Resource
## One body part: a small recipe of primitive meshes placed on a slot's anchor.
## Each piece: {shape, size: Vector3, offset: Vector3, rotation: Vector3 (degrees), role}
## shape is box, sphere, capsule, cylinder, cone, prism or torus, built at unit size
## and scaled by `size`. role picks the colour: primary, accent or glow.

const MAX_PIECES := 4

@export var id: StringName = &""
@export var label: String = ""
@export var slot: StringName = &""
@export var archetypes: Array[StringName] = [&"humanoid"]
## Arms and legs are drawn once per side; a part that isn't mirrored is drawn once, centred.
@export var mirrored: bool = false
@export var pieces: Array[Dictionary] = []
## Empty when free. Unlock rules arrive with the career loop.
@export var unlock: StringName = &""
