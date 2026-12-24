class_name BattleView3D
extends Node3D
## Real-3D battlefield renderer (camera looks down at the field).
##   * every soldier is drawn from a pre-baked, vertex-coloured mesh per (civ, type, animation frame),
##     batched with MultiMeshes (one draw call per used mesh) -> no per-soldier nodes
##   * terrain (mountains / forest hills / dunes) is generated from the biome, props are chunked MultiMeshes
##   * a castle model is placed behind the defending (or enemy) army depending on the mission
## The simulation stays 2D: sim (x, y) px  ->  world (x, 0, y) * S metres.

const S := 0.06                 # metres per simulation pixel
const FRAMES := 14
const F_WALK := 0
const F_IDLE := 6
const F_ATTACK := 7
const F_DEATH := 11
const PITCH := 58.0             # camera pitch in degrees
const FOV := 48.0
const UNIT_SCALE := 1.5         # soldiers are drawn slightly larger than life so details stay readable

var sim: BattleSim
var camera: Camera3D
var biome := "plain"
var fortress := "none"          # none | defend | attack
var cam_target := Vector2.ZERO  # sim coordinates
var cam_dist := 44.0
var selected_group := -1
var show_health_bars_force := false
var marker_pos := Vector2.ZERO  # sim coordinates
var marker_age := 99.0
var draw_ms_sum := 0.0
var draw_frames := 0
var draw_ms_last := 0.0
var stat_drawn := 0
var stat_culled := 0
var stat_lod_dot := 0
var stat_lod_static := 0
var stat_lod_anim := 0
var castle_side := 0            # -1 left, 1 right, 0 none
var tri_estimate := 0

var _prof: Dictionary
var _anim_t := 0.0
var _sun: DirectionalLight3D
var _env: Environment
var _mm: Array = []               # key = (civ*3+ut)*FRAMES + frame -> MultiMesh
var _counts := PackedInt32Array()
var _ring_mm: MultiMesh
var _blob_mm: MultiMesh
var _arrow_mm: MultiMesh
var _fx_mm: MultiMesh
var _marker: MeshInstance3D
var _decor: Array = []            # [MultiMeshInstance3D, total_count]
var _team_cols: Array[Color] = []
var _bars: Control
var _terrain_noise := FastNoiseLite.new()
var _noise2 := FastNoiseLite.new()
var _W := 0.0                     # playfield size in metres
var _H := 0.0
var _flat: Array = []             # flat rects [x0, z0, x1, z1]
var _mesh_cache := {}


func setup(s: BattleSim, biome_name: String, fort: String, ui_parent: Control) -> void:
	sim = s
	biome = biome_name
	fortress = fort
	_W = sim.world_w * S
	_H = sim.world_h * S
	for t in range(3):
		_team_cols.append(Cfg.team_color(t))
	_flat = [[0.0, 0.0, _W, _H]]
	if fortress != "none":
		# defend: castle behind the player's army (left); attack: behind the enemy (right)
		castle_side = -1 if fortress == "defend" else 1
		if castle_side < 0:
			_flat.append([-50.0, _H * 0.5 - 38.0, 0.0, _H * 0.5 + 38.0])
		else:
			_flat.append([_W, _H * 0.5 - 38.0, _W + 50.0, _H * 0.5 + 38.0])
	_terrain_noise.seed = 11 + sim.seed_value
	_terrain_noise.frequency = 0.022
	_terrain_noise.fractal_octaves = 4
	_noise2.seed = 91 + sim.seed_value
	_noise2.frequency = 0.045
	_noise2.fractal_octaves = 3
	_build_environment()
	camera = Camera3D.new()
	camera.fov = FOV
	camera.near = 1.0
	camera.far = 420.0
	add_child(camera)
	camera.current = true
	_build_terrain()
	_build_props()
	if castle_side != 0:
		_build_castle()
	_build_units()
	_build_misc()
	_bars = Control.new()
	_bars.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bars.draw.connect(_draw_bars)
	ui_parent.add_child(_bars)
	apply_profile()
	Perf.profile_changed.connect(func(_n, _r): apply_profile())
	set_camera(Vector2(sim.world_w * 0.5, sim.world_h * 0.5), cam_dist)


# ------------------------------------------------------------------ camera
func cam_limits() -> Rect2:
	var x0 := -22.0 if castle_side < 0 else 0.0
	var x1 := _W + (22.0 if castle_side > 0 else 0.0)
	return Rect2(x0 / S, -4.0 / S, (x1 - x0) / S, (_H + 8.0) / S)


