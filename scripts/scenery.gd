extends RefCounted
## Bakes the scenery props (houses, palms, bananas, bushes) into single meshes.
## A prop built from 30 little boxes becomes ONE MeshInstance3D, which is what lets the
## roadside be packed with hundreds of them without killing the frame rate.
##
## Usage:  var baked := Scenery.bake(prop_root_node)   # -> ArrayMesh with one surface per colour
##         Scenery.place(parent, baked, position, rotation_y_degrees, scale)


## Merge every MeshInstance3D under `root` into one ArrayMesh (surfaces grouped by material).
static func bake(root: Node3D) -> ArrayMesh:
	var by_mat: Dictionary = {}          # Material -> SurfaceTool
	for c in root.get_children():
		_collect(c, Transform3D.IDENTITY, by_mat)
	var out := ArrayMesh.new()
	for mat in by_mat:
		var st: SurfaceTool = by_mat[mat]
		st.generate_normals()
		st.set_material(mat)
		st.commit(out)
	return out


## `xf` is the accumulated transform of `n`'s PARENT; compose n's own local transform onto it.
static func _collect(n: Node, xf: Transform3D, by_mat: Dictionary) -> void:
	var here := xf
	if n is Node3D:
		here = xf * (n as Node3D).transform
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var mi := n as MeshInstance3D
		var mat: Material = mi.material_override
		if mat == null:
			mat = mi.mesh.surface_get_material(0)
		if mat == null:
			mat = StandardMaterial3D.new()
		if not by_mat.has(mat):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			by_mat[mat] = st
		for si in mi.mesh.get_surface_count():
			(by_mat[mat] as SurfaceTool).append_from(mi.mesh, si, here)
	for c in n.get_children():
		_collect(c, here, by_mat)


static func place(parent: Node3D, mesh: Mesh, pos: Vector3, yaw_deg: float = 0.0, scale_v: float = 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees.y = yaw_deg
	mi.scale = Vector3.ONE * scale_v
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
