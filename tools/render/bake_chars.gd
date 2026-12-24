extends Node
## Offline: bakes the Quaternius characters (skinned FBX) into the same u_{civ}_{ut}_{frame}.res slots.
## usage: xvfb-run godot --path . --rendering-driver opengl3 res://tools/render/bake_chars.tscn   (needs a renderer for skin baking)
var out := "res://assets/models/"
# [anim suffix, normalised time]
const PLAN := [["Walk", 0.0], ["Walk", 1.0 / 6.0], ["Walk", 2.0 / 6.0], ["Walk", 3.0 / 6.0], ["Walk", 4.0 / 6.0], ["Walk", 5.0 / 6.0],
	["Idle", 0.0], ["ATK", 0.15], ["ATK", 0.4], ["ATK", 0.6], ["ATK", 0.85], ["Defeat", 0.35], ["Defeat", 0.7], ["Defeat", 1.0]]
const HEAD_K := 1.25

func _ready() -> void:
	var only := -1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ut="):
			only = int(a.substr(5))
	var tri := 0
	var n := 0
	for civ in range(3):
		for ut in range(3):
			if only >= 0 and ut != only:
				continue
			var holder := Node3D.new()
			add_child(holder)
			var rig: Dictionary
			var cav: Dictionary = {}
			var cd: Dictionary
			if ut == 2:
				cav = GfxCav.cavalry(civ)
				(cav["rider"]["root"] as Node3D).visible = false
				holder.add_child(cav["root"])
				cd = GfxChars.build(civ, 0)
				(cav["body"] as Node3D).add_child(cd["root"])
				(cd["root"] as Node3D).position = Vector3(-0.05, 0.62, 0)
			else:
				cd = GfxChars.build(civ, ut)
				holder.add_child(cd["root"])
			(cd["root"] as Node3D).rotation_degrees.y = 90.0  # faces +X
			var ap: AnimationPlayer = cd["ap"]
			var mi: MeshInstance3D = cd["mi"]
			var sk: Skeleton3D = cd["sk"]
			var anim_atk := "Shoot_OneHanded" if ut == 1 else "Punch"
			for f in range(PLAN.size()):
				var key: String = PLAN[f][0]
				var t: float = PLAN[f][1]
				var an := ""
				if ut == 2:
					an = GfxChars.anim_name(ap, "SitDown")
					t = 1.0
				else:
					an = GfxChars.anim_name(ap, anim_atk if key == "ATK" else key)
				var al: Animation = ap.get_animation(an)
				ap.play(an)
				ap.seek(minf(t, 0.999) * al.length, true)
				ap.pause()
				if ut == 2:
					var kind: String = ["walk", "walk", "walk", "walk", "walk", "walk", "idle", "attack", "attack", "attack", "attack", "death", "death", "death"][f]
					var tt: float = [0.0, 1.0 / 6, 2.0 / 6, 3.0 / 6, 4.0 / 6, 5.0 / 6, 0.0, 0.12, 0.46, 0.66, 0.92, 0.35, 0.7, 1.0][f]
					GfxPose.pose(cav, kind, tt)
					(cav["rider"]["root"] as Node3D).visible = false
				await get_tree().process_frame
				await get_tree().process_frame
				var bm := mi.bake_mesh_from_current_skeleton_pose()
				var tmp := MeshInstance3D.new()
				tmp.mesh = bm
				mi.get_parent().add_child(tmp)
				tmp.transform = mi.transform
				for s in range(bm.get_surface_count()):
					tmp.set_surface_override_material(s, mi.get_surface_override_material(s) if mi.get_surface_override_material(s) else mi.mesh.surface_get_material(s))
				mi.visible = false
				# bigger head for the cartoon look is applied by scaling the mesh around the neck: skip (chars are already chibi)
				var m := GfxBake.merge(holder, 0.10, 1.9, 0.02, 1.25)
				mi.visible = true
				tmp.queue_free()
				ResourceSaver.save(m, "%su_%d_%d_%d.res" % [out, civ, ut, f], ResourceSaver.FLAG_COMPRESS)
				n += 1
				tri += (m.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			print("civ ", civ, " ut ", ut, " done")
			holder.queue_free()
	print("baked ", n, " tris ", tri)
	get_tree().quit()
