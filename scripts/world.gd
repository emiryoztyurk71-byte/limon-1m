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
var _grass: MultiMeshInstance3D
var _env: Environment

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
		var k := 1.0 if m.site == 0 else 1.8
		m.near_d = [2.5, 6.0, 12.0][q] * k
		m.mid_d = [12.0, 23.0, 42.0][q] * k
		m.pile_mat.set_shader_parameter("near_fade", m.mid_d * 1.05)
	_sun.shadow_enabled = q > 0
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096][q], true)
	_sun.directional_shadow_max_distance = [20.0, 38.0, 65.0][q]
	_grass.multimesh.visible_instance_count = [0, 1800, 6000][q]
	get_viewport().scaling_3d_scale = [0.6, 0.8, 1.0][q]
	get_viewport().msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][q]

# ---------------------------------------------------------------- kurulum

func _environment() -> void:
	var sm := PanoramaSkyMaterial.new()
	sm.panorama = load("res://assets/sky/gok.exr")
	sm.energy_multiplier = 1.4
	var e := Environment.new()
	_env = e
	e.background_mode = Environment.BG_SKY
	e.sky = Sky.new()
	e.sky.sky_material = sm
	e.sky.radiance_size = Sky.RADIANCE_SIZE_128
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_sky_contribution = 0.65
	e.ambient_light_color = Color(0.80, 0.82, 0.86)
	e.ambient_light_energy = 0.85
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_white = 5.0
	e.tonemap_exposure = 1.12
	e.fog_enabled = true
	e.fog_light_color = Color(0.68, 0.76, 0.86)
	e.fog_density = 0.0009
	e.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = e
	add_child(we)
	_sun = DirectionalLight3D.new()
	# Yön, gökyüzü fotoğrafındaki güneşten ölçüldü.
	_sun.look_at_from_position(Vector3.ZERO, -Vector3(-0.368, 0.749, 0.551))
	_sun.light_color = Color(1.0, 0.94, 0.84)
	_sun.light_energy = 2.3
	_sun.shadow_enabled = true
	_sun.shadow_blur = 1.4
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(_sun)

const MASK := Rect2(-100, -100, 350, 230)

## Zemin haritası. R: toprak, G: ot çıkabilir, B: renk oynaması.
func _mask(pads: PackedVector4Array) -> ImageTexture:
	var im := Image.create(525, 345, false, Image.FORMAT_RGB8)
	var ns := FastNoiseLite.new()
	ns.frequency = 0.06
	for y in im.get_height():
		for x in im.get_width():
			var p := MASK.position + Vector2(x + 0.5, y + 0.5) / 1.5
			var w := ns.get_noise_2d(p.x * 3, p.y * 3) * 1.4
			var m := smoothstep(3.6, 1.8, absf(p.y - 74.0) + w)
			if p.x > -9.0 and p.x < 144.0: m = maxf(m, smoothstep(2.6, 0.9, absf(p.y - 58.0) + w))
			for q in pads: m = maxf(m, smoothstep(q.z + 0.3, q.z - 1.6, p.distance_to(Vector2(q.x, q.y)) + w))
			var g := 1.0 - smoothstep(0.1, 0.4, m)
			for s in 2: g *= smoothstep(D.FRUIT[s].radius - 1.5, D.FRUIT[s].radius + 0.5, p.distance_to(Vector2(D.FRUIT[s].cx, 0)))
			im.set_pixel(x, y, Color(m, g, ns.get_noise_2d(p.x, p.y) * 0.8 + 0.5))
	return ImageTexture.create_from_image(im)

