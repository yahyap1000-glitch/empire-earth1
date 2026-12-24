class_name GfxPose
extends RefCounted
## Poses for every rig. t in [0,1). anim: walk | idle | attack | death

const ANIM_NODES := ["body", "hips", "torso", "head", "hipL", "kneeL", "hipR", "kneeR", "shL", "elL", "shR", "elR", "wep", "shield"]


static func reset(rig: Dictionary) -> void:
	for k in ANIM_NODES:
		if rig.has(k):
			var n: Node3D = rig[k]
			n.rotation = Vector3.ZERO
	(rig["body"] as Node3D).position = Vector3.ZERO
	(rig["body"] as Node3D).rotation = Vector3.ZERO
	if rig["kind"] == "cavalry":
		(rig["hips"] as Node3D).position = Vector3(0, 0.95, 0)
		(rig["neck"] as Node3D).rotation_degrees = Vector3(0, 0, -42)
		(rig["horse_head"] as Node3D).rotation_degrees = Vector3(0, 0, 40)
		(rig["tail"] as Node3D).rotation_degrees = Vector3(0, 0, 18)
		for lg in rig["legs"]:
			(lg[0] as Node3D).rotation = Vector3.ZERO
			(lg[1] as Node3D).rotation = Vector3.ZERO
		((rig["rider"] as Dictionary)["root"] as Node3D).position = Vector3(-0.02, 0.50, 0)
		((rig["rider"] as Dictionary)["root"] as Node3D).rotation = Vector3.ZERO
	else:
		(rig["hips"] as Node3D).position = Vector3(0, 0.95, 0)
	if rig.has("arrow"):
		(rig["arrow"] as Node3D).visible = false
	if rig.has("strT"):
		(rig["strT"] as Node3D).visible = false
		(rig["strB"] as Node3D).visible = false


static func _weapon_world(rig: Dictionary, world_angle: float) -> void:
	# keep the weapon at a given world pitch regardless of arm angles
	var sh := (rig["shR"] as Node3D).rotation.z
	var el := (rig["elR"] as Node3D).rotation.z
	var tz := (rig["torso"] as Node3D).rotation.z
	(rig["wep"] as Node3D).rotation.z = world_angle - sh - el - tz


static func pose(rig: Dictionary, anim: String, t: float) -> void:
	reset(rig)
	var kind: String = rig["kind"]
	match kind:
		"infantry": _infantry(rig, anim, t)
		"archer": _archer(rig, anim, t)
		"cavalry": _cavalry(rig, anim, t)


static func _walk_legs(rig: Dictionary, phi: float, amp: float = 0.62) -> void:
	var s := sin(phi)
	var c := cos(phi)
	(rig["hipL"] as Node3D).rotation.z = amp * s
	(rig["hipR"] as Node3D).rotation.z = -amp * s
	(rig["kneeL"] as Node3D).rotation.z = -(0.10 + 0.95 * maxf(0.0, c))
	(rig["kneeR"] as Node3D).rotation.z = -(0.10 + 0.95 * maxf(0.0, -c))


static func _infantry(rig: Dictionary, anim: String, t: float) -> void:
	var civ: int = rig["civ"]
	var hips: Node3D = rig["hips"]
	var torso: Node3D = rig["torso"]
	var phi := t * TAU
	var sword := civ == 1
	# base stance: shield forward on the left, weapon held on the right
	(rig["shL"] as Node3D).rotation.z = 0.55
	(rig["elL"] as Node3D).rotation.z = 1.15
	(rig["shR"] as Node3D).rotation.z = 0.30
	(rig["elR"] as Node3D).rotation.z = 1.25
	torso.rotation.z = 0.06
	var wep_angle := 0.55 if not sword else 0.25
	match anim:
		"walk":
			_walk_legs(rig, phi)
			hips.position.y = 0.935 + 0.035 * absf(sin(phi))
			torso.rotation.y = 0.10 * sin(phi)
			(rig["shL"] as Node3D).rotation.z += 0.05 * sin(phi)
			(rig["head"] as Node3D).rotation.y = -0.10 * sin(phi)
			(rig["shR"] as Node3D).rotation.z += 0.07 * -sin(phi)
		"idle":
			(rig["hipL"] as Node3D).rotation.z = 0.06
			(rig["hipR"] as Node3D).rotation.z = -0.06
			hips.position.y = 0.945
		"attack":
			# phase curve p: -0.6 (wind-up) -> 1 (thrust) -> 0 (recover)
			var p: float
			if t < 0.3:
				p = -0.6 * Gfx.smooth(t / 0.3)
			elif t < 0.55:
				p = lerpf(-0.6, 1.0, Gfx.smooth((t - 0.3) / 0.25))
			else:
				p = lerpf(1.0, 0.0, Gfx.smooth((t - 0.55) / 0.45))
			var pp := maxf(p, 0.0)
			var pw := maxf(-p, 0.0)
			(rig["shR"] as Node3D).rotation.z = 0.30 + 0.95 * pp - 0.55 * pw
			(rig["elR"] as Node3D).rotation.z = 1.25 - 1.15 * pp + 0.4 * pw
			(rig["shL"] as Node3D).rotation.z = 0.55 + (0.45 * pp if sword else 0.0)
			torso.rotation.z = 0.06 + 0.28 * pp - 0.12 * pw
			torso.rotation.y = 0.35 * pp - 0.2 * pw
			(rig["hipL"] as Node3D).rotation.z = 0.50 * pp - 0.1
			(rig["hipR"] as Node3D).rotation.z = -0.42 * pp + 0.1
			(rig["kneeL"] as Node3D).rotation.z = -0.35 * pp
			(rig["kneeR"] as Node3D).rotation.z = -0.15 * pp
			hips.position.y = 0.945 - 0.07 * pp
			wep_angle = lerpf(wep_angle, 0.05, pp) + 0.5 * pw
		"death":
			_death_humanoid(rig, t)
			return
	_weapon_world(rig, wep_angle)


