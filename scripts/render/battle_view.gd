class_name BattleView
extends Node2D
## Draws the whole battlefield from a BattleSim in 2.5D.
##
## Projection: the simulation is a flat 2D world. The view maps (x, y) -> (x, y * YS) (camera tilted 45 deg),
## and all soldiers/props are pre-rendered 3D sprites (see tools/render) packed in ONE atlas, so the
## whole y-sorted scene is drawn from a single texture and batches well.
##
## Performance features:
##   * camera culling (only things inside the view rectangle are drawn)
##   * LOD: far/small soldiers -> single coloured dot, mid -> static frame, near -> animated
##   * animation frame rate reduced for distant soldiers (and per profile)
##   * atlas swap (high / balanced / performance resolution) + shadow quality + particles + corpses per graphics profile
##   * y-sorting with a linked-list bucket sort (O(n), no per-frame allocations)

const YS := 0.70710678          # ground y-scale of the 45 degree camera
const PPM := 20.0               # world pixels per metre
const DIRS := 8
const FRAMES := 14
const F_WALK := 0
const F_IDLE := 6
const F_ATTACK := 7
const F_DEATH := 11
const BUCKET := 4.0             # y-sort bucket height (sim px)
const SPRITE_H := 1.9           # metres, used for LOD / health bar placement

var sim: BattleSim
var cam_zoom: float = 1.0
var view_rect := Rect2()        # in SCREEN space (x, y*YS)
var selected_group: int = -1
var show_health_bars_force: bool = false
var marker_pos := Vector2.ZERO  # screen space
var marker_age: float = 99.0

var _atlas: Texture2D
var _tier := "high"
var _shadow: Texture2D
var _ring: Texture2D
var _dot: Texture2D
var _prof: Dictionary
var _tex_cache := {}
var _flash_mod := Color(1.9, 1.9, 1.9, 1.0)
var _team_cols: Array[Color] = []
var _anim_t := 0.0
var draw_ms_sum: float = 0.0
var draw_frames: int = 0
var draw_ms_last: float = 0.0

# atlas lookup (units: index ((civ*3+ut)*8+d)*14+f)
var _u_rect := PackedFloat32Array()    # x,y,w,h per sprite (4 floats)
var _u_anc := PackedFloat32Array()     # ax,ay per sprite
var _props := {}                       # name -> [Rect2, Vector2 anchor]
var _a_scale: float = 1.0              # world px per atlas px

# static props (trees, rocks, walls, towers, bushes): parallel arrays
var _sp_n := 0
var _sp_x := PackedFloat32Array()
var _sp_y := PackedFloat32Array()      # sim y (foot)
var _sp_dest := PackedFloat32Array()   # dest rect relative to foot screen pos: x,y,w,h (4 floats)
var _sp_src := PackedFloat32Array()    # src rect (4 floats)
var _sp_shadow := PackedFloat32Array() # shadow w (0 = none)
var _sp_top := PackedFloat32Array()    # height above foot, for culling
var _dec_x := PackedFloat32Array()     # ground decals (tufts/flowers)
var _dec_y := PackedFloat32Array()
var _dec_k := PackedInt32Array()
var _dec_n := 0
var _dec_names: Array[String] = ["tuft_0", "tuft_1", "tuft_2", "flower_0", "flower_1"]
var _ground: ColorRect

# y-sort scratch
var _head := PackedInt32Array()
var _next := PackedInt32Array()
var _vis := PackedInt32Array()
var _vis_n := 0

# frame statistics (read by HUD / benchmark)
var stat_drawn: int = 0
var stat_culled: int = 0
var stat_lod_dot: int = 0
var stat_lod_static: int = 0
var stat_lod_anim: int = 0

# ambient particles (pooled, fixed)
var _amb_pos := PackedVector2Array()
var _amb_vel := PackedVector2Array()
var _amb_n := 0


func setup(s: BattleSim) -> void:
	sim = s
	for t in range(3):
		_team_cols.append(Cfg.team_color(t))
	_ring = _tex("sprites/ring.png")
	_dot = _tex("sprites/dot.png")
	_shadow = _tex("sprites/shadow.png")
	_make_ground()
	apply_profile()
	_build_static()
	Perf.profile_changed.connect(func(_n, _r): apply_profile())
	z_index = 0
	texture_repeat = CanvasItem.TEXTURE_REPEAT_DISABLED


