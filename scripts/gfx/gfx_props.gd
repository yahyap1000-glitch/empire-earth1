class_name GfxProps
extends RefCounted
## Props (trees, rocks, walls, towers, grass) built from primitives for the sprite renderer.

const STONE := Color(0.50, 0.47, 0.43)
const STONE_D := Color(0.32, 0.30, 0.28)

# name -> [builder, ortho(m), look-at height]
static func specs() -> Array:
	return [
		["pine_0", "pine", 0, 9.0, 3.6], ["pine_1", "pine", 1, 9.0, 3.6],
		["oak_0", "oak", 0, 8.0, 3.2], ["oak_1", "oak", 1, 8.0, 3.2], ["oak_2", "oak", 2, 8.0, 3.2],
		["bush_0", "bush", 0, 3.4, 0.5], ["bush_1", "bush", 1, 3.4, 0.5],
		["rock_0", "rock", 0, 5.0, 0.9], ["rock_1", "rock", 1, 5.0, 0.9], ["rock_2", "rock", 2, 5.0, 0.9],
		["wall_h", "wall_h", 0, 6.0, 1.1], ["wall_v", "wall_v", 0, 6.0, 1.1],
		["tower", "tower", 0, 7.0, 2.6],
		["tuft_0", "tuft", 0, 1.4, 0.2], ["tuft_1", "tuft", 1, 1.4, 0.2], ["tuft_2", "tuft", 2, 1.4, 0.2],
		["flower_0", "flower", 0, 1.4, 0.2], ["flower_1", "flower", 1, 1.4, 0.2],
		["stump", "stump", 0, 2.0, 0.4],
	]


static func build(kind: String, v: int) -> Node3D:
	var r := Node3D.new()
	match kind:
		"pine": _pine(r, v)
		"oak": _oak(r, v)
		"bush": _bush(r, v)
		"rock": _rock(r, v)
		"wall_h": _wall(r, true)
		"wall_v": _wall(r, false)
		"tower": _tower(r)
		"tuft": _tuft(r, v)
		"flower": _flower(r, v)
		"stump": _stump(r)
	return r


static func _g(c: Color) -> Color:
	return Color(c.r * 0.66, c.g * 0.74, c.b * 0.62)


static func _trunk(r: Node3D, h: float, rad: float) -> void:
	var m := Gfx.mat(Color(0.36, 0.23, 0.13), 0.95)
	Gfx.add(r, Gfx.cyl(rad * 0.7, rad, h, 10), m, Vector3(0, h * 0.5, 0))
	Gfx.add(r, Gfx.cyl(rad, rad * 1.5, 0.35, 10), m, Vector3(0, 0.17, 0))


static func _pine(r: Node3D, v: int) -> void:
	_trunk(r, 2.0, 0.28)
	var cols := [Color(0.12, 0.34, 0.18), Color(0.16, 0.42, 0.22), Color(0.22, 0.50, 0.26), Color(0.30, 0.58, 0.30)]
	var h0 := 1.3
	var n := 4 + v
	for i in range(n):
		var u := float(i) / float(n - 1)
		var rad := lerpf(2.1, 0.7, u)
		var m := Gfx.mat(_g(cols[mini(i, 3)]), 0.9)
		Gfx.add(r, Gfx.cyl(0.05, rad, 1.55, 9), m, Vector3(0, h0 + i * 1.05 + 0.7, 0), Vector3(0, 17.0 * i + 9.0 * v, 0))
	var snow := Gfx.mat(Color(0.2, 0.5, 0.25), 0.9)
	Gfx.add(r, Gfx.cyl(0.0, 0.35, 0.9, 8), snow, Vector3(0, h0 + n * 1.05 + 0.3, 0))


static func _blob(r: Node3D, c: Color, p: Vector3, rad: float, sy: float = 0.85) -> void:
	Gfx.add(r, Gfx.sph(rad, sy, 10), Gfx.mat(_g(c), 0.9), p)


