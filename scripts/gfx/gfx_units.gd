class_name GfxUnits
extends RefCounted
## Parametric low-poly humanoids / horses. Model faces +X, up is +Y, right-hand side is +Z. Units are metres.
## Rig dictionary keys: root body hips torso head hipL kneeL hipR kneeR shL elL shR elR wep shield bow arrow
##                      strL strR (bow string pieces)  handR  kind  civ  extra{}

const SKIN := [Color(0.72, 0.50, 0.34), Color(0.86, 0.66, 0.52), Color(0.76, 0.56, 0.40)]
const WOOD := Color(0.45, 0.30, 0.17)
const LEATHER := Color(0.36, 0.24, 0.14)
const BRONZE := Color(0.80, 0.58, 0.22)
const STEEL := Color(0.72, 0.75, 0.80)
const GOLD := Color(0.95, 0.76, 0.20)
const DARKSTEEL := Color(0.42, 0.44, 0.50)


static func _limb(parent: Node3D, hip_pos: Vector3, r_up: float, len_up: float, r_lo: float, len_lo: float, col_up: Color, col_lo: Color, foot: bool, foot_col: Color) -> Array:
	var up := Gfx.pivot(parent, hip_pos)
	Gfx.add(up, Gfx.cap(r_up, len_up), Gfx.mat(col_up), Vector3(0, -len_up * 0.5, 0))
	var knee := Gfx.pivot(up, Vector3(0, -len_up * 0.95, 0))
	Gfx.add(knee, Gfx.cap(r_lo, len_lo), Gfx.mat(col_lo), Vector3(0, -len_lo * 0.5, 0))
	Gfx.add(knee, Gfx.sph(r_lo * 1.05), Gfx.mat(col_up), Vector3.ZERO)
	if foot:
		Gfx.add(knee, Gfx.box(Vector3(0.24, 0.085, 0.115)), Gfx.mat(foot_col, 0.9), Vector3(0.06, -len_lo * 0.97, 0))
	return [up, knee]


static func _skin(civ: int) -> Color:
	return SKIN[civ]