func _tex(rel: String) -> Texture2D:
	if not _tex_cache.has(rel):
		_tex_cache[rel] = load("res://assets/" + rel)
	return _tex_cache[rel]


func _make_ground() -> void:
	_ground = ColorRect.new()
	_ground.show_behind_parent = true
	_ground.position = Vector2(-500, -500)
	_ground.size = Vector2(sim.world_w + 1000.0, sim.world_h * YS + 1000.0)
	_ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = load("res://assets/gfx/ground.gdshader")
	sm.set_shader_parameter("grass", _tex("gfx/grass.png"))
	sm.set_shader_parameter("dirt", _tex("gfx/dirt.png"))
	sm.set_shader_parameter("nz", _tex("gfx/noise.png"))
	sm.set_shader_parameter("origin", _ground.position)
	sm.set_shader_parameter("map_size", Vector2(sim.world_w, sim.world_h * YS))
	_ground.material = sm
	add_child(_ground)


func apply_profile() -> void:
	_prof = Perf.profile()
	_tier = String(_prof["atlas"])
	_atlas = _tex("gfx/atlas_%s.png" % _tier)
	_load_meta()
	var filt: String = _prof["texture_filter"]
	match filt:
		"nearest": texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR   # sprites are pre-filtered; nearest looks broken at fractional scales
		"linear": texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_: texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var gm := _ground.material as ShaderMaterial
	gm.set_shader_parameter("quality", int(_prof.get("ground_quality", 2)))
	if sim:
		sim.vfx_scale = float(_prof["vfx_scale"])
		sim.corpses_enabled = bool(_prof["corpses"])
	var n := int(_prof["ambient_particles"])
	_amb_n = n
	_amb_pos.resize(n)
	_amb_vel.resize(n)
	var r := RandomNumberGenerator.new()
	r.seed = 99
	for i in range(n):
		_amb_pos[i] = Vector2(r.randf() * 1600.0, r.randf() * 900.0)
		_amb_vel[i] = Vector2(r.randf_range(8.0, 22.0), r.randf_range(-4.0, 6.0))
	if _sp_n > 0:
		_build_static()
	queue_redraw()


func _load_meta() -> void:
	var f := FileAccess.open("res://assets/gfx/atlas_%s.json" % _tier, FileAccess.READ)
	var d: Dictionary = JSON.parse_string(f.get_as_text())
	f.close()
	var sp: Dictionary = d["s"]
	_a_scale = PPM / float(d["ppm"])
	_u_rect.resize(9 * DIRS * FRAMES * 4)
	_u_anc.resize(9 * DIRS * FRAMES * 2)
	_props.clear()
	for k in sp.keys():
		var a: Array = sp[k]
		if String(k).begins_with("u_"):
			var p := String(k).split("_")
			var idx := ((int(p[1]) * 3 + int(p[2])) * DIRS + int(p[3])) * FRAMES + int(p[4])
			_u_rect[idx * 4] = a[0]
			_u_rect[idx * 4 + 1] = a[1]
			_u_rect[idx * 4 + 2] = a[2]
			_u_rect[idx * 4 + 3] = a[3]
			_u_anc[idx * 2] = a[4]
			_u_anc[idx * 2 + 1] = a[5]
		else:
			_props[k] = [Rect2(a[0], a[1], a[2], a[3]), Vector2(a[4], a[5])]


