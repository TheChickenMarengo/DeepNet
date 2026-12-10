class_name Persona
extends Runner
## The decker's persona: on-foot anime-style movement (Runner) wearing a
## PersonaLook built by RigBuilder, animated by PersonaAnimator, with a trail.
## The look is cosmetic: it never changes speed or the rules.

var look: PersonaLook
var deck: DeckDef
var rig: Node3D
var animator: PersonaAnimator
var trail: PersonaTrail
var _trail_anchor: Node3D


func _ready() -> void:
	super._ready()
	_trail_anchor = Node3D.new()
	_trail_anchor.name = "TrailAnchor"
	_trail_anchor.position = Vector3(0, 0.9, 0.25)
	visual.add_child(_trail_anchor)
	apply_look(look if look else PersonaLook.default_look(), deck)


## Rebuilds the body (and trail) from a look. Gear touches come from `p_deck`.
func apply_look(p_look: PersonaLook, p_deck: DeckDef = null) -> void:
	look = p_look.clamped()
	deck = p_deck
	if not is_node_ready():
		return   # _ready builds it
	if rig:
		rig.queue_free()
		rig.get_parent().remove_child(rig)
	if animator:
		animator.queue_free()
		remove_child(animator)
	rig = RigBuilder.build(look, deck, OS.has_feature("web"))
	animator = PersonaAnimator.new()
	animator.name = "Animator"
	add_child(animator)
	animator.setup(self, rig)
	animator.set_motion(look.motion)
	if trail:
		trail.queue_free()
		remove_child(trail)
		trail = null
	if look.trail != &"none":
		trail = PersonaTrail.new()
		trail.name = "Trail"
		trail.setup(look.trail, look.glow, _trail_anchor)
		add_child(trail)
