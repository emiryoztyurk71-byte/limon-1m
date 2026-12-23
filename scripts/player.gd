class_name Player extends CharacterBody3D
## Yerel oyuncu: hareket, kamera, eldeki alet ve etkileşim.

const VAC_POS := Vector3(0.40, -0.40, -0.78)
const SKIN := Color(0.98, 0.72, 0.55)
const SLEEVE := Color(0.20, 0.50, 0.42)
var cam: Camera3D
var tool := 0
var clicks := 0
var using := false
var spot := ""
var _view: Node3D
var _tools: Array[Node3D] = []
var _basket: Node3D
var _fill: MultiMesh
var _swing := 0.0
var _swing_cd := 0.0
var _send := 0.0
var _use_t := 0.0
var _step := 0.0
var _bob := 0.0
var _sway := Vector2.ZERO
var _sprint_fov := 0.0

func _ready() -> void:
	var cs := CollisionShape3D.new()
	var c := CapsuleShape3D.new()
	c.radius = 0.35
	c.height = 1.75
	cs.shape = c
	cs.position.y = 0.875
	add_child(cs)
	collision_layer = 4
	collision_mask = 1
	floor_max_angle = deg_to_rad(58)
	floor_snap_length = 0.45
	cam = Camera3D.new()
	cam.position.y = 1.6
	cam.near = 0.04
	cam.far = 420
	add_child(cam)
	_view = Node3D.new()
	cam.add_child(_view)
	_build_view()
	_view.scale = Vector3.ONE * 0.8
	refresh_tools()

# ---------------------------------------------------------------- eldekiler

static func make_shovel(parent: Node) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	var h := Kit.cyl(n, 0.025, 0.025, 1.0, Vector3(0, 0, 0.1), Color(0.66, 0.42, 0.24), 8)
	h.rotation.x = PI / 2
	Kit.box(n, Vector3(0.2, 0.04, 0.04), Vector3(0, 0, 0.6), Color(0.66, 0.42, 0.24))
	var b := Kit.box(n, Vector3(0.34, 0.025, 0.42), Vector3(0, -0.02, -0.58), Color(0.72, 0.76, 0.84))
	b.rotation.x = 0.12
	for x in [-0.17, 0.17]: Kit.box(n, Vector3(0.025, 0.08, 0.42), Vector3(x, 0.01, -0.58), Color(0.62, 0.66, 0.76))
	return n

static func make_vacuum(parent: Node) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	var tank := Kit.cyl(n, 0.13, 0.13, 0.36, Vector3(0, 0.02, 0.1), Color(0.95, 0.55, 0.16), 12)
	tank.rotation.x = PI / 2
	var ring := Kit.cyl(n, 0.137, 0.137, 0.05, Vector3(0, 0.02, 0.0), Color(0.30, 0.33, 0.50), 12)
	ring.rotation.x = PI / 2
	var hose := Kit.cyl(n, 0.055, 0.055, 0.4, Vector3(0, 0, -0.26), Color(0.30, 0.33, 0.50), 10)
	hose.rotation.x = PI / 2
	var mouth := Kit.cyl(n, 0.14, 0.06, 0.16, Vector3(0, 0, -0.52), Color(0.85, 0.88, 0.95), 12)
	mouth.rotation.x = -PI / 2
	Kit.box(n, Vector3(0.05, 0.16, 0.07), Vector3(0, -0.15, 0.12), Color(0.30, 0.33, 0.50))
	return n

func _arm(parent: Node, pos: Vector3) -> void:
	var a := Node3D.new()
	parent.add_child(a)
	a.position = pos
	Kit.box(a, Vector3(0.11, 0.11, 0.14), Vector3.ZERO, SKIN)
	Kit.box(a, Vector3(0.14, 0.14, 0.4), Vector3(0, -0.02, 0.26), SLEEVE)