# ------------------------------------------------------------------ static scenery
func _add_static(name: String, x: float, y: float, k: float, shadow_w: float, stretch := Vector2.ONE, fixed_size := Vector2.ZERO) -> void:
	var pr: Array = _props[name]
	var r: Rect2 = pr[0]
	var a: Vector2 = pr[1]
	var s := _a_scale * k
	var dw := r.size.x * s * stretch.x
	var dh := r.size.y * s * stretch.y
	if fixed_size.x > 0.0:
		dw = fixed_size.x
	if fixed_size.y > 0.0:
		dh = fixed_size.y
	var kx := dw / r.size.x
	var ky := dh / r.size.y
	var i := _sp_n
	_sp_n += 1
	if _sp_x.size() < _sp_n:
		var cap := maxi(64, _sp_n * 2)
		_sp_x.resize(cap)
		_sp_y.resize(cap)
		_sp_dest.resize(cap * 4)
		_sp_src.resize(cap * 4)
		_sp_shadow.resize(cap)
		_sp_top.resize(cap)
	_sp_x[i] = x
	_sp_y[i] = y
	_sp_dest[i * 4] = -a.x * kx
	_sp_dest[i * 4 + 1] = -a.y * ky
	_sp_dest[i * 4 + 2] = dw
	_sp_dest[i * 4 + 3] = dh
	_sp_src[i * 4] = r.position.x
	_sp_src[i * 4 + 1] = r.position.y
	_sp_src[i * 4 + 2] = r.size.x
	_sp_src[i * 4 + 3] = r.size.y
	_sp_shadow[i] = shadow_w
	_sp_top[i] = a.y * ky


func _build_static() -> void:
	_sp_n = 0
	var deco: bool = _prof["decorations"]
	var seed_i := 0
	var wall_rects: Array = []
	for o in sim.obstacles:
		var kind: String = o["kind"]
		seed_i += 1
		if kind == "wall":
			wall_rects.append(o)
			_add_wall(o)
		elif kind == "rock":
			var r: float = o["r"]
			_add_static("rock_%d" % (seed_i % 3), o["x"], o["y"], r / (1.6 * PPM), r * 2.2)
		else:
			var r2: float = o["r"]
			var nm := ("pine_%d" if seed_i % 2 == 0 else "oak_%d") % (seed_i % 2 if seed_i % 2 == 0 else seed_i % 3)
			if not deco:
				nm = "oak_0"
			_add_static(nm, o["x"], o["y"], r2 / (3.0 * PPM), r2 * 2.0)
	# towers at wall ends / corners
	var ends: Array = []
	for o in wall_rects:
		var w: float = o["w"]
		var h: float = o["h"]
		var c: Vector2
		var pts: Array
		if w >= h:
			pts = [Vector2(o["x"], o["y"] + h * 0.5), Vector2(o["x"] + w, o["y"] + h * 0.5)]
		else:
			pts = [Vector2(o["x"] + w * 0.5, o["y"]), Vector2(o["x"] + w * 0.5, o["y"] + h)]
		for p in pts:
			var dup := false
			for e in ends:
				if (e as Vector2).distance_to(p) < 30.0:
					dup = true
					break
			if not dup:
				ends.append(p)
	for e in ends:
		_add_static("tower", e.x, e.y, 1.0, 62.0)
	# map border dressing (visual only, outside the playable rectangle)
	var rr := RandomNumberGenerator.new()
	rr.seed = 4242 + sim.seed_value
	var ww := sim.world_w
	var hh := sim.world_h
	var step := 70.0
	var x := -10.0
	while x < ww + 30.0:
		var nm1 := "pine_%d" % rr.randi_range(0, 1) if rr.randf() < 0.55 else "oak_%d" % rr.randi_range(0, 2)
		_add_static(nm1, x + rr.randf_range(-12, 12), -8.0 + rr.randf_range(-14, 8), rr.randf_range(0.8, 1.1), 90.0)
		x += step * rr.randf_range(0.7, 1.1)
	var y := 30.0
	while y < hh:
		var nm2 := "pine_%d" % rr.randi_range(0, 1) if rr.randf() < 0.5 else "oak_%d" % rr.randi_range(0, 2)
		_add_static(nm2, -14.0 + rr.randf_range(-10, 8), y, rr.randf_range(0.8, 1.1), 90.0)
		_add_static(nm2, ww + 14.0 + rr.randf_range(-8, 10), y + 20.0, rr.randf_range(0.8, 1.1), 90.0)
		y += step * rr.randf_range(0.8, 1.2)
	x = 10.0
	while x < ww:
		var kb := rr.randf()
		if kb < 0.5:
			_add_static("bush_%d" % rr.randi_range(0, 1), x, hh + 6.0, rr.randf_range(0.9, 1.4), 40.0)
		else:
			_add_static("rock_%d" % rr.randi_range(0, 2), x, hh + 10.0, rr.randf_range(0.35, 0.6), 50.0)
		x += rr.randf_range(60.0, 130.0)
	# scattered bushes & stumps
	if deco:
		var n_b := int(ww * hh / 90000.0)
		for i in range(n_b):
			var bx := rr.randf_range(60.0, ww - 60.0)
			var by := rr.randf_range(60.0, hh - 60.0)
			if sim.is_blocked(bx, by):
				continue
			if rr.randf() < 0.8:
				_add_static("bush_%d" % rr.randi_range(0, 1), bx, by, rr.randf_range(0.7, 1.1), 36.0)
			else:
				_add_static("stump", bx, by, 1.0, 26.0)
	# ground decals
	_dec_x.clear()
	_dec_y.clear()
	_dec_k.clear()
	var n_d := int(ww * hh / (2400.0 if deco else 1.0e9))
	for i in range(n_d):
		_dec_x.append(rr.randf_range(0.0, ww))
		_dec_y.append(rr.randf_range(0.0, hh))
		_dec_k.append(rr.randi_range(0, 2) if rr.randf() < 0.85 else rr.randi_range(3, 4))
	_dec_n = n_d