func set_camera(target: Vector2, dist: float) -> void:
	cam_dist = clampf(dist, 16.0, 95.0)
	var lim := cam_limits()
	cam_target = Vector2(clampf(target.x, lim.position.x, lim.end.x), clampf(target.y, lim.position.y, lim.end.y))
	var t := Vector3(cam_target.x * S, 0.0, cam_target.y * S)
	var p := deg_to_rad(PITCH)
	camera.position = t + Vector3(0.0, sin(p), cos(p)) * cam_dist
	camera.look_at(t, Vector3.UP)


func screen_to_sim(pos: Vector2) -> Vector2:
	var o := camera.project_ray_origin(pos)
	var n := camera.project_ray_normal(pos)
	if absf(n.y) < 0.0001:
		return cam_target
	var t := -o.y / n.y
	var p := o + n * t
	return Vector2(p.x / S, p.z / S)


func sim_to_screen(p: Vector2, h: float = 0.0) -> Vector2:
	return camera.unproject_position(Vector3(p.x * S, h, p.y * S))


func metres_per_pixel() -> float:
	return 2.0 * cam_dist * tan(deg_to_rad(FOV * 0.5)) / maxf(1.0, get_viewport().get_visible_rect().size.y)


# ------------------------------------------------------------------ environment / light
func _build_environment() -> void:
	_env = Environment.new()
	var sky := ProceduralSkyMaterial.new()
	var top := Color(0.30, 0.48, 0.78)
	var hor := Color(0.70, 0.80, 0.90)
	var fog := Color(0.68, 0.76, 0.84)
	var sun_col := Color(1.0, 0.95, 0.85)
	var fog_d := 0.0012
	match biome:
		"desert":
			top = Color(0.42, 0.58, 0.82); hor = Color(0.93, 0.85, 0.68); fog = Color(0.90, 0.80, 0.62); sun_col = Color(1.0, 0.93, 0.78); fog_d = 0.0016
		"mountains":
			top = Color(0.27, 0.42, 0.68); hor = Color(0.70, 0.76, 0.84); fog = Color(0.66, 0.72, 0.80); fog_d = 0.0016
		"forest":
			top = Color(0.30, 0.50, 0.74); hor = Color(0.66, 0.78, 0.82); fog = Color(0.60, 0.72, 0.70); fog_d = 0.0016
	sky.sky_top_color = top
	sky.sky_horizon_color = hor
	sky.ground_horizon_color = hor
	sky.ground_bottom_color = fog
	var sk := Sky.new()
	sk.sky_material = sky
	_env.background_mode = Environment.BG_SKY
	_env.sky = sk
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.62, 0.68, 0.80)
	_env.ambient_light_energy = 0.8
	_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_env.tonemap_exposure = 1.0
	_env.tonemap_white = 4.0
	_env.fog_enabled = true
	_env.fog_light_color = fog
	_env.fog_density = fog_d
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	_sun = DirectionalLight3D.new()
	_sun.light_color = sun_col
	_sun.light_energy = 1.0
	_sun.shadow_enabled = true
	_sun.shadow_bias = 0.04
	_sun.shadow_normal_bias = 1.0
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sun.directional_shadow_max_distance = 110.0
	add_child(_sun)
	_sun.look_at_from_position(Vector3(-30, 44, 24), Vector3.ZERO, Vector3.UP)
	var fill := DirectionalLight3D.new()
	fill.light_energy = 0.3
	fill.light_color = Color(0.75, 0.82, 1.0)
	fill.shadow_enabled = false
	add_child(fill)
	fill.look_at_from_position(Vector3(30, 20, -24), Vector3.ZERO, Vector3.UP)


func apply_profile() -> void:
	_prof = Perf.profile()
	var sh := String(_prof["shadow"])
	var vp := get_viewport()
	_sun.shadow_enabled = sh != "minimal"
	if sh == "advanced":
		RenderingServer.directional_shadow_atlas_set_size(4096, true)
	elif sh == "reduced":
		RenderingServer.directional_shadow_atlas_set_size(2048, true)
	_sun.directional_shadow_max_distance = 110.0 if sh == "advanced" else 80.0
	vp.msaa_3d = int(_prof.get("msaa_3d", 0))
	vp.scaling_3d_scale = float(_prof.get("render_scale", 1.0))
	var density := float(_prof.get("decor_density", 1.0))
	for d in _decor:
		var mm: MultiMesh = (d[0] as MultiMeshInstance3D).multimesh
		mm.visible_instance_count = int(round(float(d[1]) * density))
	var cast := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if sh != "minimal" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for k in range(_mm.size()):
		if _mm[k] != null and _mm_inst.has(k):
			(_mm_inst[k] as GeometryInstance3D).cast_shadow = cast
	if _blob_inst:
		_blob_inst.visible = sh == "minimal"
	sim.vfx_scale = float(_prof["vfx_scale"])
	sim.corpses_enabled = bool(_prof["corpses"])