## Builds a standing humanoid (without weapon). Returns the rig.
static func humanoid(civ: int, kind: String, riding: bool = false) -> Dictionary:
	var rig := {"civ": civ, "kind": kind}
	var root := Node3D.new()
	var body := Gfx.pivot(root)
	var hips := Gfx.pivot(body, Vector3(0, 0.95, 0))
	rig["root"] = root
	rig["body"] = body
	rig["hips"] = hips
	var skin := _skin(civ)
	# colours per civilization
	var tunic: Color
	var trim: Color
	var cloth: Color
	var leg_col: Color
	match civ:
		0:  # Egypt: linen kilt, bare chest, blue/gold
			tunic = Color(0.93, 0.89, 0.76)
			trim = GOLD
			cloth = Color(0.12, 0.32, 0.72)
			leg_col = skin
		1:  # Rome: red tunic, leather, steel
			tunic = Color(0.70, 0.12, 0.12)
			trim = Color(0.50, 0.08, 0.08)
			cloth = Color(0.70, 0.12, 0.12)
			leg_col = Color(0.62, 0.50, 0.36)
		_:  # Persia: purple, gold, teal
			tunic = Color(0.40, 0.16, 0.58)
			trim = GOLD
			cloth = Color(0.10, 0.52, 0.55)
			leg_col = Color(0.22, 0.20, 0.36)
	rig["tunic"] = tunic
	rig["trim"] = trim
	rig["cloth"] = cloth
	# --- legs
	var lw := Vector3(0, 0, -0.105)
	var rw := Vector3(0, 0, 0.105)
	var foot_col := LEATHER
	var l := _limb(hips, lw, 0.078, 0.5, 0.062, 0.48, leg_col, leg_col, true, foot_col)
	var r := _limb(hips, rw, 0.078, 0.5, 0.062, 0.48, leg_col, leg_col, true, foot_col)
	rig["hipL"] = l[0]
	rig["kneeL"] = l[1]
	rig["hipR"] = r[0]
	rig["kneeR"] = r[1]
	# --- pelvis / skirt
	Gfx.add(hips, Gfx.box(Vector3(0.25, 0.20, 0.36)), Gfx.mat(tunic if civ != 0 else tunic), Vector3(0, 0.0, 0))
	if civ == 0:
		Gfx.add(hips, Gfx.cyl(0.19, 0.27, 0.38, 20), Gfx.mat(Color(0.95, 0.92, 0.82), 0.95), Vector3(0, -0.10, 0), Vector3.ZERO, Vector3(0.85, 1, 1.25))
		Gfx.add(hips, Gfx.cyl(0.205, 0.205, 0.045, 20), Gfx.mat(trim, 0.4, 0.3), Vector3(0, 0.07, 0), Vector3.ZERO, Vector3(0.85, 1, 1.25))
	elif civ == 1:
		for k in range(8):
			var a := float(k) / 8.0 * TAU
			Gfx.add(hips, Gfx.box(Vector3(0.05, 0.26, 0.05)), Gfx.mat(Color(0.45, 0.30, 0.16), 0.9), Vector3(cos(a) * 0.15, -0.14, sin(a) * 0.2), Vector3(0, 0, 0))
		Gfx.add(hips, Gfx.cyl(0.18, 0.2, 0.06, 20), Gfx.mat(LEATHER), Vector3(0, 0.08, 0), Vector3.ZERO, Vector3(0.9, 1, 1.25))
	else:
		Gfx.add(hips, Gfx.cyl(0.19, 0.30, 0.55, 20), Gfx.mat(tunic, 0.9), Vector3(0, -0.20, 0), Vector3.ZERO, Vector3(0.8, 1, 1.15))
		Gfx.add(hips, Gfx.cyl(0.30, 0.30, 0.035, 20), Gfx.mat(trim, 0.4, 0.3), Vector3(0, -0.44, 0), Vector3.ZERO, Vector3(0.8, 1, 1.15))
		Gfx.add(hips, Gfx.cyl(0.19, 0.19, 0.05, 20), Gfx.mat(Color(0.8, 0.7, 0.3), 0.5, 0.3), Vector3(0, 0.09, 0), Vector3.ZERO, Vector3(0.8, 1, 1.15))
	# --- torso
	var torso := Gfx.pivot(hips, Vector3(0, 0.10, 0))
	rig["torso"] = torso
	var torso_col := skin if civ == 0 else tunic
	Gfx.add(torso, Gfx.cap(0.19, 0.58), Gfx.mat(torso_col, 0.85), Vector3(0, 0.27, 0), Vector3.ZERO, Vector3(0.78, 1, 1.18))
	if civ == 0:
		# broad gold collar + shoulder straps
		Gfx.add(torso, Gfx.cyl(0.23, 0.17, 0.07, 20), Gfx.mat(trim, 0.35, 0.4), Vector3(0, 0.55, 0), Vector3.ZERO, Vector3(0.8, 1, 1.15))
		Gfx.add(torso, Gfx.cyl(0.235, 0.235, 0.012, 20), Gfx.mat(cloth, 0.5), Vector3(0, 0.575, 0), Vector3.ZERO, Vector3(0.8, 1, 1.15))
	elif civ == 1:
		# lorica segmentata: stacked plates
		for k in range(4):
			var y := 0.10 + 0.12 * k
			Gfx.add(torso, Gfx.cyl(0.205 - 0.006 * k, 0.215 - 0.006 * k, 0.085, 20), Gfx.mat(STEEL, 0.35, 0.35), Vector3(0, y, 0), Vector3.ZERO, Vector3(0.80, 1, 1.20))
		Gfx.add(torso, Gfx.box(Vector3(0.1, 0.05, 0.43)), Gfx.mat(STEEL, 0.35, 0.35), Vector3(0, 0.58, 0))
	else:
		# scale armour: gold-ish plates with dark rows
		for k in range(5):
			var y2 := 0.06 + 0.1 * k
			Gfx.add(torso, Gfx.cyl(0.205, 0.215, 0.07, 20), Gfx.mat(Color(0.78, 0.66, 0.30) if k % 2 == 0 else Color(0.62, 0.52, 0.24), 0.4, 0.45), Vector3(0, y2, 0), Vector3.ZERO, Vector3(0.80, 1, 1.20))
		Gfx.add(torso, Gfx.cyl(0.21, 0.21, 0.05, 20), Gfx.mat(cloth, 0.8), Vector3(0, 0.56, 0), Vector3.ZERO, Vector3(0.80, 1, 1.20))
	# --- head
	var head := Gfx.pivot(torso, Vector3(0, 0.69, 0))
	rig["head"] = head
	Gfx.add(head, Gfx.cyl(0.05, 0.055, 0.09), Gfx.mat(skin), Vector3(0, -0.07, 0))
	Gfx.add(head, Gfx.sph(0.112, 1.08), Gfx.mat(skin, 0.7), Vector3(0, 0.07, 0))
	Gfx.add(head, Gfx.box(Vector3(0.03, 0.025, 0.03)), Gfx.mat(skin.darkened(0.15)), Vector3(0.115, 0.06, 0))  # nose
	Gfx.add(head, Gfx.sph(0.016), Gfx.mat(Color(0.05, 0.04, 0.04)), Vector3(0.10, 0.10, -0.04))
	Gfx.add(head, Gfx.sph(0.016), Gfx.mat(Color(0.05, 0.04, 0.04)), Vector3(0.10, 0.10, 0.04))
	match civ:
		0:  # nemes headdress (blue/gold stripes) + lappets
			Gfx.add(head, Gfx.sph(0.132, 0.95), Gfx.mat(cloth, 0.8), Vector3(-0.01, 0.10, 0))
			for k in range(4):
				Gfx.add(head, Gfx.box(Vector3(0.265, 0.012, 0.012 + 0.05)), Gfx.mat(trim, 0.4, 0.3), Vector3(-0.01, 0.11 + 0.025 * k, 0), Vector3(0, 0, -6 + k * 4))
			for s in [-1, 1]:
				Gfx.add(head, Gfx.box(Vector3(0.06, 0.2, 0.06)), Gfx.mat(cloth, 0.8), Vector3(-0.02, -0.04, s * 0.115), Vector3(0, 0, 0))
				Gfx.add(head, Gfx.box(Vector3(0.062, 0.02, 0.062)), Gfx.mat(trim, 0.4, 0.3), Vector3(-0.02, -0.07, s * 0.115))
			Gfx.add(head, Gfx.box(Vector3(0.03, 0.06, 0.02)), Gfx.mat(trim, 0.35, 0.5), Vector3(0.12, 0.2, 0))  # uraeus
		1:  # galea with crest and cheek guards
			Gfx.add(head, Gfx.sph(0.128, 0.92), Gfx.mat(STEEL, 0.3, 0.45), Vector3(-0.005, 0.12, 0))
			Gfx.add(head, Gfx.cyl(0.133, 0.133, 0.03), Gfx.mat(STEEL, 0.3, 0.45), Vector3(-0.005, 0.07, 0), Vector3.ZERO, Vector3(1, 1, 1))
			Gfx.add(head, Gfx.box(Vector3(0.3, 0.07, 0.04)), Gfx.mat(Color(0.85, 0.12, 0.10), 0.8), Vector3(0, 0.275, 0), Vector3(0, 0, 0))
			Gfx.add(head, Gfx.box(Vector3(0.28, 0.015, 0.05)), Gfx.mat(Color(0.5, 0.06, 0.06), 0.8), Vector3(0, 0.31, 0))
			for s in [-1, 1]:
				Gfx.add(head, Gfx.box(Vector3(0.09, 0.11, 0.02)), Gfx.mat(STEEL, 0.3, 0.45), Vector3(0.02, 0.0, s * 0.105), Vector3(0, 0, 0))
		_:  # Persian tiara / turban + beard
			Gfx.add(head, Gfx.sph(0.14, 1.0), Gfx.mat(Color(0.92, 0.92, 0.94), 0.9), Vector3(-0.01, 0.13, 0))
			Gfx.add(head, Gfx.cyl(0.145, 0.145, 0.05), Gfx.mat(cloth, 0.8), Vector3(-0.01, 0.09, 0))
			Gfx.add(head, Gfx.cyl(0.10, 0.12, 0.10), Gfx.mat(trim, 0.35, 0.4), Vector3(-0.01, 0.255, 0))
			Gfx.add(head, Gfx.sph(0.07, 0.9), Gfx.mat(Color(0.08, 0.06, 0.05), 0.95), Vector3(0.07, -0.02, 0), Vector3.ZERO, Vector3(0.9, 1.1, 1.3))
	# --- arms
	var sh_y := 0.53
	var la := _limb(torso, Vector3(0, sh_y, -0.255), 0.058, 0.32, 0.05, 0.30, skin if civ != 1 else tunic, skin, false, skin)
	var ra := _limb(torso, Vector3(0, sh_y, 0.255), 0.058, 0.32, 0.05, 0.30, skin if civ != 1 else tunic, skin, false, skin)
	rig["shL"] = la[0]
	rig["elL"] = la[1]
	rig["shR"] = ra[0]
	rig["elR"] = ra[1]
	# shoulder pads / bracers
	for s in [-1, 1]:
		var up: Node3D = rig["shL"] if s < 0 else rig["shR"]
		var lo: Node3D = rig["elL"] if s < 0 else rig["elR"]
		Gfx.add(up, Gfx.sph(0.075, 0.8), Gfx.mat(STEEL if civ == 1 else (trim if civ != 0 else cloth), 0.4, 0.3), Vector3(0, 0.0, 0), Vector3.ZERO, Vector3(1, 1, 1))
		Gfx.add(lo, Gfx.cyl(0.056, 0.052, 0.12), Gfx.mat(BRONZE if civ != 1 else LEATHER, 0.4, 0.3), Vector3(0, -0.2, 0))
		Gfx.add(lo, Gfx.sph(0.05), Gfx.mat(skin), Vector3(0, -0.31, 0))  # hand
	# weapon / shield holders (set by the specific builders)
	rig["wep"] = Gfx.pivot(rig["elR"], Vector3(0, -0.31, 0))
	rig["shield"] = Gfx.pivot(rig["elL"], Vector3(0, -0.2, 0))
	rig["handR"] = rig["wep"]
	return rig


