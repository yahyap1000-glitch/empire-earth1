class_name GfxCav
extends RefCounted
## Horse + rider.

static func cavalry(civ: int) -> Dictionary:
	var rider := GfxUnits.humanoid(civ, "cavalry", true)
	var rig := {"civ": civ, "kind": "cavalry"}
	var root := Node3D.new()
	var bob := Gfx.pivot(root)
	rig["root"] = root
	rig["body"] = bob
	var horse_cols := [Color(0.50, 0.33, 0.20), Color(0.90, 0.90, 0.88), Color(0.16, 0.12, 0.11)]
	var hc: Color = horse_cols[civ]
	var dark := hc.darkened(0.35)
	var hm := Gfx.mat(hc, 0.85)
	var dm := Gfx.mat(dark, 0.9)
	# barrel, chest, rump
	Gfx.add(bob, Gfx.cap(0.31, 1.45), hm, Vector3(0.0, 1.05, 0), Vector3(0, 0, 90), Vector3(1, 1, 0.95))
	Gfx.add(bob, Gfx.sph(0.34, 1.0), hm, Vector3(0.58, 1.12, 0), Vector3.ZERO, Vector3(1.0, 1.05, 0.9))
	Gfx.add(bob, Gfx.sph(0.33, 1.0), hm, Vector3(-0.6, 1.08, 0), Vector3.ZERO, Vector3(1.0, 1.0, 0.95))
	# neck + head
	var neck := Gfx.pivot(bob, Vector3(0.66, 1.25, 0))
	Gfx.add(neck, Gfx.cap(0.15, 0.78), hm, Vector3(0, 0.34, 0))
	var mane := Gfx.add(neck, Gfx.box(Vector3(0.05, 0.7, 0.07)), dm, Vector3(-0.12, 0.36, 0))
	var head := Gfx.pivot(neck, Vector3(0, 0.74, 0))
	Gfx.add(head, Gfx.cap(0.11, 0.52), hm, Vector3(0.12, 0.0, 0), Vector3(0, 0, -80))
	Gfx.add(head, Gfx.sph(0.085), dm, Vector3(0.40, -0.04, 0), Vector3.ZERO, Vector3(1.0, 0.85, 0.9))
	for sd in [-1, 1]:
		Gfx.add(head, Gfx.cyl(0.0, 0.03, 0.12, 6), hm, Vector3(-0.02, 0.13, sd * 0.06))
		Gfx.add(head, Gfx.sph(0.017), Gfx.mat(Color(0.03, 0.03, 0.03)), Vector3(0.14, 0.05, sd * 0.09))
	rig["neck"] = neck
	rig["horse_head"] = head
	neck.rotation_degrees = Vector3(0, 0, -42)
	head.rotation_degrees = Vector3(0, 0, 40)
	# tail
	var tail := Gfx.pivot(bob, Vector3(-0.86, 1.22, 0))
	Gfx.add(tail, Gfx.cap(0.05, 0.62), dm, Vector3(0, -0.28, 0))
	rig["tail"] = tail
	tail.rotation_degrees = Vector3(0, 0, 18)
	# legs: [front-left, front-right, hind-left, hind-right]
	var legs: Array = []
	for k in range(4):
		var fx := 0.55 if k < 2 else -0.55
		var sz := -0.17 if k % 2 == 0 else 0.17
		var up := Gfx.pivot(bob, Vector3(fx, 0.95, sz))
		Gfx.add(up, Gfx.cap(0.095, 0.58), hm, Vector3(0, -0.27, 0))
		var kn := Gfx.pivot(up, Vector3(0, -0.52, 0))
		Gfx.add(kn, Gfx.cap(0.065, 0.50), hm, Vector3(0, -0.24, 0))
		Gfx.add(kn, Gfx.cyl(0.08, 0.085, 0.09), Gfx.mat(Color(0.12, 0.1, 0.09), 0.6), Vector3(0.015, -0.5, 0))
		legs.append([up, kn])
	rig["legs"] = legs
	# civilisation trappings
	var cloth: Color = rider["cloth"]
	var trim: Color = rider["trim"]
	match civ:
		0:
			Gfx.add(bob, Gfx.box(Vector3(0.7, 0.04, 0.72)), Gfx.mat(cloth, 0.8), Vector3(0.0, 1.37, 0))
			Gfx.add(bob, Gfx.box(Vector3(0.72, 0.045, 0.1)), Gfx.mat(trim, 0.4, 0.3), Vector3(0.0, 1.375, 0))
			Gfx.add(head, Gfx.cyl(0.0, 0.03, 0.3), Gfx.mat(Color(0.9, 0.2, 0.2), 0.7), Vector3(0.05, 0.22, 0), Vector3(0, 0, 8))  # plume
		1:
			Gfx.add(bob, Gfx.box(Vector3(0.75, 0.04, 0.74)), Gfx.mat(Color(0.6, 0.08, 0.08), 0.8), Vector3(0.0, 1.37, 0))
			Gfx.add(bob, Gfx.box(Vector3(0.18, 0.12, 0.1)), Gfx.mat(Color(0.3, 0.18, 0.1), 0.9), Vector3(0.08, 1.4, 0))
		_:
			# armoured barding for the cataphract
			Gfx.add(bob, Gfx.cap(0.345, 1.0), Gfx.mat(cloth, 0.7), Vector3(0.0, 1.03, 0), Vector3(0, 0, 90), Vector3(1.0, 0.92, 1.0))
			Gfx.add(bob, Gfx.cap(0.35, 0.34), Gfx.mat(trim, 0.4, 0.45), Vector3(0.28, 1.04, 0), Vector3(0, 0, 90), Vector3(1, 0.93, 1.0))
			Gfx.add(bob, Gfx.cap(0.35, 0.34), Gfx.mat(trim, 0.4, 0.45), Vector3(-0.28, 1.04, 0), Vector3(0, 0, 90), Vector3(1, 0.93, 1.0))
			Gfx.add(head, Gfx.cap(0.115, 0.46), Gfx.mat(GfxUnits.STEEL, 0.3, 0.5), Vector3(0.14, 0.02, 0), Vector3(0, 0, -80))
			Gfx.add(neck, Gfx.cap(0.17, 0.5), Gfx.mat(trim, 0.4, 0.4), Vector3(0, 0.3, 0))
	# rider seated on the saddle
	var rroot: Node3D = rider["root"]
	bob.add_child(rroot)
	rroot.position = Vector3(-0.02, 0.50, 0)
	rig["rider"] = rider
	for k in ["hips", "torso", "head", "hipL", "kneeL", "hipR", "kneeR", "shL", "elL", "shR", "elR", "wep", "shield"]:
		rig[k] = rider[k]
	# lance + shield
	var wep: Node3D = rider["wep"]
	var shield: Node3D = rider["shield"]
	Gfx.add(wep, Gfx.cyl(0.02, 0.02, 2.7, 8), Gfx.mat(GfxUnits.WOOD, 0.8), Vector3(0.7, 0, 0), Vector3(0, 0, 90))
	Gfx.add(wep, Gfx.sph(0.05, 3.0, 10), Gfx.mat(GfxUnits.STEEL if civ != 0 else GfxUnits.BRONZE, 0.25, 0.55), Vector3(2.12, 0, 0), Vector3(0, 0, 90), Vector3(0.55, 1, 0.55))
	Gfx.add(wep, Gfx.cyl(0.07, 0.07, 0.03), Gfx.mat(trim, 0.4, 0.3), Vector3(0.1, 0, 0), Vector3(0, 0, 90))
	if civ == 1:
		Gfx.add(shield, Gfx.cyl(0.30, 0.30, 0.05, 24), Gfx.mat(Color(0.72, 0.09, 0.09), 0.7), Vector3(0.12, -0.05, -0.2), Vector3(0, 0, 90) * 0.0 + Vector3(90, 0, 90))
		Gfx.add(shield, Gfx.sph(0.07, 0.6), Gfx.mat(GfxUnits.GOLD, 0.3, 0.5), Vector3(0.16, -0.05, -0.2))
	else:
		Gfx.add(shield, Gfx.cyl(0.25, 0.25, 0.05, 24), Gfx.mat(cloth, 0.7), Vector3(0.12, -0.05, -0.2), Vector3(90, 0, 90))
		Gfx.add(shield, Gfx.cyl(0.18, 0.18, 0.055, 24), Gfx.mat(trim, 0.4, 0.3), Vector3(0.12, -0.05, -0.2), Vector3(90, 0, 90))
	return rig
