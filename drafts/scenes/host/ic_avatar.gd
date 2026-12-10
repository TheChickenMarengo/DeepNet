class_name ICAvatar
extends Node3D
## The look of one IC in the cathedral theme. Moves between rooms when the rules move it.

var ic: ICInstance
var _target := Vector3.ZERO
var _t := 0.0


func setup(p_ic: ICInstance, at: Vector3) -> void:
	ic = p_ic
	position = at
	_target = at
	add_child(_build_look(p_ic.def.id))


func move_to_point(p: Vector3) -> void:
	_target = p


func _process(delta: float) -> void:
	_t += delta
	position = position.move_toward(_target, 10.0 * delta)
	position.y += sin(_t * 2.0) * 0.01
	visible = ic != null and ic.is_active()
	rotation.y += delta * 0.6


static func _build_look(id: StringName) -> Node3D:
	var root := Node3D.new()
	match id:
		&"watcher":
			# Floating eye-lantern.
			var eye := MeshInstance3D.new()
			var s := SphereMesh.new()
			s.radius = 0.7
			s.height = 1.4
			eye.mesh = s
			eye.material_override = Grid.emissive(Color(1.0, 0.95, 0.75), 2.0)
			root.add_child(eye)
			var iris := MeshInstance3D.new()
			var s2 := SphereMesh.new()
			s2.radius = 0.3
			s2.height = 0.6
			iris.mesh = s2
			iris.position = Vector3(0, 0, -0.55)
			iris.material_override = Grid.emissive(Color(1.0, 0.3, 0.45), 4.0)
			root.add_child(iris)
		&"shredder":
			# Bladed sentinel statue.
			var torso := MeshInstance3D.new()
			var c := CapsuleMesh.new()
			c.radius = 0.45
			c.height = 2.4
			torso.mesh = c
			torso.material_override = Grid.emissive(Color(0.85, 0.87, 0.95), 0.6)
			root.add_child(torso)
			for side in [-1, 1]:
				var blade := MeshInstance3D.new()
				var pm := PrismMesh.new()
				pm.size = Vector3(0.25, 2.2, 0.08)
				blade.mesh = pm
				blade.position = Vector3(side * 0.9, 0.2, 0)
				blade.rotation.z = side * 0.5
				blade.material_override = Grid.emissive(Color(1.0, 0.3, 0.42), 3.0)
				root.add_child(blade)
		_:
			# Neuroburn: dark winged figure with a red core.
			var body := MeshInstance3D.new()
			var c2 := CapsuleMesh.new()
			c2.radius = 0.4
			c2.height = 2.2
			body.mesh = c2
			var dark := StandardMaterial3D.new()
			dark.albedo_color = Color(0.05, 0.03, 0.08)
			body.material_override = dark
			root.add_child(body)
			var core := MeshInstance3D.new()
			var s3 := SphereMesh.new()
			s3.radius = 0.22
			s3.height = 0.44
			core.mesh = s3
			core.position = Vector3(0, 0.3, -0.35)
			core.material_override = Grid.emissive(Color(1.0, 0.05, 0.15), 6.0)
			root.add_child(core)
			for side in [-1, 1]:
				var wing := MeshInstance3D.new()
				var q := QuadMesh.new()
				q.size = Vector2(2.4, 1.4)
				wing.mesh = q
				wing.position = Vector3(side * 1.3, 0.6, 0.1)
				wing.rotation = Vector3(0, side * 0.4, side * 0.3)
				wing.material_override = dark
				root.add_child(wing)
	return root
