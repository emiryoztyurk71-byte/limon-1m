class_name Look
## Gerçekçi görünüm: PBR malzemeler, taranmış modeller, insanlar ve eller.

const PEOPLE := ["m01", "m09", "m08", "m12", "f01", "f02", "f05", "f08"]
static var _c := {}

static func tex(p: String) -> Texture2D: return load("res://assets/%s" % p)

## Gerçek yüzey dokusu; kutu ve silindirlere üç yönden kaplanır.
static func pbr(n: String, scl := 1.0, tint := Color.WHITE, metal := -1.0, rough := 1.0) -> StandardMaterial3D:
	var k := "%s%s%s%s%s" % [n, scl, tint, metal, rough]
	if not _c.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_texture = tex("tex/%s_diff.jpg" % n)
		m.albedo_color = tint
		m.normal_enabled = true
		m.normal_texture = tex("tex/%s_nor.jpg" % n)
		m.roughness_texture = tex("tex/%s_arm.jpg" % n)
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.roughness = rough
		if metal >= 0.0: m.metallic = metal
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * scl
		_c[k] = m
	return _c[k]

static func flat(c: Color, rough := 0.6, metal := 0.0) -> StandardMaterial3D:
	var k := "f%s%s%s" % [c, rough, metal]
	if not _c.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rough
		m.metallic = metal
		if c.a < 1.0: m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_c[k] = m
	return _c[k]

static func wood(tint := Color.WHITE) -> StandardMaterial3D: return pbr("weathered_brown_planks", 0.7, tint)
static func steel() -> StandardMaterial3D: return flat(Color(0.60, 0.62, 0.64), 0.36, 0.8)
static func dark() -> StandardMaterial3D: return flat(Color(0.05, 0.05, 0.055), 0.45, 0.2)
static func rubber() -> StandardMaterial3D: return flat(Color(0.03, 0.03, 0.032), 0.85)
static func glass() -> StandardMaterial3D: return flat(Color(0.85, 0.95, 0.95, 0.16), 0.05, 0.3)

static func scan(n: String) -> Node3D:
	return (load("res://assets/scan/%s/%s.gltf" % [n, n]) as PackedScene).instantiate()

## Taranmış modeli tabanı y=0'da, verilen yükseklikte koyar.
static func put(parent: Node, n: String, pos: Vector3, height: float, yaw := 0.0) -> Node3D:
	var root := Node3D.new()
	parent.add_child(root)
	var s := scan(n)
	root.add_child(s)
	var bb := bounds(s)
	var k := height / bb.size.y
	s.scale = Vector3.ONE * k
	s.position = -Vector3(bb.get_center().x, bb.position.y, bb.get_center().z) * k
	root.position = pos
	root.rotation.y = yaw
	return root

