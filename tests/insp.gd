extends SceneTree
func _init():
	for f in ["m01", "f01", "m_walk_neutral_01", "m_idle_breathe_01"]:
		var s = load("res://assets/human/%s.fbx" % f)
		if not s: print("YOK ", f); continue
		s = s.instantiate(); print("== ", f)
		for n in s.find_children("*", "", true, false):
			if n is Skeleton3D: print(n.get_path_to(s), n.name, " kemik ", n.get_bone_count(), " ", n.get_bone_name(0), ",", n.get_bone_name(1), ",", n.get_bone_name(5), " yol ", s.get_path_to(n), " olcek ", n.scale, n.rotation)
			elif n is MeshInstance3D:
				print(" mesh ", s.get_path_to(n), " ", n.get_aabb(), " skel ", n.skeleton)
				for i in n.mesh.get_surface_count(): print("   ", n.mesh.surface_get_material(i).resource_name if n.mesh.surface_get_material(i) else "-", " tri ", n.mesh.surface_get_array_index_len(i) / 3)
			elif n is AnimationPlayer:
				for q in n.get_animation_list():
					var an: Animation = n.get_animation(q); print(" anim ", q, " ", an.length, " iz ", an.get_track_count(), " ", an.track_get_path(0), " ", an.track_get_path(mini(3, an.get_track_count() - 1)))
		s.free()
	quit()
