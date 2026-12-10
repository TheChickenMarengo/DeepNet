extends HostTheme
## Kessler-Mori's data cathedral (CathedralKit), with a second layout: the side
## rooms swap sides, the chapel is raised and the crypt lies off to one side.

const LAYOUT_B := {
	&"narthex": Vector3(0, 0, 0),
	&"nave": Vector3(0, 0, -50),
	&"chapel": Vector3(44, 6, -50),
	&"choir": Vector3(-42, 10, -53.5),
	&"crypt": Vector3(30, -12, -104),
}


func layouts() -> Array:
	return [CathedralKit.LAYOUT, LAYOUT_B]


func sizes() -> Dictionary:
	return CathedralKit.SIZE


func environment() -> Environment:
	return CathedralKit.environment()


func build_room(kind: StringName, label: String) -> Node3D:
	return CathedralKit.build_room(kind, label)