# ------------------------------------------------------------------ terrain
func _dist_flat(x: float, z: float) -> float:
	var best := 1.0e9
	for r in _flat:
		var dx := maxf(maxf(r[0] - x, 0.0), x - r[2])
		var dz := maxf(maxf(r[1] - z, 0.0), z - r[3])
		best = minf(best, sqrt(dx * dx + dz * dz))
	return best


func height_at(x: float, z: float) -> float:
	var d := _dist_flat(x, z)
	var ramp := smoothstep(2.0, 34.0, d)
	if ramp <= 0.0:
		return 0.0
	var n := _terrain_noise.get_noise_2d(x, z)
	var n2 := _noise2.get_noise_2d(x * 1.7, z * 1.7)
	var h := 0.0
	match biome:
		"mountains":
			var ridge := 1.0 - absf(n)
			h = ramp * (4.0 + 34.0 * pow(ridge, 2.2)) + smoothstep(0.0, 14.0, d) * 2.0 * n2
		"forest":
			h = ramp * (4.0 + 11.0 * (0.5 + 0.5 * n)) + smoothstep(0.0, 10.0, d) * 1.2 * n2
		"desert":
			var dune := sin((x * 0.55 + z * 0.25 + n * 9.0) * 0.32) * 0.5 + 0.5
			h = ramp * (2.5 + 7.5 * (0.5 + 0.5 * n)) + ramp * 3.0 * dune
		_:
			h = ramp * (2.0 + 7.0 * (0.5 + 0.5 * n)) + smoothstep(0.0, 8.0, d) * 0.8 * n2
	return h


func _terrain_color(x: float, z: float, h: float, ny: float) -> Color:
	var n := _noise2.get_noise_2d(x, z) * 0.5 + 0.5
	var d := _dist_flat(x, z)
	var c := Color.WHITE
	var patch := smoothstep(0.55, 0.68, _terrain_noise.get_noise_2d(x * 0.6 + 40.0, z * 0.6) * 0.5 + 0.5)
	match biome:
		"desert":
			c = Color(0.66, 0.52, 0.30).lerp(Color(0.72, 0.58, 0.34), n)
			c = c.lerp(Color(0.56, 0.43, 0.24), clampf((0.88 - ny) * 4.0, 0.0, 1.0))
			c = c.lerp(Color(0.52, 0.42, 0.30), patch * 0.55)
			c = c.lerp(Color(0.52, 0.44, 0.36), clampf((0.72 - ny) * 4.0, 0.0, 1.0) * 0.8)
		"mountains":
			c = Color(0.38, 0.42, 0.24).lerp(Color(0.46, 0.47, 0.28), n)
			c = c.lerp(Color(0.46, 0.40, 0.32), patch * 0.6)
			c = c.lerp(Color(0.42, 0.40, 0.38), clampf((0.90 - ny) * 5.0, 0.0, 1.0))
			c = c.lerp(Color(0.34, 0.33, 0.32), smoothstep(10.0, 26.0, h) * 0.6)
			c = c.lerp(Color(0.95, 0.96, 0.98), smoothstep(21.0, 27.0, h + n * 4.0) * clampf(0.5 + ny, 0.0, 1.0))
		"forest":
			c = Color(0.20, 0.38, 0.14).lerp(Color(0.28, 0.47, 0.17), n)
			c = c.lerp(Color(0.34, 0.28, 0.18), patch * 0.55)
			c = c.lerp(Color(0.40, 0.38, 0.34), clampf((0.82 - ny) * 4.0, 0.0, 1.0) * 0.8)
			c = c.lerp(Color(0.16, 0.30, 0.12), smoothstep(2.0, 12.0, h) * 0.5)
		_:
			c = Color(0.36, 0.56, 0.20).lerp(Color(0.46, 0.64, 0.25), n)
			c = c.lerp(Color(0.52, 0.44, 0.28), patch * 0.5)
			c = c.lerp(Color(0.45, 0.42, 0.38), clampf((0.80 - ny) * 4.0, 0.0, 1.0) * 0.8)
	var k := 0.94 + 0.12 * _noise2.get_noise_2d(x * 5.0, z * 5.0)
	return Color(c.r * k, c.g * k, c.b * k, 1.0)


