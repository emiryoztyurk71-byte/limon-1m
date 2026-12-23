extends Node
## Oyunun beyni: ekonomi, host simülasyonu, ağ ve kayıt.
## Her kararı host verir; istemci yalnızca istek ve kendi hareketini yollar.

signal toast(text: String, good: bool)
signal bought(key: String)
signal left(reason: String)
signal joined()

var save_path := "user://kayit.dat"
var world: World
var hosting := true
var online := false
var playing := false
var my_name := "Oyuncu"
var players := {}
# Ekonomi
var money := 0
var up := {}
var hopper := [0, 0]
var juice := [0, 0]
var sold := [0, 0]
var loose_n := [0, 0]
var gold := 0
var time := 0.0
var won := [false, false]
var customers := [[], []]
var auto_spot := [Vector3.INF, Vector3.INF]
var _saved_pos := Vector3.ZERO
var _cust_id := 0
var _spawn_t := [1.0, 1.0]
var _serve_t := [0.0, 0.0]
var _press_acc := [0.0, 0.0]
var _auto_acc := [0.0, 0.0]
var _auto_t := [0.0, 0.0]
var _t_eco := 0.0
var _t_cell := 0.0
var _t_loose := 0.0
var _t_cust := 0.0
var _t_save := 0.0
var _tell_t := {}
var _synced := {}

func _ready() -> void:
	reset()
	multiplayer.peer_disconnected.connect(_gone)
	multiplayer.server_disconnected.connect(func(): _lost("Host oyundan ayrıldı."))
	multiplayer.connection_failed.connect(func(): _lost("Bağlanılamadı. Adresi, Tailscale'i ve host'un güvenlik duvarını kontrol et. Oda dolu da olabilir."))
	multiplayer.connected_to_server.connect(func(): hello.rpc_id(1, D.VERSION, my_name))
	get_tree().auto_accept_quit = false

func reset() -> void:
	money = 0
	up = {}
	for k in D.UP: up[k] = 0
	hopper = [0, 0]; juice = [0, 0]; sold = [0, 0]; loose_n = [0, 0]
	gold = 0
	time = 0.0
	won = [false, false]
	customers = [[], []]
	players = {}
	auto_spot = [Vector3.INF, Vector3.INF]
	_saved_pos = Vector3.ZERO
	_synced = {}

func new_player(nm: String) -> Dictionary:
	return {name = nm, pos = D.spawn_pos(0), yaw = 0.0, pitch = 0.0, tool = 0, use = false, clicks = 0,
		done = 0, carry = [0, 0], cd = 0.0, acc = 0.0, hits = 0, ground = true, ecd = 0.0}

func me() -> Dictionary: return players.get(multiplayer.get_unique_id(), {})
func cap() -> int: return D.BASKET[up.basket]
func price(s: int) -> float: return D.FRUIT[s].price * D.RECIPE[up.recipe]
func weight(p: Dictionary) -> int: return p.carry[0] * D.FRUIT[0].weight + p.carry[1] * D.FRUIT[1].weight
func collected(s: int) -> int: return D.FRUIT[s].total - world.mount[s].remaining - loose_n[s]
func open(s: int) -> bool: return s == 0 or up.land > 0

func cost(k: String) -> int:
	var l: Array = D.UP[k][3]
	return l[up[k]] if up[k] < l.size() else -1

## Neden alınamadığını söyler; alınabiliyorsa "".
func locked(k: String) -> String:
	if k in ["press1", "stand1", "seller1", "tokmak", "auto1"] and up.land == 0: return "Önce karpuz arazisini al"
	if k == "land" and up.auto0 == 0: return "Önce toplayıcı dronları kur"
	if k in ["auto0", "auto1"]:
		var s := int(k.right(1))
		if collected(s) < D.FRUIT[s].goal: return "%s %s topla" % [D.num(D.FRUIT[s].goal), D.FRUIT[s].name]
		if up["press%d" % s] == 0: return "Önce elektrikli pres al"
		if up["seller%d" % s] == 0: return "Önce satıcı tut"
	return ""

# ---------------------------------------------------------------- oturum

