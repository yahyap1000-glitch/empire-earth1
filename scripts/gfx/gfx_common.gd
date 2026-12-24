class_name Gfx
extends RefCounted

## When true (runtime models) primitives are generated with few segments.
static var LOW := false

## Small helpers for building low-poly 3D models out of primitives (used only by the sprite renderer tool).

static func mat(col: Color, rough: float = 0.75, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	m.metallic_specular = 0.5
	return m


static func box(s: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = s
	return m


static func sph(r: float, sy: float = 1.0, seg: int = 20) -> SphereMesh:
	if LOW:
		seg = mini(seg, 6)
	var m := SphereMesh.new()
	m.radius = r
	m.height = 2.0 * r * sy
	m.radial_segments = seg
	m.rings = seg / 2
	return m


static func cap(r: float, h: float, seg: int = 12) -> CapsuleMesh:
	if LOW:
		seg = mini(seg, 6)
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = maxf(h, 2.0 * r + 0.001)
	m.radial_segments = seg
	m.rings = 2 if LOW else 4
	return m


static func cyl(rt: float, rb: float, h: float, seg: int = 16) -> CylinderMesh:
	if LOW:
		seg = mini(seg, 6)
	var m := CylinderMesh.new()
	m.top_radius = rt
	m.bottom_radius = rb
	m.height = h
	m.radial_segments = seg
	m.rings = 1
	return m


static func add(parent: Node3D, mesh: Mesh, material: Material, pos: Vector3 = Vector3.ZERO, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scl
	parent.add_child(mi)
	return mi


static func pivot(parent: Node3D, pos: Vector3 = Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n


## Places a thin box between two local points (used for bow strings, poles, ropes).
static func segment(mi: MeshInstance3D, a: Vector3, b: Vector3, thick: float) -> void:
	var d := b - a
	var l := d.length()
	mi.mesh = box(Vector3(maxf(l, 0.001), thick, thick))
	mi.position = (a + b) * 0.5
	var up := Vector3.UP if absf(d.normalized().dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	var x := d.normalized()
	var z := x.cross(up).normalized()
	var y := z.cross(x).normalized()
	mi.basis = Basis(x, y, z)


static func lerpf_t(a: float, b: float, t: float) -> float:
	return a + (b - a) * clampf(t, 0.0, 1.0)


static func smooth(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)