func _build_terrain() -> void:
	var step := 1.6
	var x0 := -110.0
	var x1 := _W + 110.0
	var z0 := -90.0
	var z1 := _H + 90.0
	var nx := int((x1 - x0) / step) + 1
	var nz := int((z1 - z0) / step) + 1
	var hs := PackedFloat32Array()
	hs.resize(nx * nz)
	for j in range(nz):
		for i in range(nx):
			hs[j * nx + i] = height_at(x0 + i * step, z0 + j * step)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	verts.resize(nx * nz)
	norms.resize(nx * nz)
	cols.resize(nx * nz)
	for j in range(nz):
		for i in range(nx):
			var h := hs[j * nx + i]
			var hl := hs[j * nx + maxi(i - 1, 0)]
			var hr := hs[j * nx + mini(i + 1, nx - 1)]
			var hu := hs[maxi(j - 1, 0) * nx + i]
			var hd := hs[mini(j + 1, nz - 1) * nx + i]
			var nrm := Vector3(hl - hr, 2.0 * step, hu - hd).normalized()
			var x := x0 + i * step
			var z := z0 + j * step
			verts[j * nx + i] = Vector3(x, h, z)
			norms[j * nx + i] = nrm
			cols[j * nx + i] = _terrain_color(x, z, h, nrm.y)
	var idx := PackedInt32Array()
	idx.resize((nx - 1) * (nz - 1) * 6)
	var q := 0
	for j in range(nz - 1):
		for i in range(nx - 1):
			var a := j * nx + i
			idx[q] = a; idx[q + 1] = a + 1; idx[q + 2] = a + nx
			idx[q + 3] = a + 1; idx[q + 4] = a + nx + 1; idx[q + 5] = a + nx
			q += 6
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 1.0
	mat.metallic_specular = 0.1
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


# ------------------------------------------------------------------ props (static scenery)
func _mesh(name: String) -> Mesh:
	if not _mesh_cache.has(name):
		_mesh_cache[name] = load("res://assets/models/%s.res" % name)
	return _mesh_cache[name]


func _prop_material() -> Material:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.8
	return m


## Builds chunked MultiMeshes: items = Array of [model, Transform3D, Color]
func _place(items: Array, decor: bool, vis_end: float = 170.0) -> void:
	var chunks := {}
	for it in items:
		var o: Vector3 = (it[1] as Transform3D).origin
		var key := Vector3i(int(floor(o.x / 26.0)), int(it[3]), int(floor(o.z / 26.0)))
		if not chunks.has(key):
			chunks[key] = []
		(chunks[key] as Array).append(it)
	var mat := _prop_material()
	var models := {}
	for key in chunks.keys():
		# group by model inside the chunk
		var by := {}
		for it in chunks[key]:
			var nm: String = it[0]
			if not by.has(nm):
				by[nm] = []
			(by[nm] as Array).append(it)
		for nm in by.keys():
			var arr: Array = by[nm]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = _mesh(nm)
			mm.instance_count = arr.size()
			for i in range(arr.size()):
				mm.set_instance_transform(i, arr[i][1])
				mm.set_instance_color(i, arr[i][2])
			var inst := MultiMeshInstance3D.new()
			inst.multimesh = mm
			inst.material_override = mat
			inst.visibility_range_end = vis_end
			inst.visibility_range_end_margin = 20.0
			inst.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			add_child(inst)
			if decor:
				_decor.append([inst, arr.size()])
			tri_estimate += arr.size() * 400


func _xf(pos: Vector3, yaw: float, sc: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(sc, sc, sc)), pos)


