class_name World extends Node3D
## Sahneyi kurar ve G'deki durumu görünür kılar.

var mount: Array[Mountain] = []
var loose: Loose
var player: Player
var ui: Ui
var spots: Array = []            # {id, pos, r}
var _sun: DirectionalLight3D
var _menu_cam: Camera3D
var _marker: Node3D
var _gate: Node3D
var _site: Array = [{}, {}]
var _avatars := {}
var _cust := {}
var _fly: Array = []
var _fly_mm: Array[MultiMesh] = []
var _drones: Array = [[], []]
var _texts: Array = []
var _splash: Array[CPUParticles3D] = []
var _splash_i := 0
var _t := 0.0

func _ready() -> void:
	G.world = self
	_environment()
	for s in 2:
		var m := Mountain.new()
		add_child(m)
		m.setup(s)
		mount.append(m)
	loose = Loose.new()
	add_child(loose)
	_scenery()
	for s in 2: _build_site(s)
	_build_gate()
	_build_fx()
	_menu_cam = Camera3D.new()
	_menu_cam.fov = 60
	_menu_cam.far = 420
	add_child(_menu_cam)
	_menu_cam.make_current()
	ui = Ui.new()
	add_child(ui)
	G.bought.connect(_on_bought)
	G.joined.connect(enter)
	G.left.connect(func(_w): exit())
	for s in 2: mount[s].set_counts(Mountain.generate(s))
	refresh()

func _exit_tree() -> void:
	if G.world == self: G.world = null

# ---------------------------------------------------------------- giriş / çıkış

func enter() -> void:
	if player: player.queue_free()
	player = Player.new()
	player.position = G.me().get("pos", D.spawn_pos(0)) + Vector3(randf_range(-1, 1), 0.2, 0)
	add_child(player)
	player.cam.make_current()
	refresh()
	ui.show_game()

func exit() -> void:
	if player:
		player.queue_free()
		player = null
	for d in [_avatars, _cust]:
		for k in d: d[k].queue_free()
		d.clear()
	loose.kind.fill(-1)
	for i in Loose.CAP: loose.remove(i)
	_menu_cam.make_current()
	for s in 2: mount[s].set_counts(Mountain.generate(s))
	refresh()

func quality(q: int) -> void:
	for m in mount:
		var k := 1.0 if m.site == 0 else 1.7
		m.near_d = [5.0, 10.0, 18.0][q] * k
		m.mid_d = [18.0, 32.0, 52.0][q] * k
	_sun.shadow_enabled = q > 0
	_sun.directional_shadow_max_distance = [20.0, 45.0, 70.0][q]
	get_viewport().scaling_3d_scale = [0.67, 0.85, 1.0][q]
	get_viewport().msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][q]

# ---------------------------------------------------------------- kurulum

func _environment() -> void:
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.20, 0.52, 0.82)
	sm.sky_horizon_color = Color(0.80, 0.90, 0.90)
	sm.ground_bottom_color = Color(0.45, 0.62, 0.38)
	sm.ground_horizon_color = Color(0.80, 0.90, 0.90)
	sm.sun_angle_max = 12.0
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = Sky.new()
	e.sky.sky_material = sm
	e.sky.radiance_size = Sky.RADIANCE_SIZE_64
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.85, 0.95)
	e.ambient_light_energy = 0.38
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_white = 2.2
	e.fog_enabled = true
	e.fog_light_color = Color(0.62, 0.78, 0.84)
	e.fog_density = 0.0011
	e.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = e
	add_child(we)
	_sun = DirectionalLight3D.new()
	_sun.rotation = Vector3(-0.85, 0.65, 0)
	_sun.light_color = Color(1.0, 0.95, 0.83)
	_sun.light_energy = 0.92
	_sun.shadow_enabled = true
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(_sun)