func _build_view() -> void:
	var hand := Node3D.new()
	_view.add_child(hand)
	hand.position = Vector3(0.30, -0.27, -0.55)
	hand.rotation = Vector3(0.25, 0.2, 0)
	_arm(hand, Vector3.ZERO)
	for i in 3: Kit.box(hand, Vector3(0.03, 0.035, 0.09), Vector3(-0.037 + i * 0.037, 0.03, -0.1), SKIN)
	var sh := make_shovel(_view)
	sh.position = Vector3(0.30, -0.28, -0.62)
	sh.rotation = Vector3(-0.1, 0.18, 0.1)
	_arm(sh, Vector3(0.0, 0.0, 0.25))
	var v := make_vacuum(_view)
	v.position = VAC_POS
	v.rotation = Vector3(0.06, 0.12, 0)
	_arm(v, Vector3(0.0, -0.16, 0.16))
	_tools = [hand, sh, v]
	_basket = Node3D.new()
	_view.add_child(_basket)
	_basket.position = Vector3(-0.47, -0.50, -0.86)
	_basket.rotation = Vector3(0.3, 0.3, 0)
	var wood := Color(0.72, 0.47, 0.26)
	var body := Kit.cyl(_basket, 0.17, 0.12, 0.17, Vector3.ZERO, wood, 12)
	(body.mesh as CylinderMesh).cap_top = false
	body.material_override = Kit.mat(wood).duplicate()
	(body.material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	for y in [-0.05, 0.03, 0.085]:
		var t := TorusMesh.new()
		var r: float = 0.135 + (y + 0.05) * 0.28
		t.inner_radius = r - 0.006
		t.outer_radius = r + 0.016
		t.rings = 14
		t.ring_segments = 5
		Kit._mi(_basket, t, Vector3(0, y, 0), wood.darkened(0.18))
	_fill = MultiMesh.new()
	_fill.transform_format = MultiMesh.TRANSFORM_3D
	_fill.instance_count = 34
	_fill.visible_instance_count = 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 34:
		var lay := i / 9
		var a := i * 2.4
		var rr: float = sqrt((i % 9 + 0.4) / 9.0) * (0.12 - lay * 0.018)
		_fill.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(rng.randf() * 6, rng.randf() * 6, 0)).scaled(Vector3.ONE * 0.2), Vector3(cos(a) * rr, -0.05 + lay * 0.045, sin(a) * rr)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _fill
	_basket.add_child(mi)
	for m in _view.find_children("*", "GeometryInstance3D", true, false): m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func refresh_tools() -> void:
	if not has_tool(tool): tool = 0
	for i in 3: _tools[i].visible = i == tool

static func has_tool(t: int) -> bool:
	return t == 0 or (t == 1 and G.up.shovel > 0) or (t == 2 and G.up.vac > 0)

func set_tool(t: int) -> void:
	if t == tool: return
	if not has_tool(t):
		G.toast.emit("%s henüz yok. Tab ile al" % ["", "Kürek", "Vakum"][t], false)
		return
	tool = t
	refresh_tools()
	_swing = 0.6
	Sfx.play("tahta" if t == 1 else "metal" if t == 2 else "click")

func nozzle() -> Vector3:
	return cam.global_transform * Vector3(-0.3, -0.3, -0.7)

# ---------------------------------------------------------------- girdi

func _unhandled_input(e: InputEvent) -> void:
	if G.world.ui.busy(): return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var k: float = Ui.cfg.sens * 0.0022
		rotation.y = wrapf(rotation.y - e.relative.x * k, -PI, PI)
		cam.rotation.x = clampf(cam.rotation.x - e.relative.y * k, -1.5, 1.5)
		_sway = (_sway + e.relative * 0.0004).limit_length(0.05)
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_LEFT: clicks += 1
		elif e.button_index == MOUSE_BUTTON_WHEEL_UP: _cycle(-1)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN: _cycle(1)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_1: set_tool(0)
			KEY_2: set_tool(1)
			KEY_3: set_tool(2)
			KEY_E:
				if spot.begins_with("kiosk"): G.world.ui.open_shop()
				elif spot.begins_with("travel"): _travel()
				elif spot == "gate" and G.up.land == 0: G.world.ui.open_shop("Karpuz")

func _cycle(d: int) -> void:
	var t := tool
	for i in 3:
		t = posmod(t + d, 3)
		if has_tool(t):
			set_tool(t)
			return

func _travel() -> void:
	if G.up.land == 0:
		G.toast.emit("Karpuz arazisini alınca açılır", false)
		return
	var to := 1 - int(spot.right(1))
	position = D.travel_pos(to) + Vector3(0, 0.3, 2.5)
	velocity = Vector3.ZERO
	Sfx.play("fanfar", 1.3)

# ---------------------------------------------------------------- her adım