static func bounds(s: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for m in s.find_children("*", "MeshInstance3D", true, false):
		var t := Transform3D.IDENTITY
		var q: Node = m
		while q != s:
			t = (q as Node3D).transform * t
			q = q.get_parent()
		var b: AABB = t * (m as MeshInstance3D).get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out

## Taranmış limonun sadeleştirilmiş hali; merkezi orijinde, boyu 0,45.
static func lemon(tris: int) -> Mesh:
	var s := scan("lemon")
	var src: Mesh = (s.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	var bb := src.get_aabb()
	var k := 0.45 / maxf(bb.size.y, maxf(bb.size.x, bb.size.z))
	var st := SurfaceTool.new()
	st.append_from(src, 0, Transform3D(Basis.from_scale(Vector3.ONE * k), -bb.get_center() * k))
	st.index()
	var lod := st.generate_lod(1.0, tris * 3)
	var a := st.commit_to_arrays()
	a[Mesh.ARRAY_INDEX] = lod
	var out := SurfaceTool.new()
	out.create_from_arrays(a)
	out.deindex()
	out.index()
	out.generate_tangents()
	s.free()
	return out.commit()

# ---------------------------------------------------------------- insanlar

static func _human_mat(id: String, part: String) -> StandardMaterial3D:
	var k := "h" + id + part
	if not _c.has(k):
		var m := StandardMaterial3D.new()
		m.roughness = 0.75
		if part == "opacity":
			m.albedo_texture = tex("human/%s_opacity_color.png" % id)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.45
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		else:
			m.albedo_texture = tex("human/%s_%s_color.jpg" % [id, part])
			m.normal_enabled = true
			m.normal_texture = tex("human/%s_%s_normal.jpg" % [id, part])
		_c[k] = m
	return _c[k]

static func _anim(f: String) -> Animation:
	if not _c.has("a" + f):
		var s: Node = (load("res://assets/human/%s.fbx" % f) as PackedScene).instantiate()
		var ap: AnimationPlayer = s.find_children("*", "AnimationPlayer", true, false)[0]
		var a: Animation = ap.get_animation(ap.get_animation_list()[0]).duplicate(true)
		for i in range(a.get_track_count() - 1, -1, -1):
			if not String(a.track_get_path(i)).begins_with("Skeleton3D:"): a.remove_track(i)
		a.loop_mode = Animation.LOOP_LINEAR
		_c["a" + f] = a
		s.free()
	return _c["a" + f]

static func human(parent: Node, id: String, pos: Vector3) -> Node3D:
	var s: Node3D = (load("res://assets/human/%s.fbx" % id) as PackedScene).instantiate()
	s.position = pos
	parent.add_child(s)
	var mi: MeshInstance3D = s.find_children("*", "MeshInstance3D", true, false)[0]
	for i in mi.mesh.get_surface_count():
		var nm: String = mi.mesh.surface_get_material(i).resource_name
		mi.set_surface_override_material(i, _human_mat(id, nm.get_slice("_", 1)))
	var ap: AnimationPlayer = s.find_children("*", "AnimationPlayer", true, false)[0]
	var g := id.left(1)
	var lib := AnimationLibrary.new()
	lib.add_animation("idle", _anim(g + "_idle_neutral_01"))
	lib.add_animation("walk", _anim(g + "_walk_neutral_01"))
	lib.add_animation("run", _anim("m_run_neutral_01"))
	ap.add_animation_library("h", lib)
	return s

static func play(n: Node, a: String, speed := 1.0) -> void:
	var ap: AnimationPlayer = n.find_children("*", "AnimationPlayer", true, false)[0]
	if ap.current_animation != "h/" + a: ap.play("h/" + a, 0.2)
	ap.speed_scale = speed

## İnsan modelinden sağ önkol ve eli, parmakları `curl` kadar kapalı olarak keser.
static func hand(id: String, curl: float) -> Mesh:
	var s: Node3D = (load("res://assets/human/%s.fbx" % id) as PackedScene).instantiate()
	var sk: Skeleton3D = s.find_children("*", "Skeleton3D", true, false)[0]
	var mi: MeshInstance3D = s.find_children("*", "MeshInstance3D", true, false)[0]
	var hand_b := sk.find_bone("Bip01 R Hand")
	var keep := {}
	for b in sk.get_bone_count():
		var q := b
		while q >= 0:
			if q == hand_b or sk.get_bone_name(q) == "Bip01 R Forearm":
				keep[b] = true
				break
			q = sk.get_bone_parent(q)
		if sk.get_bone_name(b).begins_with("Bip01 R Finger"):
			var thumb := sk.get_bone_name(b).begins_with("Bip01 R Finger0")
			sk.set_bone_pose_rotation(b, sk.get_bone_rest(b).basis.get_rotation_quaternion() * Quaternion(Vector3(0, 0, 1), -curl * (0.35 if thumb else 1.0)))
	var skin := mi.skin
	var mats: Array = []
	var bi: Array = []
	for i in skin.get_bind_count():
		var b := skin.get_bind_bone(i)
		if b < 0: b = sk.find_bone(skin.get_bind_name(i))
		bi.append(b)
		mats.append(sk.get_bone_global_pose(b) * skin.get_bind_pose(i))
	var inv := sk.get_bone_global_pose(hand_b).affine_inverse()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in mi.mesh.get_surface_count():
		if not mi.mesh.surface_get_material(q).resource_name.ends_with("body"): continue
		var a := mi.mesh.surface_get_arrays(q)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var nr: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		var bo: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var we: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var per := bo.size() / v.size()
		for t in range(0, ix.size(), 3):
			var ok := true
			for e in 3:
				var w := 0.0
				for j in per:
					if keep.has(bi[bo[ix[t + e] * per + j]]): w += we[ix[t + e] * per + j]
				if w < 0.5: ok = false
			if not ok: continue
			for e in 3:
				var i := ix[t + e]
				var p := Vector3.ZERO
				var n := Vector3.ZERO
				for j in per:
					var w := we[i * per + j]
					if w <= 0.0: continue
					var m: Transform3D = mats[bo[i * per + j]]
					p += (m * v[i]) * w
					n += (m.basis * nr[i]) * w
				st.set_uv(uv[i])
				st.set_normal((inv.basis * n).normalized())
				st.add_vertex(inv * p)
	st.index()
	st.generate_tangents()
	# Kameraya yakın ten, güneşte patlamasın diye koyulaştırılır.
	var skin_mat: StandardMaterial3D = _human_mat(id, "body").duplicate()
	skin_mat.albedo_color = Color(0.60, 0.50, 0.44)
	st.set_material(skin_mat)
	s.free()
	return st.commit()

# ---------------------------------------------------------------- bitkiler

## Çapraz kartlar: gerçek ağacın iki yönden çekilmiş görüntüsü.
static func cards(n: String, size: float, planes := 2) -> Mesh:
	var am := ArrayMesh.new()
	for v in 2:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for q in planes / 2:
			var ang := (0.0 if v == 0 else PI / 2) + q * PI / 4
			var r := Vector3(cos(ang), 0, -sin(ang)) * size * 0.5
			for c in [[-1, 0], [1, 0], [1, 1], [-1, 0], [1, 1], [-1, 1]]:
				st.set_uv(Vector2(c[0] * 0.5 + 0.5, 1.0 - c[1]))
				st.set_normal((Vector3.UP * 1.2 + r.normalized() * c[0] * 0.8).normalized())
				st.add_vertex(r * c[0] + Vector3.UP * size * c[1])
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/leaf.gdshader")
		m.set_shader_parameter("tex", tex("nature2/%s_%d.png" % [n, v]))
		st.set_material(m)
		st.commit(am)
	return am

static func scatter(parent: Node, mesh: Mesh, xf: Array, shadow := false) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for i in xf.size(): mm.set_instance_transform(i, xf[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	if not shadow: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
