class_name ConeAudio
extends Node3D

## Uderzenie w pachołek / słupek przekroju (użytkownik 2026-12-19: "jak auto
## uderza w pachołki, powinien być dźwięk uderzenia w pachołek drogowy").
##
## Próbki generowane w kodzie i wypalane raz (static, przy pierwszym
## ConeAudio): kilka wariantów pachołka i słupka. Każda próbka to cała
## "historia" przewrócenia zgrana z lotem z StuntTrack.knock_items (tween
## 0,6 s): głuche "tump" zderzaka o pusty stożek (rezonatory: dół ~95 Hz
## + mody skorupy), a po ~0,6 s upadek na asfalt - stuk, odbicie i krótki
## szur. Słupek (cieńsza rura z PE) wyżej i krócej, z drganiem giętkiej rury.
##
## Odtwarzanie: pula MAX_VOICES odtwarzaczy 3D (bez alokacji przy uderzeniu),
## pełna pula - zabiera najstarszy głos. Głośność od prędkości uderzenia,
## wariant i drobna zmiana tonu z hasha pachołka (ten sam pachołek brzmi
## zawsze tak samo, niezależnie od kolejności). Szyna "Env" (echo i pogłos
## otoczenia, jak CarAudio i TrafficAudio) - osobnej głośności efektów
## w ustawieniach nie ma.

const MIX_RATE := 22050
const MAX_VOICES := 6
const CONE_VARIANTS := 3
const POST_VARIANTS := 2
const LAND_T := 0.6                    # [s] lot pachołka w knock_items (tween)
const V_FULL := 25.0                   # [m/s] od tej prędkości pełna głośność (90 km/h)
const MIN_GAIN := 0.06                 # muśnięcie przy ~5 km/h
const CONE_DB := -4.0
const POST_DB := -6.0
const PITCH_VAR := 0.06                # ± zmiana tonu między pachołkami

static var _cone_wavs: Array[AudioStreamWAV] = []
static var _post_wavs: Array[AudioStreamWAV] = []

## Do testów: liczniki i (z keep_log) dziennik [klucz, rodzaj, prędkość, dB, głos].
var played := 0
var stolen := 0
var peak_active := 0
var keep_log := false
var hit_log: Array = []

var _voices: Array[AudioStreamPlayer3D] = []
var _ends := PackedFloat64Array()      # chwila końca próbki głosu (zegar _now)
var _starts := PackedFloat64Array()
var _now := 0.0


func _ready() -> void:
	name = "ConeAudio"
	EnvAudio.ensure_bus()
	bake_all()
	for i in range(MAX_VOICES):
		var p := AudioStreamPlayer3D.new()
		p.bus = EnvAudio.BUS
		p.unit_size = 3.0
		p.max_distance = 120.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		add_child(p)
		_voices.append(p)
	_ends.resize(MAX_VOICES)
	_starts.resize(MAX_VOICES)
	_ends.fill(-1.0)
	_starts.fill(-1.0)


func _process(delta: float) -> void:
	_now += delta


static func bake_all() -> void:
	if not _cone_wavs.is_empty():
		return
	var t0 := Time.get_ticks_usec()
	for v in range(CONE_VARIANTS):
		_cone_wavs.append(AudioUtil.wav(bake(false, v), MIX_RATE))
	for v in range(POST_VARIANTS):
		_post_wavs.append(AudioUtil.wav(bake(true, v), MIX_RATE))
	# Raz na proces; w logu gogli (./quest.sh log) widać czas na Queście.
	Perf.add("pacholki_wypal", t0)
	print("ConeAudio: wypalenie próbek %d ms" % ((Time.get_ticks_usec() - t0) / 1000))


static func wavs(post: bool) -> Array[AudioStreamWAV]:
	bake_all()
	return _post_wavs if post else _cone_wavs


