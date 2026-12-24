extends Node
## Renders 3D models to transparent PNG frames (the 2.5D sprite pipeline).
## usage: godot --path <proj> --rendering-driver opengl3 res://tools/render/render_main.tscn -- --mode=preview|units|props --out=DIR [--ss=3]
const ELEV := 45.0          # camera elevation in degrees (45 -> ground y-scale 0.7071)
var out_dir := "/home/claude/artwork"
var mode := "preview"
var ss := 3                  # supersampling vs the final cell size
var cell := 96
var vp: SubViewport
var cam: Camera3D
var world: Node3D
var light: DirectionalLight3D


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out_dir = a.substr(6)
		if a.begins_with("--mode="): mode = a.substr(7)
		if a.begins_with("--ss="): ss = int(a.substr(5))
		if a.begins_with("--cell="): cell = int(a.substr(7))
	DirAccess.make_dir_recursive_absolute(out_dir)
	_setup()
	await get_tree().process_frame
	match mode:
		"preview": await _preview()
		"units": await _units()
		"props": await _props()
	get_tree().quit()


func _setup() -> void:
	vp = SubViewport.new()
	vp.size = Vector2i(cell * ss, cell * ss)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_4X
	add_child(vp)
	world = Node3D.new()
	vp.add_child(world)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.66, 0.70, 0.82)
	env.ambient_light_energy = 0.62
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 5.0
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	light = DirectionalLight3D.new()
	light.light_energy = 1.35
	light.light_color = Color(1.0, 0.95, 0.86)
	light.shadow_enabled = true
	light.shadow_bias = 0.03
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	light.directional_shadow_max_distance = 12.0
	world.add_child(light)
	light.look_at_from_position(Vector3(-4, 7, 4.5), Vector3.ZERO, Vector3.UP)
	var fill := DirectionalLight3D.new()
	fill.light_energy = 0.38
	fill.light_color = Color(0.7, 0.8, 1.0)
	world.add_child(fill)
	fill.look_at_from_position(Vector3(5, 3, -4), Vector3.ZERO, Vector3.UP)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.near = 0.1
	cam.far = 60.0
	world.add_child(cam)


## Frames the subject: ortho = view height in metres, hc = height of the look-at point.
func frame(ortho: float, hc: float) -> void:
	cam.size = ortho
	var e := deg_to_rad(ELEV)
	var target := Vector3(0, hc, 0)
	cam.position = target + Vector3(0, sin(e), cos(e)) * 25.0
	cam.look_at(target, Vector3.UP)


func grab() -> Image:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	return img


func _build(civ: int, ut: int) -> Dictionary:
	match ut:
		0: return GfxUnits.infantry(civ)
		1: return GfxUnits.archer(civ)
		_: return GfxCav.cavalry(civ)


const FRAME_PLAN := [
	# [anim, t]  : 6 walk, 1 idle, 4 attack, 3 death  => 14 frames
	["walk", 0.0], ["walk", 1.0 / 6.0], ["walk", 2.0 / 6.0], ["walk", 3.0 / 6.0], ["walk", 4.0 / 6.0], ["walk", 5.0 / 6.0],
	["idle", 0.0],
	["attack", 0.12], ["attack", 0.46], ["attack", 0.66], ["attack", 0.92],
	["death", 0.35], ["death", 0.7], ["death", 1.0],
]


func type_frame(ut: int) -> Array:
	# [ortho, hc]
	if ut == 2:
		return [4.4, 1.25]
	return [3.2, 1.05]


func _preview() -> void:
	# contact sheet: for each civ x type -> walk(1), idle, attack(2), death(2) in direction 0 (right) and 2 (towards camera)
	var sheet := Image.create(cell * 7, cell * 9 * 2, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.35, 0.5, 0.28, 1))
	var row := 0
	for civ in range(3):
		for ut in range(3):
			var rig := _build(civ, ut)
			world.add_child(rig["root"])
			var fr := type_frame(ut)
			frame(fr[0], fr[1])
			for dd in [0, 2]:
				var cols := [1, 6, 8, 9, 11, 12, 13]
				for ci in range(cols.size()):
					var fp: Array = FRAME_PLAN[cols[ci]]
					GfxPose.pose(rig, fp[0], fp[1])
					(rig["root"] as Node3D).rotation.y = -float(dd) * TAU / 8.0
					var img := await grab()
					img.resize(cell, cell, Image.INTERPOLATE_LANCZOS)
					sheet.blend_rect(img, Rect2i(0, 0, cell, cell), Vector2i(ci * cell, row * cell))
				row += 1
			(rig["root"] as Node3D).queue_free()
	sheet.save_png(out_dir + "/preview.png")
	print("preview saved")


func _units() -> void:
	var fdir := out_dir + "/frames"
	DirAccess.make_dir_recursive_absolute(fdir)
	var only := -1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="): only = int(a.substr(7))
	var n := 0
	for civ in range(3):
		for ut in range(3):
			if only >= 0 and only != civ * 3 + ut: continue
			var rig := _build(civ, ut)
			world.add_child(rig["root"])
			var fr := type_frame(ut)
			set_cell(int(round(float(fr[0]) * PPM)))
			frame(fr[0], fr[1])
			for d in range(8):
				(rig["root"] as Node3D).rotation.y = -float(d) * TAU / 8.0
				for f in range(FRAME_PLAN.size()):
					var fp: Array = FRAME_PLAN[f]
					GfxPose.pose(rig, fp[0], fp[1])
					(rig["root"] as Node3D).rotation.y = -float(d) * TAU / 8.0
					var img := await grab()
					img.save_png("%s/u_%d_%d_%d_%d.png" % [fdir, civ, ut, d, f])
					n += 1
			(rig["root"] as Node3D).queue_free()
	print("units saved ", n)


const PPM := 30.0   # source pixels per metre at the HIGH tier


func set_cell(c: int) -> void:
	cell = c
	vp.size = Vector2i(c * ss, c * ss)


func _props() -> void:
	var fdir := out_dir + "/props"
	DirAccess.make_dir_recursive_absolute(fdir)
	for sp in GfxProps.specs():
		var rig := GfxProps.build(sp[1], sp[2])
		world.add_child(rig)
		set_cell(int(round(float(sp[3]) * PPM)))
		frame(sp[3], sp[4])
		var img := await grab()
		img.save_png("%s/%s.png" % [fdir, sp[0]])
		rig.queue_free()
	print("props saved")