func _build_props() -> void:
	var rr := RandomNumberGenerator.new()
	rr.seed = 1234 + sim.seed_value
	var items_game: Array = []
	var items_decor: Array = []
	# --- obstacles from the simulation (these block soldiers)
	var oi := 0
	for o in sim.obstacles:
		oi += 1
		var kind: String = o["kind"]
		var r: float = float(o["r"]) * S
		var pos := Vector3(float(o["x"]) * S, 0.0, float(o["y"]) * S)
		var yaw := rr.randf() * TAU
		var tint := Color(1, 1, 1, 1)
		var nm := ""
		var sc := 1.0
		if kind == "tree":
			match biome:
				"desert":
					if oi % 3 == 0:
						nm = "cactus"; sc = r / 1.6
					else:
						nm = "palm_%d" % (oi % 2); sc = r / 2.0
				"mountains":
					nm = "pine_%d" % (oi % 2) if oi % 3 != 0 else "dead_tree"
					sc = r / 2.0
				"forest":
					nm = "pine_%d" % (oi % 2) if oi % 2 == 0 else "oak_%d" % (oi % 3)
					sc = r / 2.0
				_:
					nm = "oak_%d" % (oi % 3) if oi % 3 != 0 else "pine_%d" % (oi % 2)
					sc = r / 2.0
			tint = Color(1, 1, 1).lerp(Color(0.85, 1.0, 0.8), rr.randf())
		else:
			nm = "boulder_%d" % (oi % 3) if biome == "mountains" else "rock_%d" % (oi % 3)
			sc = r / (1.9 if biome == "mountains" else 1.3)
			if biome == "desert":
				tint = Color(1.12, 0.98, 0.78)
		items_game.append([nm, _xf(pos, yaw, sc), tint, 0])
	_place(items_game, false)
	# --- decoration around the playfield (never inside it)
	var area := Rect2(-100.0, -80.0, _W + 200.0, _H + 160.0)
	var count := 0
	var target := 0
	match biome:
		"forest": target = 520
		"mountains": target = 110
		"desert": target = 90
		_: target = 150
	var tries := 0
	while count < target and tries < target * 12:
		tries += 1
		var x := rr.randf_range(area.position.x, area.end.x)
		var z := rr.randf_range(area.position.y, area.end.y)
		var d := _dist_flat(x, z)
		if d < 1.5 or d > 80.0:
			continue
		var h := height_at(x, z)
		if biome == "mountains" and h > 17.0:
			continue
		var yaw2 := rr.randf() * TAU
		var tint2 := Color(1, 1, 1).lerp(Color(0.8, 1.0, 0.75), rr.randf())
		var nm2 := ""
		var sc2 := rr.randf_range(0.85, 1.5)
		match biome:
			"forest":
				nm2 = "pine_%d" % rr.randi_range(0, 1) if rr.randf() < 0.72 else "oak_%d" % rr.randi_range(0, 2)
				sc2 = rr.randf_range(0.9, 1.6)
			"mountains":
				var u := rr.randf()
				if u < 0.55:
					nm2 = "boulder_%d" % rr.randi_range(0, 2); sc2 = rr.randf_range(0.8, 2.0)
				elif u < 0.85:
					nm2 = "pine_%d" % rr.randi_range(0, 1)
				else:
					nm2 = "dead_tree"
			"desert":
				var u2 := rr.randf()
				if u2 < 0.38:
					nm2 = "palm_%d" % rr.randi_range(0, 1)
				elif u2 < 0.6:
					nm2 = "cactus"; sc2 = rr.randf_range(0.8, 1.3)
				else:
					nm2 = "rock_%d" % rr.randi_range(0, 2); sc2 = rr.randf_range(0.8, 1.8); tint2 = Color(1.12, 0.98, 0.78)
			_:
				var u3 := rr.randf()
				if u3 < 0.5:
					nm2 = "oak_%d" % rr.randi_range(0, 2)
				elif u3 < 0.75:
					nm2 = "pine_%d" % rr.randi_range(0, 1)
				else:
					nm2 = "rock_%d" % rr.randi_range(0, 2); sc2 = rr.randf_range(0.8, 1.6)
		items_decor.append([nm2, _xf(Vector3(x, h - 0.15, z), yaw2, sc2), tint2, 1])
		count += 1
	# --- mountain peaks (silhouettes) along the ridge
	if biome == "mountains":
		for i in range(70):
			var x3 := rr.randf_range(area.position.x, area.end.x)
			var z3 := rr.randf_range(area.position.y, area.end.y)
			var d3 := _dist_flat(x3, z3)
			if d3 < 22.0 or d3 > 90.0:
				continue
			var h3 := height_at(x3, z3)
			if h3 < 9.0:
				continue
			items_decor.append(["peak_%d" % rr.randi_range(0, 2), _xf(Vector3(x3, h3 - 1.0, z3), rr.randf() * TAU, rr.randf_range(0.8, 1.4)), Color(1, 1, 1), 1])
	# --- ground clutter inside the playfield (small, non-blocking): rocks / bushes
	var clutter := 0
	var ctarget := 70 if biome != "desert" else 40
	tries = 0
	while clutter < ctarget and tries < 600:
		tries += 1
		var x4 := rr.randf_range(1.0, _W - 1.0)
		var z4 := rr.randf_range(1.0, _H - 1.0)
		if sim.is_blocked(x4 / S, z4 / S):
			continue
		var small := rr.randf() < (0.5 if biome != "desert" else 0.9)
		if small:
			items_decor.append(["rock_%d" % rr.randi_range(0, 2), _xf(Vector3(x4, 0.0, z4), rr.randf() * TAU, rr.randf_range(0.18, 0.34)), Color(1.12, 0.98, 0.8) if biome == "desert" else Color.WHITE, 1])
		else:
			items_decor.append(["bush_%d" % rr.randi_range(0, 1), _xf(Vector3(x4, 0.0, z4), rr.randf() * TAU, rr.randf_range(0.55, 0.9)), Color.WHITE, 1])
		clutter += 1
	# shuffle so a lower decor_density hides a random subset
	for i in range(items_decor.size() - 1, 0, -1):
		var j := rr.randi_range(0, i)
		var tmp = items_decor[i]
		items_decor[i] = items_decor[j]
		items_decor[j] = tmp
	_place(items_decor, true)


