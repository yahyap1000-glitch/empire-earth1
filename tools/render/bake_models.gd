extends Node
## Offline: bakes every 3D model used at runtime into vertex-coloured meshes under res://assets/models/.
## usage: godot --headless --path . res://tools/render/bake_models.tscn
var out := "res://assets/models/"

func _ready() -> void:
	Gfx.LOW = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var root := Node3D.new()
	add_child(root)
	var n := 0
	var tri := 0
	var plan: Array = [["walk", 0.0], ["walk", 1.0 / 6.0], ["walk", 2.0 / 6.0], ["walk", 3.0 / 6.0], ["walk", 4.0 / 6.0], ["walk", 5.0 / 6.0], ["idle", 0.0], ["attack", 0.12], ["attack", 0.46], ["attack", 0.66], ["attack", 0.92], ["death", 0.35], ["death", 0.7], ["death", 1.0]]
	for civ in range(3):
		for ut in range(3):
			var rig: Dictionary
			match ut:
				0: rig = GfxUnits.infantry(civ)
				1: rig = GfxUnits.archer(civ)
				_: rig = GfxCav.cavalry(civ)
			root.add_child(rig["root"])
			for f in range(plan.size()):
				GfxPose.pose(rig, plan[f][0], plan[f][1])
				_chibi(rig)
				var m := GfxBake.merge(rig["root"], 0.12, 1.8, 0.03, 1.3)
				ResourceSaver.save(m, "%su_%d_%d_%d.res" % [out, civ, ut, f], ResourceSaver.FLAG_COMPRESS)
				n += 1
				tri += (m.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			(rig["root"] as Node3D).queue_free()
	var props := {
		"pine_0": GfxProps.build("pine", 0), "pine_1": GfxProps.build("pine", 1),
		"oak_0": GfxProps.build("oak", 0), "oak_1": GfxProps.build("oak", 1), "oak_2": GfxProps.build("oak", 2),
		"bush_0": GfxProps.build("bush", 0), "bush_1": GfxProps.build("bush", 1),
		"rock_0": GfxProps.build("rock", 0), "rock_1": GfxProps.build("rock", 1), "rock_2": GfxProps.build("rock", 2),
		"stump": GfxProps.build("stump", 0),
		"palm_0": GfxWorld.palm(0), "palm_1": GfxWorld.palm(1), "cactus": GfxWorld.cactus(), "dead_tree": GfxWorld.dead_tree(),
		"boulder_0": GfxWorld.boulder(0), "boulder_1": GfxWorld.boulder(1), "boulder_2": GfxWorld.boulder(2),
		"peak_0": GfxWorld.peak(0, 22.0, 9.0, true), "peak_1": GfxWorld.peak(1, 16.0, 8.0, false), "peak_2": GfxWorld.peak(2, 12.0, 7.0, false),
		"castle": GfxWorld.castle(),
	}
	for k in props.keys():
		var nd: Node3D = props[k]
		root.add_child(nd)
		var ao := 0.0 if k == "castle" else 0.0
		var m2 := GfxBake.merge(nd, 0.16 if k != "castle" else 0.22, 4.0 if k != "castle" else 9.0, 0.04, 1.25)
		ResourceSaver.save(m2, "%s%s.res" % [out, k], ResourceSaver.FLAG_COMPRESS)
		tri += (m2.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		print(k, " tris=", (m2.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3)
		nd.queue_free()
	print("baked units=", n, " total tris=", tri)
	get_tree().quit()


## Cartoon proportions: big head, slightly chunky body.
func _chibi(rig: Dictionary) -> void:
	var h = rig.get("head", null)
	if h == null and rig.has("rider"):
		h = (rig["rider"] as Dictionary).get("head", null)
	if h is Node3D:
		(h as Node3D).scale = Vector3(1.55, 1.55, 1.55)
		(h as Node3D).position.y += 0.05