func start_host(load_save: bool, net: bool) -> String:
	hosting = true
	online = net
	if net:
		var peer := ENetMultiplayerPeer.new()
		if peer.create_server(D.PORT, D.GUESTS) != OK:
			online = false
			return "%d portu açılamadı. Oyun zaten açık olabilir." % D.PORT
		multiplayer.multiplayer_peer = peer
	reset()
	if load_save:
		if not _load():
			leave()
			return "Kayıt okunamadı."
	else:
		for s in 2: world.mount[s].set_counts(Mountain.generate(s))
	players[1] = new_player(my_name)
	if up.land > 0 and _saved_pos.x > D.GATE.x: players[1].pos = D.spawn_pos(1)
	playing = true
	return ""

func start_join(ip: String) -> String:
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(ip.strip_edges(), D.PORT) != OK: return "Adres geçersiz."
	hosting = false
	online = true
	multiplayer.multiplayer_peer = peer
	return ""

func leave() -> void:
	if playing and hosting: save()
	playing = false
	if online: multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	online = false
	hosting = true
	reset()

func _lost(why: String) -> void:
	leave()
	left.emit(why)

func _gone(id: int) -> void:
	if not hosting or not players.has(id): return
	var p: Dictionary = players[id]
	for s in 2: hopper[s] += p.carry[s]   # taşıdığı meyve kaybolmasın
	toast.emit("%s ayrıldı" % p.name, false)
	players.erase(id)
	_synced.erase(id)

@rpc("any_peer", "reliable")
func hello(ver: String, nm: String) -> void:
	if not hosting or not playing: return
	var id := multiplayer.get_remote_sender_id()
	if ver != D.VERSION:
		refuse.rpc_id(id, "Sürümler farklı. Host: %s, sen: %s" % [D.VERSION, ver])
		return
	if players.has(id): return
	_flush_cells()
	nm = nm.strip_edges().left(16)
	players[id] = new_player(nm if nm != "" else "Arkadaş")
	var raw: Array = []
	for m in world.mount:
		raw.append(m.counts.to_byte_array().compress(FileAccess.COMPRESSION_ZSTD))
	snapshot.rpc_id(id, raw, _eco())
	_synced[id] = true
	toast.emit("%s katıldı!" % players[id].name, true)
	Sfx.play("fanfar")

@rpc("authority", "reliable")
func refuse(why: String) -> void: _lost(why)

@rpc("authority", "reliable")
func snapshot(raw: Array, eco: Dictionary) -> void:
	for s in 2:
		var nn: int = D.FRUIT[s].n
		world.mount[s].set_counts((raw[s] as PackedByteArray).decompress(nn * nn * 4, FileAccess.COMPRESSION_ZSTD).to_int32_array())
	_set_eco(eco)
	playing = true
	joined.emit()

# ---------------------------------------------------------------- eşitleme

func _eco() -> Dictionary:
	var ps := {}
	for id in players: ps[id] = [players[id].name, players[id].carry]
	return {m = money, u = up, h = hopper, j = juice, s = sold, l = loose_n, g = gold, t = time, a = auto_spot, p = ps}

@rpc("authority", "reliable")
func _set_eco(e: Dictionary) -> void:
	money = e.m; up = e.u; hopper = e.h; juice = e.j; sold = e.s; loose_n = e.l; gold = e.g; time = e.t; auto_spot = e.a
	for id in e.p:
		if not players.has(id): players[id] = new_player(e.p[id][0])
		players[id].carry = e.p[id][1]
	for id in players.keys():
		if not e.p.has(id): players.erase(id)

@rpc("any_peer", "unreliable_ordered")
func pstate(pos: Vector3, yaw: float, pitch: float, tool: int, use: bool, clicks: int, ground: bool) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not players.has(id) or not pos.is_finite() or not is_finite(yaw) or not is_finite(pitch): return
	var p: Dictionary = players[id]
	p.pos = pos; p.yaw = yaw; p.pitch = pitch; p.tool = clampi(tool, 0, 2); p.use = use; p.clicks = clicks; p.ground = ground