func _scenery() -> void:
	var pads := PackedVector4Array()
	for s in 2:
		var stand := D.stand_pos(s)
		for q in [[D.press_pos(s) + Vector3(1, 0, 0), 5.2], [stand, 5.6], [D.kiosk_pos(s), 3.0], [D.travel_pos(s), 3.0], [Vector3(D.FRUIT[s].cx, 0, D.FRUIT[s].radius + 4.0), 6.5]]:
			pads.append(Vector4(q[0].x, q[0].z, q[1], 0))
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(900, 700)
	g.mesh = pm
	g.position = Vector3(65, 0, 0)
	var gm := ShaderMaterial.new()
	gm.shader = preload("res://shaders/ground.gdshader")
	for q in [["grass", "leafy_grass_diff"], ["grass2", "sparse_grass_diff"], ["dirt", "stony_dirt_path_diff"], ["dirt_n", "stony_dirt_path_nor"]]:
		gm.set_shader_parameter(q[0], Look.tex("tex/%s.jpg" % q[1]))
	var mask := _mask(pads)
	var area := Vector4(MASK.position.x, MASK.position.y, MASK.size.x, MASK.size.y)
	gm.set_shader_parameter("mask", mask)
	gm.set_shader_parameter("area", area)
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
				if p.distance_to(q) < pad + 2.0: return false
			if absf(p.x - D.FRUIT[s].cx) < 17.0 and p.z > 30.0 and p.z < 90.0 and pad > 3.0: return false
		return absf(p.z - 74.0) > (7.0 if pad > 3.0 else 4.0) and absf(p.x - D.GATE.x) > pad * 0.7 and (absf(p.z - 58.0) > pad or p.x < -12.0)
	var place := func(m: Mesh, count: int, smin: float, smax: float, pad: float, far: bool, shadow: bool) -> void:
		var xf: Array = []
		while xf.size() < count:
			var p := Vector3(rng.randf_range(-95, 245), 0, rng.randf_range(-95, 125))
			if far and p.x > -58 and p.x < 194 and p.z > -58 and p.z < 84 and rng.randf() < 0.72: continue
			if not free.call(p, pad): continue
			var k := rng.randf_range(smin, smax)
			xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(k, k * rng.randf_range(0.9, 1.15), k)), p - Vector3(0, 0.03 * k, 0)))
		Look.scatter(self, m, xf, shadow)
	place.call(Look.cards("island_tree_01", 1.0), 100, 7.0, 11.5, 6.0, true, true)
	place.call(Look.cards("island_tree_02", 1.0), 60, 7.0, 10.0, 6.0, true, true)
	place.call(Look.cards("tree_small_02", 1.0), 70, 8.0, 13.0, 6.0, true, true)
	place.call(Look.cards("searsia_lucida", 1.0), 70, 2.2, 4.4, 3.5, false, false)
	# Ufku kapatan orman ve tepeler
	var ring: Array = []
	for i in 320:
		var a := rng.randf() * TAU
		var r := rng.randf_range(1.0, 1.3)
		var k := rng.randf_range(15.0, 23.0)
		ring.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * k), Vector3(72 + cos(a) * 205 * r, -0.4, 10 + sin(a) * 150 * r)))
	Look.scatter(self, Look.cards("island_tree_01", 1.0), ring.slice(0, 200))
	Look.scatter(self, Look.cards("tree_small_02", 1.0), ring.slice(200))
	var hill := StandardMaterial3D.new()
	hill.albedo_texture = Look.tex("tex/leafy_grass_diff.jpg")
	hill.albedo_color = Color(0.30, 0.44, 0.22)
	hill.uv1_scale = Vector3(14, 7, 1)
	hill.roughness = 1.0
	for i in 26:
		var a := TAU * i / 26.0
		var sm := SphereMesh.new()
		sm.radius = rng.randf_range(50, 85)
		sm.height = sm.radius * rng.randf_range(0.6, 0.95)
		sm.radial_segments = 32
		sm.rings = 12
		var mi := MeshInstance3D.new()
		mi.mesh = sm
		mi.material_override = hill
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(70 + cos(a) * 320, -10, sin(a) * 260)
		add_child(mi)
	var fence: Array = []
	for z in range(-24, 27):
		if absf(z * 2.5 + 1.25 - D.GATE.z) < 4.2: continue
		fence.append(Transform3D(Basis(Vector3.RIGHT, rng.randf_range(-0.01, 0.01)), Vector3(D.GATE.x, 0, z * 2.5 + 1.25)))
	Look.scatter(self, Props.fence_mesh(), fence, true)
	var gx: Array = []
	for i in 6000:
		var k := rng.randf_range(0.35, 0.8)
		gx.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(k * 1.3, k, k * 1.3)), Vector3(rng.randf() * 40.0, 0, rng.randf() * 40.0)))
	var gmesh := Look.cards("grass_medium_01", 1.0)
	for i in 2:
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/grass.gdshader")
		m.set_shader_parameter("tex", Look.tex("nature2/grass_medium_01_%d.png" % i))
		m.set_shader_parameter("mask", mask)
		m.set_shader_parameter("area", area)
		gmesh.surface_set_material(i, m)
	_grass = Look.scatter(self, gmesh, gx)
	_grass.custom_aabb = AABB(Vector3(-500, -10, -500), Vector3(1200, 60, 1000))

