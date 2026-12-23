class_name Mountain extends Node3D
## Her kolon, içindeki meyve sayısını tutar. Toplam her zaman gerçek adettir.

const CH := 16
const MAX_SHOW := 3
var site := 0
var n := 0
var cell := 0.0
var layer := 0.0
var ox := 0.0
var oz := 0.0
var counts := PackedInt32Array()
var remaining := 0
var changed := {}          # host: ağa gönderilecek kolonlar
var slump_q: Array[int] = []
var cn := 0
var _surf: Array[MeshInstance3D] = []
var _mm: Array[MultiMeshInstance3D] = []
var _hm: Array[HeightMapShape3D] = []
var _lod := PackedByteArray()
var _dirty := {}
var _dirty_inst := {}
var _idx := PackedInt32Array()
var _bases := PackedFloat32Array()
var _lod_t := 0.0
var near_d := 12.0
var mid_d := 34.0
var budget_us := 2500
var mesh_near: Mesh
var pile_mat: ShaderMaterial
var mesh_mid: Mesh

func setup(s: int) -> void:
	site = s
	var f: Dictionary = D.FRUIT[s]
	n = f.n; cell = f.cell; layer = f.layer
	cn = n / CH
	ox = f.cx - (n - 1) * cell * 0.5
	oz = -(n - 1) * cell * 0.5
	mesh_near = Kit.fruit(s, true)
	mesh_mid = Kit.fruit(s, false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 64:
		var b := Basis.from_euler(Vector3(rng.randf_range(-1.4, 1.4), rng.randf() * TAU, rng.randf_range(-1.4, 1.4)))
		b = b.scaled(Vector3.ONE * rng.randf_range(0.92, 1.08))
		_bases.append_array([b.x.x, b.y.x, b.z.x, b.x.y, b.y.y, b.z.y, b.x.z, b.y.z, b.z.z])
	for z in CH:
		for x in CH:
			var a := z * (CH + 1) + x
			_idx.append_array([a, a + 1, a + CH + 1, a + 1, a + CH + 2, a + CH + 1])
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/pile.gdshader")
	pile_mat = mat
	mat.set_shader_parameter("cell", cell)
	mat.set_shader_parameter("origin", Vector2(ox, oz))
	mat.set_shader_parameter("base", Kit.COL[s])
	mat.set_shader_parameter("stripes", float(s))
	var body := StaticBody3D.new()
	add_child(body)
	for c in cn * cn:
		var mi := MeshInstance3D.new()
		mi.mesh = ArrayMesh.new()
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_surf.append(mi)
		var m := MultiMeshInstance3D.new()
		m.multimesh = MultiMesh.new()
		m.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visible = false
		add_child(m)
		_mm.append(m)
		var hs := HeightMapShape3D.new()
		hs.map_width = CH + 1
		hs.map_depth = CH + 1
		var cs := CollisionShape3D.new()
		cs.shape = hs
		cs.scale = Vector3.ONE * cell
		cs.position = Vector3(ox + ((c % cn) * CH + CH * 0.5) * cell, 0, oz + ((c / cn) * CH + CH * 0.5) * cell)
		body.add_child(cs)
		_hm.append(hs)
	_lod.resize(cn * cn)

## Tam olarak `total` meyvelik bir dağ üretir.
static func generate(s: int) -> PackedInt32Array:
	var f: Dictionary = D.FRUIT[s]
	var nn: int = f.n
	var noise := FastNoiseLite.new()
	noise.seed = 1881 + s
	noise.frequency = 0.045
	var h := PackedFloat32Array()
	h.resize(nn * nn)
	var sum := 0.0
	for z in nn:
		for x in nn:
			var p: Vector2 = Vector2(x - (nn - 1) * 0.5, z - (nn - 1) * 0.5) * float(f.cell)
			var t: float = p.length() / (float(f.radius) * (1.0 + 0.09 * noise.get_noise_2d(p.x * 0.7 + 90, p.y * 0.7)))
			if t < 1.0:
				var v: float = (1.0 - t) * (1.0 + 0.28 * noise.get_noise_2d(p.x, p.y)) + 0.02
				h[z * nn + x] = v
				sum += v
	var out := PackedInt32Array()
	out.resize(nn * nn)
	var k: float = f.total / sum
	var acc := 0.0
	var given := 0
	for i in h.size():
		if h[i] > 0.0:
			acc += h[i] * k
			var c := int(acc + 0.0001) - given
			out[i] = c
			given += c
	out[(nn / 2) * nn + nn / 2] += int(f.total) - given
	return out

func set_counts(c: PackedInt32Array) -> void:
	counts = c
	remaining = 0
	for v in counts: remaining += v
	changed.clear()
	slump_q.clear()
	for i in cn * cn:
		_rebuild(i)
	_dirty.clear()
	_lod_t = 0.0

func setn(i: int, v: int) -> void:
	remaining += v - counts[i]
	counts[i] = v
	changed[i] = true
	var x := i % n
	var z := i / n
	var cx := x / CH
	var cz := z / CH
	var c := cz * cn + cx
	_dirty[c] = true
	var mx := x % CH
	var mz := z % CH
	if mx == 0 and cx > 0: _dirty[c - 1] = true
	if mz == 0 and cz > 0: _dirty[c - cn] = true
	if mx == 0 and mz == 0 and cx > 0 and cz > 0: _dirty[c - cn - 1] = true
	if mx == CH - 1 and cx < cn - 1: _dirty_inst[c + 1] = true
	if mz == CH - 1 and cz < cn - 1: _dirty_inst[c + cn] = true

func cell_at(x: float, z: float) -> int:
	var i := roundi((x - ox) / cell)
	var j := roundi((z - oz) / cell)
	if i < 0 or j < 0 or i >= n or j >= n: return -1
	return j * n + i

func cell_pos(i: int) -> Vector3:
	return Vector3(ox + (i % n) * cell, (counts[i] - 0.5) * layer, oz + (i / n) * cell)

func height_at(x: float, z: float) -> float:
	var fx := (x - ox) / cell
	var fz := (z - oz) / cell
	var i := floori(fx)
	var j := floori(fz)
	if i < 0 or j < 0 or i >= n - 1 or j >= n - 1: return 0.0
	fx -= i; fz -= j
	var a := j * n + i
	return lerpf(lerpf(counts[a], counts[a + 1], fx), lerpf(counts[a + n], counts[a + n + 1], fx), fz) * layer

## Işının dağa değdiği nokta; değmiyorsa INF.
func ray(from: Vector3, dir: Vector3, reach: float) -> Vector3:
	var t := 0.2
	while t < reach:
		var p := from + dir * t
		var h := height_at(p.x, p.z)
		if h > 0.05 and p.y < h: return p
		t += 0.08
	return Vector3.INF

static func hsh(i: int, k: int) -> int:
	var h := (i * 73856093) ^ (k * 19349663)
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return h ^ (h >> 11)

static func is_gold(i: int, k: int) -> bool:
	return (hsh(i, k) >> 6) % D.GOLD_ODDS == 0

## Çevreden en fazla `amount` meyve alır. Dönen: konumlar. Altın sayısı `last_gold` içinde.
var last_gold := 0
func take(p: Vector3, r: float, amount: int) -> PackedVector3Array:
	last_gold = 0
	var out := PackedVector3Array()
	var ci := roundi((p.x - ox) / cell)
	var cj := roundi((p.z - oz) / cell)
	var rc := maxi(0, ceili(r / cell))
	var cand: Array = []
	for z in range(maxi(0, cj - rc), mini(n, cj + rc + 1)):
		for x in range(maxi(0, ci - rc), mini(n, ci + rc + 1)):
			var i := z * n + x
			if counts[i] <= 0: continue
			var q := cell_pos(i)
			var d := Vector2(q.x - p.x, q.z - p.z).length()
			if d > r + cell * 0.5 or q.y < p.y - r - 1.0: continue
			cand.append([q.y - d * 0.9, i])
	if cand.is_empty(): return out
	cand.sort_custom(func(a, b): return a[0] > b[0])
	# Üstteki yarıdan sırayla alınca düzgün bir çukur oluşur.
	var use := clampi(cand.size() / 2, 1, cand.size())
	var guard := 0
	while out.size() < amount and guard < amount * 4 + cand.size() * 2:
		var i: int = cand[guard % (use if guard < amount * 2 else cand.size())][1]
		guard += 1
		if counts[i] <= 0: continue
		out.append(cell_pos(i))
		if is_gold(i, counts[i] - 1): last_gold += 1
		setn(i, counts[i] - 1)
		slump_q.append(i)
	return out

## Meyveyi en yakın alçak kolona ekler.
func put(x: float, z: float) -> void:
	var m := (n - 1) * cell
	var i := cell_at(clampf(x, ox, ox + m), clampf(z, oz, oz + m))
	for _k in 40:
		var b := _lowest(i)
		if counts[b] >= counts[i]: break
		i = b
	setn(i, counts[i] + 1)

func _lowest(i: int) -> int:
	var x := i % n
	var z := i / n
	var b := i
	if x > 0 and counts[i - 1] < counts[b]: b = i - 1
	if x < n - 1 and counts[i + 1] < counts[b]: b = i + 1
	if z > 0 and counts[i - n] < counts[b]: b = i - n
	if z < n - 1 and counts[i + n] < counts[b]: b = i + n
	return b

## Fazla dikleşen yerden meyve kaydırır. loose varsa gerçek fizikle yuvarlanır.
func slump(loose: Loose, limit: int) -> void:
	var done := 0
	while done < limit and not slump_q.is_empty():
		var i: int = slump_q.pop_back()
		var x := i % n
		var z := i / n
		var best := -1
		var top := counts[i] + 2
		for d in [[-1, 0], [1, 0], [0, -1], [0, 1]]:
			var a: int = x + d[0]
			var b: int = z + d[1]
			if a < 0 or b < 0 or a >= n or b >= n: continue
			var j := b * n + a
			if counts[j] > top:
				top = counts[j]
				best = j
		if best < 0: continue
		done += 1
		var from := cell_pos(best)
		setn(best, counts[best] - 1)
		var to := cell_pos(i) - from
		to.y = 0
		if not loose or not loose.spawn(site, from + to * 0.7 + Vector3.UP * 0.12, to.normalized() * randf_range(0.8, 1.8)):
			setn(i, counts[i] + 1)
		slump_q.append(best)
		slump_q.append(i)
	if slump_q.size() > 4000: slump_q = slump_q.slice(-2000)

## Dronların kazacağı yer: rastgele örneklerin en yükseği.
func dig_spot() -> Vector3:
	var best := -1
	for k in 60:
		var i := randi() % counts.size()
		if counts[i] > 0 and (best < 0 or counts[i] > counts[best]): best = i
	if best < 0:
		for i in counts.size():
			if counts[i] > 0: return cell_pos(i)
		return Vector3.INF
	return cell_pos(best)

func _process(dt: float) -> void:
	if counts.is_empty(): return
	_lod_t -= dt
	if _lod_t <= 0.0:
		_lod_t = 0.2
		_update_lod()
	var t0 := Time.get_ticks_usec()
	while not _dirty.is_empty() and Time.get_ticks_usec() - t0 < budget_us:
		var c := _pick(_dirty)
		_dirty.erase(c)
		_dirty_inst.erase(c)
		_rebuild(c)
		if _lod[c] > 0: _instances(c)
	while not _dirty_inst.is_empty() and Time.get_ticks_usec() - t0 < budget_us:
		var c := _pick(_dirty_inst)
		_dirty_inst.erase(c)
		if _lod[c] > 0: _instances(c)

func _center(c: int) -> Vector3:
	var x := (c % cn) * CH + CH / 2
	var z := (c / cn) * CH + CH / 2
	return Vector3(ox + x * cell, counts[z * n + x] * layer, oz + z * cell)

func _pick(d: Dictionary) -> int:
	var cam := get_viewport().get_camera_3d()
	if not cam or d.size() == 1: return d.keys()[0]
	var best := -1
	var bd := INF
	for c in d:
		var v := cam.global_position.distance_squared_to(_center(c))
		if v < bd: bd = v; best = c
	return best

func _update_lod() -> void:
	var cam := get_viewport().get_camera_3d()
	if not cam: return
	var half := CH * cell * 0.7
	for c in cn * cn:
		var d := cam.global_position.distance_to(_center(c)) - half
		var l := 2 if d < near_d else (1 if d < mid_d else 0)
		if l == _lod[c]: continue
		if _lod[c] == 0: _dirty_inst[c] = true
		_lod[c] = l
		_mm[c].visible = l > 0
		if l > 0: _mm[c].multimesh.mesh = mesh_near if l == 2 else mesh_mid

func _rebuild(c: int) -> void:
	var x0 := (c % cn) * CH
	var z0 := (c / cn) * CH
	var w := CH + 1
	var v := PackedVector3Array()
	var nm := PackedVector3Array()
	var hd := PackedFloat32Array()
	v.resize(w * w); nm.resize(w * w); hd.resize(w * w)
	var any := false
	var k := 0
	var up := 2.0 * cell
	for z in range(z0, z0 + w):
		for x in range(x0, x0 + w):
			var inside := x < n and z < n
			var i := z * n + x
			var h := counts[i] if inside else 0
			if h > 0: any = true
			v[k] = Vector3(ox + x * cell, h * layer - layer * 0.55 if h > 0 else -0.4, oz + z * cell)
			hd[k] = h * layer / cell if h > 0 else -1.0
			var l := counts[i - 1] if inside and x > 0 else h
			var r := counts[i + 1] if inside and x < n - 1 else h
			var u := counts[i - n] if inside and z > 0 else h
			var d := counts[i + n] if inside and z < n - 1 else h
			nm[k] = Vector3((l - r) * layer, up, (u - d) * layer).normalized()
			k += 1
	var am: ArrayMesh = _surf[c].mesh
	am.clear_surfaces()
	_surf[c].visible = any
	_hm[c].map_data = hd
	if not any: return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nm
	arr[Mesh.ARRAY_INDEX] = _idx
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)