static func _death_humanoid(rig: Dictionary, t: float) -> void:
	var k := Gfx.smooth(t)
	var body: Node3D = rig["body"]
	body.rotation.z = 1.50 * k
	body.rotation.x = 0.22 * k
	body.position.y = 0.16 * k
	(rig["hipL"] as Node3D).rotation.z = 0.3 * k
	(rig["hipR"] as Node3D).rotation.z = -0.2 * k
	(rig["kneeL"] as Node3D).rotation.z = -0.5 * k
	(rig["shL"] as Node3D).rotation.z = 1.9 * k
	(rig["shR"] as Node3D).rotation.z = 1.2 * k
	(rig["elR"] as Node3D).rotation.z = 0.5
	(rig["head"] as Node3D).rotation.z = 0.4 * k
	_weapon_world(rig, 1.2 * k)


static func _archer(rig: Dictionary, anim: String, t: float) -> void:
	var hips: Node3D = rig["hips"]
	var torso: Node3D = rig["torso"]
	var phi := t * TAU
	var bow: Node3D = rig["bow"]
	var raise := 0.0
	var draw := 0.0
	var show_arrow := false
	# rest: bow held low in the left hand, right hand near the hip
	(rig["shL"] as Node3D).rotation.z = 0.55
	(rig["elL"] as Node3D).rotation.z = 0.45
	(rig["shR"] as Node3D).rotation.z = 0.15
	(rig["elR"] as Node3D).rotation.z = 0.55
	torso.rotation.z = 0.04
	match anim:
		"walk":
			_walk_legs(rig, phi, 0.66)
			hips.position.y = 0.935 + 0.035 * absf(sin(phi))
			(rig["shR"] as Node3D).rotation.z += -0.35 * sin(phi)
			torso.rotation.y = 0.08 * sin(phi)
		"idle":
			(rig["hipL"] as Node3D).rotation.z = 0.06
			(rig["hipR"] as Node3D).rotation.z = -0.06
			hips.position.y = 0.945
		"attack":
			if t < 0.28:
				raise = Gfx.smooth(t / 0.28)
				draw = 0.0
			elif t < 0.72:
				raise = 1.0
				draw = Gfx.smooth((t - 0.28) / 0.44)
				show_arrow = true
			elif t < 0.80:
				raise = 1.0
				draw = 1.0 - Gfx.smooth((t - 0.72) / 0.08)
				show_arrow = draw > 0.5
			else:
				raise = 1.0 - Gfx.smooth((t - 0.8) / 0.2)
				draw = 0.0
			(rig["shL"] as Node3D).rotation.z = lerpf(0.55, 1.50, raise)
			(rig["shL"] as Node3D).rotation.y = -0.28 * raise
			(rig["elL"] as Node3D).rotation.z = lerpf(0.45, 0.04, raise)
			(rig["shR"] as Node3D).rotation.z = lerpf(0.15, 1.48, raise)
			(rig["shR"] as Node3D).rotation.y = 0.22 * raise
			(rig["elR"] as Node3D).rotation.z = lerpf(lerpf(0.55, 0.05, raise), -2.25, draw)
			(rig["hipL"] as Node3D).rotation.z = 0.22 * raise
			(rig["hipR"] as Node3D).rotation.z = -0.22 * raise
			torso.rotation.z = 0.04 - 0.07 * draw
			hips.position.y = 0.94
		"death":
			_death_humanoid(rig, t)
			(rig["bow"] as Node3D).rotation.z = 0.0
			bow.rotation.z = -((rig["shL"] as Node3D).rotation.z + (rig["elL"] as Node3D).rotation.z + (rig["body"] as Node3D).rotation.z)
			return
	# keep the bow vertical in world space, arrow pointing forward
	bow.rotation.z = -((rig["shL"] as Node3D).rotation.z + (rig["elL"] as Node3D).rotation.z + torso.rotation.z)
	var arrow: Node3D = rig["arrow"]
	arrow.visible = show_arrow
	arrow.rotation.z = -((rig["shR"] as Node3D).rotation.z + (rig["elR"] as Node3D).rotation.z + torso.rotation.z)
	arrow.rotation.y = -(rig["shR"] as Node3D).rotation.y
	# bow string follows the right hand while drawing
	var root: Node3D = rig["root"]
	var tt := root.to_local((rig["tipT"] as Node3D).global_position)
	var tb := root.to_local((rig["tipB"] as Node3D).global_position)
	var mid := (tt + tb) * 0.5
	var hand := root.to_local((rig["wep"] as Node3D).global_position)
	var h := mid.lerp(hand, draw)
	(rig["strT"] as Node3D).visible = true
	(rig["strB"] as Node3D).visible = true
	Gfx.segment(rig["strT"], tt, h, 0.008)
	Gfx.segment(rig["strB"], h, tb, 0.008)


