extends Node
## godot --headless --path . tests/test.tscn        -> kurallar
## godot --headless --path . tests/test.tscn -- bot -> baştan sona oynayan bot (denge)
var w: World
var fails := 0

func ok(c: bool, t: String) -> void:
	print(("  tamam  " if c else "  HATA   ") + t)
	if not c: fails += 1

func total(s: int) -> int:
	var t: int = w.mount[s].remaining + w.loose.active(s) + G.hopper[s] + G.juice[s] + G.sold[s]
	for id in G.players: t += G.players[id].carry[s]
	return t

func real(s: int) -> int:
	var t := 0
	for v in w.mount[s].counts: t += v
	return t

func _ready() -> void:
	G.save_path = "user://test_kayit.dat"
	for x in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(G.save_path + x): DirAccess.remove_absolute(G.save_path + x)
	w = load("res://main.tscn").instantiate()
	add_child(w)
	seed(5)
	G.start_host(false, false)
	G.set_physics_process(false)
	if OS.get_cmdline_user_args().has("bot"): bot()
	else: await rules()
	print("SONUC: %d hata" % fails)
	get_tree().quit(1 if fails else 0)

func rules() -> void:
	ok(real(0) == 1000000 and w.mount[0].remaining == 1000000, "dağda tam 1.000.000 limon var")
	ok(real(1) == 250000, "dağda tam 250.000 karpuz var")
	var lo := 0
	for v in w.mount[0].counts: lo = mini(lo, v)
	ok(lo == 0, "eksi kolon yok")
	var p: Dictionary = G.players[1]
	face(p, 0)
	p.clicks = 1
	G.step(0.05)
	ok(p.carry[0] == 1 and w.mount[0].remaining + w.loose.active(0) == 999999, "bir tık bir limon alır")
	G.step(0.5)
	ok(p.carry[0] == 1, "tık bir kere sayılır")
	p.use = true
	for i in 400: G.step(0.05)
	ok(p.carry[0] == 10, "sepet sınırı aşılmaz")
	p.use = false
	ok(not G._buy(1, "basket") and not G._buy(1, "yok") and G.money == 0, "parasız veya geçersiz alım olmaz")
	G.money = 10000000
	ok(not G._buy(1, "auto0") and not G._buy(1, "land"), "kilitli yükseltme alınamaz")
	p.pos = Vector3(0, 0, 0)
	G._use(1, "press0")
	ok(p.carry[0] == 10, "uzaktan sıkacağa boşaltılamaz")
	p.pos = D.press_pos(0); p.ecd = 0.0
	G._use(1, "press0")
	ok(p.carry[0] == 0 and G.hopper[0] == 10, "boşaltma")
	for i in 6: p.ecd = 0.0; G._use(1, "press0")
	ok(G.juice[0] == 10 and G.hopper[0] == 0, "elle sıkma")
	p.pos = D.stand_pos(0)
	var before := G.money
	for i in 1200:
		G.step(0.05)
		p.ecd = 0.0
		G._use(1, "stand0")
	ok(G.sold[0] == 10 and G.money == before + 10, "satış ve para")
	for k in ["shovel", "vac", "vac", "vac", "basket", "basket", "basket", "basket", "basket", "basket"]: G._buy(1, k)
	p.tool = 2; p.use = true
	for i in 40:
		face(p, 0)
		for j in 10: G.step(0.05)
		await get_tree().physics_frame
	p.use = false
	ok(p.carry[0] > 1000, "vakum çeker (%d)" % p.carry[0])
	ok(total(0) == 1000000 and real(0) == w.mount[0].remaining, "vakum ve kayma sonrası hiçbir limon kaybolmadı")
	p.tool = 0
	for i in 30:
		p.ecd = 0.0
		G._use(1, "throw")
		G.step(0.05)
	ok(total(0) == 1000000, "fırlatınca kaybolmaz")
	ok(w.loose.active(0) > 0, "fırlatılan limon fizikli")
	G.save()
	var m := G.money
	var rem: int = w.mount[0].remaining
	var h: int = G.hopper[0] + p.carry[0] + w.loose.active(0)
	for i in Loose.CAP: w.loose.remove(i)
	ok(G.start_host(true, false) == "", "kayıt açılır")
	ok(G.money == m and w.mount[0].remaining == rem and G.hopper[0] == h and total(0) == 1000000, "kayıt birebir döner")
	G.save()
	var f := FileAccess.open(G.save_path, FileAccess.WRITE)
	f.store_string("bozuk")
	f.close()
	ok(G.start_host(true, false) == "" and G.money == m, "bozuk kayıtta yedek açılır")
	# Dağın dibi: son limonlar da toplanabilmeli
	var c := PackedInt32Array()
	c.resize(256 * 256)
	c[128 * 256 + 128] = 3
	c[10 * 256 + 10] = 2
	w.mount[0].set_counts(c)
	G.up.auto0 = 4
	for i in 400: G.step(0.05)
	ok(w.mount[0].remaining == 0, "dronlar son limonu da bulur")
	ok(G.won[0], "bitiş tetiklenir")

