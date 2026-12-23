class_name Kit
## Model ve malzeme yardımcıları.

const COL := [Color(1.0, 0.76, 0.05), Color(0.20, 0.50, 0.15)]
static var _cache := {}

static func scene(path: String) -> Node3D:
	return (load("res://assets/%s.glb" % path) as PackedScene).instantiate()

static func put(parent: Node, path: String, pos: Vector3, scl := 1.0, yaw := 0.0) -> Node3D:
	var s := scene(path)
	s.position = pos
	s.scale = Vector3.ONE * scl
	s.rotation.y = yaw
	parent.add_child(s)
	return s

static func mesh(path: String) -> Mesh:
	if not _cache.has(path):
		var s := scene(path)
		var l := s.find_children("*", "MeshInstance3D", true, false)
		_cache[path] = (l[0] as MeshInstance3D).mesh
		s.free()
	return _cache[path]

static func mat(c: Color, rough := 0.8) -> StandardMaterial3D:
	var k := "m%s%s" % [c.to_html(), rough]
	if not _cache.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rough
		if c.a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_cache[k] = m
	return _cache[k]

static func box(parent: Node, size: Vector3, pos: Vector3, c: Color) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return _mi(parent, b, pos, c)

static func cyl(parent: Node, r1: float, r2: float, h: float, pos: Vector3, c: Color, seg := 14) -> MeshInstance3D:
	var b := CylinderMesh.new()
	b.top_radius = r1
	b.bottom_radius = r2
	b.height = h
	b.radial_segments = seg
	b.rings = 1
	return _mi(parent, b, pos, c)

static func _mi(parent: Node, m: Mesh, pos: Vector3, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat(c)
	mi.position = pos
	parent.add_child(mi)
	return mi

static func solid(parent: Node, size: Vector3, pos: Vector3) -> void:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	cs.shape = s
	b.position = pos
	b.add_child(cs)
	parent.add_child(b)

static func label(parent: Node, text: String, pos: Vector3, size := 64, c := Color.WHITE) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = Ui.font(700)
	l.font_size = size
	l.outline_size = size / 5
	l.outline_modulate = Color(0.13, 0.2, 0.14)
	l.modulate = c
	l.pixel_size = 0.009
	l.position = pos
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(l)
	return l

static func _lathe(prof: Array, seg: int) -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for i in prof.size() - 1:
		var a: Vector2 = prof[i]
		var b: Vector2 = prof[i + 1]
		for s in seg:
			var t0 := TAU * s / seg
			var t1 := TAU * (s + 1) / seg
			var a0 := Vector3(cos(t0) * a.y, a.x, sin(t0) * a.y)
			var a1 := Vector3(cos(t1) * a.y, a.x, sin(t1) * a.y)
			var b0 := Vector3(cos(t0) * b.y, b.x, sin(t0) * b.y)
			var b1 := Vector3(cos(t1) * b.y, b.x, sin(t1) * b.y)
			if a.y > 0.0001:
				for v in [a0, a1, b0]: st.add_vertex(v)
			if b.y > 0.0001:
				for v in [a1, b1, b0]: st.add_vertex(v)
	st.generate_normals()
	return st

## Merkezi orijinde duran meyve modeli. near: yakın, değilse sadeleştirilmiş hali.
static func fruit(s: int, near: bool) -> Mesh:
	var key := "f%d%s" % [s, near]
	if _cache.has(key): return _cache[key]
	var st: SurfaceTool
	if s == D.LIMON:
		if near:
			st = SurfaceTool.new()
			var src := mesh("food/lemon")
			var bb := src.get_aabb()
			var k := 0.39 / bb.size.y
			st.append_from(src, 0, Transform3D(Basis.from_scale(Vector3.ONE * k), -bb.get_center() * k))
		else:
			st = _lathe([Vector2(-0.19, 0), Vector2(-0.075, 0.145), Vector2(0.075, 0.145), Vector2(0.19, 0)], 6)
	elif near:
		st = _lathe([Vector2(-0.40, 0), Vector2(-0.34, 0.17), Vector2(-0.18, 0.30), Vector2(0, 0.335), Vector2(0.18, 0.30), Vector2(0.34, 0.17), Vector2(0.40, 0)], 11)
	else:
		st = _lathe([Vector2(-0.38, 0), Vector2(-0.17, 0.31), Vector2(0.17, 0.31), Vector2(0.38, 0)], 7)
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/fruit.gdshader")
	m.set_shader_parameter("base", COL[s])
	m.set_shader_parameter("radius", D.FRUIT[s].r)
	m.set_shader_parameter("stripes", float(s))
	st.set_material(m)
	_cache[key] = st.commit()
	return _cache[key]

## Kenney doğa paketinin nane yeşilini sıcak çimen yeşiline çeker.
static func _natural(src: Mesh) -> Mesh:
	var m: Mesh = src.duplicate()
	for i in m.get_surface_count():
		var o := m.surface_get_material(i) as StandardMaterial3D
		if not o: continue
		var c := o.duplicate() as StandardMaterial3D
		var a := c.albedo_color
		if a.h > 0.30 and a.h < 0.55: c.albedo_color = Color.from_hsv(0.29, 0.62, a.v * 0.72)
		c.metallic = 0.0
		c.roughness = 0.9
		m.surface_set_material(i, c)
	return m

## Çok sayıda aynı modeli tek çizimde basar.
static func scatter(parent: Node, path: String, xf: Array, shadow := false) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _natural(mesh(path))
	mm.instance_count = xf.size()
	for i in xf.size(): mm.set_instance_transform(i, xf[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	if not shadow: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
