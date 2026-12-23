class_name Kit
## Model ve malzeme yardımcıları.

const COL := [Color(0.83, 0.64, 0.10), Color(0.42, 0.52, 0.27)]
static var _cache := {}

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
	var out: Mesh
	if s == D.LIMON: out = Look.lemon(200 if near else 30)
	elif near:
		out = _lathe([Vector2(-0.40, 0), Vector2(-0.385, 0.09), Vector2(-0.33, 0.185), Vector2(-0.24, 0.265), Vector2(-0.12, 0.32), Vector2(0, 0.335), Vector2(0.12, 0.32), Vector2(0.24, 0.265), Vector2(0.33, 0.185), Vector2(0.385, 0.09), Vector2(0.40, 0)], 18).commit()
	else: out = _lathe([Vector2(-0.39, 0), Vector2(-0.28, 0.23), Vector2(0, 0.335), Vector2(0.28, 0.23), Vector2(0.39, 0)], 8).commit()
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/fruit.gdshader")
	m.set_shader_parameter("radius", D.FRUIT[s].r)
	m.set_shader_parameter("stripes", float(s))
	if s == D.KARPUZ:
		var nt := NoiseTexture2D.new()
		nt.seamless = true
		nt.generate_mipmaps = true
		nt.noise = FastNoiseLite.new()
		nt.noise.frequency = 0.03
		m.set_shader_parameter("noise", nt)
	m.set_shader_parameter("detail", 1.0 if near else 0.0)
	if s == D.LIMON:
		for q in [["tex", "diff"], ["nor", "nor_gl"], ["arm", "arm"]]:
			m.set_shader_parameter(q[0], load("res://assets/scan/lemon/textures/lemon_%s_1k.jpg" % q[1]))
	(out as ArrayMesh).surface_set_material(0, m)
	_cache[key] = out
	return out