func face(p: Dictionary, s: int, x := 0.0) -> void:
	var m: Mountain = w.mount[s]
	var px: float = D.FRUIT[s].cx + x
	var z: float = D.FRUIT[s].radius + 3.0
	while z > -30.0 and m.height_at(px, z) < 0.15: z -= 0.1
	p.pos = Vector3(px, m.height_at(px, z + 1.2), z + 1.2)
	p.yaw = 0.0
	p.pitch = -0.75

var t := 0.0
func run(sec: float) -> void:
	var n := ceili(sec / 0.05)
	for i in n: G.step(0.05)
	t += n * 0.05

func bot() -> void:
	var plan := ["basket", "hand", "shovel", "stand0", "press0", "recipe", "basket", "shoes", "seller0", "stand0", "basket", "hand", "shovel", "press0", "recipe", "stand0", "vac", "basket", "press0", "recipe", "stand0", "vac", "shoes", "shovel", "basket", "press0", "stand0", "recipe", "auto0", "vac", "land", "press0",
		"tokmak", "press1", "stand1", "seller1", "tokmak", "stand1", "press1", "basket", "stand1", "press1", "recipe", "shoes", "auto0", "vac", "stand1", "press1", "stand0", "press0", "auto0", "auto1", "stand1", "press1", "auto1", "auto0", "auto1", "auto1"]
	var p: Dictionary = G.players[1]
	var log_at := {}
	while t < 6 * 3600 and not (G.won[0] and G.won[1]):
		var s := 1 if G.up.land > 0 and G.collected(1) < D.FRUIT[1].total else 0
		var v: float = 7.2 * D.SHOES[G.up.shoes]
		p.tool = 0
		if s == 0: p.tool = 2 if G.up.vac > 0 else 1 if G.up.shovel > 0 else 0
		else: p.tool = 2 if G.up.tokmak > 1 else 1
		p.use = true
		var guard := 0
		while G.weight(p) <= G.cap() - D.FRUIT[s].weight and guard < 120 and w.mount[s].remaining > 0:
			face(p, s, randf_range(-6, 6))
			run(1.2)   # nişan alma payı
			guard += 1
		p.use = false
		var pp := D.press_pos(s)
		run(p.pos.distance_to(pp) / v)
		p.pos = pp; p.ecd = 0.0
		G._use(1, "press%d" % s)
		if G.up["press%d" % s] == 0:
			while G.hopper[s] > 0: p.ecd = 0.0; G._use(1, "press%d" % s); run(0.22)
		if G.up["seller%d" % s] == 0:
			run(pp.distance_to(D.stand_pos(s)) / v)
			p.pos = D.stand_pos(s)
			var q := 0.0
			while G.juice[s] > 0 and q < 40.0: p.ecd = 0.0; G._use(1, "stand%d" % s); run(0.25); q += 0.25
		while not plan.is_empty() and G.cost(plan[0]) < 0: plan.pop_front()
		while not plan.is_empty() and G._buy(1, plan[0]):
			print("%4.0f dk  %-9s para %-9d limon %-7d karpuz %d  bekleyen huni %s su %s" % [t / 60, plan[0], G.money, G.collected(0), G.collected(1), G.hopper, G.juice])
			plan.pop_front()
		run(p.pos.distance_to(Vector3(D.FRUIT[s].cx, 0, D.FRUIT[s].radius)) / v)
		for s2 in 2:
			if G.won[s2] and not log_at.has(s2):
				log_at[s2] = true
				print("%4.0f dk  *** %s DAĞI BİTTİ" % [t / 60, D.FRUIT[s2].title])
	print("bitiş: %.0f dk  limon %d karpuz %d para %d altın %d  kalan plan %s" % [t / 60, G.collected(0), G.collected(1), G.money, G.gold, plan])
	ok(total(0) == 1000000 and total(1) == 250000, "bütün oyun boyunca hiçbir meyve kaybolmadı")
	ok(G.won[0] and G.won[1], "oyun baştan sona bitirilebiliyor")