@rpc("authority", "reliable")
func cells(s: int, d: PackedInt32Array) -> void:
	if not playing: return
	for i in range(0, d.size() - 1, 2): world.mount[s].setn(d[i], d[i + 1])

func _flush_cells() -> void:
	for s in 2:
		var ch: Dictionary = world.mount[s].changed
		if ch.is_empty(): continue
		if not _synced.is_empty():
			var o := PackedInt32Array()
			for i in ch: o.append_array([i, world.mount[s].counts[i]])
			for id in _synced: cells.rpc_id(id, s, o)
		ch.clear()

@rpc("authority", "unreliable_ordered", "call_remote", 1)
func loose_state(o: PackedByteArray) -> void:
	if playing: world.loose.unpack(o)

@rpc("authority", "unreliable_ordered", "call_remote", 2)
func cust_state(a: Array) -> void: customers = a

@rpc("authority", "call_local", "unreliable")
func fx_all(what: String, pos: Vector3, n: int) -> void:
	if world and playing: world.fx(what, pos, n)

## who = kime uçuyor; 0 ise sıkacağa.
@rpc("authority", "call_local", "unreliable")
func fx_fly(who: int, s: int, from: PackedVector3Array) -> void:
	if world and playing: world.fly(who, s, from)

@rpc("authority", "call_local", "reliable")
func say(text: String, good: bool) -> void: toast.emit(text, good)

@rpc("authority", "call_local", "reliable")
func got(key: String) -> void: bought.emit(key)

func _tell(id: int, text: String) -> void:
	if Time.get_ticks_msec() < _tell_t.get(id, 0): return
	_tell_t[id] = Time.get_ticks_msec() + 1800
	if id == multiplayer.get_unique_id(): say(text, false)
	else: say.rpc_id(id, text, false)

# ---------------------------------------------------------------- istekler

func ask_buy(k: String) -> void:
	if hosting: _buy(1, k)
	else: req_buy.rpc_id(1, k)

@rpc("any_peer", "reliable")
func req_buy(k: String) -> void:
	if hosting: _buy(multiplayer.get_remote_sender_id(), k)

func _buy(id: int, k: String) -> bool:
	if not D.UP.has(k) or not players.has(id): return false
	var c := cost(k)
	if c < 0 or locked(k) != "" or money < c: return false
	money -= c
	up[k] += 1
	for q in _synced: _set_eco.rpc_id(q, _eco())   # istemci modeli yeni seviyeyle kursun
	got.rpc(k)
	say.rpc("%s aldı: %s" % [players[id].name, D.UP[k][1] + (" %d" % up[k] if D.UP[k][3].size() > 1 else "")], true)
	_t_eco = 0.0
	return true

func ask_use(what: String) -> void:
	if hosting: _use(1, what)
	else: req_use.rpc_id(1, what)

@rpc("any_peer", "reliable")
func req_use(what: String) -> void:
	if hosting: _use(multiplayer.get_remote_sender_id(), what)

func _use(id: int, what: String) -> void:
	if not players.has(id): return
	var p: Dictionary = players[id]
	if p.ecd > 0.0: return
	p.ecd = 0.15
	if what == "throw":
		_throw(p)
		return
	var s := 1 if what.ends_with("1") else 0
	if not open(s): return
	if what.begins_with("press") and p.pos.distance_to(D.press_pos(s)) < 6.0:
		if p.carry[s] > 0:
			hopper[s] += p.carry[s]
			var a := PackedVector3Array()
			for i in mini(14, p.carry[s]): a.append(p.pos + Vector3(randf_range(-0.4, 0.4), 1.1, randf_range(-0.4, 0.4)))
			p.carry[s] = 0
			fx_fly.rpc(0, s, a)
		elif hopper[s] > 0:
			var k := mini(hopper[s], maxi(3, D.PRESS[up["press%d" % s]] / 3))
			hopper[s] -= k
			juice[s] += k
			fx_all.rpc("squeeze%d" % s, D.press_pos(s), k)
		elif p.carry[1 - s] > 0: _tell(id, "Bu sıkacak %s için" % D.FRUIT[s].name)
		else: _tell(id, "Sıkacak boş, önce %s topla" % D.FRUIT[s].name)
	elif what.begins_with("stand") and p.pos.distance_to(D.stand_pos(s)) < 6.0:
		if _serve_t[s] > 0.0: return
		if not _serve(s, 0.45):
			_tell(id, "Satacak %s yok, meyve sık" % D.FRUIT[s].juice if juice[s] <= 0 else "Müşteri geliyor…")

