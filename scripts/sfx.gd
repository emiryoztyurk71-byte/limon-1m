extends Node
## Ses çalar. Ad verilen grubun rastgele bir varyasyonunu seçer.

const SETS := {
	adim = ["footstep_grass_00%d.ogg", 5, -14.0], meyveadim = ["footstep_snow_00%d.ogg", 5, -13.0],
	dolu = ["impactSoft_medium_00%d.ogg", 5, -8.0], kaz = ["impactSoft_heavy_00%d.ogg", 3, -5.0],
	bardak = ["impactGlass_light_00%d.ogg", 5, -10.0], metal = ["impactMetal_light_00%d.ogg", 3, -10.0],
	tahta = ["impactWood_medium_00%d.ogg", 3, -8.0], kir = ["impactPunch_heavy_00%d.ogg", 3, -4.0],
	pop = ["pop.wav", 0, -9.0], coin = ["coin.wav", 0, -11.0], alis = ["alis.wav", 0, -6.0], fanfar = ["fanfar.wav", 0, -4.0],
	altin = ["altin.wav", 0, -3.0], hata = ["hata.wav", 0, -9.0], sik = ["sik.wav", 0, -5.0],
	click = ["click.wav", 0, -8.0], hover = ["hover.wav", 0, -14.0],
}
var _lib := {}
var _pool: Array[AudioStreamPlayer] = []
var _i := 0
var _last := {}
var vac: AudioStreamPlayer

func _ready() -> void:
	for b in ["Efekt", "Muzik"]:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
	for k in SETS:
		var l: Array = []
		if SETS[k][1] == 0: l.append(load("res://assets/sfx/" + SETS[k][0]))
		else:
			for i in SETS[k][1]: l.append(load("res://assets/sfx/" + SETS[k][0] % i))
		_lib[k] = l
	for i in 20:
		var p := AudioStreamPlayer.new()
		p.bus = "Efekt"
		add_child(p)
		_pool.append(p)
	vac = _loop("vakum", "Efekt", -60.0)
	_loop("ortam", "Efekt", -16.0)
	_loop("muzik", "Muzik", -13.0)

func _loop(f: String, bus: String, db: float) -> AudioStreamPlayer:
	var s: AudioStreamWAV = load("res://assets/sfx/%s.wav" % f)
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_end = int(s.get_length() * s.mix_rate)
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.bus = bus
	p.volume_db = db
	add_child(p)
	p.play()
	return p

## at verilirse uzaklığa göre kısılır.
func play(k: String, pitch := 1.0, at := Vector3.INF, vol := 0.0) -> void:
	var now := Time.get_ticks_msec()
	if now - _last.get(k, -1000) < 35: return
	var db: float = SETS[k][2] + vol
	if at != Vector3.INF:
		var cam := get_viewport().get_camera_3d()
		if cam:
			var d := cam.global_position.distance_to(at)
			if d > 45.0: return
			db -= d * 0.65
	_last[k] = now
	var p := _pool[_i]
	_i = (_i + 1) % _pool.size()
	p.stream = _lib[k].pick_random()
	p.pitch_scale = pitch * randf_range(0.94, 1.06)
	p.volume_db = db
	p.play()

func set_volume(bus: String, v: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001)))
	AudioServer.set_bus_mute(i, v <= 0.001)