func _build_site(s: int) -> void:
	var d: Dictionary = _site[s]
	var press := D.press_pos(s)
	var stand := D.stand_pos(s)
	# Sıkacak
	d.press = Node3D.new()
	d.press.position = press
	add_child(d.press)
	d.heap = Props.heap(self, s, 60 if s == 0 else 16, Vector3(0.85, 0.42, 0.85), press, 0.62 if s == 0 else 0.55)
	Kit.solid(self, Vector3(1.8, 1.6, 1.8), press + Vector3(0, 0.8, 0))
	d.press_label = Kit.label(self, "", press + Vector3(0, 3.5, 0), 30)
	# Su tankı
	var tank := press + Vector3(3.0, 0, 0.6)
	var st := Look.steel()
	Props.cyl(self, 0.95, 1.0, 0.22, tank + Vector3(0, 0.11, 0), st)
	Props.cyl(self, 0.95, 0.95, 0.12, tank + Vector3(0, 2.76, 0), st)
	Props.cyl(self, 0.2, 0.95, 0.22, tank + Vector3(0, 2.93, 0), st)
	for i in 4: Props.cyl(self, 0.03, 0.03, 2.5, tank + Vector3(sin(i * PI / 2 + 0.8) * 0.92, 1.45, cos(i * PI / 2 + 0.8) * 0.92), st)
	d.fluid = Props.cyl(self, 0.80, 0.80, 1.0, tank, Look.flat([Color(0.93, 0.74, 0.16), Color(0.80, 0.12, 0.14)][s], 0.12))
	Props.cyl(self, 0.87, 0.87, 2.5, tank + Vector3(0, 1.45, 0), Look.glass())
	Props.cyl(self, 0.04, 0.04, 0.25, tank + Vector3(0, 0.45, 0.98), st, Vector3(PI / 2, 0, 0))
	Kit.solid(self, Vector3(1.8, 2.8, 1.8), tank + Vector3(0, 1.4, 0))
	# Araba
	Props.stall(self, s, stand)
	Kit.solid(self, Vector3(2.9, 1.1, 0.8), stand + Vector3(0, 0.55, 0.5))
	d.stand_label = Props.board(self, stand + Vector3(2.75, 0, 1.5), 1.35, 0.25)
	d.order = Kit.label(self, "", stand, 24)
	Look.put(self, "hand_truck", stand + Vector3(3.3, 0, -1.0), 1.35, 0.5)
	for i in 3: Look.put(self, "wooden_crate_02", stand + Vector3(4.3 - (i % 2) * 0.15, 0.5 * (i / 2), 0.1 + (i % 2) * -1.35), 0.5, 1.5 + i * 0.1)
	# Satıcı
	d.seller = Look.human(self, "m05", stand + Vector3(0, 0, -0.35))
	Look.play(d.seller, "idle")
	# Yükseltme panosu
	var k := D.kiosk_pos(s)
	Props.board(self, k, 2.0, 0.0).text = "YÜKSELTMELER\n\nSepet, kürek,\nvakum, pres…\n\nTab"
	Kit.solid(self, Vector3(1.3, 2.0, 1.0), k + Vector3(0, 1.0, 0))
	# Hızlı geçiş
	var t := D.travel_pos(s)
	var w := Look.wood()
	for i in 8: Props.box(self, Vector3(2.2, 0.08, 0.26), t + Vector3(0, 0.05, -0.98 + i * 0.28), w)
	Props.cyl(self, 0.055, 0.065, 2.5, t + Vector3(-1.3, 1.25, -0.9), Look.wood(Color(0.7, 0.64, 0.58)))
	Props.box(self, Vector3(1.7, 0.4, 0.05), t + Vector3(-0.75, 2.2, -0.82), w, Vector3(0, 0, 0.03))
	d.travel_label = Label3D.new()
	d.travel_label.font = Ui.font(800)
	d.travel_label.font_size = 64
	d.travel_label.outline_size = 0
	d.travel_label.modulate = Color(0.10, 0.07, 0.04)
	d.travel_label.pixel_size = 0.0032
	d.travel_label.position = t + Vector3(-0.75, 2.19, -0.79)
	d.travel_label.rotation.z = 0.03
	add_child(d.travel_label)
	# Otomasyon bandı: sıkacaktan arabaya
	d.belt = Node3D.new()
	add_child(d.belt)
	var a := press + Vector3(0.4, 0, 1.6)
	var b := stand + Vector3(-1.9, 0, -1.5)
	Props.belt(d.belt, a, b)
	d.belt_a = a + Vector3(0, 0.64, 0)
	d.belt_b = b + Vector3(0, 0.64, 0)
	d.items = []
	for i in 6: d.items.append(Look.put(d.belt, "metal_jug", a, 0.46, i))
	spots.append_array([{id = "press%d" % s, pos = press, r = 4.2}, {id = "stand%d" % s, pos = stand, r = 4.2},
		{id = "kiosk%d" % s, pos = k, r = 3.4}, {id = "travel%d" % s, pos = t, r = 2.4}])

