extends SceneTree
## Makes the crowd's body: the mannequin (CC0, see CREDITS.md) with far fewer
## points, same skeleton weights. Writes assets/characters/citizen_body.res.
## Run: godot --headless --path . -s tools/build_citizen_mesh.gd

const OUT := "res://assets/characters/citizen_body.res"
const TARGET := 1100          # triangles


func _init() -> void:
	var rig: Node = load("res://assets/characters/ual/ual_standard.glb").instantiate()
	var src: Mesh = (rig.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	# Weld: keep only positions, bones and weights, so split points merge again.
	var verts := PackedVector3Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var index := PackedInt32Array()
	var seen := {}
	for surf in src.get_surface_count():
		var a := src.surface_get_arrays(surf)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var per: int = a[Mesh.ARRAY_BONES].size() / v.size()
		for i in a[Mesh.ARRAY_INDEX]:
			var key := v[i].snappedf(0.0005)
			if not seen.has(key):
				seen[key] = verts.size()
				verts.append(v[i])
				for k in 4:
					bones.append(a[Mesh.ARRAY_BONES][i * per + k])
					weights.append(a[Mesh.ARRAY_WEIGHTS][i * per + k])
			index.append(seen[key])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = _normals(verts, index)
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = index
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	im.generate_lods(180.0, 0.0, [])
	var pick := index
	for l in im.get_surface_lod_count(0):
		var idx := im.get_surface_lod_indices(0, l)
		print("lod %d: %d triangles" % [l, idx.size() / 3])
		if absi(idx.size() / 3 - TARGET) < absi(pick.size() / 3 - TARGET):
			pick = idx
	# Keep only the points still in use.
	var remap := {}
	var o := [PackedVector3Array(), PackedInt32Array(), PackedFloat32Array(), PackedInt32Array()]
	for i in pick:
		if not remap.has(i):
			remap[i] = o[0].size()
			o[0].append(verts[i])
			for k in 4:
				o[1].append(bones[i * 4 + k])
				o[2].append(weights[i * 4 + k])
		o[3].append(remap[i])
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = o[0]
	out[Mesh.ARRAY_NORMAL] = _normals(o[0], o[3])
	out[Mesh.ARRAY_BONES] = o[1]
	out[Mesh.ARRAY_WEIGHTS] = o[2]
	out[Mesh.ARRAY_INDEX] = o[3]
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	m.custom_aabb = AABB(Vector3(-1.5, -0.5, -1.5), Vector3(3, 3, 3))
	print("PRINT from %d points to %d, %d triangles: %s" % [src.surface_get_array_len(0), o[0].size(), pick.size() / 3, error_string(ResourceSaver.save(m, OUT, ResourceSaver.FLAG_COMPRESS))])
	rig.free()
	quit()


func _normals(v: PackedVector3Array, idx: PackedInt32Array) -> PackedVector3Array:
	var n := PackedVector3Array()
	n.resize(v.size())
	for t in range(0, idx.size(), 3):
		var f := (v[idx[t + 2]] - v[idx[t]]).cross(v[idx[t + 1]] - v[idx[t]])
		for k in 3:
			n[idx[t + k]] += f
	for i in n.size():
		n[i] = n[i].normalized()
	return n