## Głośność [dB] uderzenia z prędkością speed [m/s] (bez odległości).
static func volume_for(kind: String, speed: float) -> float:
	var g := clampf(absf(speed) / V_FULL, MIN_GAIN, 1.0)
	return (POST_DB if kind == "post" else CONE_DB) + linear_to_db(g)


## Ton pachołka o kluczu key (StuntTrack.knock_key): 1 ± PITCH_VAR.
static func pitch_for(key: String) -> float:
	return 1.0 + (float(posmod(hash(key) >> 8, 1000)) / 999.0 - 0.5) * 2.0 * PITCH_VAR


## Ile głosów jeszcze gra.
func active() -> int:
	var n := 0
	for e in _ends:
		if e > _now:
			n += 1
	return n


## Uderzenia z StuntTrack.knock_items (out): [{"kind", "pos", "key"}].
func play_hits(hits: Array, speed: float) -> void:
	for h in hits:
		hit(String(h["kind"]), h["pos"], speed, String(h["key"]))


func hit(kind: String, pos: Vector3, speed: float, key: String) -> void:
	if _voices.is_empty():
		return                          # przed _ready (poza drzewem)
	var list := wavs(kind == "post")
	var wav: AudioStreamWAV = list[posmod(hash(key), list.size())]
	var pitch := pitch_for(key)
	# Wolny głos, inaczej najstarszy (najdalej w swojej próbce - już cichy szur).
	var vi := -1
	var oldest := INF
	for i in range(MAX_VOICES):
		if _ends[i] <= _now:
			vi = i
			break
		if _starts[i] < oldest:
			oldest = _starts[i]
			vi = i
	if _ends[vi] > _now:
		stolen += 1
	var p := _voices[vi]
	var db := volume_for(kind, speed)
	p.stream = wav
	p.pitch_scale = pitch
	p.volume_db = db
	p.global_position = pos
	p.play()
	_starts[vi] = _now
	_ends[vi] = _now + wav.get_length() / pitch
	played += 1
	peak_active = maxi(peak_active, active())
	if keep_log:
		hit_log.append([key, kind, speed, db, vi])


## Przesunięcie świata (WorldOrigin): grające głosy razem ze światem.
func shift(v: Vector3) -> void:
	for p in _voices:
		p.global_position -= v


# --------------------------------------------------------------------------
# Synteza. Rezonatory dwubiegunowe (y = 2r cos w y1 - r² y2 + x sin w) -
# kilka mnożeń na próbkę zamiast sinusów; pobudzenie: impuls + krótki szum.
# --------------------------------------------------------------------------