func _add_wall(o: Dictionary) -> void:
	var x: float = o["x"]
	var y: float = o["y"]
	var w: float = o["w"]
	var h: float = o["h"]
	var pr_h: Array = _props["wall_h"]
	var pr_v: Array = _props["wall_v"]
	if w >= h:
		var r: Rect2 = pr_h[0]
		var n := maxi(1, int(round(w / (r.size.x * _a_scale))))
		var tw := w / float(n)
		for i in range(n):
			_add_static("wall_h", x + tw * (float(i) + 0.5), y + h * 0.5, 1.0, 0.0, Vector2.ONE, Vector2(tw + 0.6, 0.0))
	else:
		var r2: Rect2 = pr_v[0]
		var n2 := maxi(1, int(round(h * YS / (r2.size.y * _a_scale))))
		var th := h / float(n2)
		for i in range(n2):
			_add_static("wall_v", x + w * 0.5, y + th * (float(i) + 0.5), 1.0, 0.0, Vector2.ONE, Vector2(0.0, th * YS + 0.6))


func _process(delta: float) -> void:
	_anim_t += delta
	marker_age += delta
	if _amb_n > 0:
		for i in range(_amb_n):
			var p := _amb_pos[i] + _amb_vel[i] * delta
			if p.x > 1700.0:
				p.x = -100.0
			if p.y < -50.0 or p.y > 950.0:
				p.y = fposmod(p.y, 900.0)
			_amb_pos[i] = p
	queue_redraw()


func _draw() -> void:
	if sim == null:
		return
	var t_draw := Time.get_ticks_usec()
	_draw_decals()
	if sim.corpses_enabled:
		_draw_corpses()
	_draw_scene()
	_draw_projectiles()
	_draw_vfx()
	_draw_ambient()
	draw_ms_last = float(Time.get_ticks_usec() - t_draw) / 1000.0
	draw_ms_sum += draw_ms_last
	draw_frames += 1
	if marker_age < 0.9:
		var u := marker_age / 0.9
		var mr := (14.0 + 26.0 * u) / maxf(0.35, cam_zoom) * 0.8
		draw_set_transform(marker_pos, 0.0, Vector2(1.0, YS))
		draw_arc(Vector2.ZERO, mr, 0.0, TAU, 24, Color(1, 1, 1, 1.0 - u), 3.0 / maxf(0.5, cam_zoom))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _sim_rect(grow_top: float, grow: float) -> Rect2:
	## view rectangle in simulation coordinates (with margins for tall sprites)
	var r := Rect2(view_rect.position.x, view_rect.position.y / YS, view_rect.size.x, view_rect.size.y / YS)
	r = r.grow(grow)
	r.size.y += grow_top / YS
	return r


# ------------------------------------------------------------------ ground decals
func _draw_decals() -> void:
	if _dec_n == 0 or cam_zoom < 0.5:
		return
	var vr := _sim_rect(0.0, 20.0)
	var sc := _a_scale * 1.0
	for i in range(_dec_n):
		var x := _dec_x[i]
		var y := _dec_y[i]
		if x < vr.position.x or x > vr.end.x or y < vr.position.y or y > vr.end.y:
			continue
		var pr: Array = _props[_dec_names[_dec_k[i]]]
		var r: Rect2 = pr[0]
		var a: Vector2 = pr[1]
		draw_texture_rect_region(_atlas, Rect2(x - a.x * sc, y * YS - a.y * sc, r.size.x * sc, r.size.y * sc), r)


