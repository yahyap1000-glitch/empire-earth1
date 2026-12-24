class_name GfxWorld
extends RefCounted
## Extra world models: desert/mountain props and the castle backdrop (built from primitives, baked offline).

static func _m(c: Color, r: float = 0.9) -> StandardMaterial3D:
	return Gfx.mat(c, r)


static func palm(v: int) -> Node3D:
	var r := Node3D.new()
	var trunk := _m(Color(0.45, 0.33, 0.2))
	var h := 5.5 + v
	var lean := 0.6 + 0.3 * v
	for i in range(5):
		var u := float(i) / 5.0
		Gfx.add(r, Gfx.cyl(0.2 - 0.02 * i, 0.26 - 0.02 * i, h / 5.0 + 0.1, 6), trunk, Vector3(lean * u * u * 1.5, u * h + h / 10.0, 0), Vector3(0, 0, -lean * 8.0 * u))
	var top := Vector3(lean * 1.5, h, 0)
	for k in range(8):
		var a := TAU * float(k) / 8.0
		var leaf := _m(Color(0.22, 0.45, 0.16).lerp(Color(0.4, 0.62, 0.2), float(k % 3) / 3.0))
		var mi := Gfx.add(r, Gfx.box(Vector3(2.8, 0.06, 0.55)), leaf, top + Vector3(cos(a) * 1.2, -0.25, sin(a) * 1.2), Vector3(0, -rad_to_deg(a), -22.0))
	Gfx.add(r, Gfx.sph(0.3, 1.0, 6), _m(Color(0.4, 0.28, 0.12)), top + Vector3(0, -0.2, 0))
	return r


static func cactus() -> Node3D:
	var r := Node3D.new()
	var g := _m(Color(0.2, 0.42, 0.22))
	Gfx.add(r, Gfx.cap(0.35, 2.6, 7), g, Vector3(0, 1.3, 0))
	Gfx.add(r, Gfx.cap(0.22, 1.2, 6), g, Vector3(0.7, 1.5, 0), Vector3(0, 0, 0))
	Gfx.add(r, Gfx.box(Vector3(0.5, 0.2, 0.2)), g, Vector3(0.45, 1.0, 0))
	Gfx.add(r, Gfx.cap(0.2, 1.0, 6), g, Vector3(-0.65, 1.8, 0))
	Gfx.add(r, Gfx.box(Vector3(0.5, 0.2, 0.2)), g, Vector3(-0.4, 1.3, 0))
	return r


static func dead_tree() -> Node3D:
	var r := Node3D.new()
	var w := _m(Color(0.3, 0.24, 0.18))
	Gfx.add(r, Gfx.cyl(0.12, 0.3, 3.2, 6), w, Vector3(0, 1.6, 0))
	Gfx.add(r, Gfx.cyl(0.05, 0.12, 1.6, 5), w, Vector3(0.6, 2.8, 0), Vector3(0, 0, -50))
	Gfx.add(r, Gfx.cyl(0.04, 0.1, 1.3, 5), w, Vector3(-0.5, 2.4, 0.2), Vector3(10, 0, 55))
	return r


## A jagged mountain peak (stack of rotated cones with snow cap on tall ones).
static func peak(v: int, height: float, rad: float, snow: bool) -> Node3D:
	var r := Node3D.new()
	var rr := RandomNumberGenerator.new()
	rr.seed = 900 + v
	var rock := Color(0.40, 0.37, 0.34)
	var n := 3
	for i in range(n):
		var a := rr.randf() * TAU
		var d := 0.0 if i == 0 else rr.randf_range(0.3, 0.6) * rad
		var h := height * (1.0 if i == 0 else rr.randf_range(0.45, 0.75))
		var rd := rad * (1.0 if i == 0 else rr.randf_range(0.45, 0.7))
		var c := rock.lerp(Color(0.55, 0.5, 0.45), rr.randf() * 0.5)
		Gfx.add(r, Gfx.cyl(0.0, rd, h, 7), _m(c, 1.0), Vector3(cos(a) * d, h * 0.5, sin(a) * d), Vector3(rr.randf_range(-4, 4), rr.randf() * 90, rr.randf_range(-4, 4)))
		if snow and h > height * 0.7:
			var sh := h * 0.28
			var sr := rd * (sh / h)
			Gfx.add(r, Gfx.cyl(0.0, sr * 1.02, sh, 7), _m(Color(0.93, 0.95, 0.98), 0.8), Vector3(cos(a) * d, h - sh * 0.5 + 0.02, sin(a) * d))
	return r


