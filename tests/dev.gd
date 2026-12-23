extends Node
## Geliştirme aracı: `-- shots` ekran görüntüsü alır, `-- perf` FPS ölçer.
var out := "user://shot/"
var w: World

func _ready() -> void:
	G.save_path = "user://test_kayit.dat"
	w = load("res://main.tscn").instantiate()
	add_child(w)
	DirAccess.make_dir_recursive_absolute(out)
	var a := OS.get_cmdline_user_args()
	if a.has("shots"): await shots()
	if a.has("play"): await play()
	if a.has("perf"): await perf()
	if a.has("abl"): await abl()
	get_tree().quit()

func wait(t: float) -> void: await get_tree().create_timer(t).timeout
func snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(out + n + ".jpg", 0.85)
func pose(p: Vector3, yaw: float, pitch: float) -> void:
	w.player.position = p
	w.player.rotation.y = yaw
	w.player.cam.rotation.x = pitch

func shots() -> void:
	await wait(1.5)
	await snap("01_menu")
	G.start_host(false, false); w.enter()
	w.player.set_physics_process(true)
	await wait(1.0)
	await snap("02_basla")
	pose(Vector3(1, 0.1, 36.8), 0.0, -0.35)
	await wait(1.0)
	await snap("03_dag")
	G.money = 9000000
	for k in ["shovel", "shovel", "vac", "vac", "basket", "basket", "basket", "basket", "press0", "press0", "stand0", "stand0", "seller0"]: G._buy(1, k)
	pose(Vector3(1, 4, 28), 0.3, -0.45)
	await wait(0.5)
	w.player.set_tool(2)
	w.player.set_physics_process(false)
	var me := G.me()
	me.pos = w.player.position; me.yaw = 0.3; me.pitch = -0.45; me.tool = 2; me.use = true
	await wait(2.0)
	await snap("04_vakum")
	me.use = false
	w.player.set_physics_process(true)
	G.juice[0] = 5000; G.hopper[0] = 900
	pose(Vector3(-2, 0.1, 52), 0.45, -0.05)
	await wait(3.0)
	await snap("05_sikacak")
	pose(Vector3(5, 0.1, 71), 0.4, 0.0)
	await wait(4.0)
	await snap("06_araba")
	w.ui.open_shop()
	await wait(0.4)
	await snap("07_magaza")
	w.ui.close()
	G.up.auto0 = 3; G.up.land = 1; w.refresh()
	pose(Vector3(14, 0.1, 62), 0.55, 0.08)
	await wait(6.0)
	await snap("08_dron")
	pose(Vector3(50, 0.1, 62), -1.3, 0.05)
	await wait(1.0)
	await snap("09_kapi")
	pose(Vector3(135, 0.1, 48), 0.0, -0.2)
	await wait(1.5)
	await snap("10_karpuz")
	w.ui._pause()
	await wait(0.4)
	await snap("11_mola")