static func infantry(civ: int) -> Dictionary:
	var rig := humanoid(civ, "infantry")
	var wep: Node3D = rig["wep"]
	var shield: Node3D = rig["shield"]
	match civ:
		0:  # spear with leaf bronze blade + tall wooden shield with hide
			Gfx.add(wep, Gfx.cyl(0.018, 0.018, 2.0, 8), Gfx.mat(WOOD, 0.8), Vector3(0.45, 0, 0), Vector3(0, 0, 90))
			Gfx.add(wep, Gfx.sph(0.05, 3.2, 10), Gfx.mat(BRONZE, 0.3, 0.5), Vector3(1.50, 0, 0), Vector3(0, 0, 90), Vector3(0.55, 1, 0.55))
			Gfx.add(wep, Gfx.cyl(0.024, 0.024, 0.07, 8), Gfx.mat(BRONZE, 0.3, 0.5), Vector3(1.36, 0, 0), Vector3(0, 0, 90))
			Gfx.add(shield, Gfx.box(Vector3(0.05, 0.62, 0.40)), Gfx.mat(Color(0.78, 0.66, 0.44), 0.9), Vector3(0.10, -0.05, -0.20))
			Gfx.add(shield, Gfx.cyl(0.20, 0.20, 0.05, 20), Gfx.mat(Color(0.78, 0.66, 0.44), 0.9), Vector3(0.10, 0.26, -0.20), Vector3(0, 0, 90) * 0.0 + Vector3(90, 0, 90), Vector3(1, 1, 1))
			Gfx.add(shield, Gfx.box(Vector3(0.055, 0.5, 0.06)), Gfx.mat(Color(0.25, 0.17, 0.1), 0.9), Vector3(0.115, -0.02, -0.20))
			Gfx.add(shield, Gfx.sph(0.05, 0.5), Gfx.mat(GOLD, 0.3, 0.5), Vector3(0.13, 0.0, -0.20))
		1:  # gladius + big red scutum
			Gfx.add(wep, Gfx.box(Vector3(0.62, 0.012, 0.055)), Gfx.mat(STEEL, 0.22, 0.6), Vector3(0.45, 0, 0))
			Gfx.add(wep, Gfx.box(Vector3(0.05, 0.05, 0.12)), Gfx.mat(BRONZE, 0.3, 0.5), Vector3(0.13, 0, 0))
			Gfx.add(wep, Gfx.cyl(0.016, 0.016, 0.14, 8), Gfx.mat(WOOD), Vector3(0.04, 0, 0), Vector3(0, 0, 90))
			Gfx.add(shield, Gfx.box(Vector3(0.06, 0.82, 0.52)), Gfx.mat(Color(0.72, 0.09, 0.09), 0.7), Vector3(0.13, -0.08, -0.22))
			Gfx.add(shield, Gfx.box(Vector3(0.07, 0.86, 0.04)), Gfx.mat(GOLD, 0.35, 0.4), Vector3(0.13, -0.08, -0.48))
			Gfx.add(shield, Gfx.box(Vector3(0.07, 0.86, 0.04)), Gfx.mat(GOLD, 0.35, 0.4), Vector3(0.13, -0.08, 0.04))
			Gfx.add(shield, Gfx.box(Vector3(0.07, 0.04, 0.52)), Gfx.mat(GOLD, 0.35, 0.4), Vector3(0.13, 0.33, -0.22))
			Gfx.add(shield, Gfx.box(Vector3(0.07, 0.04, 0.52)), Gfx.mat(GOLD, 0.35, 0.4), Vector3(0.13, -0.49, -0.22))
			Gfx.add(shield, Gfx.sph(0.09, 0.55), Gfx.mat(STEEL, 0.3, 0.5), Vector3(0.17, -0.08, -0.22))
		_:  # long spear + wicker rectangular spara shield
			Gfx.add(wep, Gfx.cyl(0.017, 0.017, 2.15, 8), Gfx.mat(WOOD, 0.8), Vector3(0.50, 0, 0), Vector3(0, 0, 90))
			Gfx.add(wep, Gfx.sph(0.04, 3.0, 10), Gfx.mat(STEEL, 0.25, 0.6), Vector3(1.64, 0, 0), Vector3(0, 0, 90), Vector3(0.6, 1, 0.6))
			Gfx.add(wep, Gfx.sph(0.035), Gfx.mat(GOLD, 0.3, 0.5), Vector3(-0.58, 0, 0))
			Gfx.add(shield, Gfx.box(Vector3(0.05, 0.74, 0.50)), Gfx.mat(Color(0.74, 0.60, 0.34), 0.95), Vector3(0.10, -0.06, -0.22))
			Gfx.add(shield, Gfx.box(Vector3(0.055, 0.70, 0.46)), Gfx.mat(Color(0.62, 0.48, 0.26), 0.95), Vector3(0.115, -0.06, -0.22), Vector3(0, 0, 0), Vector3(1, 1, 1))
			Gfx.add(shield, Gfx.box(Vector3(0.06, 0.74, 0.035)), Gfx.mat(trim_color(civ), 0.5, 0.3), Vector3(0.12, -0.06, -0.22))
			Gfx.add(shield, Gfx.box(Vector3(0.06, 0.035, 0.5)), Gfx.mat(trim_color(civ), 0.5, 0.3), Vector3(0.12, -0.06, -0.22))
	rig["kind"] = "infantry"
	return rig