static func _cavalry(rig: Dictionary, anim: String, t: float) -> void:
	var phi := t * TAU
	var body: Node3D = rig["body"]
	var legs: Array = rig["legs"]
	var neck: Node3D = rig["neck"]
	var hh: Node3D = rig["horse_head"]
	var tail: Node3D = rig["tail"]
	var rider: Dictionary = rig["rider"]
	var hips: Node3D = rig["hips"]
	var torso: Node3D = rig["torso"]
	# rider seated: thighs forward, knees bent, hands on the lance
	(rig["hipL"] as Node3D).rotation.z = 1.05
	(rig["hipR"] as Node3D).rotation.z = 1.05
	(rig["kneeL"] as Node3D).rotation.z = -1.55
	(rig["kneeR"] as Node3D).rotation.z = -1.55
	hips.position.y = 0.95
	(rig["shL"] as Node3D).rotation.z = 0.7
	(rig["elL"] as Node3D).rotation.z = 0.9
	(rig["shR"] as Node3D).rotation.z = 0.45
	(rig["elR"] as Node3D).rotation.z = 1.1
	var wep_angle := 0.30
	torso.rotation.z = 0.05
	match anim:
		"walk":
			# canter: diagonal legs with a rocking body
			var ph := [0.0, 0.5, 0.35, 0.85]
			for k in range(4):
				var a: float = sin(phi + float(ph[k]) * TAU)
				var c: float = cos(phi + float(ph[k]) * TAU)
				(legs[k][0] as Node3D).rotation.z = 0.75 * a
				(legs[k][1] as Node3D).rotation.z = -(0.15 + 1.0 * maxf(0.0, c))
			body.position.y = 0.07 * absf(sin(phi))
			body.rotation.z = 0.04 * sin(phi + 0.5)
			neck.rotation_degrees.z = -42 + 5 * sin(phi + 1.0)
			tail.rotation_degrees.z = 18 + 12 * sin(phi)
			torso.rotation.z = 0.05 + 0.05 * sin(phi)
		"idle":
			neck.rotation_degrees.z = -38
			(legs[0][0] as Node3D).rotation.z = 0.08
		"attack":
			var p: float
			if t < 0.3:
				p = -0.5 * Gfx.smooth(t / 0.3)
			elif t < 0.55:
				p = lerpf(-0.5, 1.0, Gfx.smooth((t - 0.3) / 0.25))
			else:
				p = lerpf(1.0, 0.0, Gfx.smooth((t - 0.55) / 0.45))
			var pp := maxf(p, 0.0)
			var pw := maxf(-p, 0.0)
			var ph2 := [0.0, 0.5, 0.35, 0.85]
			for k in range(4):
				var a2: float = sin(phi * 0.5 + float(ph2[k]) * TAU)
				(legs[k][0] as Node3D).rotation.z = 0.55 * a2
				(legs[k][1] as Node3D).rotation.z = -(0.2 + 0.7 * maxf(0.0, cos(phi * 0.5 + float(ph2[k]) * TAU)))
			body.rotation.z = -0.07 * pp
			neck.rotation_degrees.z = -42 + 14 * pp
			(rig["shR"] as Node3D).rotation.z = 0.45 + 0.65 * pp - 0.3 * pw
			(rig["elR"] as Node3D).rotation.z = 1.1 - 1.0 * pp + 0.3 * pw
			torso.rotation.z = 0.05 + 0.22 * pp - 0.1 * pw
			torso.rotation.y = 0.28 * pp
			wep_angle = lerpf(0.30, -0.05, pp) + 0.35 * pw
		"death":
			var k2 := Gfx.smooth(t)
			body.rotation.x = 1.45 * k2
			body.position.y = 0.34 * k2
			body.position.z = 0.35 * k2
			for k in range(4):
				(legs[k][0] as Node3D).rotation.z = 0.5 * k2 * (1 if k % 2 == 0 else -1)
				(legs[k][1] as Node3D).rotation.z = -0.9 * k2
			neck.rotation_degrees.z = -42 + 30 * k2
			(rider["root"] as Node3D).position = Vector3(-0.2 * k2, 0.50 + 0.1 * k2, -0.35 * k2)
			(rider["root"] as Node3D).rotation.x = -0.5 * k2
			(rig["shL"] as Node3D).rotation.z = 1.8 * k2
			(rig["shR"] as Node3D).rotation.z = 1.3 * k2
			wep_angle = 1.0 * k2
	_weapon_world(rig, wep_angle)