func _build_castle() -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh("castle")
	mi.material_override = _prop_material()
	var sgn := float(castle_side)
	mi.position = Vector3(0.0 if castle_side < 0 else _W, 0.0, _H * 0.5)
	mi.rotation.y = PI * 0.5 if castle_side < 0 else -PI * 0.5
	mi.position.x += -0.3 * sgn
	add_child(mi)
	tri_estimate += 7500


# ------------------------------------------------------------------ units
var _mm_inst := {}
var _blob_inst: MultiMeshInstance3D


func _build_units() -> void:
	var civs := {}
	for t in range(sim.team_count):
		civs[sim.team_civ[t]] = true
	var cap := Cfg.max_total_soldiers + 8
	_mm.resize(9 * FRAMES)
	_counts.resize(9 * FRAMES)
	var mat := _prop_material()
	var big := AABB(Vector3(-20, -6, -20), Vector3(_W + 40.0, 24.0, _H + 40.0))
	for civ in civs.keys():
		for ut in range(3):
			for f in range(FRAMES):
				var key := (int(civ) * 3 + ut) * FRAMES + f
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = load("res://assets/models/u_%d_%d_%d.res" % [civ, ut, f])
				mm.instance_count = cap
				mm.visible_instance_count = 0
				var inst := MultiMeshInstance3D.new()
				inst.multimesh = mm
				inst.material_override = mat
				inst.custom_aabb = big
				add_child(inst)
				_mm[key] = mm
				_mm_inst[key] = inst


func _quad_mm(tex: Texture2D, count: int, y_up: bool) -> MultiMeshInstance3D:
	var pm := PlaneMesh.new()
	pm.size = Vector2(1, 1)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = tex
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = false
	mat.render_priority = 1
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = pm
	mm.instance_count = count
	mm.visible_instance_count = 0
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.custom_aabb = AABB(Vector3(-20, -2, -20), Vector3(_W + 40.0, 6.0, _H + 40.0))
	add_child(inst)
	return inst


func _build_misc() -> void:
	var cap := Cfg.max_total_soldiers + 8
	var ri := _quad_mm(load("res://assets/sprites/ring.png"), cap + 8, true)
	_ring_mm = ri.multimesh
	_blob_inst = _quad_mm(load("res://assets/sprites/shadow.png"), cap, true)
	_blob_mm = _blob_inst.multimesh
	# arrows
	var am := BoxMesh.new()
	am.size = Vector3(1.1, 0.05, 0.05)
	var amat := StandardMaterial3D.new()
	amat.albedo_color = Color(0.85, 0.78, 0.6)
	amat.roughness = 0.8
	_arrow_mm = MultiMesh.new()
	_arrow_mm.transform_format = MultiMesh.TRANSFORM_3D
	_arrow_mm.mesh = am
	_arrow_mm.instance_count = int(Cfg.data["performance"]["projectile_pool"])
	_arrow_mm.visible_instance_count = 0
	var ai := MultiMeshInstance3D.new()
	ai.multimesh = _arrow_mm
	ai.material_override = amat
	ai.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ai.custom_aabb = AABB(Vector3(-20, -2, -20), Vector3(_W + 40.0, 20.0, _H + 40.0))
	add_child(ai)
	# effects: billboard puffs / sparks
	var qm := QuadMesh.new()
	qm.size = Vector2(1, 1)
	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fmat.billboard_keep_scale = true
	fmat.albedo_texture = load("res://assets/sprites/dot.png")
	fmat.vertex_color_use_as_albedo = true
	_fx_mm = MultiMesh.new()
	_fx_mm.transform_format = MultiMesh.TRANSFORM_3D
	_fx_mm.use_colors = true
	_fx_mm.mesh = qm
	_fx_mm.instance_count = int(Cfg.data["performance"]["vfx_pool"])
	_fx_mm.visible_instance_count = 0
	var fi := MultiMeshInstance3D.new()
	fi.multimesh = _fx_mm
	fi.material_override = fmat
	fi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fi.custom_aabb = AABB(Vector3(-20, -2, -20), Vector3(_W + 40.0, 20.0, _H + 40.0))
	add_child(fi)
	# move marker
	_marker = MeshInstance3D.new()
	var mp := PlaneMesh.new()
	mp.size = Vector2(1, 1)
	_marker.mesh = mp
	var mmat := StandardMaterial3D.new()
	mmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mmat.albedo_texture = load("res://assets/sprites/ring.png")
	mmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_marker.material_override = mmat
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.visible = false
	add_child(_marker)