func _throw(p: Dictionary) -> void:
	var s := 0 if p.carry[0] > 0 else 1
	if p.carry[s] <= 0: return
	var dir := aim(p)
	if world.loose.spawn(s, eye(p) + dir * 0.7, dir * (13.0 if s == 0 else 8.0) + Vector3.UP * 1.5):
		p.carry[s] -= 1
		fx_all.rpc("throw", p.pos, 1)

func _serve(s: int, cd: float) -> bool:
	if juice[s] <= 0: return false
	for c in customers[s]:
		if c.st != 1: continue
		var k: int = mini(c.want, juice[s])
		var gain := ceili(k * price(s))
		juice[s] -= k
		sold[s] += k
		money += gain
		c.st = 2
		_serve_t[s] = cd
		fx_all.rpc("sale", D.stand_pos(s) + Vector3(0, 2.6, 0), gain)
		return true
	return false

# ---------------------------------------------------------------- host döngüsü

static func eye(p: Dictionary) -> Vector3: return p.pos + Vector3(0, 1.6, 0)
static func aim(p: Dictionary) -> Vector3:
	return Vector3(-sin(p.yaw) * cos(p.pitch), sin(p.pitch), -cos(p.yaw) * cos(p.pitch))

func _physics_process(dt: float) -> void:
	if playing and hosting and world: step(dt)

func step(dt: float) -> void:
	time += dt
	for id in players: _harvest(id, players[id], dt)
	for s in 2:
		if not open(s): continue
		_run_press(s, dt)
		_run_auto(s, dt)
		_run_customers(s, dt)
		world.mount[s].slump(world.loose, 14)
	world.loose.host_step(dt)
	loose_n = [world.loose.active(0), world.loose.active(1)]
	for s in 2:
		if not won[s] and collected(s) >= D.FRUIT[s].total:
			won[s] = true
			say.rpc("%s DAĞI BİTTİ! Son %s de toplandı." % [D.FRUIT[s].title, D.FRUIT[s].name], true)
			got.rpc("win%d" % s)
	_t_cell -= dt; _t_eco -= dt; _t_loose -= dt; _t_cust -= dt; _t_save += dt
	if _t_cell <= 0.0:
		_t_cell = 0.08
		_flush_cells()
	if not _synced.is_empty():
		if _t_eco <= 0.0:
			_t_eco = 0.2
			var e := _eco()
			for id in _synced: _set_eco.rpc_id(id, e)
		if _t_loose <= 0.0:
			_t_loose = 0.06
			var o := world.loose.pack()
			for id in _synced: loose_state.rpc_id(id, o)
		if _t_cust <= 0.0:
			_t_cust = 0.1
			for id in _synced: cust_state.rpc_id(id, customers)
	if _t_save > 60.0:
		_t_save = 0.0
		save()

