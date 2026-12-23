class_name Props
## Çiftliğin elle kurulan nesneleri: tezgâh, makineler, çit, aletler.

static func mesh(parent: Node, m: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

static func box(parent: Node, size: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return mesh(parent, b, mat, pos, rot)

static func cyl(parent: Node, r_top: float, r_bot: float, h: float, pos: Vector3, mat: Material, rot := Vector3.ZERO, open_top := false) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bot
	c.height = h
	c.radial_segments = 28
	c.rings = 1
	c.cap_top = not open_top
	return mesh(parent, c, mat, pos, rot)

static func ring(parent: Node, r: float, t: float, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := TorusMesh.new()
	m.inner_radius = r - t
	m.outer_radius = r + t
	m.rings = 28
	m.ring_segments = 8
	return mesh(parent, m, mat, pos, rot)

## Yığın meyve (kasa, sepet, ağ içi)
static func heap(parent: Node, s: int, n: int, size: Vector3, pos: Vector3, scl: float) -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = n * 7 + s
	var xf: Array = []
	for i in n:
		var y := float(i) / n
		var k := 1.0 - y * y * 0.6
		xf.append(Transform3D(Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, 0)).scaled(Vector3.ONE * scl),
			Vector3(rng.randf_range(-0.5, 0.5) * size.x * k, y * size.y, rng.randf_range(-0.5, 0.5) * size.z * k)))
	var mi := Look.scatter(parent, Kit.fruit(s, true), xf)
	mi.position = pos
	return mi

# ---------------------------------------------------------------- tezgâh

static func awning(parent: Node, w: float, d: float, pos: Vector3, col: Color) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pt := func(u: float, v: float) -> Vector3:
		if v > 1.0:   # öndeki sarkan etek
			return Vector3((u - 0.5) * w, -0.46 - (v - 1.0) * (0.9 + 0.35 * absf(sin(u * PI * 8.0))), d * 0.5 + 0.02)
		return Vector3((u - 0.5) * w, -v * 0.46 - sin(v * PI) * 0.09 - 0.03 * sin(u * PI), (v - 0.5) * d)
	var nu := 32
	var vs := [0.0, 0.2, 0.4, 0.6, 0.8, 1.0, 1.22]
	for i in nu:
		for j in vs.size() - 1:
			for q in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				var u: float = float(i + q[0]) / nu
				var v: float = vs[j + q[1]]
				st.set_uv(Vector2(u, v))
				st.add_vertex(pt.call(u, v))
	st.generate_normals()
	st.generate_tangents()
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/cloth.gdshader")
	m.set_shader_parameter("col", col)
	m.set_shader_parameter("nor", Look.tex("tex/cotton_jersey_nor.jpg"))
	mesh(parent, st.commit(), m, pos)

static func drink(parent: Node, s: int, pos: Vector3) -> void:
	cyl(parent, 0.043, 0.034, 0.13, pos + Vector3(0, 0.065, 0), Look.glass())
	cyl(parent, 0.038, 0.031, 0.1, pos + Vector3(0, 0.056, 0), Look.flat([Color(0.95, 0.80, 0.22, 0.85), Color(0.86, 0.16, 0.18, 0.88)][s], 0.15))

static func stall(parent: Node, s: int, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	var w := Look.wood()
	var dk := Look.wood(Color(0.62, 0.55, 0.5))
	for x in [-1.35, 1.35]:
		box(n, Vector3(0.1, 2.75, 0.1), Vector3(x, 1.375, -0.75), dk)
		box(n, Vector3(0.1, 2.35, 0.1), Vector3(x, 1.175, 0.75), dk)
		box(n, Vector3(0.07, 0.07, 1.5), Vector3(x, 2.5, 0), dk, Vector3(0.25, 0, 0))
	box(n, Vector3(2.8, 0.07, 0.07), Vector3(0, 2.7, -0.75), dk)
	box(n, Vector3(2.8, 0.07, 0.07), Vector3(0, 2.31, 0.75), dk)
	box(n, Vector3(2.95, 0.06, 0.75), Vector3(0, 0.98, 0.5), w)
	for i in 5: box(n, Vector3(2.7, 0.165, 0.03), Vector3(0, 0.12 + i * 0.18, 0.78 + 0.004 * (i % 2)), w, Vector3(0, 0, 0.004 * (i % 3 - 1)))
	box(n, Vector3(2.7, 0.04, 0.6), Vector3(0, 0.45, 0.45), w)
	awning(n, 3.2, 2.05, Vector3(0, 2.88, 0.05), [Color(0.82, 0.55, 0.05), Color(0.62, 0.08, 0.09)][s])
	Look.put(n, "jug_01", Vector3(-0.95, 1.01, 0.5), 0.3, 0.6)
	Look.put(n, "metal_jug", Vector3(-1.2, 1.01, 0.35), 0.36)
	for i in 5: drink(n, s, Vector3(-0.62 + i * 0.13, 1.01, 0.62 - 0.1 * (i % 2)))
	Look.put(n, "wicker_basket_01", Vector3(0.75, 1.01, 0.5), 0.2)
	heap(n, s, 34 if s == 0 else 9, Vector3(0.48, 0.17, 0.33), Vector3(0.75, 1.07, 0.5), 0.36 if s == 0 else 0.33)
	Look.put(n, "wine_barrel_01", Vector3(-2.0, 0, -0.5), 1.0)
	Look.put(n, "wooden_bucket_02", Vector3(1.95, 0, 0.3), 0.4)
	heap(n, s, 30 if s == 0 else 7, Vector3(0.5, 0.14, 0.5), Vector3(1.95, 0.3, 0.3), 0.42 if s == 0 else 0.4)
	return n

## Üzerine yazı konan kara tahta
static func board(parent: Node, pos: Vector3, h: float, yaw := 0.0) -> Label3D:
	var n := Look.put(parent, "standing_chalkboard_01", pos, h, yaw)
	var l := Label3D.new()
	l.font = Ui.font(700)
	l.font_size = 64
	l.outline_size = 0
	l.modulate = Color(0.93, 0.92, 0.86)
	l.pixel_size = 0.0027 * h / 1.5
	l.position = Vector3(0, h * 0.60, h * 0.142)
	l.rotation.x = -0.235
	l.double_sided = false
	n.add_child(l)
	return l

# ---------------------------------------------------------------- makineler

## Eski usul vidalı pres: fıçı üstünde çıtalı sepet
static func hand_press(n: Node3D) -> void:
	var w := Look.wood()
	var st := Look.steel()
	Look.put(n, "wine_barrel_01", Vector3.ZERO, 1.0)
	cyl(n, 0.62, 0.62, 0.07, Vector3(0, 1.03, 0), w)
	for i in 20:
		var a := TAU * i / 20.0
		box(n, Vector3(0.1, 0.55, 0.025), Vector3(sin(a) * 0.48, 1.34, cos(a) * 0.48), w, Vector3(0, a, 0))
	for y in [1.16, 1.5]: ring(n, 0.50, 0.016, Vector3(0, y, 0), Look.dark())
	for x in [-0.66, 0.66]: box(n, Vector3(0.12, 2.3, 0.12), Vector3(x, 1.15, -0.05), w)
	box(n, Vector3(1.56, 0.17, 0.16), Vector3(0, 2.28, -0.05), w)
	cyl(n, 0.045, 0.045, 0.75, Vector3(0, 2.1, -0.05), st)
	cyl(n, 0.4, 0.4, 0.06, Vector3(0, 1.74, -0.05), w)
	cyl(n, 0.022, 0.022, 0.95, Vector3(0, 2.46, -0.05), st, Vector3(0, 0, PI / 2))
	for x in [-0.47, 0.47]: cyl(n, 0.035, 0.035, 0.12, Vector3(x, 2.46, -0.05), w, Vector3(0, 0, PI / 2))
	Look.put(n, "wooden_bucket_02", Vector3(0.2, 0, 0.75), 0.32)

## Paslanmaz sıkma makinesi; seviye arttıkça büyür
static func steel_press(n: Node3D, lv: int) -> void:
	var st := Look.steel()
	var dk := Look.dark()
	var r := 0.62 + lv * 0.05
	for i in 4:
		var a := TAU * (i + 0.5) / 4.0
		cyl(n, 0.045, 0.045, 0.6, Vector3(sin(a) * r * 0.8, 0.3, cos(a) * r * 0.8), dk)
	cyl(n, r, r, 1.0, Vector3(0, 1.0, 0), st)
	cyl(n, r, 0.12, 0.28, Vector3(0, 0.36, 0), st)
	for y in [0.52, 1.0, 1.48]: ring(n, r, 0.022, Vector3(0, y, 0), dk)
	cyl(n, r + 0.22, 0.26, 0.6, Vector3(0, 1.8, 0), st, Vector3.ZERO, true)
	ring(n, r + 0.22, 0.025, Vector3(0, 2.1, 0), st)
	# kumanda kutusu ve gösterge
	box(n, Vector3(0.34, 0.44, 0.14), Vector3(0, 1.08, r + 0.05), Look.flat(Color(0.12, 0.25, 0.18), 0.4, 0.3))
	cyl(n, 0.075, 0.075, 0.03, Vector3(0, 1.18, r + 0.13), Look.flat(Color(0.93, 0.93, 0.9), 0.3), Vector3(PI / 2, 0, 0))
	box(n, Vector3(0.008, 0.055, 0.008), Vector3(0.012, 1.195, r + 0.15), Look.flat(Color(0.7, 0.05, 0.03)), Vector3(0, 0, -0.5))
	for i in 2: cyl(n, 0.022, 0.022, 0.03, Vector3(-0.06 + i * 0.12, 0.97, r + 0.13), Look.flat([Color(0.1, 0.6, 0.15), Color(0.7, 0.06, 0.04)][i], 0.3), Vector3(PI / 2, 0, 0))
	# motor, kayış ve volan
	cyl(n, 0.19, 0.19, 0.42, Vector3(-r - 0.22, 0.72, 0), Look.flat(Color(0.12, 0.25, 0.18), 0.45, 0.4), Vector3(PI / 2, 0, 0))
	for i in 5: ring(n, 0.19, 0.012, Vector3(-r - 0.22, 0.72, -0.16 + i * 0.08), dk, Vector3(PI / 2, 0, 0))
	var fw := Node3D.new()
	fw.name = "cog"
	fw.position = Vector3(-r - 0.22, 0.72, 0.28)
	fw.rotation.x = PI / 2
	n.add_child(fw)
	ring(fw, 0.27, 0.03, Vector3.ZERO, dk)
	for i in 3: box(fw, Vector3(0.52, 0.03, 0.045), Vector3.ZERO, st, Vector3(0, i * PI / 3, 0))
	# tanka giden boru
	cyl(n, 0.06, 0.06, 2.0, Vector3(1.3, 0.62, 0.25), st, Vector3(0, 0, PI / 2))
	# büyük modellerde ek kazanlar
	for i in clampi(lv - 2, 0, 2):
		var x := -0.75 + i * 1.5
		cyl(n, 0.42, 0.42, 1.5 + lv * 0.12, Vector3(x, 0.95 + lv * 0.06, -1.15), st)
		var dome := SphereMesh.new()
		dome.radius = 0.42
		dome.height = 0.42
		dome.is_hemisphere = true
		mesh(n, dome, st, Vector3(x, 1.7 + lv * 0.12, -1.15))
		for y in [0.5, 1.4]: ring(n, 0.42, 0.018, Vector3(x, y, -1.15), dk)
		cyl(n, 0.05, 0.05, 1.2, Vector3(x * 0.5, 1.45, -0.7), st, Vector3(0.9, 0, 0))

static func belt(parent: Node, a: Vector3, b: Vector3) -> void:
	var n := Node3D.new()
	parent.add_child(n)
	n.position = (a + b) * 0.5
	n.rotation.y = atan2(b.x - a.x, b.z - a.z)
	var ln := a.distance_to(b)
	box(n, Vector3(0.6, 0.04, ln), Vector3(0, 0.62, 0), Look.rubber())
	for x in [-0.34, 0.34]:
		box(n, Vector3(0.05, 0.14, ln), Vector3(x, 0.6, 0), Look.steel())
		for i in int(ln / 1.6) + 1: box(n, Vector3(0.05, 0.6, 0.05), Vector3(x, 0.3, -ln * 0.5 + 0.1 + i * 1.6), Look.dark())
	for i in int(ln / 0.4): cyl(n, 0.045, 0.045, 0.62, Vector3(0, 0.55, -ln * 0.5 + i * 0.4), Look.steel(), Vector3(0, 0, PI / 2))

static func drone(n: Node3D, s: int) -> Dictionary:
	var dk := Look.dark()
	var hull := SphereMesh.new()
	hull.radius = 0.34
	hull.height = 0.34
	mesh(n, hull, Look.flat([Color(0.85, 0.55, 0.05), Color(0.6, 0.08, 0.08)][s], 0.35, 0.1), Vector3(0, 0.04, 0))
	cyl(n, 0.27, 0.3, 0.12, Vector3(0, -0.06, 0), dk)
	mesh(n, hull, dk, Vector3(0, -0.12, 0.2)).scale = Vector3.ONE * 0.3
	var rot: Array = []
	for a in 4:
		var ang := PI / 4 + a * PI / 2
		var p := Vector3(sin(ang), 0.08, cos(ang)) * Vector3(0.72, 1, 0.72)
		cyl(n, 0.03, 0.03, 0.62, p * Vector3(0.62, 1, 0.62), dk, Vector3(PI / 2, ang, 0))
		cyl(n, 0.055, 0.065, 0.13, p + Vector3(0, 0.04, 0), dk)
		cyl(n, 0.33, 0.33, 0.004, p + Vector3(0, 0.12, 0), Look.flat(Color(0.1, 0.1, 0.1, 0.16), 0.4))
		rot.append(box(n, Vector3(0.64, 0.008, 0.045), p + Vector3(0, 0.125, 0), dk))
	for x in [-0.22, 0.22]:
		cyl(n, 0.014, 0.014, 0.55, Vector3(x, -0.3, 0), dk, Vector3(PI / 2, 0, 0))
		for z in [-0.18, 0.18]: cyl(n, 0.011, 0.011, 0.24, Vector3(x, -0.18, z), dk)
	var load := Node3D.new()
	n.add_child(load)
	heap(load, s, 16 if s == 0 else 4, Vector3(0.5, -0.38, 0.5), Vector3(0, -0.32, 0), 0.72 if s == 0 else 0.6)
	return {load = load, rot = rot}

# ---------------------------------------------------------------- çit ve kapı

## Tek parça çit: iki yatay, bir dikme (çoklu çizime uygun tek mesh)
static func fence_mesh() -> Mesh:
	var st := SurfaceTool.new()
	for q in [[Vector3(0.14, 1.3, 0.14), Vector3(0, 0.62, -1.25), 0.0], [Vector3(0.05, 0.15, 2.6), Vector3(0.09, 0.95, 0), 0.012], [Vector3(0.05, 0.15, 2.6), Vector3(0.09, 0.5, 0), -0.01]]:
		var b := BoxMesh.new()
		b.size = q[0]
		st.append_from(b, 0, Transform3D(Basis(Vector3.RIGHT, q[2]), q[1]))
	st.set_material(Look.wood(Color(0.8, 0.76, 0.7)))
	return st.commit()

static func gate_frame(parent: Node, pos: Vector3) -> void:
	var w := Look.wood(Color(0.7, 0.64, 0.58))
	for z in [-3.2, 3.2]:
		box(parent, Vector3(0.38, 4.6, 0.38), pos + Vector3(0, 2.3, z), w)
		box(parent, Vector3(0.14, 1.5, 0.14), pos + Vector3(0, 3.9, z - signf(z) * 0.5), w, Vector3(signf(z) * 0.8, 0, 0))
	box(parent, Vector3(0.34, 0.34, 7.6), pos + Vector3(0, 4.7, 0), w)
	box(parent, Vector3(0.09, 0.95, 4.4), pos + Vector3(-0.2, 3.95, 0), Look.wood())
	var l := Label3D.new()
	l.text = "KARPUZ DAĞI"
	l.font = Ui.font(800)
	l.font_size = 96
	l.outline_size = 0
	l.modulate = Color(0.10, 0.07, 0.04)
	l.pixel_size = 0.0062
	l.position = pos + Vector3(-0.26, 3.9, 0)
	l.rotation.y = -PI / 2
	parent.add_child(l)

static func gate_doors(parent: Node, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	var w := Look.wood()
	for i in 14: box(n, Vector3(0.07, 2.9 + 0.12 * (i % 3), 0.42), Vector3(0, 1.55, -2.8 + i * 0.431), w)
	for y in [0.7, 2.3]: box(n, Vector3(0.08, 0.2, 6.0), Vector3(-0.08, y, 0), Look.wood(Color(0.65, 0.58, 0.52)))
	for y in [0.7, 2.3]:
		for z in [-2.6, 2.6]: box(n, Vector3(0.03, 0.1, 0.8), Vector3(-0.135, y, z), Look.dark())
	cyl(n, 0.09, 0.09, 0.05, Vector3(-0.15, 1.5, 0.2), Look.steel(), Vector3(0, 0, PI / 2))
	return n

# ---------------------------------------------------------------- aletler (-Z ileri bakar)

static func shovel(parent: Node) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	var s := Look.scan("rusted_spade_01")
	n.add_child(s)
	var bb := Look.bounds(s)
	s.rotation.x = PI / 2
	s.position = Vector3(-bb.get_center().x, bb.get_center().z, -bb.get_center().y)
	return n

static func vacuum(parent: Node) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	var body := Look.flat(Color(0.80, 0.33, 0.03), 0.38)
	var dk := Look.dark()
	var ax := Vector3(PI / 2, 0, 0)
	cyl(n, 0.1, 0.115, 0.34, Vector3(0, 0.02, 0.12), body, ax)
	cyl(n, 0.115, 0.1, 0.07, Vector3(0, 0.02, 0.32), dk, ax)
	cyl(n, 0.055, 0.1, 0.09, Vector3(0, 0.02, -0.095), body, -ax)
	for i in 9: ring(n, 0.1165, 0.0035, Vector3(0, 0.02, 0.2 + i * 0.012), dk, ax)
	cyl(n, 0.05, 0.05, 0.62, Vector3(0, 0.02, -0.42), dk, ax)
	for i in 5: ring(n, 0.051, 0.006, Vector3(0, 0.02, -0.18 - i * 0.03), dk, ax)
	cyl(n, 0.12, 0.052, 0.18, Vector3(0, 0.02, -0.8), Look.steel(), -ax, true)
	ring(n, 0.12, 0.008, Vector3(0, 0.02, -0.89), Look.rubber(), ax)
	# üst tutamak
	cyl(n, 0.017, 0.017, 0.2, Vector3(0, 0.2, 0.1), Look.rubber(), ax)
	for z in [0.0, 0.2]: cyl(n, 0.015, 0.015, 0.09, Vector3(0, 0.155, z), dk)
	return n
