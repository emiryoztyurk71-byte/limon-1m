extends Node3D
func _ready() -> void:
	var e := Environment.new(); e.background_mode = Environment.BG_SKY; e.sky = Sky.new()
	var sm := PanoramaSkyMaterial.new(); sm.panorama = load("res://assets/sky/gok.exr"); e.sky.sky_material = sm
	e.tonemap_mode = Environment.TONE_MAPPER_ACES; e.tonemap_white = 6.0
	var we := WorldEnvironment.new(); we.environment = e; add_child(we)
	var su := DirectionalLight3D.new(); su.rotation = Vector3(-0.8, 0.6, 0); su.shadow_enabled = true; add_child(su)
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(30, 30); fl.mesh = pm; fl.material_override = Look.pbr("leafy_grass", 0.5); add_child(fl)
	var x := -5.0
	for id in ["m05", "m09", "m04"] + Look.PEOPLE:
		var h := Look.human(self, id, Vector3(x, 0, 0)); Look.play(h, "walk" if int(x) % 2 else "idle"); x += 0.95
	var hx := -3.0
	for c in [0.0, 0.5, 1.0]:
		var m := MeshInstance3D.new(); m.mesh = Look.hand("m09", c); m.position = Vector3(hx, 1.3, 2.2); m.scale = Vector3.ONE * 2; add_child(m); hx += 1.0
	for t in [4000, 320, 60]:
		var m := MeshInstance3D.new(); m.mesh = Look.lemon(t)
		var mt := StandardMaterial3D.new(); mt.albedo_texture = load("res://assets/scan/lemon/textures/lemon_diff_1k.jpg"); m.material_override = mt
		print("limon ", t, " -> ", m.mesh.surface_get_array_index_len(0) / 3, " ", m.mesh.get_aabb()); m.position = Vector3(hx, 1.3, 2.2); m.scale = Vector3.ONE * 1.8; add_child(m); hx += 0.8
	var px := -5.0
	for p in [["rusted_spade_01", 1.0], ["wicker_basket_01", .3], ["wine_barrel_01", 1.1], ["standing_chalkboard_01", 1.3], ["wooden_crate_02", .4], ["hand_truck", 1.2], ["jug_01", .35], ["wooden_bucket_02", .4], ["metal_jug", .4], ["propane_tank", .5]]:
		var n := Look.put(self, p[0], Vector3(px, 0, 1.6), p[1]); print(p[0], " ", Look.bounds(n.get_child(0)).size); px += 1.05
	Look.scatter(self, Look.cards("island_tree_01", 7.0, 4), [Transform3D(Basis(), Vector3(-6, 0, -6)), Transform3D(Basis(), Vector3(5, 0, -7))], true)
	Look.scatter(self, Look.cards("tree_small_02", 7.0, 4), [Transform3D(Basis(), Vector3(0, 0, -7))], true)
	var c := Camera3D.new(); c.position = Vector3(0, 1.7, 5.6); c.fov = 62; add_child(c); c.look_at(Vector3(0, 1.0, 0))
	await get_tree().create_timer(1.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("user://shot/gal.jpg", 0.9); get_tree().quit()