func _build_gate() -> void:
	var p := D.GATE
	Props.gate_frame(self, p)
	_gate = Props.gate_doors(self, p)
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
	var mat := Look.flat(Color(1.0, 0.72, 0.1), 0.4).duplicate() as StandardMaterial3D
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.5, 0.05)
	var cone := Props.cyl(_marker, 0.22, 0.0, 0.45, Vector3.ZERO, mat)
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.visible = false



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
		if lv == 0: Props.hand_press(d.press)
		else: Props.steel_press(d.press, lv)
		d.heap.position = D.press_pos(s) + Vector3(0, 1.12 if lv == 0 else 1.78, 0)
		d.seller.visible = G.up["seller%d" % s] > 0
		d.belt.visible = G.up["auto%d" % s] > 0
		var want: int = G.up["auto%d" % s] * 3
		while _drones[s].size() < want: _drones[s].append(_drone(s, _drones[s].size()))
		while _drones[s].size() > want: _drones[s].pop_back().node.queue_free()
		d.travel_label.text = ("KARPUZ DAĞI" if s == 0 else "LİMON DAĞI") if G.up.land > 0 else "KİLİTLİ"
		d.travel_label.font_size = 64 if G.up.land > 0 else 52
	_gate.visible = G.up.land == 0

func _drone(s: int, i: int) -> Dictionary:
	var n := Node3D.new()
	add_child(n)
	var d := Props.drone(n, s)
	n.scale = Vector3.ONE * (1.25 if s == 0 else 1.7)
	n.position = D.press_pos(s) + Vector3(0, 6, 0)
	return {node = n, load = d.load, rot = d.rot, t = i * 0.37, spot = D.press_pos(s)}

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
	c.material_override = Look.flat([Color(0.95, 0.78, 0.2, 0.8), Color(0.82, 0.12, 0.14, 0.85)][s], 0.1)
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
		_marker.position = ui.goal_pos + Vector3(0, 4.6 + sin(_t * 3.0) * 0.3, 0)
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
				_cust[c.id] = Look.human(self, Look.PEOPLE[c.m % 8], tgt)
			var n: Node3D = _cust[c.id]
			var mv := tgt - n.position
			n.position = n.position.lerp(tgt, minf(1.0, dt * 9.0))
			if mv.length() > 0.03:
				n.rotation.y = lerp_angle(n.rotation.y, atan2(mv.x, mv.z), dt * 9.0)
				Look.play(n, "walk", 2.2 if c.st == 0 else 1.9)
			else:
				n.rotation.y = lerp_angle(n.rotation.y, PI, dt * 6.0)
				Look.play(n, "idle")
			if c.st == 1:
				order = "%s bardak" % D.num(c.want)
				opos = n.position + Vector3(0, 2.05, 0)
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
		var sp := Vector2(mv.x, mv.z).length()
		if sp > 0.42: Look.play(body, "run", 1.5)
		elif sp > 0.05: Look.play(body, "walk", 2.6)
		else: Look.play(body, "idle")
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
	# Ekranda aynı karakterden iki tane olmasın.
	var model := "m06"
	if id != 1:
		var used: Array = _avatars.values().map(func(q): return q.get_meta("model"))
		model = "m09" if "m04" in used else "m04"
	n.set_meta("model", model)
	var b := Look.human(n, model, Vector3.ZERO)
	b.rotation.y = PI
	b.name = "govde"
	var sh := Props.shovel(n)
	sh.position = Vector3(0.38, 0.95, -0.35)
	sh.rotation.x = -0.35
	sh.name = "alet1"
	var v := Props.vacuum(n)
	v.position = Vector3(0.34, 0.98, -0.2)
	v.rotation.x = -0.3
	v.name = "alet2"
	var bs := Look.put(n, "wicker_basket_01", Vector3(0, 1.0, 0.33), 0.26)
	bs.rotation.x = -PI / 2
	Kit.label(n, "", Vector3(0, 2.15, 0), 22).name = "ad"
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
		d.heap.visible = G.hopper[s] > 0
		d.press_label.text = "Huni %s   Su %s" % [D.num(G.hopper[s]), D.num(G.juice[s])]
		d.stand_label.text = ("BUZ GİBİ\nLİMONATA\n\n%s ₺" if s == 0 else "TAZE\nKARPUZ SUYU\n\n%s ₺") % _money(G.price(s))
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