static func boulder(v: int) -> Node3D:
	var r := Node3D.new()
	var rr := RandomNumberGenerator.new()
	rr.seed = 300 + v
	for i in range(4 + v):
		var rad := rr.randf_range(1.2, 2.2) if i == 0 else rr.randf_range(0.7, 1.4)
		var a := rr.randf() * TAU
		var d := 0.0 if i == 0 else rr.randf_range(0.8, 1.8)
		Gfx.add(r, Gfx.sph(rad, 0.75, 7), _m(Color(0.42, 0.40, 0.37).lerp(Color(0.6, 0.56, 0.5), rr.randf() * 0.5), 1.0), Vector3(cos(a) * d, rad * 0.5, sin(a) * d), Vector3(rr.randf() * 25, rr.randf() * 360, rr.randf() * 25), Vector3(1, 1, rr.randf_range(0.8, 1.25)))
	return r


static func _tower(r: Node3D, p: Vector3, rad: float, h: float, roof: bool, stone: Color) -> void:
	Gfx.add(r, Gfx.cyl(rad * 0.92, rad, h, 8), _m(stone), p + Vector3(0, h * 0.5, 0))
	Gfx.add(r, Gfx.cyl(rad * 1.15, rad * 1.15, 0.5, 8), _m(stone.darkened(0.15)), p + Vector3(0, h, 0))
	if roof:
		Gfx.add(r, Gfx.cyl(0, rad * 1.3, rad * 2.0, 8), _m(Color(0.16, 0.26, 0.55), 0.7), p + Vector3(0, h + 0.25 + rad, 0))
		Gfx.add(r, Gfx.cyl(0.04, 0.04, 2.0, 4), _m(Color(0.3, 0.2, 0.1)), p + Vector3(0, h + rad * 2.0 + 1.0, 0))
		Gfx.add(r, Gfx.box(Vector3(1.1, 0.7, 0.05)), _m(Color(0.2, 0.35, 0.85)), p + Vector3(0.6, h + rad * 2.0 + 1.5, 0))
	else:
		for k in range(8):
			var a := TAU * float(k) / 8.0
			Gfx.add(r, Gfx.box(Vector3(0.55, 0.6, 0.5)), _m(stone), p + Vector3(cos(a) * rad * 1.1, h + 0.55, sin(a) * rad * 1.1), Vector3(0, -rad_to_deg(a), 0))


static func _wall(r: Node3D, a: Vector3, b: Vector3, h: float, t: float, stone: Color) -> void:
	var d := b - a
	var l := d.length()
	var mid := (a + b) * 0.5
	var ang := -atan2(d.z, d.x)
	var holder := Node3D.new()
	holder.position = mid
	holder.rotation.y = ang
	r.add_child(holder)
	Gfx.add(holder, Gfx.box(Vector3(l, h, t)), _m(stone), Vector3(0, h * 0.5, 0))
	Gfx.add(holder, Gfx.box(Vector3(l, 0.9, t + 0.3)), _m(stone.darkened(0.18)), Vector3(0, 0.45, 0))
	var n := int(l / 1.5)
	for i in range(n):
		var x := -l * 0.5 + (float(i) + 0.5) * l / float(n)
		for s in [-1.0, 1.0]:
			Gfx.add(holder, Gfx.box(Vector3(0.8, 0.8, 0.55)), _m(stone.lightened(0.05)), Vector3(x, h + 0.4, s * (t * 0.5 - 0.27)))
	# banner
	if l > 8.0:
		Gfx.add(holder, Gfx.box(Vector3(1.4, 2.6, 0.06)), _m(Color(0.16, 0.3, 0.75), 0.8), Vector3(l * 0.18, h * 0.55, t * 0.5 + 0.04))
		Gfx.add(holder, Gfx.box(Vector3(0.5, 0.5, 0.07)), _m(Color(0.92, 0.9, 0.85), 0.8), Vector3(l * 0.18, h * 0.55 + 0.3, t * 0.5 + 0.06))