func _scenery() -> void:
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(700, 500)
	g.mesh = pm
	g.position = Vector3(65, 0, 0)
	var gm := ShaderMaterial.new()
	gm.shader = preload("res://shaders/ground.gdshader")
	g.material_override = gm
	add_child(g)
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	b.add_child(cs)
	add_child(b)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var free := func(p: Vector3, pad: float) -> bool:
		for s in 2:
			if Vector2(p.x - D.FRUIT[s].cx, p.z).length() < D.FRUIT[s].radius + pad: return false
			for q in [D.press_pos(s), D.kiosk_pos(s), D.stand_pos(s), D.travel_pos(s)]:
				if p.distance_to(q) < pad + 1.0: return false
			if absf(p.x - D.FRUIT[s].cx) < 16.0 and p.z > 30.0 and p.z < 90.0 and pad > 3.0: return false
		return absf(p.z - 74.0) > 4.5 and absf(p.x - D.GATE.x) > 1.5
	var place := func(path: String, count: int, smin: float, smax: float, pad: float, far: bool) -> void:
		var xf: Array = []
		while xf.size() < count:
			var p := Vector3(rng.randf_range(-85, 235), 0, rng.randf_range(-85, 115))
			if far and p.x > -58 and p.x < 194 and p.z > -58 and p.z < 82 and rng.randf() < 0.8: continue
			if not free.call(p, pad): continue
			xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(smin, smax)), p))
		Kit.scatter(self, path, xf, pad > 3.0)
	place.call("nature/tree_default", 90, 4.5, 8.0, 5.0, true)
	place.call("nature/tree_oak", 80, 5.0, 8.5, 5.0, true)
	place.call("nature/tree_fat", 70, 4.5, 7.5, 5.0, true)
	place.call("nature/tree_detailed", 40, 5.0, 7.5, 5.0, true)
	place.call("nature/plant_bush", 90, 2.5, 5.0, 2.0, false)
	place.call("nature/rock_largeA", 24, 1.5, 4.0, 3.0, true)
	place.call("nature/rock_smallA", 40, 1.5, 3.5, 2.0, false)
	place.call("nature/flower_yellowA", 120, 2.0, 3.0, 1.0, false)
	place.call("nature/flower_redA", 80, 2.0, 3.0, 1.0, false)
	place.call("nature/flower_purpleA", 80, 2.0, 3.0, 1.0, false)
	place.call("nature/grass", 420, 1.6, 3.0, 1.0, false)
	var fence: Array = []
	for z in range(-24, 27):
		if absf(z * 2.5 + 1.25 - D.GATE.z) < 4.0: continue
		fence.append(Transform3D(Basis(Vector3.UP, PI / 2).scaled(Vector3.ONE * 2.5), Vector3(D.GATE.x, 0, z * 2.5 + 1.25)))
	Kit.scatter(self, "nature/fence_simple", fence)
	var hills: Array = []
	for i in 26:
		var a := TAU * i / 26.0
		var sm := SphereMesh.new()
		sm.radius = rng.randf_range(35, 60)
		sm.height = sm.radius * rng.randf_range(0.7, 1.1)
		sm.radial_segments = 14
		sm.rings = 6
		var mi := MeshInstance3D.new()
		mi.mesh = sm
		mi.material_override = Kit.mat(Color(0.20, 0.42, 0.20).lerp(Color(0.28, 0.50, 0.30), rng.randf()), 1.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(70 + cos(a) * 270, -8, sin(a) * 210)
		add_child(mi)

func _build_site(s: int) -> void:
	var d: Dictionary = _site[s]
	var cx: float = D.FRUIT[s].cx
	var pad := Color(0.80, 0.70, 0.50)
	var press := D.press_pos(s)
	var stand := D.stand_pos(s)
	Kit.cyl(self, 3.6, 3.6, 0.06, press + Vector3(0, 0.03, 0), pad, 24)
	Kit.cyl(self, 4.2, 4.2, 0.06, stand + Vector3(0, 0.03, 0), pad, 24)
	# Sıkacak
	d.press = Node3D.new()
	d.press.position = press
	add_child(d.press)
	Kit.solid(self, Vector3(2.0, 1.4, 2.0), press + Vector3(0, 0.7, 0))
	d.press_label = Kit.label(self, "", press + Vector3(0, 4.6, 0), 52)
	# Su tankı
	var tank := press + Vector3(3.0, 0, 0.6)
	Kit.cyl(self, 0.95, 0.95, 0.25, tank + Vector3(0, 0.125, 0), Color(0.36, 0.38, 0.52))
	Kit.cyl(self, 0.95, 0.95, 0.15, tank + Vector3(0, 2.75, 0), Color(0.36, 0.38, 0.52))
	d.fluid = Kit.cyl(self, 0.78, 0.78, 1.0, tank, [Color(1.0, 0.86, 0.25), Color(0.95, 0.25, 0.28)][s])
	d.fluid_y = 0.25
	Kit.cyl(self, 0.88, 0.88, 2.5, tank + Vector3(0, 1.45, 0), Color(0.75, 0.92, 1.0, 0.22))
	Kit.solid(self, Vector3(1.8, 2.8, 1.8), tank + Vector3(0, 1.4, 0))
	# Araba
	Kit.put(self, "town/stall-red" if s == 0 else "town/stall-green", stand, 2.3, 0.0)
	Kit.solid(self, Vector3(2.3, 1.0, 2.0), stand + Vector3(0, 0.5, 0))
	Kit.put(self, "town/cart-high", stand + Vector3(3.4, 0, -0.5), 2.4, 0.5)
	Kit.solid(self, Vector3(1.6, 1.6, 2.6), stand + Vector3(3.4, 0.8, -0.5))
	for i in 3: Kit.put(self, "food/cocktail" if s else "food/glass", stand + Vector3(-0.7 + i * 0.35, 0.86, 0.75), 1.1)
	var pile := MeshInstance3D.new()
	pile.mesh = Kit.fruit(s, true)
	pile.position = stand + Vector3(0, 3.35, 0)
	pile.scale = Vector3.ONE * (3.2 if s == 0 else 1.7)
	pile.rotation.z = 0.5
	add_child(pile)
	d.stand_label = Kit.label(self, "", stand + Vector3(0, 4.5, 0), 58, Color(1, 0.93, 0.5) if s == 0 else Color(1, 0.7, 0.68))
	d.order = Kit.label(self, "", stand, 36)
	for i in 2: Kit.put(self, "town/lantern", stand + Vector3(-3.4 + i * 9.4, 0, 2.6), 2.0)
	# Satıcı
	d.seller = Kit.put(self, "chars/character-worker", stand + Vector3(0, 0, -1.5), 2.5)
	_loop_anim(d.seller, "idle")
	# Yükseltme panosu
	var k := D.kiosk_pos(s)
	Kit.put(self, "factory/screen-wide", k, 2.4)
	Kit.solid(self, Vector3(2.8, 2.2, 0.8), k + Vector3(0, 1.1, 0))
	Kit.label(self, "YÜKSELTMELER", k + Vector3(0, 3.0, 0), 50)
	# Hızlı geçiş
	var t := D.travel_pos(s)
	Kit.cyl(self, 1.5, 1.7, 0.18, t + Vector3(0, 0.09, 0), Color(0.30, 0.55, 0.62), 20)
	Kit.cyl(self, 1.1, 1.1, 0.2, t + Vector3(0, 0.12, 0), Color(0.62, 0.90, 0.88), 20)
	d.travel_label = Kit.label(self, "", t + Vector3(0, 2.4, 0), 46)
	# Otomasyon bandı: sıkacaktan arabaya
	d.belt = Node3D.new()
	add_child(d.belt)
	var a := press + Vector3(0, 0, 2.2)
	var b := stand + Vector3(-1.6, 0, -1.4)
	var ln := a.distance_to(b)
	var yaw := atan2(b.x - a.x, b.z - a.z) + PI / 2
	for i in int(ln / 1.8):
		Kit.put(d.belt, "factory/conveyor-long", a.lerp(b, (i + 0.5) / int(ln / 1.8)), 0.92, yaw)
	d.belt_a = a + Vector3(0, 0.38, 0)
	d.belt_b = b + Vector3(0, 0.38, 0)
	d.items = []
	for i in 7: d.items.append(Kit.put(d.belt, "food/barrel", a, 0.7))
	spots.append_array([{id = "press%d" % s, pos = press, r = 4.2}, {id = "stand%d" % s, pos = stand, r = 4.2},
		{id = "kiosk%d" % s, pos = k, r = 3.4}, {id = "travel%d" % s, pos = t, r = 2.4}])

func _build_gate() -> void:
	var p := D.GATE
	Kit.put(self, "factory/structure-doorway-wide", p + Vector3(0, 0, 0), 2.0, PI / 2)
	_gate = Kit.put(self, "factory/door-wide-closed", p, 2.0, PI / 2)
	Kit.label(self, "KARPUZ DAĞI →", p + Vector3(-1, 7.2, 0), 80, Color(0.75, 1.0, 0.6))
	spots.append({id = "gate", pos = p + Vector3(-1, 0, 0), r = 5.0})

func _build_fx() -> void:
	for s in 2:
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.mesh = Kit.fruit(s, true)
		m.instance_count = 160
		m.visible_instance_count = 0
		_fly_mm.append(m)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = m
		mi.custom_aabb = AABB(Vector3(-400, -50, -400), Vector3(800, 200, 800))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	for i in 8:
		var c := CPUParticles3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.06
		sm.height = 0.12
		sm.radial_segments = 5
		sm.rings = 3
		c.mesh = sm
		c.emitting = false
		c.one_shot = true
		c.explosiveness = 0.95
		c.amount = 18
		c.lifetime = 0.7
		c.direction = Vector3.UP
		c.spread = 60
		c.initial_velocity_min = 2.0
		c.initial_velocity_max = 4.5
		c.scale_amount_min = 0.5
		c.scale_amount_max = 1.4
		add_child(c)
		_splash.append(c)
	_marker = Node3D.new()
	add_child(_marker)
	var cone := Kit.cyl(_marker, 0.45, 0.0, 0.9, Vector3.ZERO, Color(1.0, 0.45, 0.2), 4)
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.visible = false

static func _loop_anim(n: Node, a: String, speed := 1.0) -> void:
	var ap: AnimationPlayer = n.find_children("*", "AnimationPlayer", true, false)[0]
	if ap.current_animation == a: return
	ap.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	ap.play(a, 0.15, speed)

# ---------------------------------------------------------------- satın almalar

func _on_bought(k: String) -> void:
	if k.begins_with("win"):
		Sfx.play("fanfar")
		if ui: ui.win(int(k.right(1)))
		return
	Sfx.play("fanfar" if k in ["land", "auto0", "auto1", "vac"] else "alis")
	refresh.call_deferred()
	if player: player.refresh_tools.call_deferred()

## Seviyelere göre değişen modelleri yeniden kurar.
func refresh() -> void:
	for s in 2:
		var d: Dictionary = _site[s]
		var lv: int = G.up["press%d" % s]
		for c in d.press.get_children(): c.queue_free()
		if lv == 0:
			Kit.put(d.press, "food/barrel", Vector3.ZERO, 2.2)
			Kit.put(d.press, "factory/hopper-round", Vector3(0, 1.45, 0), 1.0)
			Kit.put(d.press, "factory/lever-single", Vector3(1.0, 0.9, 0), 1.6)
		else:
			Kit.put(d.press, ["factory/machine", "factory/machine-window", "factory/machine-window-bar", "factory/machine-fortified", "factory/machine-fortified"][lv - 1], Vector3.ZERO, 1.35)
			Kit.put(d.press, "factory/hopper-square" if lv < 4 else "factory/hopper-high-square", Vector3(0, 1.7, 0), 1.1 + lv * 0.08)
			for i in lv - 1: Kit.put(d.press, "factory/cog-a", Vector3(-0.95, 0.5 + i * 0.35, 0.5 - i * 0.3), 0.5 + i * 0.12).rotation.z = PI / 2
		d.seller.visible = G.up["seller%d" % s] > 0
		d.belt.visible = G.up["auto%d" % s] > 0
		var want: int = G.up["auto%d" % s] * 3
		while _drones[s].size() < want: _drones[s].append(_drone(s, _drones[s].size()))
		while _drones[s].size() > want: _drones[s].pop_back().node.queue_free()
		d.travel_label.text = ("KARPUZ DAĞI" if s == 0 else "LİMON DAĞI") if G.up.land > 0 else "KİLİTLİ"
	_gate.visible = G.up.land == 0

func _drone(s: int, i: int) -> Dictionary:
	var n := Node3D.new()
	add_child(n)
	var c := [Color(0.95, 0.55, 0.16), Color(0.85, 0.25, 0.25)][s] as Color
	Kit.box(n, Vector3(0.7, 0.28, 0.7), Vector3.ZERO, Color(0.30, 0.33, 0.50))
	Kit.box(n, Vector3(0.4, 0.12, 0.4), Vector3(0, 0.2, 0), c)
	var rot: Array = []
	for a in 4:
		var p := Vector3(0.55 if a % 2 else -0.55, 0.12, 0.55 if a < 2 else -0.55)
		Kit.box(n, Vector3(0.09, 0.09, 0.09), p, Color(0.2, 0.22, 0.3))
		rot.append(Kit.box(n, Vector3(0.75, 0.02, 0.08), p + Vector3(0, 0.08, 0), Color(0.92, 0.94, 0.96)))
	var load := Node3D.new()
	n.add_child(load)
	for q in 5:
		var m := MeshInstance3D.new()
		m.mesh = Kit.fruit(s, false)
		m.position = Vector3((q % 2) * 0.3 - 0.15, -0.35 - (q / 4) * 0.25, (q / 2) * 0.3 - 0.2)
		m.scale = Vector3.ONE * (1.0 if s == 0 else 0.6)
		load.add_child(m)
	n.scale = Vector3.ONE * (1.1 if s == 0 else 1.5)
	n.position = D.press_pos(s) + Vector3(0, 6, 0)
	return {node = n, load = load, rot = rot, t = i * 0.37, spot = D.press_pos(s)}

# ---------------------------------------------------------------- efektler

func fx(what: String, pos: Vector3, n: int) -> void:
	match what:
		"plop":
			Sfx.play("pop", 0.8, pos)
			splash(pos, 0)
		"squeeze0", "squeeze1":
			var s := int(what.right(1))
			Sfx.play("sik", 1.0, pos)
			splash(pos + Vector3(0, 1.5, 0), s)
			var tw := create_tween()
			tw.tween_property(_site[s].press, "scale", Vector3(1.07, 0.88, 1.07), 0.07)
			tw.tween_property(_site[s].press, "scale", Vector3.ONE, 0.16)
		"sale":
			Sfx.play("coin", 1.0, pos)
			Sfx.play("bardak", 1.0, pos)
			_float("+%s ₺" % D.num(n), pos, Color(1.0, 0.92, 0.4))
		"gold":
			Sfx.play("altin")
			splash(pos, 0)
			_float("ALTIN! +%s ₺" % D.num(n), pos + Vector3.UP * 0.6, Color(1.0, 0.75, 0.2))
		"crack":
			Sfx.play("kir", 1.0, pos)
			splash(pos, 1)
		"throw": Sfx.play("dolu", 1.4, pos)

func _float(t: String, pos: Vector3, c: Color) -> void:
	if _texts.size() > 8: return
	var l := Kit.label(self, t, pos, 64, c)
	l.no_depth_test = true
	_texts.append(l)
	var tw := create_tween()
	tw.tween_property(l, "position:y", pos.y + 1.5, 1.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.4).set_delay(0.6)
	tw.parallel().tween_property(l, "outline_modulate:a", 0.0, 0.4).set_delay(0.6)
	tw.tween_callback(func(): _texts.erase(l); l.queue_free())

func splash(pos: Vector3, s: int) -> void:
	var c := _splash[_splash_i]
	_splash_i = (_splash_i + 1) % _splash.size()
	c.position = pos
	c.material_override = Kit.mat([Color(1.0, 0.88, 0.25), Color(0.95, 0.22, 0.26)][s])
	c.restart()

func fly(who: int, s: int, from: PackedVector3Array) -> void:
	for p in from:
		if _fly.size() > 150: return
		_fly.append({s = s, a = p, who = who, t = -randf() * 0.09, d = randf_range(0.2, 0.32) if who else randf_range(0.35, 0.6),
			o = Vector3(randf_range(-0.2, 0.2), randf_range(0, 0.25), randf_range(-0.2, 0.2))})

func _target(who: int, s: int) -> Vector3:
	if who == 0: return D.press_pos(s) + Vector3(0, 2.6, 0)
	if who == multiplayer.get_unique_id() and player: return player.nozzle()
	if _avatars.has(who): return _avatars[who].position + Vector3(0, 1.0, 0)
	return D.press_pos(s)

# ---------------------------------------------------------------- her kare

func _process(dt: float) -> void:
	_t += dt
	if not G.playing:
		var a := _t * 0.045 + 0.9
		_menu_cam.position = Vector3(sin(a) * 62, 17 + sin(_t * 0.2) * 1.5, cos(a) * 62)
		_menu_cam.look_at(Vector3(0, 6, 0))
	_update_fly(dt)
	_update_drones(dt)
	_update_customers(dt)
	_update_avatars(dt)
	_update_sites(dt)
	_marker.visible = G.playing and ui.goal_pos != Vector3.INF
	if _marker.visible:
		_marker.position = ui.goal_pos + Vector3(0, 6.0 + sin(_t * 3.0) * 0.3, 0)
		_marker.rotation.y = _t * 2.0

func _update_fly(dt: float) -> void:
	var n := [0, 0]
	var i := _fly.size() - 1
	while i >= 0:
		var f: Dictionary = _fly[i]
		f.t += dt
		if f.t >= f.d:
			_fly.remove_at(i)
			if f.who == multiplayer.get_unique_id(): Sfx.play("pop", 0.9 + randf() * 0.5)
			elif f.who == 0: Sfx.play("dolu", 1.0, f.a)
		elif f.t > 0.0:
			var k: float = f.t / f.d
			var p: Vector3 = f.a.lerp(_target(f.who, f.s) + f.o, k * k * (3.0 - 2.0 * k))
			p.y += sin(k * PI) * (0.35 if f.who else 1.6)
			var b := Basis.from_euler(Vector3(k * 9.0, k * 5.0, 0)).scaled(Vector3.ONE * (1.0 - 0.55 * k * float(f.who != 0)))
			_fly_mm[f.s].set_instance_transform(n[f.s], Transform3D(b, p))
			n[f.s] += 1
		i -= 1
	for s in 2: _fly_mm[s].visible_instance_count = n[s]

func _update_drones(dt: float) -> void:
	for s in 2:
		var done: bool = mount[s].remaining <= 0
		var home := D.press_pos(s) + Vector3(0, 4.4, 0)
		for q in _drones[s].size():
			var d: Dictionary = _drones[s][q]
			d.t += dt * 0.16
			if d.t >= 1.0:
				d.t -= 1.0
			var spot: Vector3 = G.auto_spot[s]
			if d.t < 0.05 and spot != Vector3.INF: d.spot = spot + Vector3((q % 3 - 1) * 1.2, 1.0, (q / 3 - 1) * 1.2)
			var k: float = d.t * 2.0 if d.t < 0.5 else 2.0 - d.t * 2.0
			k = smoothstep(0.08, 0.92, k)
			var goal: Vector3 = home.lerp(d.spot, k) + Vector3(0, sin(k * PI) * 7.0 + sin(_t * 2.0 + q) * 0.2, 0)
			if done: goal = home + Vector3((q % 4 - 1.5) * 1.6, 1.5 + (q / 4) * 1.4, 0)
			var nd: Node3D = d.node
			var mv: Vector3 = goal - nd.position
			nd.position = nd.position.lerp(goal, minf(1.0, dt * 5.0))
			if Vector2(mv.x, mv.z).length() > 0.05: nd.rotation.y = lerp_angle(nd.rotation.y, atan2(mv.x, mv.z), dt * 4.0)
			d.load.visible = d.t > 0.5 and not done
			for r in d.rot: r.rotation.y += dt * 38.0

func _update_customers(dt: float) -> void:
	var seen := {}
	for s in 2:
		var order := ""
		var opos := Vector3.ZERO
		for c in G.customers[s]:
			seen[c.id] = true
			var tgt := Vector3(c.x, 0, c.z)
			if not _cust.has(c.id):
				var nm := "chars/character-%s-%s" % ["male" if c.m < 6 else "female", "abcdef"[c.m % 6]]
				_cust[c.id] = Kit.put(self, nm, tgt, 2.5)
			var n: Node3D = _cust[c.id]
			var mv := tgt - n.position
			n.position = n.position.lerp(tgt, minf(1.0, dt * 9.0))
			if mv.length() > 0.03:
				n.rotation.y = lerp_angle(n.rotation.y, atan2(mv.x, mv.z), dt * 9.0)
				_loop_anim(n, "walk", 1.4)
			else:
				n.rotation.y = lerp_angle(n.rotation.y, PI, dt * 6.0)
				_loop_anim(n, "idle")
			if c.st == 1:
				order = "%s bardak" % D.num(c.want)
				opos = n.position + Vector3(0, 2.4, 0)
		_site[s].order.text = order
		_site[s].order.position = opos
	for id in _cust.keys():
		if not seen.has(id):
			_cust[id].queue_free()
			_cust.erase(id)

func _update_avatars(dt: float) -> void:
	var my := multiplayer.get_unique_id()
	for id in G.players:
		if id == my or not G.playing: continue
		if not _avatars.has(id): _avatars[id] = _avatar(id)
		var p: Dictionary = G.players[id]
		var n: Node3D = _avatars[id]
		var mv: Vector3 = p.pos - n.position
		n.position = p.pos if mv.length() > 12.0 else n.position.lerp(p.pos, minf(1.0, dt * 13.0))
		n.rotation.y = lerp_angle(n.rotation.y, p.yaw, minf(1.0, dt * 13.0))
		var body := n.get_node("govde")
		if not p.ground: _loop_anim(body, "jump")
		elif Vector2(mv.x, mv.z).length() > 0.06: _loop_anim(body, "sprint")
		elif p.use: _loop_anim(body, "interact-right", 1.5)
		else: _loop_anim(body, "idle")
		for t in 2: n.get_node("alet%d" % (t + 1)).visible = p.tool == t + 1
		(n.get_node("ad") as Label3D).text = "%s\n%s/%s" % [p.name, D.num(G.weight(p)), D.num(G.cap())]
	for id in _avatars.keys():
		if not G.players.has(id):
			_avatars[id].queue_free()
			_avatars.erase(id)

func _avatar(id: int) -> Node3D:
	var n := Node3D.new()
	n.position = G.players[id].pos
	add_child(n)
	var b := Kit.put(n, "chars/character-male-b" if id == 1 else "chars/character-male-e", Vector3.ZERO, 2.5, PI)
	b.name = "govde"
	var sh := Player.make_shovel(n)
	sh.position = Vector3(0.6, 0.9, -0.5)
	sh.name = "alet1"
	var v := Player.make_vacuum(n)
	v.position = Vector3(0.55, 0.95, -0.5)
	v.name = "alet2"
	Kit.label(n, "", Vector3(0, 2.35, 0), 26).name = "ad"
	return n

func _update_sites(dt: float) -> void:
	for s in 2:
		var d: Dictionary = _site[s]
		var f: Dictionary = D.FRUIT[s]
		var on: bool = G.open(s)
		var cam := get_viewport().get_camera_3d()
		var near := cam and cam.global_position.distance_to(D.press_pos(s)) < 60.0
		d.press_label.visible = near and on and G.playing
		d.stand_label.visible = near and on
		if not near: continue
		d.press_label.text = "Huni %s   Su %s" % [D.num(G.hopper[s]), D.num(G.juice[s])]
		d.stand_label.text = "LİMONATA  %s ₺" % _money(G.price(s)) if s == 0 else "KARPUZ SUYU  %s ₺" % _money(G.price(s))
		var h := clampf(log(1.0 + G.juice[s]) / log(20000.0), 0.0, 1.0) * 2.45 + 0.02
		var fl: MeshInstance3D = d.fluid
		fl.scale.y = lerpf(fl.scale.y, h, minf(1.0, dt * 5.0))
		fl.position.y = 0.25 + fl.scale.y * 0.5
		var lv: int = G.up["press%d" % s]
		if lv > 0 and G.hopper[s] > 0:
			d.press.scale.y = 1.0 + sin(_t * 22.0) * 0.012
			for c in d.press.get_children():
				if String(c.name).begins_with("cog"): c.rotate_object_local(Vector3.UP, dt * 4.0)
		if d.belt.visible:
			for i in d.items.size():
				var k := fposmod(_t * 0.13 + float(i) / d.items.size(), 1.0)
				d.items[i].position = d.belt_a.lerp(d.belt_b, k)

static func _money(v: float) -> String:
	return D.num(v) if is_equal_approx(v, roundf(v)) else ("%.1f" % v).replace(".", ",")
