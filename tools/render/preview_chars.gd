extends Node
## Preview of the civ units: rows = civ*type, columns = poses.  usage: --rig=0 (infantry+archer)
func _ready() -> void:
	var cell := 300
	var combos: Array = [[0, 0], [0, 1], [1, 0], [1, 1], [2, 0], [2, 1]]
	var poses := [["Idle", 0.3, 0.0], ["Walk", 0.25, 0.0], ["Walk", 0.25, 70.0], ["Punch", 0.35, 0.0], ["Shoot_OneHanded", 0.5, 0.0], ["Defeat", 0.95, 0.0]]
	var vp := SubViewport.new()
	vp.size = Vector2i(cell, cell)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_4X
	add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.5, 0.75, 0.35)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.8, 0.9)
	env.ambient_light_energy = 0.8
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	vp.add_child(sun)
	sun.look_at_from_position(Vector3(-3, 6, 4), Vector3.ZERO)
	var cam := Camera3D.new()
	cam.fov = 32.0
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(0, 4.2, 4.4), Vector3(0, 0.85, 0))
	var sheet := Image.create(cell * poses.size(), cell * combos.size(), false, Image.FORMAT_RGBA8)
	for r in range(combos.size()):
		var d := GfxChars.build(combos[r][0], combos[r][1])
		var root: Node3D = d["root"]
		vp.add_child(root)
		var ap: AnimationPlayer = d["ap"]
		for c in range(poses.size()):
			var an := GfxChars.anim_name(ap, poses[c][0])
			ap.play(an)
			ap.seek(float(poses[c][1]) * ap.get_animation(an).length, true)
			ap.pause()
			root.rotation_degrees.y = poses[c][2]
			for i in range(3):
				await RenderingServer.frame_post_draw
			sheet.blit_rect(vp.get_texture().get_image(), Rect2i(0, 0, cell, cell), Vector2i(c * cell, r * cell))
		root.queue_free()
	sheet.save_png("/home/claude/artwork/units_sheet.png")
	print("sheet saved")
	get_tree().quit()