static func trim_color(civ: int) -> Color:
	return [GOLD, Color(0.5, 0.06, 0.06), GOLD][civ]


static func archer(civ: int) -> Dictionary:
	var rig := humanoid(civ, "archer")
	var root: Node3D = rig["root"]
	var shield: Node3D = rig["shield"]
	var torso: Node3D = rig["torso"]
	# quiver on the back
	var qcol := LEATHER
	Gfx.add(torso, Gfx.cyl(0.055, 0.05, 0.42, 10), Gfx.mat(qcol, 0.9), Vector3(-0.17, 0.38, 0.09), Vector3(0, 0, 18))
	for k in range(4):
		Gfx.add(torso, Gfx.cyl(0.006, 0.006, 0.18, 6), Gfx.mat(Color(0.9, 0.88, 0.8)), Vector3(-0.22 - 0.005 * k, 0.62, 0.07 + 0.02 * k), Vector3(0, 0, 18))
		Gfx.add(torso, Gfx.sph(0.014), Gfx.mat(Color(0.8, 0.2, 0.2) if civ == 1 else Color(0.2, 0.4, 0.8)), Vector3(-0.235 - 0.005 * k, 0.70, 0.07 + 0.02 * k))
	# bow (held in the left hand): vertical arc in the XY plane, pivot at the hand (counter-rotated in pose())
	var bow := Gfx.pivot(rig["elL"], Vector3(0, -0.31, 0))
	var bcol := Color(0.42, 0.26, 0.12) if civ != 1 else Color(0.30, 0.20, 0.12)
	var pieces := 9
	for k in range(pieces):
		var u := float(k) / float(pieces - 1) * 2.0 - 1.0
		var y := u * 0.55
		var x := (1.0 - u * u) * 0.13
		var ang := rad_to_deg(atan2(2.0 * u * 0.13, 0.55))
		Gfx.add(bow, Gfx.cap(0.017, 0.16, 6), Gfx.mat(bcol, 0.7), Vector3(0.07 + x, y, 0), Vector3(0, 0, ang))
	Gfx.add(bow, Gfx.sph(0.03), Gfx.mat(LEATHER), Vector3(0.20, 0, 0))
	var tip_t := Gfx.pivot(bow, Vector3(0.07, 0.56, 0))
	var tip_b := Gfx.pivot(bow, Vector3(0.07, -0.56, 0))
	rig["bow"] = bow
	rig["tipT"] = tip_t
	rig["tipB"] = tip_b
	var str_top := Gfx.add(root, Gfx.box(Vector3(0.1, 0.006, 0.006)), Gfx.mat(Color(0.92, 0.9, 0.84), 0.9))
	var str_bot := Gfx.add(root, Gfx.box(Vector3(0.1, 0.006, 0.006)), Gfx.mat(Color(0.92, 0.9, 0.84), 0.9))
	rig["strT"] = str_top
	rig["strB"] = str_bot
	# nocked arrow (hidden when not drawing)
	var arrow := Gfx.pivot(rig["wep"])
	Gfx.add(arrow, Gfx.cyl(0.007, 0.007, 0.78, 6), Gfx.mat(Color(0.8, 0.7, 0.5)), Vector3(0.34, 0, 0), Vector3(0, 0, 90))
	Gfx.add(arrow, Gfx.cyl(0.0, 0.02, 0.07, 6), Gfx.mat(STEEL, 0.3, 0.6), Vector3(0.76, 0, 0), Vector3(0, 0, -90))
	Gfx.add(arrow, Gfx.box(Vector3(0.06, 0.003, 0.04)), Gfx.mat(Color(0.9, 0.9, 0.9)), Vector3(-0.03, 0, 0))
	rig["arrow"] = arrow
	rig["kind"] = "archer"
	return rig


static func rad_to_deg(r: float) -> float:
	return r * 180.0 / PI