static func _house(r: Node3D, p: Vector3, w: float, d: float, h: float, yaw: float, rc: Color) -> void:
	var holder := Node3D.new()
	holder.position = p
	holder.rotation.y = yaw
	r.add_child(holder)
	Gfx.add(holder, Gfx.box(Vector3(w, h, d)), _m(Color(0.78, 0.7, 0.55)), Vector3(0, h * 0.5, 0))
	Gfx.add(holder, Gfx.box(Vector3(w, 0.35, 0.2)), _m(Color(0.35, 0.22, 0.12)), Vector3(0, h * 0.6, d * 0.5 + 0.02))
	var roof := PrismMesh.new()
	roof.size = Vector3(w + 0.8, h * 0.6, d + 0.8)
	Gfx.add(holder, roof, _m(rc, 0.8), Vector3(0, h + h * 0.3, 0))
	Gfx.add(holder, Gfx.box(Vector3(0.6, 1.1, 0.1)), _m(Color(0.3, 0.2, 0.12)), Vector3(0, 0.55, d * 0.5 + 0.03))
	Gfx.add(holder, Gfx.box(Vector3(0.5, h * 0.9, 0.5)), _m(Color(0.5, 0.45, 0.4)), Vector3(w * 0.3, h + h * 0.55, -d * 0.2))


