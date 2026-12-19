class_name RailCrossing
extends Node3D

## Przejazd kolejowy (pułapka 8, etap 4b): ruchome części zbudowane przez
## StuntTrack._build_crossing - ramiona zapór (obrót wokół osi drogi),
## światła (dwa materiały emisyjne na zmianę, bez OmniLight - Quest)
## i dzwonek. Stan (światła, zapory) ustawia xr_main._update_crossings
## z ruchu pociągu; tu tylko animacja i złamanie ramienia przy wjeździe.
## Grupa GROUP, meta "k" (odcinek pułapki) i "d".

const GROUP := "rail_crossing"
const ARM_OPEN := deg_to_rad(85.0)
const ARM_TIME := 5.0                  # [s] opuszczanie / podnoszenie
const FLASH_HZ := 1.0                  # pełny cykl (każda lampa 0,5 s)
const LAMP_ON := 4.0

## Ramiona: [przegub (Node3D, oś +X = ramię), długość, złamane].
var arms: Array = []
var lamp_a: StandardMaterial3D
var lamp_b: StandardMaterial3D
var lights_on := false
var gates_down := false
var arm_f := 0.0                       # 0 podniesione, 1 opuszczone
var _t := 0.0
var _bell: AudioStreamPlayer3D = null
static var _bell_wav: AudioStreamWAV = null


func add_bell(pos: Vector3) -> void:
	EnvAudio.ensure_bus()
	if _bell_wav == null:
		_bell_wav = bake_bell()
	_bell = AudioStreamPlayer3D.new()
	_bell.stream = _bell_wav
	_bell.bus = EnvAudio.BUS
	_bell.unit_size = 12.0
	_bell.max_distance = 400.0
	_bell.position = pos
	add_child(_bell)


func set_state(lights: bool, gates: bool) -> void:
	if lights != lights_on and _bell:
		if lights:
			_bell.play()
		else:
			_bell.stop()
	lights_on = lights
	gates_down = gates


func _process(delta: float) -> void:
	var goal := 1.0 if gates_down else 0.0
	if not is_equal_approx(arm_f, goal):
		arm_f = move_toward(arm_f, goal, delta / ARM_TIME)
		for a in arms:
			(a[0] as Node3D).rotation.z = (1.0 - arm_f) * ARM_OPEN
	if lights_on:
		_t += delta
		var first := fmod(_t * FLASH_HZ, 1.0) < 0.5
		if lamp_a:
			lamp_a.emission_energy_multiplier = LAMP_ON if first else 0.0
			lamp_b.emission_energy_multiplier = 0.0 if first else LAMP_ON
	elif _t > 0.0:
		_t = 0.0
		if lamp_a:
			lamp_a.emission_energy_multiplier = 0.0
			lamp_b.emission_energy_multiplier = 0.0


## Auto (środek w `pos`, świat) w opuszczonym ramieniu (najwyżej ~17° nad
## poziomem - wyżej auto przejeżdża pod nim): ramię się łamie
## (znika - lekka rura, bez blokady); zwraca liczbę złamanych.
func check_hit(pos: Vector3) -> int:
	if arm_f < 0.8:
		return 0
	var n := 0
	for a in arms:
		if a[2]:
			continue
		var pv: Node3D = a[0]
		var p0 := pv.global_position
		var dir := pv.global_basis.x.normalized()
		var rel := pos - p0
		var u := rel.dot(dir)
		if u < -0.5 or u > float(a[1]) + 0.5:
			continue
		var off := rel - dir * u
		if Vector2(off.x, off.z).length() < 1.2 and absf(off.y) < 1.6:
			a[2] = true
			pv.visible = false
			n += 1
	return n


## Dzwonek przejazdu: dwa uderzenia na sekundę (partie 1250 / 2610 /
## 3920 Hz, zanik), pętla 0,5 s.
static func bake_bell() -> AudioStreamWAV:
	var rate := 22050
	var n := rate / 2
	var data := PackedInt32Array()
	data.resize(n)
	for i in n:
		var t := float(i) / rate
		var x := sin(TAU * 1250.0 * t) + 0.5 * sin(TAU * 2610.0 * t) + 0.25 * sin(TAU * 3920.0 * t)
		var env := exp(-t * 9.0) * minf(t / 0.002, 1.0)
		data[i] = int(x * env * 14000.0)
	return AudioUtil.wav(data, rate, 16, true)