# ------------------------------------------------------------------ corpses
func _draw_corpses() -> void:
	var n := sim.c_n
	if n == 0:
		return
	var vr := _sim_rect(0.0, 30.0)
	for k in range(n):
		var px := sim.c_x[k]
		var py := sim.c_y[k]
		if px < vr.position.x or px > vr.end.x or py < vr.position.y or py > vr.end.y:
			continue
		var age := sim.c_age[k]
		if age > 40.0:
			continue
		var col := Color(0.82, 0.78, 0.78, 1.0)
		col.a = clampf(1.0 - (age - 25.0) / 15.0, 0.0, 1.0)
		var d := _dir_of(sim.c_face[k])
		var fr := F_DEATH + (0 if age < 0.35 else (1 if age < 0.7 else 2))
		var ty := (int(sim.c_civ[k]) * 3 + int(sim.c_ut[k]))
		var idx := (ty * DIRS + d) * FRAMES + fr
		_blit_unit(idx, px, py * YS, col)


func _dir_of(face: float) -> int:
	return int(roundf(face / (TAU / 8.0))) & 7


func _blit_unit(idx: int, sx: float, sy: float, mod: Color) -> void:
	var rx := _u_rect[idx * 4]
	var ry := _u_rect[idx * 4 + 1]
	var rw := _u_rect[idx * 4 + 2]
	var rh := _u_rect[idx * 4 + 3]
	var s := _a_scale
	draw_texture_rect_region(_atlas, Rect2(sx - _u_anc[idx * 2] * s, sy - _u_anc[idx * 2 + 1] * s, rw * s, rh * s), Rect2(rx, ry, rw, rh), mod)