func _instances(c: int) -> void:
	var x0 := (c % cn) * CH
	var z0 := (c / cn) * CH
	var buf := PackedFloat32Array()
	buf.resize(CH * CH * MAX_SHOW * 12)
	var o := 0
	var jit := cell * 0.32 / 255.0
	for z in range(z0, z0 + CH):
		for x in range(x0, x0 + CH):
			var i := z * n + x
			var h := counts[i]
			if h <= 0: continue
			var lo := h
			if x > 0: lo = mini(lo, counts[i - 1])
			if x < n - 1: lo = mini(lo, counts[i + 1])
			if z > 0: lo = mini(lo, counts[i - n])
			if z < n - 1: lo = mini(lo, counts[i + n])
			for k in range(maxi(mini(lo, h - 1), h - MAX_SHOW), h):
				var q := hsh(i, k)
				var b := (q & 63) * 9
				var s := 1.45 if (q >> 6) % D.GOLD_ODDS == 0 else 1.0
				buf[o] = _bases[b] * s; buf[o + 1] = _bases[b + 1] * s; buf[o + 2] = _bases[b + 2] * s
				buf[o + 3] = ox + x * cell + (((q >> 5) & 255) - 127) * jit
				buf[o + 4] = _bases[b + 3] * s; buf[o + 5] = _bases[b + 4] * s; buf[o + 6] = _bases[b + 5] * s
				buf[o + 7] = (k + 0.5) * layer + (((q >> 9) & 255) - 127) * jit * 0.6
				buf[o + 8] = _bases[b + 6] * s; buf[o + 9] = _bases[b + 7] * s; buf[o + 10] = _bases[b + 8] * s
				buf[o + 11] = oz + z * cell + (((q >> 13) & 255) - 127) * jit
				o += 12
	buf.resize(o)
	var mm := _mm[c].multimesh
	mm.instance_count = 0
	mm.instance_count = o / 12
	if o > 0: mm.buffer = buf
