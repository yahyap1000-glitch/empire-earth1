class_name GfxBake
extends RefCounted
## Merges a tree of MeshInstance3D primitives into ONE vertex-coloured ArrayMesh (colour = material albedo).
## Used offline by tools/render/bake_models.gd; the game only loads the baked .res meshes.

static func merge(root: Node3D, ao: float = 0.0, ao_h: float = 3.0, jitter: float = 0.0, sat: float = 1.0) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var inv := root.global_transform.affine_inverse()
	var rr := RandomNumberGenerator.new()
	rr.seed = 5
	for mi in _collect(root):
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var xf: Transform3D = inv * mi.global_transform
		var nb := xf.basis.inverse().transposed()
		var col0 := Color(0.7, 0.7, 0.7)
		if mi.material_override is StandardMaterial3D:
			col0 = (mi.material_override as StandardMaterial3D).albedo_color
		var jit := 1.0 + (rr.randf() - 0.5) * jitter
		for s in range(mi.mesh.get_surface_count()):
			var col := col0
			if mi.material_override == null:
				var am: Material = mi.get_active_material(s)
				if am is StandardMaterial3D:
					col = (am as StandardMaterial3D).albedo_color
			var arr: Array = mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			var ix = arr[Mesh.ARRAY_INDEX]
			var base := verts.size()
			for i in range(v.size()):
				var p := xf * v[i]
				verts.append(p)
				norms.append((nb * n[i]).normalized())
				var k := jit
				if ao > 0.0:
					k *= (1.0 - ao) + ao * clampf(p.y / ao_h, 0.0, 1.0)
				var cc := Color(col.r * k, col.g * k, col.b * k, 1.0)
				if sat != 1.0:
					cc.s = clampf(cc.s * sat, 0.0, 1.0)
					cc.v = clampf(cc.v * 1.08, 0.0, 1.0)
				cols.append(cc)
			if ix == null or (ix as PackedInt32Array).size() == 0:
				for i in range(v.size()):
					idx.append(base + i)
			else:
				for i in (ix as PackedInt32Array):
					idx.append(base + i)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


static func _collect(n: Node) -> Array:
	var out := []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out.append_array(_collect(c))
	return out