# ------------------------------------------------------------------ the y-sorted scene (soldiers + props)
func _draw_scene() -> void:
	var n := sim.count
	var z := cam_zoom
	var vr := _sim_rect(40.0, 40.0)
	var tall := _sim_rect(170.0, 70.0)           # props are taller than soldiers
	var dot_px: float = _prof["lod_dot_px"]
	var anim_fps: float = _prof["anim_fps"]
	var far_fps: float = _prof["far_anim_fps"]
	var shadow_mode: String = _prof["shadow"]
	var hb: bool = _prof["health_bars"] or show_health_bars_force
	var screen_h := SPRITE_H * PPM * z
	var as_dots := screen_h < dot_px
	var detail_full := z >= 0.55
	var total := n + _sp_n
	if _next.size() < total:
		_next.resize(total + 64)
		_vis.resize(total + 64)
	var nb := int(sim.world_h / BUCKET) + 64
	if _head.size() < nb:
		_head.resize(nb)
	_head.fill(-1)
	var oy := 40.0 / BUCKET                      # bucket offset: props at y < 0 (border trees)
	var drawn := 0
	var culled := 0
	# ---- bucket (counting) sort of visible items by foot y
	var minb := 1 << 30
	var maxb := -1
	for i in range(n):
		if sim.state[i] == BattleSim.ST_DEAD:
			continue
		var x := sim.px[i]
		var y := sim.py[i]
		if x < vr.position.x or x > vr.end.x or y < vr.position.y or y > vr.end.y:
			culled += 1
			continue
		var b := clampi(int(y / BUCKET + oy), 0, nb - 1)
		_next[i] = _head[b]
		_head[b] = i
		if b < minb: minb = b
		if b > maxb: maxb = b
		drawn += 1
	for k in range(_sp_n):
		var sx := _sp_x[k]
		var sy := _sp_y[k]
		if sx < tall.position.x - 90.0 or sx > tall.end.x + 90.0 or sy < vr.position.y - 20.0 or sy > tall.end.y + 140.0:
			continue
		var b2 := clampi(int(sy / BUCKET + oy), 0, nb - 1)
		_next[n + k] = _head[b2]
		_head[b2] = n + k
		if b2 < minb: minb = b2
		if b2 > maxb: maxb = b2
	if maxb < 0:
		stat_drawn = 0
		stat_culled = culled
		return
	# ---- pass 1: shadows (one texture -> one batch)
	var shadow_alpha := 0.5 if shadow_mode == "advanced" else (0.36 if shadow_mode == "reduced" else 0.0)
	if shadow_alpha > 0.0:
		var sc := Color(1, 1, 1, shadow_alpha)
		for b3 in range(minb, maxb + 1):
			var it := _head[b3]
			while it >= 0:
				if it < n:
					if not as_dots:
						var r := sim.rad[it]
						var w := r * 3.0
						draw_texture_rect(_shadow, Rect2(sim.px[it] - w * 0.4, sim.py[it] * YS - w * 0.12, w, w * 0.55), false, sc)
				else:
					var sw := _sp_shadow[it - n]
					if sw > 0.0:
						draw_texture_rect(_shadow, Rect2(_sp_x[it - n] - sw * 0.35, _sp_y[it - n] * YS - sw * 0.2, sw * 1.15, sw * 0.5), false, Color(1, 1, 1, shadow_alpha * 1.15))
				it = _next[it]
	# ---- pass 2: sprites, back to front
	var t_now := _anim_t
	var n_dot := 0
	var n_static := 0
	var n_anim := 0
	_vis_n = 0
	for b4 in range(minb, maxb + 1):
		var it2 := _head[b4]
		while it2 >= 0:
			if it2 >= n:
				var k2 := it2 - n
				var sx2 := _sp_x[k2]
				var sy2 := _sp_y[k2] * YS
				draw_texture_rect_region(_atlas, Rect2(sx2 + _sp_dest[k2 * 4], sy2 + _sp_dest[k2 * 4 + 1], _sp_dest[k2 * 4 + 2], _sp_dest[k2 * 4 + 3]), Rect2(_sp_src[k2 * 4], _sp_src[k2 * 4 + 1], _sp_src[k2 * 4 + 2], _sp_src[k2 * 4 + 3]))
				it2 = _next[it2]
				continue
			var i := it2
			it2 = _next[it2]
			var px := sim.px[i]
			var py := sim.py[i] * YS
			var t_id := sim.team[i]
			if as_dots:
				var r2 := maxf(2.2 / z, sim.rad[i] * 0.8)
				draw_texture_rect(_dot, Rect2(px - r2, py - r2 * 1.6, r2 * 2.0, r2 * 2.0), false, _team_cols[t_id])
				n_dot += 1
				continue
			var ty := sim.civ[i] * 3 + sim.utype[i]
			var st := sim.state[i]
			var frame := F_IDLE
			if st == BattleSim.ST_MOVE:
				var fps_here := anim_fps if detail_full else far_fps
				if fps_here > 0.0:
					frame = F_WALK + int((t_now + sim.anim[i]) * fps_here * 0.8) % 6
				else:
					frame = F_WALK + 1
				if detail_full: n_anim += 1
				else: n_static += 1
			elif sim.swing[i] > 0.0:
				var ph := 1.0 - sim.swing[i] / 0.32
				frame = F_ATTACK + clampi(int(ph * 4.0), 0, 3)
				n_anim += 1
			else:
				n_static += 1
			var d := _dir_of(sim.face[i])
			var mod := _flash_mod if sim.flash[i] > 0.0 else Color.WHITE
			_blit_unit((ty * DIRS + d) * FRAMES + frame, px, py, mod)
			_vis[_vis_n] = i
			_vis_n += 1
	# ---- pass 3: team rings (flattened ellipses) - one texture -> one batch
	for k3 in range(_vis_n):
		var q := _vis[k3]
		var rr := sim.rad[q] * 1.25
		draw_texture_rect(_ring, Rect2(sim.px[q] - rr, sim.py[q] * YS - rr * YS, rr * 2.0, rr * 2.0 * YS), false, Color(_team_cols[sim.team[q]], 0.85))
	# ---- pass 4: health bars (only wounded soldiers)
	if hb:
		for k4 in range(_vis_n):
			var q2 := _vis[k4]
			var frac := sim.hp[q2] / sim.maxhp[q2]
			if frac < 0.995:
				var head := (2.5 if sim.utype[q2] == 2 else 1.95) * PPM
				var bx := sim.px[q2] - 8.0
				var by := sim.py[q2] * YS - head - 4.0
				draw_rect(Rect2(bx, by, 16.0, 3.0), Color(0, 0, 0, 0.6))
				draw_rect(Rect2(bx, by, 16.0 * frac, 3.0), Color(1.0 - frac, frac, 0.15, 1.0))
	# selection highlight
	if selected_group >= 0 and not as_dots:
		for k5 in range(_vis_n):
			var q3 := _vis[k5]
			if sim.team[q3] * 3 + sim.utype[q3] != selected_group:
				continue
			var qq := sim.rad[q3] * 1.9
			draw_texture_rect(_ring, Rect2(sim.px[q3] - qq, sim.py[q3] * YS - qq * YS, qq * 2.0, qq * 2.0 * YS), false, Color(1, 1, 1, 0.9))
	stat_drawn = drawn
	stat_culled = culled
	stat_lod_dot = n_dot
	stat_lod_static = n_static
	stat_lod_anim = n_anim


