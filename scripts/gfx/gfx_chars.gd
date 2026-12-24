class_name GfxChars
extends RefCounted
## Imported Quaternius characters (FBX) + procedural weapons, recoloured per civilization.
## build() returns {root, sk, ap, mi, attach:{bone->Node3D}} ready to be posed and baked.

const K := 0.509
const SRC := {
	"golden": "Knight_Golden_Male", "knight": "Knight_Male", "ninja": "Ninja_Sand",
	"soldier": "Soldier_Male", "blue": "BlueSoldier_Male",
}

# [source, {material name: colour}] per civ, per unit type (0 inf, 1 archer, 2 cavalry rider)
static func look(civ: int, ut: int) -> Array:
	var skin: Color = [Color(0.80, 0.56, 0.38), Color(0.93, 0.72, 0.55), Color(0.72, 0.5, 0.34)][civ]
	match civ:
		0: # Egypt: gold + blue + linen
			if ut == 1:
				return ["ninja", {"Skin": skin, "Main": Color(0.93, 0.89, 0.76), "Details": Color(0.12, 0.35, 0.8), "Grey": Color(0.85, 0.7, 0.25), "Face": Color(0.93, 0.89, 0.76)}]
			return ["golden", {"Skin": skin, "Armor": Color(0.9, 0.72, 0.18), "Armor_Dark": Color(0.55, 0.42, 0.1), "Detail": Color(0.12, 0.35, 0.8), "Red": Color(0.12, 0.35, 0.8)}]
		1: # Rome: silver + red
			if ut == 1:
				return ["soldier", {"Skin": skin, "Main": Color(0.75, 0.13, 0.1), "Black": Color(0.35, 0.22, 0.12), "DarkGreen": Color(0.55, 0.12, 0.1), "Face": skin, "Helmet": Color(0.75, 0.77, 0.8)}]
			return ["knight", {"Skin": skin, "Armor": Color(0.74, 0.76, 0.8), "Armor_Dark": Color(0.45, 0.47, 0.5), "Detail": Color(0.4, 0.25, 0.12), "Red": Color(0.82, 0.12, 0.1)}]
		_: # Persia: purple + gold + teal
			if ut == 1:
				return ["ninja", {"Skin": skin, "Main": Color(0.45, 0.18, 0.62), "Details": Color(0.95, 0.78, 0.2), "Grey": Color(0.1, 0.55, 0.58), "Face": Color(0.45, 0.18, 0.62)}]
			return ["golden", {"Skin": skin, "Armor": Color(0.5, 0.2, 0.7), "Armor_Dark": Color(0.28, 0.1, 0.4), "Detail": Color(0.95, 0.78, 0.2), "Red": Color(0.1, 0.6, 0.62)}]


static func build(civ: int, ut: int) -> Dictionary:
	var lk := look(civ, ut)
	var scn: Node3D = (load("res://assets/chars/%s.fbx" % SRC[lk[0]]) as PackedScene).instantiate()
	var root := Node3D.new()
	root.add_child(scn)
	scn.scale = Vector3.ONE * K  # source is 3.54 m tall (armature x100) -> 1.8 m
	var d := {"root": root, "civ": civ, "ut": ut, "scene": scn}
	d["sk"] = _find(scn, "Skeleton3D")
	d["ap"] = _find(scn, "AnimationPlayer")
	d["mi"] = _find(scn, "MeshInstance3D")
	_recolor(d["mi"], lk[1])
	var sk: Skeleton3D = d["sk"]
	var att := {}
	for b in ["Fist.R", "Fist.L", "Torso", "Head"]:
		var ba := BoneAttachment3D.new()
		ba.bone_name = b
		sk.add_child(ba)
		att[b] = ba
	d["attach"] = att
	_weapons(d, civ, ut)
	return d


static func _find(n: Node, cls: String) -> Node:
	if n.get_class() == cls:
		return n
	for c in n.get_children():
		var f := _find(c, cls)
		if f:
			return f
	return null


static func _recolor(mi: MeshInstance3D, cols: Dictionary) -> void:
	for i in range(mi.mesh.get_surface_count()):
		var m := mi.mesh.surface_get_material(i)
		if m is StandardMaterial3D and cols.has(m.resource_name):
			var nm := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
			nm.albedo_color = cols[m.resource_name]
			mi.set_surface_override_material(i, nm)


static func anim_name(ap: AnimationPlayer, suffix: String) -> String:
	for a in ap.get_animation_list():
		if String(a).ends_with(suffix):
			return a
	return ""


static func _m(c: Color, r: float = 0.7, metal: float = 0.0) -> StandardMaterial3D:
	return Gfx.mat(c, r, metal)