## Próbka (16 bitów) wariantu v pachołka (post = false) albo słupka.
static func bake(post: bool, v: int) -> PackedInt32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = (0x5E0 if post else 0xC0E) + v * 7919
	var dur := 0.85 if post else 0.95
	var n := int(MIX_RATE * dur)
	# Mody: [częstotliwość, tłumienie 1/s, amplituda]
	var f1 := (520.0 if post else 290.0) * rng.randf_range(0.92, 1.08)
	var modes: Array = []
	if post:
		modes = [[135.0, 40.0, 0.35], [f1, 55.0, 1.0], [f1 * 2.9, 80.0, 0.45], [f1 * 5.6, 120.0, 0.2]]
	else:
		modes = [[95.0 * rng.randf_range(0.95, 1.05), 35.0, 0.6], [f1, 45.0, 1.0],
				[f1 * 2.6, 60.0, 0.4], [f1 * 5.1, 90.0, 0.2]]
	# Pobudzenie: uderzenie zderzaka, upadek, odbicie (czas, siła).
	var land := LAND_T + rng.randf_range(-0.03, 0.04)
	# Upadek ~5 m/s wobec 15-30 m/s zderzaka: ~-12..-15 dB pod uderzeniem.
	var hits := [[0.0, 1.0], [land, rng.randf_range(0.2, 0.3)],
			[land + rng.randf_range(0.07, 0.11), rng.randf_range(0.08, 0.14)]]
	if not post:
		hits.append([land + rng.randf_range(0.2, 0.26), rng.randf_range(0.03, 0.06)])
	var ex := PackedFloat32Array()
	ex.resize(n)
	for h in hits:
		var i0 := int(float(h[0]) * MIX_RATE)
		var a := float(h[1])
		# Impuls + szum ~3 ms (twardy, ale nie metaliczny kontakt).
		for k in range(int(0.004 * MIX_RATE)):
			if i0 + k < n:
				ex[i0 + k] += a * (rng.randf_range(-1.0, 1.0) * exp(-k / (0.001 * MIX_RATE)) * 0.6 + (1.0 if k == 0 else 0.0))
	var out := PackedFloat32Array()
	out.resize(n)
	for m in modes:
		var w := TAU * float(m[0]) / MIX_RATE
		var r := exp(-float(m[1]) / MIX_RATE)
		var c1 := 2.0 * r * cos(w)
		var c2 := r * r
		var g := sin(w) * float(m[2])
		var y1 := 0.0
		var y2 := 0.0
		for i in range(n):
			var y := c1 * y1 - c2 * y2 + ex[i] * g
			out[i] += y
			y2 = y1
			y1 = y
	# Kontakt (szum ~3 ms) wprost, nie tylko przez mody - twardszy atak.
	for i in range(n):
		out[i] += ex[i] * 0.15
	# Słupek: giętka rura drga po uderzeniu (~11 Hz) - modulacja pierwszych 0,25 s.
	if post:
		for i in range(int(0.25 * MIX_RATE)):
			var t := float(i) / MIX_RATE
			out[i] *= 1.0 - 0.35 * (1.0 - t / 0.25) * (0.5 + 0.5 * sin(TAU * 11.0 * t))
	# Szur po upadku: szum w paśmie (rezonator jako filtr) z ziarnistą obwiednią.
	var s0 := int((land + 0.02) * MIX_RATE)
	var s_len := int(rng.randf_range(0.14, 0.2) * MIX_RATE) if post else int(rng.randf_range(0.18, 0.26) * MIX_RATE)
	var fc := (2600.0 if post else 1600.0) * rng.randf_range(0.9, 1.1)
	var sw := TAU * fc / MIX_RATE
	var sr := exp(-PI * fc * 0.7 / MIX_RATE)       # pasmo ~0,7 fc
	var sc1 := 2.0 * sr * cos(sw)
	var sc2 := sr * sr
	var sy1 := 0.0
	var sy2 := 0.0
	var grain := 0.0
	var scrape_a := 0.16 if post else 0.22
	for k in range(s_len):
		var i := s0 + k
		if i >= n:
			break
		if k % int(0.012 * MIX_RATE) == 0:
			grain = rng.randf_range(0.3, 1.0)
		var env := (1.0 - float(k) / s_len) * minf(float(k) / (0.01 * MIX_RATE), 1.0)
		var y := sc1 * sy1 - sc2 * sy2 + rng.randf_range(-1.0, 1.0) * (1.0 - sr)
		sy2 = sy1
		sy1 = y
		out[i] += y * env * grain * scrape_a * 1.5
	# Plastik / guma: dolnoprzepustowy ~3,5 kHz (bez "metalicznego" brzęku).
	var lp_a := 1.0 - exp(-TAU * 3500.0 / MIX_RATE)
	var lp := 0.0
	var peak := 0.0
	for i in range(n):
		lp += (out[i] - lp) * lp_a
		out[i] = lp
		peak = maxf(peak, absf(lp))
	# Szczyt -1 dBFS, wygaszenie ostatnich 20 ms.
	var norm := 0.89 / maxf(peak, 1e-6)
	var fade := int(0.02 * MIX_RATE)
	var data := PackedInt32Array()
	data.resize(n)
	for i in range(n):
		var s := out[i] * norm
		if i > n - fade:
			s *= float(n - i) / fade
		data[i] = int(s * 32767.0)
	return data