func _harvest(id: int, p: Dictionary, dt: float) -> void:
	p.cd -= dt
	p.ecd -= dt
	if p.tool != 2: p.acc = 0.0
	if not (p.use or p.clicks > p.done) or p.cd > 0.0: return
	p.done = p.clicks
	var from := eye(p)
	var dir := aim(p)
	var reach: float = [3.4, 3.8, 7.0][p.tool]
	var amount := 0
	var radius := 0.35
	match p.tool:
		0:
			p.cd = 0.24
			amount = D.HAND[up.hand]
			radius = 0.35 + 0.1 * up.hand
		1:
			if up.shovel == 0: return
			p.cd = 0.55
			amount = D.SHOVEL[up.shovel]
			radius = 0.7 + 0.2 * up.shovel
		2:
			if up.vac == 0: return
			p.acc += D.VAC[up.vac] * dt
			radius = 1.0 + 0.25 * up.vac
	var hit := Vector3.INF
	var s := 0
	for q in 2:
		if not open(q): continue
		var h: Vector3 = world.mount[q].ray(from, dir, reach)
		if h != Vector3.INF: hit = h; s = q
	# Yakındaysa önce yuvarlanan meyveler
	var li := world.loose.nearest(from, dir, reach, 0.35 if p.tool == 0 else radius)
	if li >= 0 and (hit == Vector3.INF or world.loose.pos[li].distance_to(from) < hit.distance_to(from) + 0.6):
		s = world.loose.kind[li]
	else: li = -1
	if li < 0 and hit == Vector3.INF:
		p.acc = 0.0
		return
	var room: int = (cap() - weight(p)) / D.FRUIT[s].weight
	if room <= 0:
		p.cd = maxf(p.cd, 0.25)
		_tell(id, "Sepet dolu! Sıkacağa boşalt")
		return
	if p.tool == 2:
		if s == D.KARPUZ and up.tokmak < 2:
			p.cd = 0.4
			p.acc = 0.0
			_tell(id, "Vakum karpuzu çekemiyor. Tokmak 2 gerekli")
			return
		var div: int = D.FRUIT[s].div
		amount = int(p.acc / div)
		p.acc -= amount * div
	elif p.tool == 1: amount = maxi(1, amount / D.FRUIT[s].div)
	if amount <= 0: return
	amount = mini(amount, room)
	if li >= 0:
		var a := PackedVector3Array()
		while li >= 0 and a.size() < amount:
			a.append(world.loose.pos[li])
			world.loose.remove(li)
			li = world.loose.nearest(from, dir, reach, radius)
			if li >= 0 and world.loose.kind[li] != s: break
		_give(id, p, s, a)
		return
	if s == D.KARPUZ and p.tool == 0:
		p.hits += 1
		fx_all.rpc("crack", hit, 1)
		if p.hits < D.HITS[up.tokmak]: return
		p.hits = 0
	var m: Mountain = world.mount[s]
	var got_m := m.take(hit, radius, amount)
	if m.last_gold > 0:
		var bonus := int(m.last_gold * 100 * D.RECIPE[up.recipe] * (1 + up.basket * 2) * (10 if s else 1))
		gold += m.last_gold
		money += bonus
		fx_all.rpc("gold", hit, bonus)
		say.rpc("%s altın %s buldu! +%s ₺" % [p.name, D.FRUIT[s].name, D.num(bonus)], true)
	if got_m.size() > 0: _give(id, p, s, got_m)

func _give(id: int, p: Dictionary, s: int, a: PackedVector3Array) -> void:
	p.carry[s] += a.size()
	if a.size() > 8:
		var b := PackedVector3Array()
		for i in 8: b.append(a[i * a.size() / 8])
		a = b
	fx_fly.rpc(id, s, a)

func _run_press(s: int, dt: float) -> void:
	var r: int = D.PRESS[up["press%d" % s]]
	if r == 0 or hopper[s] <= 0: return
	_press_acc[s] += r * dt / (4.0 if s else 1.0)
	var k := mini(int(_press_acc[s]), hopper[s])
	_press_acc[s] -= int(_press_acc[s])
	hopper[s] -= k
	juice[s] += k

func _run_auto(s: int, dt: float) -> void:
	var r: int = D.AUTO[up["auto%d" % s]]
	if r == 0 or world.mount[s].remaining <= 0: return
	_auto_t[s] -= dt
	if _auto_t[s] <= 0.0 or auto_spot[s] == Vector3.INF:
		_auto_t[s] = 2.5
		auto_spot[s] = world.mount[s].dig_spot()
	_auto_acc[s] += r * dt / D.FRUIT[s].div
	if _auto_acc[s] < 6.0: return
	var k := int(_auto_acc[s])
	_auto_acc[s] -= k
	var a: PackedVector3Array = world.mount[s].take(auto_spot[s], 2.0 + s, k)
	hopper[s] += a.size()
	if a.size() < k: _auto_t[s] = 0.0