static func _weapons(d: Dictionary, civ: int, ut: int) -> void:
	var att: Dictionary = d["attach"]
	var fr: Node3D = att["Fist.R"]
	var fl: Node3D = att["Fist.L"]
	var steel := _m(Color(0.78, 0.8, 0.84), 0.35, 0.4)
	var wood := _m(Color(0.45, 0.3, 0.16))
	var gold := _m(Color(0.95, 0.78, 0.25), 0.4, 0.3)
	# weapon frames: bone +Y runs along the forearm, so a weapon pointing "up" from the fist is +Y
	# attachment world scale = K*100 -> cancel it; flip so +Y is world-up for the hanging arm
	var wr := Node3D.new()
	fr.add_child(wr)
	var wl := Node3D.new()
	fl.add_child(wl)
	for w in [wr, wl]:
		w.scale = Vector3.ONE * (0.01 / K)
		w.rotation_degrees = Vector3(180, 0, 0)
	d["wr"] = wr
	d["wl"] = wl
	if ut == 0:
		match civ:
			0:  # spear + tall shield
				Gfx.add(wr, Gfx.cyl(0.018, 0.018, 2.0, 5), wood, Vector3(0, 0.55, 0))
				Gfx.add(wr, Gfx.cyl(0.0, 0.055, 0.22, 5), steel, Vector3(0, 1.66, 0))
				_shield(wl, "tall", Color(0.12, 0.35, 0.8), gold)
			1:  # gladius + scutum
				Gfx.add(wr, Gfx.box(Vector3(0.05, 0.62, 0.012)), steel, Vector3(0, 0.38, 0))
				Gfx.add(wr, Gfx.box(Vector3(0.16, 0.03, 0.04)), gold, Vector3(0, 0.07, 0))
				_shield(wl, "scutum", Color(0.8, 0.12, 0.1), gold)
			_:  # long spear + wicker shield
				Gfx.add(wr, Gfx.cyl(0.018, 0.018, 2.2, 5), wood, Vector3(0, 0.6, 0))
				Gfx.add(wr, Gfx.cyl(0.0, 0.05, 0.3, 5), gold, Vector3(0, 1.8, 0))
				_shield(wl, "round", Color(0.62, 0.45, 0.2), gold)
	elif ut == 1:
		_bow(wl, wood)
		var q := Node3D.new()
		att["Torso"].add_child(q)
		q.scale = Vector3.ONE * (0.01 / K)
		Gfx.add(q, Gfx.cyl(0.07, 0.06, 0.55, 6), _m(Color(0.4, 0.26, 0.14)), Vector3(0.1, 0.1, -0.2), Vector3(0, 0, 18))
		for k in range(3):
			Gfx.add(q, Gfx.cyl(0.01, 0.01, 0.25, 4), _m(Color(0.9, 0.85, 0.7)), Vector3(0.14 + k * 0.012, 0.44, -0.2 + (k - 1) * 0.03), Vector3(0, 0, 18))


static func _shield(p: Node3D, kind: String, col: Color, trim: StandardMaterial3D) -> void:
	var holder := Node3D.new()
	p.add_child(holder)
	holder.position = Vector3(0.0, 0.1, 0.0)
	var face := _m(col, 0.6)
	match kind:
		"tall":
			Gfx.add(holder, Gfx.box(Vector3(0.5, 0.9, 0.06)), face, Vector3(0.0, 0.0, 0.0))
			Gfx.add(holder, Gfx.box(Vector3(0.1, 0.9, 0.08)), trim, Vector3(0, 0, 0))
		"scutum":
			Gfx.add(holder, Gfx.box(Vector3(0.55, 0.85, 0.06)), face, Vector3(0.0, 0.0, 0.0))
			Gfx.add(holder, Gfx.sph(0.1, 0.4, 8), trim, Vector3(0, 0, 0.04))
			Gfx.add(holder, Gfx.box(Vector3(0.57, 0.06, 0.08)), trim, Vector3(0, 0.4, 0))
			Gfx.add(holder, Gfx.box(Vector3(0.57, 0.06, 0.08)), trim, Vector3(0, -0.4, 0))
		_:
			Gfx.add(holder, Gfx.cyl(0.4, 0.4, 0.06, 10), face, Vector3.ZERO, Vector3(90, 0, 0))
			Gfx.add(holder, Gfx.cyl(0.1, 0.1, 0.09, 8), trim, Vector3.ZERO, Vector3(90, 0, 0))


static func _bow(p: Node3D, wood: StandardMaterial3D) -> void:
	var holder := Node3D.new()
	p.add_child(holder)
	var n := 6
	for k in range(n):
		var u := float(k) / float(n - 1) * 2.0 - 1.0
		var y := u * 0.55
		var x := (1.0 - u * u) * 0.14
		Gfx.add(holder, Gfx.box(Vector3(0.035, 0.22, 0.035)), wood, Vector3(x, y, 0), Vector3(0, 0, -u * 28.0))
	Gfx.add(holder, Gfx.box(Vector3(0.008, 1.1, 0.008)), _m(Color(0.9, 0.9, 0.85)), Vector3(-0.0, 0, 0))
