extends Node
## Contact sheet of imported .glb characters: rows = models, columns = animations.
func _ready() -> void:
	var files := ["Knight_Male", "Knight_Golden_Male", "Soldier_Male", "BlueSoldier_Male", "Viking_Male", "Ninja_Sand", "Pirate_Male", "Cowboy_Male"]
	var anims := [["Idle", 0.3], ["Walk", 0.25], ["SwordSlash", 0.35], ["Shoot_OneHanded", 0.4]]
	var cell := 280
	var vp := SubViewport.new()
	vp.size = Vector2i(cell, cell)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_4X
	add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.75, 0.4)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.75, 0.85)
	env.ambient_light_energy = 0.8
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.0
	vp.add_child(sun)
	sun.look_at_from_position(Vector3(-3, 6, 4), Vector3.ZERO)
	var cam := Camera3D.new()
	cam.fov = 35.0
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(0, 4.6, 4.6), Vector3(0, 0.75, 0))
	var sheet := Image.create(cell * anims.size(), cell * files.size(), false, Image.FORMAT_RGBA8)
	for r in range(files.size()):
		var scn: PackedScene = load("res://assets/chars/%s.fbx" % files[r])
		var inst: Node3D = scn.instantiate()
		vp.add_child(inst)
		_recolor(inst)
		var ap: AnimationPlayer = _find_ap(inst)
		print(files[r], " anims=", ap.get_animation_list(), " tris=", _tris(inst))
		for c in range(anims.size()):
			var an := _pick(ap, String(anims[c][0]))
			if an == "":
				continue
			ap.play(an)
			ap.seek(float(anims[c][1]) * ap.get_animation(an).length, true)
			ap.pause()
			await RenderingServer.frame_post_draw
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img := vp.get_texture().get_image()
			sheet.blit_rect(img, Rect2i(0, 0, cell, cell), Vector2i(c * cell, r * cell))
		inst.queue_free()
	sheet.save_png("/home/claude/artwork/chars_sheet.png")
	print("sheet saved")
	get_tree().quit()

func _find_ap(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var f := _find_ap(c)
		if f: return f
	return null

func _recolor(n: Node) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		for i in range(mi.mesh.get_surface_count()):
			var m := mi.mesh.surface_get_material(i)
			if m is StandardMaterial3D and (m as StandardMaterial3D).resource_name == "Skin":
				var nm := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
				nm.albedo_color = Color(0.93, 0.72, 0.55)
				mi.set_surface_override_material(i, nm)
	for c in n.get_children():
		_recolor(c)

func _tris(n: Node) -> int:
	var t := 0
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var m := (n as MeshInstance3D).mesh
		for i in range(m.get_surface_count()):
			var a := m.surface_get_arrays(i)
			t += (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	for c in n.get_children():
		t += _tris(c)
	return t

func _pick(ap: AnimationPlayer, suffix: String) -> String:
	for a in ap.get_animation_list():
		if String(a).ends_with(suffix):
			return a
	return ""
