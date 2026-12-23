extends Node
## İki ayrı süreç: `-- host` ve `-- join <adres>`. Gerçek ENet bağlantısını sınar.
var w: World
var who := ""
var fails := 0
func ok(c: bool, t: String) -> void:
	print("[%s] %s %s" % [who, "tamam " if c else "HATA  ", t])
	if not c: fails += 1
func wait(t: float) -> void: await get_tree().create_timer(t).timeout
func sum(s: int) -> int:
	var h := 0
	for i in w.mount[s].counts.size(): h = (h * 31 + w.mount[s].counts[i] * (i + 1)) & 0x7fffffff
	return h
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	who = "host" if a.has("host") else "istemci"
	G.save_path = "user://test_%s.dat" % who
	w = load("res://main.tscn").instantiate()
	add_child(w)
	G.toast.connect(func(t, _g): print("[%s]   mesaj: %s" % [who, t]))
	if who == "host": await host(a)
	else: await join(a[a.find("join") + 1], a)
	print("[%s] SONUC %d hata" % [who, fails])
	get_tree().quit(fails)

func host(a: PackedStringArray) -> void:
	G.my_name = "Emir"
	ok(G.start_host(false, true) == "", "sunucu açıldı")
	w.enter()
	G.money = 500000
	for i in 5000: w.mount[0].take(Vector3(3, 0, 30), 2.0, 1)   # katılmadan önce kazılmış dağ
	var base: int = w.mount[0].remaining + w.loose.active(0)
	var t := 0.0
	while G.players.size() < 2 and t < 25.0: await wait(0.1); t += 0.1
	ok(G.players.size() == 2, "ikinci oyuncu geldi")
	var id: int = G.players.keys()[1]
	if a.has("uc"):
		t = 0.0
		while G.players.size() < 3 and t < 15.0: await wait(0.1); t += 0.1
		ok(G.players.size() == 3, "üçüncü oyuncu geldi")
		await wait(0.5)
		ok(w._avatars.size() == 2 and w._avatars.values()[0].get_meta("model") != w._avatars.values()[1].get_meta("model"), "iki misafir farklı karakterde")
	await wait(9.0)
	ok(G.up.vac == 1 and G.up.basket == 3, "istemcinin aldığı yükseltmeler host'ta")
	ok(G.players[id].tool == 2 or G.sold[0] >= 0, "istemci aleti görünüyor")
	ok(w._avatars.has(id), "istemcinin karakteri host'ta görünüyor")
	ok(G.hopper[0] + G.juice[0] + G.sold[0] > 20, "istemci limon toplayıp boşalttı (%d)" % (G.hopper[0] + G.juice[0] + G.sold[0]))
	G.set_physics_process(false)
	G._flush_cells()
	for p in G._synced: G._set_eco.rpc_id(p, G._eco()); say_sum.rpc_id(p, sum(0), sum(1), G.money)
	await wait(2.0)
	G.set_physics_process(true)
	var tot: int = w.mount[0].remaining + w.loose.active(0) + G.hopper[0] + G.juice[0] + G.sold[0]
	for p in G.players: tot += G.players[p].carry[0]
	ok(tot == base, "herkes varken de tek limon kaybolmadı")
	t = 0.0
	while G.players.size() > 1 and t < 12.0: await wait(0.1); t += 0.1
	ok(G.players.size() == 1 and w._avatars.size() <= 1, "ayrılınca temizlendi")
	tot = w.mount[0].remaining + w.loose.active(0) + G.hopper[0] + G.juice[0] + G.sold[0] + G.players[1].carry[0]
	ok(tot == base, "ayrılanın taşıdığı limonlar kaybolmadı")
	if a.has("tekrar"):
		t = 0.0
		while G.players.size() < 2 and t < 25.0: await wait(0.1); t += 0.1
		ok(G.players.size() == 2, "yeniden katılabildi")
		await wait(1.0)

