class_name Loose extends Node3D
## Uyanık meyveler: host'ta gerçek fizik, istemcide yumuşatılmış kopya.

const CAP := 170
var kind := PackedInt32Array()     # -1 boş
var pos := PackedVector3Array()
var _net := PackedVector3Array()
var _rot: Array[Basis] = []
var _body: Array[RigidBody3D] = []
var _still := PackedFloat32Array()
var _age := PackedFloat32Array()
var _mm: Array[MultiMesh] = []
var _next := 0

func _ready() -> void:
	kind.resize(CAP); kind.fill(-1)
	pos.resize(CAP); _net.resize(CAP); _still.resize(CAP); _age.resize(CAP)
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.25
	pm.friction = 0.7
	for i in CAP:
		_rot.append(Basis.IDENTITY)
		var b := RigidBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = SphereShape3D.new()
		b.add_child(cs)
		b.collision_layer = 2
		b.collision_mask = 3
		b.angular_damp = 1.2
		b.linear_damp = 0.15
		b.physics_material_override = pm
		b.freeze = true
		b.process_mode = Node.PROCESS_MODE_DISABLED
		b.position = Vector3(0, -50, 0)
		add_child(b)
		_body.append(b)
	for s in 2:
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.mesh = Kit.fruit(s, true)
		m.instance_count = CAP
		m.visible_instance_count = 0
		_mm.append(m)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = m
		mi.custom_aabb = AABB(Vector3(-400, -50, -400), Vector3(800, 200, 800))
		add_child(mi)

func active(s: int) -> int:
	return kind.count(s)

func spawn(s: int, p: Vector3, v: Vector3) -> bool:
	for q in CAP:
		var i := (_next + q) % CAP
		if kind[i] >= 0: continue
		_next = i + 1
		kind[i] = s
		pos[i] = p
		_still[i] = 0.0
		_age[i] = 0.0
		var b := _body[i]
		((b.get_child(0) as CollisionShape3D).shape as SphereShape3D).radius = D.FRUIT[s].r * 0.92
		b.mass = 0.3 if s == 0 else 3.0
		b.process_mode = Node.PROCESS_MODE_INHERIT
		b.position = p
		b.freeze = false
		b.sleeping = false
		b.linear_velocity = v
		b.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
		return true
	return false

func remove(i: int) -> void:
	kind[i] = -1
	_body[i].freeze = true
	_body[i].process_mode = Node.PROCESS_MODE_DISABLED
	_body[i].position = Vector3(0, -50, 0)

## Işına yakın gevşek meyve (yoksa -1).
func nearest(from: Vector3, dir: Vector3, reach: float, r: float) -> int:
	var best := -1
	var bd := r
	for i in CAP:
		if kind[i] < 0: continue
		var v := pos[i] - from
		var t := v.dot(dir)
		if t < 0.0 or t > reach: continue
		var d := (v - dir * t).length()
		if d < bd: bd = d; best = i
	return best

func host_step(dt: float) -> void:
	for i in CAP:
		if kind[i] < 0: continue
		var b := _body[i]
		var p := b.position
		pos[i] = p
		_age[i] += dt
		var s := kind[i]
		# Sıkacağın hunisine düşen meyve sayılır.
		var h := D.press_pos(s)
		if absf(p.x - h.x) < 1.3 and absf(p.z - h.z) < 1.3 and p.y > 0.3 and p.y < 3.2:
			remove(i)
			G.hopper[s] += 1
			G.fx_all.rpc("plop", Vector3(h.x, 1.6, h.z), 1)
			continue
		_still[i] = _still[i] + dt if b.linear_velocity.length_squared() < 0.09 else 0.0
		var m: Mountain = G.world.mount[s]
		var on: bool = m.height_at(p.x, p.z) > 0.05
		if (_still[i] > 0.5 and on) or _age[i] > (9.0 if on else 60.0) or p.y < -3.0:
			remove(i)
			m.put(p.x, p.z)

func pack() -> PackedByteArray:
	var o := PackedByteArray()
	o.resize(CAP * 8)
	var c := 0
	for i in CAP:
		if kind[i] < 0: continue
		o[c] = i
		o[c + 1] = kind[i]
		o.encode_s16(c + 2, clampi(int(pos[i].x * 100), -32768, 32767))
		o.encode_s16(c + 4, clampi(int(pos[i].y * 100), -32768, 32767))
		o.encode_s16(c + 6, clampi(int(pos[i].z * 100), -32768, 32767))
		c += 8
	o.resize(maxi(c, 1))   # boş dizi RPC'de argümansız çağrıya dönüşüyor
	return o

func unpack(o: PackedByteArray) -> void:
	var seen := PackedByteArray()
	seen.resize(CAP)
	for c in range(0, o.size() - 7, 8):
		var i := o[c]
		if i >= CAP or o[c + 1] > 1: continue
		seen[i] = 1
		var p := Vector3(o.decode_s16(c + 2), o.decode_s16(c + 4), o.decode_s16(c + 6)) * 0.01
		if kind[i] != o[c + 1] or pos[i].distance_to(p) > 5.0: pos[i] = p
		kind[i] = o[c + 1]
		_net[i] = p
	for i in CAP:
		if not seen[i]: kind[i] = -1

func _process(dt: float) -> void:
	var n := [0, 0]
	for i in CAP:
		var s := kind[i]
		if s < 0: continue
		var p := pos[i]
		if G.hosting:
			p = _body[i].position
			_rot[i] = _body[i].basis
		else:
			var q := p.lerp(_net[i], minf(1.0, dt * 14.0))
			var mv := q - p
			mv.y = 0
			if mv.length() > 0.0005:
				_rot[i] = (Basis(Vector3.UP.cross(mv).normalized(), mv.length() / D.FRUIT[s].r) * _rot[i]).orthonormalized()
			pos[i] = q
			p = q
		_mm[s].set_instance_transform(n[s], Transform3D(_rot[i], p))
		n[s] += 1
	for s in 2: _mm[s].visible_instance_count = n[s]