# ------------------------------------------------------------------ per-frame update
func _process(delta: float) -> void:
	if sim == null:
		return
	var t0 := Time.get_ticks_usec()
	_anim_t += delta
	marker_age += delta
	_update_units()
	_update_rings()
	_update_arrows()
	_update_fx()
	_update_marker()
	_bars.queue_redraw()
	draw_ms_last = float(Time.get_ticks_usec() - t0) / 1000.0
	draw_ms_sum += draw_ms_last
	draw_frames += 1


func _update_units() -> void:
	_counts.fill(0)
	var anim_fps: float = _prof["anim_fps"]
	var far := cam_dist > 70.0
	var fps_here := float(_prof["far_anim_fps"]) if far else anim_fps
	var n_anim := 0
	var n_static := 0
	var drawn := 0
	var culled := 0
	for i in range(sim.count):
		var st := sim.state[i]
		if st == BattleSim.ST_DEAD:
			continue
		var wp := Vector3(sim.px[i] * S, 0.0, sim.py[i] * S)
		if not camera.is_position_in_frustum(wp):
			culled += 1
			continue
		drawn += 1
		var frame := F_IDLE
		if st == BattleSim.ST_MOVE:
			frame = F_WALK + (int((_anim_t + sim.anim[i]) * fps_here * 0.8) % 6 if fps_here > 0.0 else 1)
			if far: n_static += 1
			else: n_anim += 1
		elif sim.swing[i] > 0.0:
			frame = F_ATTACK + clampi(int((1.0 - sim.swing[i] / 0.32) * 4.0), 0, 3)
			n_anim += 1
		else:
			n_static += 1
		var key := (sim.civ[i] * 3 + sim.utype[i]) * FRAMES + frame
		var c := _counts[key]
		var mm: MultiMesh = _mm[key]
		mm.set_instance_transform(c, Transform3D(Basis(Vector3.UP, -sim.face[i]).scaled(Vector3(UNIT_SCALE, UNIT_SCALE, UNIT_SCALE)), wp))
		_counts[key] = c + 1
	if sim.corpses_enabled:
		for k in range(sim.c_n):
			var age := sim.c_age[k]
			if age > 40.0:
				continue
			var sink := clampf((age - 22.0) / 18.0, 0.0, 1.0) * 1.0
			var wp2 := Vector3(sim.c_x[k] * S, -sink, sim.c_y[k] * S)
			var fr := F_DEATH + (0 if age < 0.35 else (1 if age < 0.7 else 2))
			var key2 := (int(sim.c_civ[k]) * 3 + int(sim.c_ut[k])) * FRAMES + fr
			var c2 := _counts[key2]
			var mm2: MultiMesh = _mm[key2]
			if mm2 == null or c2 >= mm2.instance_count:
				continue
			mm2.set_instance_transform(c2, Transform3D(Basis(Vector3.UP, -sim.c_face[k]).scaled(Vector3(UNIT_SCALE, UNIT_SCALE, UNIT_SCALE)), wp2))
			_counts[key2] = c2 + 1
	for key3 in range(_mm.size()):
		if _mm[key3] != null:
			(_mm[key3] as MultiMesh).visible_instance_count = _counts[key3]
	stat_drawn = drawn
	stat_culled = culled
	stat_lod_dot = 0
	stat_lod_static = n_static
	stat_lod_anim = n_anim