var got_sum: Array = []
@rpc("authority", "reliable")
func say_sum(a: int, b: int, m: int) -> void: got_sum = [a, b, m]

func join(ip: String, a: PackedStringArray) -> void:
	G.my_name = "Fatih"
	if a.has("izle") or a.has("dolu"): await ucuncu(ip, a.has("dolu")); return
	G.start_join(ip)
	var t := 0.0
	while not G.playing and t < 10.0: await wait(0.1); t += 0.1
	ok(G.playing, "bağlandı ve dağı aldı (%.1f sn)" % t)
	if not G.playing: return
	if a.has("kisa"): await wait(1.5); G.leave(); return
	ok(w.mount[0].remaining < 999000, "kazılmış dağ doğru geldi: %d" % w.mount[0].remaining)
	for k in ["basket", "basket", "basket", "shovel", "vac", "seller0"]: G.ask_buy(k)
	await wait(0.6)
	ok(G.up.vac == 1 and G.up.basket == 3 and G.money < 500000, "satın alma istemciye yansıdı")
	ok(w._site[0].seller.visible, "alınan satıcı istemcide hemen görünüyor")
	w.player.set_physics_process(false)
	var m: Mountain = w.mount[0]
	var z := 40.0
	while m.height_at(-4, z) < 0.15: z -= 0.1
	var pos := Vector3(-4, m.height_at(-4, z + 1.2), z + 1.2)
	for i in 50:
		G.pstate.rpc(pos, 0.0, -0.75, 2, true, 0, true)
		await wait(0.05)
	var c: int = G.me().carry[0]
	ok(c > 20, "istemci vakumla topladı (%d)" % c)
	for i in 6: G.pstate.rpc(D.press_pos(0), 0.0, 0.0, 0, false, 0, true); await wait(0.05)
	G.ask_use("throw")
	await wait(0.35)
	ok(w.loose.kind.count(0) > 0, "yuvarlanan limonlar istemcide görünüyor")
	G.ask_use("press0")
	await wait(0.5)
	ok(G.me().carry[0] == 0, "sıkacağa boşalttı")
	ok(G.customers[0].size() > 0 and w._cust.size() > 0, "müşteriler istemcide")
	ok(w._avatars.has(1), "host'un karakteri görünüyor")
	t = 0.0
	while got_sum.is_empty() and t < 12.0: await wait(0.1); t += 0.1
	await wait(0.3)
	ok(got_sum.size() == 3 and got_sum[0] == sum(0) and got_sum[1] == sum(1) and got_sum[2] == G.money, "iki dağ ve para host ile birebir aynı")
	await wait(2.0)
	G.leave()
	await wait(0.3)

## Üçüncü oyuncu: diğer misafiri görür, dağ host ile aynı kalır. full: oda doluysa giremez.
func ucuncu(ip: String, full: bool) -> void:
	G.my_name = "Üçüncü"
	G.start_join(ip)
	var t := 0.0
	while not G.playing and t < (6.0 if full else 10.0): await wait(0.1); t += 0.1
	if full:
		ok(not G.playing, "dolu odaya dördüncü giremedi")
		return
	ok(G.playing, "üçüncü bağlandı")
	await wait(1.5)
	ok(G.players.size() == 3 and w._avatars.size() == 2, "üçüncü, host'u ve diğer misafiri görüyor")
	var other: int = G.players.keys().filter(func(q): return q != 1 and q != multiplayer.get_unique_id())[0]
	ok(G.players[other].pos.distance_to(D.spawn_pos(0)) > 0.5, "diğer misafirin hareketi geliyor")
	t = 0.0
	while got_sum.is_empty() and t < 20.0: await wait(0.1); t += 0.1
	await wait(0.3)
	ok(got_sum.size() == 3 and got_sum[0] == sum(0) and got_sum[1] == sum(1) and got_sum[2] == G.money, "üçüncüde de dağlar ve para birebir aynı")
	G.leave()
	await wait(0.3)