func _run_customers(s: int, dt: float) -> void:
	var lv: int = up["stand%d" % s]
	var q: Array = customers[s]
	var stand := D.stand_pos(s)
	_spawn_t[s] -= dt
	_serve_t[s] -= dt
	var waiting := 0
	for c in q:
		if c.st < 2: waiting += 1
	if _spawn_t[s] <= 0.0 and waiting < 5:
		_spawn_t[s] = D.SPAWN[lv] * randf_range(0.8, 1.2)
		_cust_id += 1
		var side := 1.0 if randf() < 0.5 else -1.0
		q.append({id = _cust_id, m = randi() % 12, x = stand.x + side * 26.0, z = stand.z + 9.0 + randf(), st = 0,
			want = maxi(1, int(D.ORDER[lv] * randf_range(0.7, 1.3) / (4.0 if s else 1.0))), side = side})
	for i in range(q.size() - 1, -1, -1):
		var c: Dictionary = q[i]
		if c.st == 2:
			_walk(c, stand.x + c.side * 28.0, stand.z + 9.5, 3.6, dt)
			if absf(c.x - stand.x) > 27.0: q.remove_at(i)
	var slot := 0
	for c in q:
		if c.st == 2: continue
		var near := _walk(c, stand.x + slot * 0.25, stand.z + 2.1 + slot * 1.25, 4.6, dt)
		c.st = 1 if near and slot == 0 else 0
		slot += 1
	if up["seller%d" % s] > 0 and _serve_t[s] <= 0.0: _serve(s, 0.7)

func _walk(c: Dictionary, x: float, z: float, v: float, dt: float) -> bool:
	var d := Vector2(x - c.x, z - c.z)
	if d.length() < 0.12: return true
	d = d.limit_length(v * dt)
	c.x += d.x
	c.z += d.y
	return false

# ---------------------------------------------------------------- kayıt

func has_save() -> bool: return FileAccess.file_exists(save_path) or FileAccess.file_exists(save_path + ".bak")

func save() -> void:
	if not hosting or not playing: return
	var h := hopper.duplicate()
	var raw: Array = []
	for id in players:
		for s in 2: h[s] += players[id].carry[s]
	for s in 2:
		h[s] += world.loose.active(s)   # yuvarlanan meyveler de kaybolmasın
		raw.append(world.mount[s].counts.to_byte_array())
	var data := {v = 1, money = money, up = up, hopper = h, juice = juice, sold = sold, gold = gold, time = time,
		won = won, counts = raw, pos = players[1].pos}
	var f := FileAccess.open_compressed(save_path + ".tmp", FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	var bad := f == null
	if f:
		f.store_var(data)
		bad = f.get_error() != OK
		f.close()
	if bad:
		toast.emit("Kayıt yazılamadı! Disk alanını kontrol et.", false)
		return
	if FileAccess.file_exists(save_path):
		if FileAccess.file_exists(save_path + ".bak"): DirAccess.remove_absolute(save_path + ".bak")
		DirAccess.rename_absolute(save_path, save_path + ".bak")
	DirAccess.rename_absolute(save_path + ".tmp", save_path)

func _load() -> bool:
	for path in [save_path, save_path + ".bak"]:
		if not FileAccess.file_exists(path): continue
		var f := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
		if not f: continue
		var d: Variant = f.get_var()
		if not d is Dictionary or not d.has_all(["money", "up", "hopper", "juice", "sold", "gold", "time", "won", "counts", "pos"]): continue
		var good := true
		for s in 2:
			if (d.counts[s] as PackedByteArray).size() != D.FRUIT[s].n * D.FRUIT[s].n * 4: good = false
		if not good: continue
		money = d.money; hopper = d.hopper; juice = d.juice; sold = d.sold; gold = d.gold; time = d.time; won = d.won
		for k in up: up[k] = clampi(d.up.get(k, 0), 0, D.UP[k][3].size())
		for s in 2: world.mount[s].set_counts(d.counts[s].to_int32_array())
		_saved_pos = d.pos
		return true
	return false

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if playing and hosting: save()
		get_tree().quit()