func _update_rings() -> void:
	var n := 0
	var cap := _ring_mm.instance_count
	var blobs := 0
	var shadows_off := String(_prof["shadow"]) == "minimal"
	for i in range(sim.count):
		if sim.state[i] == BattleSim.ST_DEAD or n >= cap - 1:
			continue
		var wp := Vector3(sim.px[i] * S, 0.06, sim.py[i] * S)
		if not camera.is_position_in_frustum(wp):
			continue
		var sel := selected_group >= 0 and sim.team[i] * 3 + sim.utype[i] == selected_group
		var r := sim.rad[i] * S * (3.1 if sel else 2.5)
		_ring_mm.set_instance_transform(n, Transform3D(Basis().scaled(Vector3(r, 1, r)), wp))
		_ring_mm.set_instance_color(n, Color(1, 1, 1, 0.95) if sel else Color(_team_cols[sim.team[i]], 0.9))
		n += 1
		if shadows_off:
			var br := sim.rad[i] * S * 3.4
			_blob_mm.set_instance_transform(blobs, Transform3D(Basis().scaled(Vector3(br, 1, br * 0.8)), Vector3(wp.x + 0.15, 0.03, wp.z - 0.05)))
			_blob_mm.set_instance_color(blobs, Color(0, 0, 0, 0.5))
			blobs += 1
	_ring_mm.visible_instance_count = n
	_blob_mm.visible_instance_count = blobs


func _update_arrows() -> void:
	var n := 0
	if sim.p_live > 0:
		for k in range(sim.p_cap):
			if sim.p_alive[k] == 0:
				continue
			var u := 1.0 - sim.p_life[k] / maxf(0.001, sim.p_total[k])
			var h := 1.3 + sin(u * PI) * 5.0
			var vh := cos(u * PI) * 5.0 * PI / maxf(0.2, sim.p_total[k])
			var dir := Vector3(sim.p_vx[k] * S, vh, sim.p_vy[k] * S).normalized()
			var side := dir.cross(Vector3.UP)
			if side.length() < 0.001:
				side = Vector3.RIGHT
			side = side.normalized()
			var up := side.cross(dir).normalized()
			_arrow_mm.set_instance_transform(n, Transform3D(Basis(dir, up, side), Vector3(sim.p_x[k] * S, h, sim.p_y[k] * S)))
			n += 1
			if n >= _arrow_mm.instance_count:
				break
	_arrow_mm.visible_instance_count = n


func _update_fx() -> void:
	var n := 0
	if sim.vfx_scale > 0.0:
		for k in range(sim.v_cap):
			var age := sim.v_age[k]
			var life := sim.v_life[k]
			if age >= life:
				continue
			var u := age / life
			var wp := Vector3(sim.v_x[k] * S, 0.0, sim.v_y[k] * S)
			var sc := 0.3
			var col := Color.WHITE
			match sim.v_kind[k]:
				0:
					wp.y = 1.2 + u * 0.4
					sc = 0.25 + 0.5 * u
					col = Color(1.0, 0.85, 0.4, 1.0 - u)
				1:
					wp.y = 0.8 + u * 1.2
					sc = 0.9 + 2.2 * u
					col = Color(0.55, 0.46, 0.36, 0.5 * (1.0 - u))
				_:
					continue
			_fx_mm.set_instance_transform(n, Transform3D(Basis().scaled(Vector3(sc, sc, sc)), wp))
			_fx_mm.set_instance_color(n, col)
			n += 1
			if n >= _fx_mm.instance_count:
				break
	_fx_mm.visible_instance_count = n


func _update_marker() -> void:
	if marker_age >= 0.9:
		_marker.visible = false
		return
	var u := marker_age / 0.9
	_marker.visible = true
	var r := 1.4 + 2.6 * u
	_marker.position = Vector3(marker_pos.x * S, 0.08, marker_pos.y * S)
	_marker.scale = Vector3(r, 1, r)
	(_marker.material_override as StandardMaterial3D).albedo_color = Color(1, 1, 1, 1.0 - u)


func _draw_bars() -> void:
	var hb: bool = _prof["health_bars"] or show_health_bars_force
	if not hb:
		return
	var k := clampf(52.0 / cam_dist, 0.45, 1.3)
	var w := 22.0 * k
	var hgt := 4.0 * k
	for i in range(sim.count):
		if sim.state[i] == BattleSim.ST_DEAD:
			continue
		var frac := sim.hp[i] / sim.maxhp[i]
		if frac >= 0.995:
			continue
		var wp := Vector3(sim.px[i] * S, 2.55 if sim.utype[i] == 2 else 2.15, sim.py[i] * S)
		if camera.is_position_behind(wp):
			continue
		var sp := camera.unproject_position(wp)
		_bars.draw_rect(Rect2(sp.x - w * 0.5 - 1, sp.y - 1, w + 2, hgt + 2), Color(0, 0, 0, 0.65))
		_bars.draw_rect(Rect2(sp.x - w * 0.5, sp.y, w * frac, hgt), Color(1.0 - frac, frac, 0.15, 1.0))