func key(k: int, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k; e.keycode = k; e.pressed = down
	Input.parse_input_event(e)
func mouse(down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT; e.pressed = down; e.position = Vector2(640, 360)
	Input.parse_input_event(e)

## Gerçek girdiyle ilk dakikalar
func play() -> void:
	G.start_host(false, false); w.enter()
	await wait(0.5)
	key(KEY_W, true); key(KEY_SHIFT, true)
	await wait(1.6)
	key(KEY_W, false); key(KEY_SHIFT, false)
	w.player.cam.rotation.x = -0.7
	print("yurudu z=%.1f" % w.player.position.z)
	mouse(true)
	await wait(3.0)
	mouse(false)
	print("toplandi ", G.me().carry, " kalan ", w.mount[0].remaining)
	await snap("20_topla")
	pose(D.press_pos(0) + Vector3(0, 0.1, 3), 0.0, -0.1)
	await wait(0.3)
	await snap("21_bosalt")
	key(KEY_E, true); await wait(2.0); key(KEY_E, false)
	print("huni ", G.hopper, " su ", G.juice)
	pose(D.stand_pos(0) + Vector3(-3.4, 0.1, 0.8), -1.5, 0.0)
	await wait(5.0)
	await snap("22_sat")
	key(KEY_E, true); await wait(6.0); key(KEY_E, false)
	print("para ", G.money, " satilan ", G.sold)
	key(KEY_TAB, true); key(KEY_TAB, false)
	await wait(0.3); print("magaza acik ", w.ui.busy()); key(KEY_TAB, true); key(KEY_TAB, false)
	await wait(0.2)
	pose(Vector3(6, 0.1, 35), 0.0, 0.0)
	w.player.position.y = w.mount[0].height_at(6, 35) + 0.2
	key(KEY_W, true); await wait(5.0)
	print("dagda y=%.1f z=%.1f zemin=%.1f" % [w.player.position.y, w.player.position.z, w.mount[0].height_at(w.player.position.x, w.player.position.z)])
	key(KEY_W, false)
	# ikinci oyuncu, kürek ve çığ
	G.players[7] = G.new_player("Fatih")
	var f: Dictionary = G.players[7]
	G.up.shovel = 3; G.up.basket = 5; G.up.vac = 2; w.refresh(); w.player.refresh_tools()
	pose(Vector3(1, w.mount[0].height_at(1, 27) + 0.1, 27), 0.0, -0.25)
	f.pos = Vector3(2.5, w.mount[0].height_at(2.5, 23), 23); f.yaw = 0.4; f.pitch = -0.6; f.tool = 2; f.use = true
	w.player.set_tool(1)
	mouse(true); await wait(4.0)
	await snap("23_ikili")
	mouse(false)
	print("gevsek ", w.loose.active(0), " toplam kalan ", w.mount[0].remaining)
	pose(Vector3(2.5, w.mount[0].height_at(2.5, 28) + 0.1, 28), 0.0, 0.05)
	await wait(0.5)
	await snap("24_arkadas")
	G.players.erase(7)
	pose(Vector3(55, 0.1, 58), -1.57, 0.1)
	await wait(0.6)
	await snap("25_kapi")
	w.ui.win(0)
	await wait(0.4)
	await snap("26_bitis")
	G.leave(); w.exit(); w.ui._friend()
	await wait(0.6)
	await snap("27_arkadas_menu")
	w.ui._settings()
	await wait(0.4)
	await snap("28_ayar")

func perf() -> void:
	G.start_host(false, false); w.enter()
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	G.up.vac = 3; G.up.basket = 6; G.up.auto0 = 3; G.up.press0 = 4; G.up.land = 1; w.refresh()
	for q in 3:
		Ui.cfg.kalite = q; w.quality(q)
		for v in [["baslangic", Vector3(1, .1, 48), 0.0, 0.0], ["dag_ustu", Vector3(0, 12, 14), 0.4, -0.5], ["vakum", Vector3(1, 4, 28), 0.3, -0.45], ["karpuz", Vector3(135, .1, 47), 0.0, 0.0]]:
			pose(v[1], v[2], v[3])
			w.player.tool = 2
			await wait(1.0)
			G.players[1].use = v[0] == "vakum"
			w.player.set_physics_process(false)
			if v[0] == "vakum": G.players[1].pos = v[1]; G.players[1].tool = 2
			var f := Engine.get_frames_drawn(); var t := Time.get_ticks_msec(); var worst := 0.0
			while Time.get_ticks_msec() - t < 2500:
				var a := Time.get_ticks_usec()
				await get_tree().process_frame
				worst = maxf(worst, (Time.get_ticks_usec() - a) / 1000.0)
			print("kalite %d  %-10s %d FPS  en kotu %.0f ms  tri %d  cizim %d  cpu %.1f fizik %.1f" % [q, v[0], (Engine.get_frames_drawn() - f) * 1000 / (Time.get_ticks_msec() - t), worst, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.TIME_PROCESS) * 1000, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000])
			G.players[1].use = false
			w.player.set_physics_process(true)

func _fps() -> float:
	await wait(0.4)
	var f := Engine.get_frames_drawn(); var t := Time.get_ticks_msec()
	await wait(1.2)
	return (Engine.get_frames_drawn() - f) * 1000.0 / (Time.get_ticks_msec() - t)

## Hangi parçanın kaç ms tuttuğunu, tek tek gizleyerek bulur.
func abl() -> void:
	G.start_host(false, false); w.enter()
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Ui.cfg.kalite = 1; w.quality(1)
	pose(Vector3(1, .1, 48), 0.0, 0.0)
	await wait(3.0)
	var g := {agac = [], ot = [w._grass], insan = [], golge = [w._sun], dag = w.mount, geri = [], el = [w.player]}
	for c in w.get_children():
		if not (c is Node3D) or c in w.mount or c == w.player or c == w._grass or c == w._sun: continue
		if c is MultiMeshInstance3D and c.multimesh.instance_count in [130, 80, 90, 380, 240]: g.agac.append(c)
		elif not c.find_children("*", "Skeleton3D", true, false).is_empty(): g.insan.append(c)
		elif c.visible: g.geri.append(c)
	for k in g:
		var ms: Array = []
		for r in 5:
			var a := await _fps()
			for c in g[k]:
				if c is DirectionalLight3D: c.shadow_enabled = false
				else: c.visible = false
			var b := await _fps()
			for c in g[k]:
				if c is DirectionalLight3D: c.shadow_enabled = true
				else: c.visible = true
			ms.append(1000 / a - 1000 / b)
		ms.sort()
		print("%s: %.1f ms (ortanca)  aralik %.1f..%.1f  parca %d" % [k, ms[2], ms[0], ms[4], g[k].size()])
	print("temel %.0f FPS" % await _fps())
	w._sun.shadow_enabled = false
	print("golge yok %.0f" % await _fps())
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	print("msaa yok %.0f" % await _fps())