## The whole castle (faces +Z, i.e. its gate looks toward +Z). Footprint ~ 70 x 46 m, local origin at the centre of the FRONT wall.
static func castle() -> Node3D:
	var r := Node3D.new()
	var stone := Color(0.60, 0.57, 0.52)
	var W := 34.0   # half width
	var D := 44.0   # depth
	var H := 7.5
	var T := 2.6
	# walls (front has a gate gap)
	_wall(r, Vector3(-W, 0, 0), Vector3(-5.5, 0, 0), H, T, stone)
	_wall(r, Vector3(5.5, 0, 0), Vector3(W, 0, 0), H, T, stone)
	_wall(r, Vector3(-W, 0, -D), Vector3(W, 0, -D), H, T, stone)
	_wall(r, Vector3(-W, 0, 0), Vector3(-W, 0, -D), H, T, stone)
	_wall(r, Vector3(W, 0, 0), Vector3(W, 0, -D), H, T, stone)
	# gate: two towers + arch lintel + dark opening
	_tower(r, Vector3(-5.8, 0, 0), 3.2, 11.0, true, stone)
	_tower(r, Vector3(5.8, 0, 0), 3.2, 11.0, true, stone)
	Gfx.add(r, Gfx.box(Vector3(8.6, 3.0, T + 0.4)), _m(stone.darkened(0.08)), Vector3(0, H - 1.5 + 0.5, 0))
	Gfx.add(r, Gfx.box(Vector3(6.0, 5.2, T + 0.1)), _m(Color(0.10, 0.08, 0.07)), Vector3(0, 2.6, 0.05))
	Gfx.add(r, Gfx.box(Vector3(6.4, 0.7, 4.0)), _m(Color(0.38, 0.26, 0.14)), Vector3(0, 0.1, 2.4))
	# corner + intermediate towers
	for p in [Vector3(-W, 0, 0), Vector3(W, 0, 0), Vector3(-W, 0, -D), Vector3(W, 0, -D)]:
		_tower(r, p, 3.6, 12.0, true, stone)
	for x in [-20.0, 20.0, -10.0, 10.0]:
		_tower(r, Vector3(x, 0, -D), 2.7, 10.0, x < -15.0 or x > 15.0, stone)
	for x in [-20.0, 20.0]:
		_tower(r, Vector3(x, 0, 0), 2.7, 10.0, false, stone)
	_tower(r, Vector3(-W, 0, -D * 0.5), 2.7, 10.0, false, stone)
	_tower(r, Vector3(W, 0, -D * 0.5), 2.7, 10.0, false, stone)
	# keep
	var kz := -D + 10.0
	Gfx.add(r, Gfx.box(Vector3(22, 17, 14)), _m(stone.lightened(0.04)), Vector3(0, 8.5, kz))
	Gfx.add(r, Gfx.box(Vector3(23, 1.0, 15)), _m(stone.darkened(0.2)), Vector3(0, 17.2, kz))
	for x in [-9.0, 9.0]:
		for z in [kz - 6.0, kz + 6.0]:
			_tower(r, Vector3(x, 0, z), 2.8, 20.0, true, stone.lightened(0.03))
	Gfx.add(r, Gfx.cyl(0, 6.0, 9.0, 8), _m(Color(0.16, 0.26, 0.55), 0.7), Vector3(0, 22.0, kz))
	Gfx.add(r, Gfx.cyl(2.4, 2.8, 5.0, 8), _m(stone.lightened(0.06)), Vector3(0, 19.5, kz))
	for k in range(5):
		Gfx.add(r, Gfx.box(Vector3(1.3, 2.4, 0.2)), _m(Color(0.18, 0.2, 0.28)), Vector3(-7.0 + k * 3.5, 9.0, kz + 7.1))
	Gfx.add(r, Gfx.box(Vector3(3.2, 4.4, 0.3)), _m(Color(0.25, 0.17, 0.1)), Vector3(0, 2.2, kz + 7.1))
	# chapel / great hall
	_house(r, Vector3(-18, 0, -18), 12, 8, 6, 0.0, Color(0.2, 0.3, 0.6))
	# houses
	var rr := RandomNumberGenerator.new()
	rr.seed = 77
	for i in range(16):
		var x := rr.randf_range(-W + 6.0, W - 6.0)
		var z := rr.randf_range(-D + 8.0, -6.0)
		if absf(x) < 9.0 and z > -14.0:
			continue
		if absf(x) < 13.0 and z < -D + 22.0:
			continue
		_house(r, Vector3(x, 0, z), rr.randf_range(3.8, 5.6), rr.randf_range(3.8, 5.0), rr.randf_range(2.6, 3.4), rr.randf_range(-0.4, 0.4) + (0.0 if rr.randf() < 0.7 else PI * 0.5), Color(0.62, 0.26, 0.16).lerp(Color(0.72, 0.4, 0.2), rr.randf()))
	# market tents + courtyard
	for i in range(3):
		Gfx.add(r, Gfx.cyl(0, 2.4, 2.0, 6), _m([Color(0.85, 0.7, 0.3), Color(0.8, 0.3, 0.25), Color(0.85, 0.85, 0.8)][i]), Vector3(-6 + i * 6, 2.6, -12), Vector3.ZERO)
		Gfx.add(r, Gfx.cyl(0.08, 0.08, 1.6, 4), _m(Color(0.35, 0.25, 0.15)), Vector3(-6 + i * 6, 0.8, -12))
	Gfx.add(r, Gfx.cyl(1.6, 1.8, 0.8, 10), _m(Color(0.55, 0.55, 0.58)), Vector3(0, 0.4, -9))
	# dirt courtyard
	Gfx.add(r, Gfx.box(Vector3(W * 2 - 6, 0.08, D - 6)), _m(Color(0.52, 0.45, 0.34), 1.0), Vector3(0, 0.04, -D * 0.5))
	return r