static func _oak(r: Node3D, v: int) -> void:
	_trunk(r, 2.4, 0.34)
	var dk := Color(0.17, 0.42, 0.17)
	var md := Color(0.25, 0.54, 0.20)
	var lt := Color(0.38, 0.65, 0.24)
	var rr := RandomNumberGenerator.new()
	rr.seed = 7 + v * 13
	_blob(r, dk, Vector3(0, 3.0, 0), 2.0)
	for i in range(7):
		var a := rr.randf() * TAU
		var d := rr.randf_range(0.9, 1.7)
		_blob(r, dk.lerp(md, rr.randf()), Vector3(cos(a) * d, 2.6 + rr.randf() * 1.0, sin(a) * d), rr.randf_range(1.0, 1.5))
	for i in range(6):
		var a2 := rr.randf() * TAU
		var d2 := rr.randf_range(0.2, 1.3)
		_blob(r, md.lerp(lt, rr.randf()), Vector3(cos(a2) * d2 - 0.3, 3.6 + rr.randf() * 1.0, sin(a2) * d2 - 0.2), rr.randf_range(0.8, 1.2))


static func _bush(r: Node3D, v: int) -> void:
	var rr := RandomNumberGenerator.new()
	rr.seed = 31 + v * 7
	for i in range(5):
		var a := rr.randf() * TAU
		var d := rr.randf_range(0.0, 0.6)
		_blob(r, Color(0.2, 0.46, 0.18).lerp(Color(0.4, 0.66, 0.26), rr.randf()), Vector3(cos(a) * d, 0.45 + rr.randf() * 0.3, sin(a) * d), rr.randf_range(0.5, 0.75), 0.8)


static func _rock(r: Node3D, v: int) -> void:
	var rr := RandomNumberGenerator.new()
	rr.seed = 101 + v * 17
	var base := Color(0.36, 0.35, 0.33)
	var n := 3 + v
	for i in range(n):
		var a := rr.randf() * TAU
		var d := 0.0 if i == 0 else rr.randf_range(0.5, 1.1)
		var rad := rr.randf_range(0.8, 1.2) if i == 0 else rr.randf_range(0.45, 0.8)
		var m := Gfx.mat(base.lerp(Color(0.52, 0.50, 0.46), rr.randf() * 0.6), 0.95)
		Gfx.add(r, Gfx.sph(rad, 0.7, 7), m, Vector3(cos(a) * d, rad * 0.45, sin(a) * d), Vector3(rr.randf() * 30, rr.randf() * 360, rr.randf() * 30), Vector3(1.0, 1.0, rr.randf_range(0.8, 1.2)))


static func _wall(r: Node3D, along_x: bool) -> void:
	var root := Node3D.new()
	r.add_child(root)
	var L := 12.0
	var T := 1.44
	var H := 2.1
	var m := Gfx.mat(STONE, 0.95)
	var md := Gfx.mat(STONE_D, 0.95)
	Gfx.add(root, Gfx.box(Vector3(L, H, T)), m, Vector3(0, H * 0.5, 0))
	# stone courses (thin dark bands on both faces) + staggered joints; period 1.0 m along the wall
	var rows := 4
	for k in range(1, rows):
		var y := H * float(k) / float(rows)
		for s in [-1.0, 1.0]:
			Gfx.add(root, Gfx.box(Vector3(L, 0.045, 0.02)), md, Vector3(0, y, s * (T * 0.5 + 0.005)))
	var x := -L * 0.5 + 0.5
	var kk := 0
	while x < L * 0.5:
		for k in range(rows):
			var off := 0.5 if k % 2 == 1 else 0.0
			var xx := x + off - 0.5
			if absf(xx) < L * 0.5 - 0.1:
				for s in [-1.0, 1.0]:
					Gfx.add(root, Gfx.box(Vector3(0.04, H / float(rows), 0.02)), md, Vector3(xx, H * (float(k) + 0.5) / float(rows), s * (T * 0.5 + 0.005)))
		x += 1.0
		kk += 1
	# crenellations, period 1.0 m
	var mm := Gfx.mat(STONE.lightened(0.08), 0.95)
	var cx := -L * 0.5 + 0.25
	while cx < L * 0.5:
		for s in [-1.0, 1.0]:
			Gfx.add(root, Gfx.box(Vector3(0.5, 0.45, 0.42)), mm, Vector3(cx, H + 0.22, s * (T * 0.5 - 0.21)))
		cx += 1.0
	Gfx.add(root, Gfx.box(Vector3(L, 0.08, T - 0.1)), md, Vector3(0, H + 0.02, 0))
	if not along_x:
		root.rotation_degrees.y = 90.0


