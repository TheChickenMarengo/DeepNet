class_name PetDaemon
extends Node3D
## Your pet daemon: a small glowing creature (cat, fox or orb) that floats
## at your shoulder and follows you through the city and into buildings.

var target: Node3D
var kind := "orb"
var _t := 0.0


static func make(p_kind: String, p_target: Node3D) -> PetDaemon:
	var p := PetDaemon.new()
	p.name = "Pet"
	p.kind = p_kind
	p.target = p_target
	return p


func _ready() -> void:
	var col: Color = Home.PETS.get(kind, Home.PETS["orb"]).colour
	var glow := CityKit.emissive(col, 2.5)
	var eye := CityKit.emissive(Color.WHITE, 5.0)
	match kind:
		"cat", "fox":
			var body := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.28, 0.24, 0.42)
			body.mesh = bm
			body.material_override = glow
			add_child(body)
			var head := MeshInstance3D.new()
			var hm := BoxMesh.new()
			hm.size = Vector3(0.26, 0.22, 0.22)
			head.mesh = hm
			head.material_override = glow
			head.position = Vector3(0, 0.16, -0.26)
			add_child(head)
			for sd in [-1.0, 1.0]:
				var ear := MeshInstance3D.new()
				var pm := PrismMesh.new()
				pm.size = Vector3(0.09, 0.14 if kind == "cat" else 0.22, 0.05)
				ear.mesh = pm
				ear.material_override = glow
				ear.position = Vector3(sd * 0.08, 0.33 if kind == "cat" else 0.37, -0.26)
				add_child(ear)
				var e := MeshInstance3D.new()
				var sm := SphereMesh.new()
				sm.radius = 0.025
				sm.height = 0.05
				e.mesh = sm
				e.material_override = eye
				e.position = Vector3(sd * 0.06, 0.18, -0.375)
				add_child(e)
			var tail := MeshInstance3D.new()
			var tm := BoxMesh.new()
			tm.size = Vector3(0.05, 0.05, 0.35 if kind == "cat" else 0.3)
			tail.mesh = tm
			tail.material_override = glow if kind == "cat" else CityKit.emissive(col.lightened(0.4), 3.0)
			tail.position = Vector3(0, 0.12, 0.35)
			tail.rotation.x = 0.6
			tail.name = "Tail"
			add_child(tail)
		_:
			var orb := MeshInstance3D.new()
			var om := SphereMesh.new()
			om.radius = 0.18
			om.height = 0.36
			orb.mesh = om
			orb.material_override = glow
			add_child(orb)
			var ring := MeshInstance3D.new()
			var rm := TorusMesh.new()
			rm.inner_radius = 0.26
			rm.outer_radius = 0.3
			ring.mesh = rm
			ring.material_override = eye
			ring.name = "Ring"
			add_child(ring)
	if target:
		global_position = target.global_position + Vector3(0.8, 1.8, 0.4)


func _process(delta: float) -> void:
	if not is_instance_valid(target):
		return
	_t += delta
	var want := target.global_position + Vector3(0.9 * cos(_t * 0.6), 1.7 + sin(_t * 2.2) * 0.12, 0.9 * sin(_t * 0.6))
	if global_position.distance_to(want) > 40.0:
		global_position = want        # you travelled: it catches up at once
	global_position = global_position.lerp(want, minf(1.0, delta * 3.0))
	var to := target.global_position - global_position
	if Vector2(to.x, to.z).length() > 0.2:
		rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), delta * 4.0)
	var ring := get_node_or_null("Ring")
	if ring:
		ring.rotation.x += delta * 2.0
	var tail := get_node_or_null("Tail")
	if tail:
		tail.rotation.y = sin(_t * 5.0) * 0.4