func _physics_process(dt: float) -> void:
	var free: bool = not G.world.ui.busy()
	var dir := Vector3.ZERO
	var run := false
	if free:
		var f := Input.is_physical_key_pressed(KEY_W) as int - (Input.is_physical_key_pressed(KEY_S) as int)
		var r := Input.is_physical_key_pressed(KEY_D) as int - (Input.is_physical_key_pressed(KEY_A) as int)
		dir = (transform.basis * Vector3(r, 0, -f)).normalized()
		run = Input.is_physical_key_pressed(KEY_SHIFT) and f > 0
	var sp: float = (8.6 if run else 5.6) * D.SHOES[G.up.shoes]
	var acc := 11.0 if is_on_floor() else 3.5
	velocity.x = lerpf(velocity.x, dir.x * sp, minf(1.0, acc * dt))
	velocity.z = lerpf(velocity.z, dir.z * sp, minf(1.0, acc * dt))
	if is_on_floor():
		if free and Input.is_physical_key_pressed(KEY_SPACE): velocity.y = 7.2
	else: velocity.y -= 20.0 * dt
	move_and_slide()
	var ground := 0.0
	for m in G.world.mount: ground = maxf(ground, m.height_at(position.x, position.z))
	if position.y < ground - 0.35: position.y = ground   # üstüne çığ düştüyse yüzeye çık
	position.x = clampf(position.x, -56.0, 192.0 if G.up.land > 0 else D.GATE.x - 1.6)
	position.z = clampf(position.z, -56.0, 80.0)
	using = free and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	_find_spot()
	_use_t -= dt
	if free and _use_t <= 0.0:
		if Input.is_physical_key_pressed(KEY_E) and (spot.begins_with("press") or spot.begins_with("stand")):
			_use_t = 0.22
			G.ask_use(spot)
			_swing = maxf(_swing, 0.5)
		elif Input.is_physical_key_pressed(KEY_Q):
			_use_t = 0.22
			G.ask_use("throw")
			_swing = 1.0
	# Durumu yay
	var me := G.me()
	if not me.is_empty():
		me.pos = position; me.yaw = rotation.y; me.pitch = cam.rotation.x; me.tool = tool; me.use = using; me.clicks = clicks; me.ground = is_on_floor()
	_send -= dt
	if G.online and _send <= 0.0:
		_send = 0.05
		G.pstate.rpc(position, rotation.y, cam.rotation.x, tool, using, clicks, is_on_floor())
	# Adım sesi
	var hv := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and hv > 1.0:
		_bob += dt * hv * 1.35
		_step += dt * hv
		if _step > 2.6:
			_step = 0.0
			Sfx.play("meyveadim" if ground > 0.1 else "adim")
	_sprint_fov = lerpf(_sprint_fov, 6.0 if run and hv > 5.0 else 0.0, dt * 7.0)
	cam.fov = Ui.cfg.fov + _sprint_fov

func _find_spot() -> void:
	spot = ""
	var bd := INF
	var fwd := -global_transform.basis.z
	for s in G.world.spots:
		var v: Vector3 = s.pos - position
		v.y = 0
		var d := v.length()
		if d > s.r or (d > 1.8 and v.normalized().dot(fwd) < 0.35): continue
		if d < bd: bd = d; spot = s.id

func _process(dt: float) -> void:
	# Alet animasyonu
	_swing_cd -= dt
	if using and _swing_cd <= 0.0 and tool < 2:
		_swing = 1.0
		_swing_cd = 0.24 if tool == 0 else 0.55
		if tool == 1: Sfx.play("kaz")
	_swing = move_toward(_swing, 0.0, dt * (5.0 if tool == 0 else 2.6))
	var k := sin(_swing * PI)
	_tools[0].position = Vector3(0.40, -0.40 + k * 0.10, -0.72 - k * 0.28)
	_tools[1].position = Vector3(0.38, -0.36 - k * 0.10, -0.72 - k * 0.34)
	_tools[1].rotation.x = -0.1 - k * 0.55
	var shake := Vector3.ZERO
	var sucking := using and tool == 2
	if sucking: shake = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.004
	_tools[2].position = VAC_POS + shake
	Sfx.vac.volume_db = lerpf(Sfx.vac.volume_db, -12.0 if sucking else -60.0, minf(1.0, dt * (12.0 if sucking else 5.0)))
	Sfx.vac.pitch_scale = 0.85 + 0.12 * G.up.vac
	_sway = _sway.lerp(Vector2.ZERO, minf(1.0, dt * 9.0))
	_view.position = Vector3(-_sway.x + cos(_bob * 0.5) * 0.006, _sway.y + absf(sin(_bob * 0.5)) * 0.012, 0)
	var me := G.me()
	if me.is_empty(): return
	var w := G.weight(me)
	var full := float(w) / G.cap()
	_fill.mesh = Kit.fruit(1 if me.carry[1] * 5 > me.carry[0] else 0, false)
	_fill.visible_instance_count = 0 if w == 0 else clampi(ceili(full * 34), 1, 34)

func _exit_tree() -> void:
	Sfx.vac.volume_db = -60.0