static func _tower(r: Node3D) -> void:
	var m := Gfx.mat(STONE, 0.95)
	var md := Gfx.mat(STONE_D, 0.95)
	Gfx.add(r, Gfx.cyl(1.25, 1.45, 3.3, 16), m, Vector3(0, 1.65, 0))
	Gfx.add(r, Gfx.cyl(1.55, 1.55, 0.35, 16), md, Vector3(0, 3.45, 0))
	for k in range(8):
		var a := TAU * float(k) / 8.0
		Gfx.add(r, Gfx.box(Vector3(0.5, 0.5, 0.45)), m, Vector3(cos(a) * 1.4, 3.85, sin(a) * 1.4), Vector3(0, -rad_to_deg(a), 0))
	Gfx.add(r, Gfx.cyl(1.2, 1.2, 0.05, 16), md, Vector3(0, 3.5, 0))
	for k in range(3):
		Gfx.add(r, Gfx.cyl(1.47 - 0.03 * k, 1.47, 0.05, 16), md, Vector3(0, 0.9 + k * 0.9, 0))
	# banner pole
	Gfx.add(r, Gfx.cyl(0.04, 0.04, 1.6, 6), Gfx.mat(Color(0.3, 0.2, 0.12)), Vector3(0, 4.3, 0))
	Gfx.add(r, Gfx.box(Vector3(0.7, 0.45, 0.03)), Gfx.mat(Color(0.8, 0.8, 0.8)), Vector3(0.38, 4.8, 0))


static func _tuft(r: Node3D, v: int) -> void:
	var rr := RandomNumberGenerator.new()
	rr.seed = 5 + v * 3
	for i in range(7):
		var a := rr.randf() * TAU
		var d := rr.randf_range(0.0, 0.25)
		var h := rr.randf_range(0.3, 0.55)
		Gfx.add(r, Gfx.cyl(0.0, 0.035, h, 4), Gfx.mat(_g(Color(0.28, 0.55, 0.2).lerp(Color(0.5, 0.75, 0.3), rr.randf())), 1.0), Vector3(cos(a) * d, h * 0.5, sin(a) * d), Vector3(rr.randf_range(-20, 20), 0, rr.randf_range(-20, 20)))


static func _flower(r: Node3D, v: int) -> void:
	var rr := RandomNumberGenerator.new()
	rr.seed = 77 + v
	var cols := [Color(0.95, 0.9, 0.3), Color(0.95, 0.95, 0.95), Color(0.9, 0.35, 0.5), Color(0.6, 0.5, 0.95)]
	for i in range(5):
		var a := rr.randf() * TAU
		var d := rr.randf_range(0.05, 0.4)
		var h := rr.randf_range(0.2, 0.35)
		Gfx.add(r, Gfx.cyl(0.01, 0.01, h, 4), Gfx.mat(Color(0.25, 0.5, 0.2)), Vector3(cos(a) * d, h * 0.5, sin(a) * d))
		Gfx.add(r, Gfx.sph(0.07, 0.6, 8), Gfx.mat(cols[(i + v * 2) % 4], 0.8), Vector3(cos(a) * d, h, sin(a) * d))


static func _stump(r: Node3D) -> void:
	Gfx.add(r, Gfx.cyl(0.35, 0.45, 0.5, 10), Gfx.mat(Color(0.4, 0.27, 0.15)), Vector3(0, 0.25, 0))
	Gfx.add(r, Gfx.cyl(0.33, 0.33, 0.02, 10), Gfx.mat(Color(0.7, 0.55, 0.35)), Vector3(0, 0.51, 0))