# ------------------------------------------------------------------ projectiles / vfx
func _draw_projectiles() -> void:
	if sim.p_live == 0:
		return
	var vr := _sim_rect(60.0, 30.0)
	var trails: bool = _prof["projectile_trails"]
	for k in range(sim.p_cap):
		if sim.p_alive[k] == 0:
			continue
		var gx := sim.p_x[k]
		var gy := sim.p_y[k]
		if gx < vr.position.x or gx > vr.end.x or gy < vr.position.y or gy > vr.end.y:
			continue
		var d := Vector2(sim.p_vx[k], sim.p_vy[k] * YS).normalized()
		var u := 1.0 - sim.p_life[k] / maxf(0.001, sim.p_total[k])
		var lift := sin(u * PI) * 26.0 + 10.0
		var tip := Vector2(gx, gy * YS - lift)
		draw_texture_rect(_shadow, Rect2(gx - 4.0, gy * YS - 1.5, 8.0, 3.0), false, Color(1, 1, 1, 0.45))
		draw_line(tip - d * 11.0, tip, Color(0.45, 0.3, 0.16), 1.8)
		draw_line(tip - d * 2.5, tip + d * 1.5, Color(0.92, 0.92, 0.95), 1.8)
		draw_line(tip - d * 11.0, tip - d * 8.5, Color(0.95, 0.95, 0.9), 2.2)
		if trails:
			draw_line(tip - d * 22.0, tip - d * 11.0, Color(1, 1, 1, 0.22), 1.0)


func _draw_vfx() -> void:
	if sim.vfx_scale <= 0.0:
		return
	var vr := _sim_rect(40.0, 30.0)
	for k in range(sim.v_cap):
		var age := sim.v_age[k]
		var life := sim.v_life[k]
		if age >= life:
			continue
		var gx := sim.v_x[k]
		var gy := sim.v_y[k]
		if gx < vr.position.x or gx > vr.end.x or gy < vr.position.y or gy > vr.end.y:
			continue
		var p := Vector2(gx, gy * YS)
		var u := age / life
		match sim.v_kind[k]:
			0:  # hit spark (a few shards flying out at chest height)
				var c := p + Vector2(0, -22.0)
				var r := 3.0 + 9.0 * u
				for q in range(5):
					var a := float(q) * 1.2566 + float(k)
					draw_line(c + Vector2(cos(a), sin(a)) * r * 0.5, c + Vector2(cos(a), sin(a)) * r, Color(1.0, 0.85, 0.4, 1.0 - u), 1.6)
			1:  # death dust puff
				draw_set_transform(p, 0.0, Vector2(1.0, YS))
				draw_circle(Vector2.ZERO, 6.0 + 16.0 * u, Color(0.45, 0.38, 0.3, 0.45 * (1.0 - u)))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			2:  # arrow stuck in the ground
				draw_line(p, p + Vector2(1.5, -7), Color(0.9, 0.85, 0.7, 1.0 - u * u), 1.6)


func _draw_ambient() -> void:
	if _amb_n == 0:
		return
	var vr := view_rect
	for i in range(_amb_n):
		var p := Vector2(vr.position.x + fposmod(_amb_pos[i].x, vr.size.x), vr.position.y + fposmod(_amb_pos[i].y, vr.size.y))
		draw_circle(p, 1.4 / maxf(0.4, cam_zoom), Color(1, 1, 0.85, 0.22))
