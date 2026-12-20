class_name RailTrain
extends Node3D

## Pociąg na wiadukcie kolejowym nad autostradą (etap 3c urozmaiceń,
## StructurePlan: `train`, `freight`) i na przejeździe kolejowym (pułapka 8,
## etap 4b). Kinematyczny; na wiadukcie bez kolizji (jedzie 4,4-6,5 m nad
## jezdnią), na przejeździe z kolizją (add_collision: AnimatableBody3D,
## bryły włączone tylko COLLIDE_REACH m od przejazdu). Lokomotywa
## i wagony z prostych brył w jednej siatce, cały skład jedzie wzdłuż
## lokalnej osi X węzła; po przejechaniu `run` metrów znika.
## Węzeł w grupie WorldOrigin.GROUP (przesunięcie świata przesuwa go razem
## z trasą).

const CAR_LEN := 15.0                  # [m] wagon z odstępem
const GAUGE_W := 3.0                   # [m] szerokość pudła

var speed := 22.0                      # [m/s]
var v_nom := 22.0                      # [m/s] prędkość rozkładowa
## Dopasowanie do gracza (xr_main._sync_trains): czoło nad drogą, gdy gracz
## jest ~250 m przed wiaduktem. center - punkt środka drogi na torze
## (współrzędna X węzła w chwili wypuszczenia), length - długość składu.
var front_left := INF                  # [m] czoło do środka drogi
var length := 0.0
var run := 1600.0                      # [m] do zniknięcia
var travelled := 0.0
## Przejazd (pułapka 8): bryły kolizji tylko do COLLIDE_REACH m od punktu
## toru na osi drogi (front_left przed czołem; koszt fizyki na Queście).
const COLLIDE_REACH := 150.0
var _body: AnimatableBody3D = null
var _shapes: Array[CollisionShape3D] = []
var _whistle: AudioStreamPlayer3D = null
var whistled := false
static var _whistle_wav: AudioStreamWAV = null
static var _rumble_wav: AudioStreamWAV = null
## Zadanie WorkerThreadPool liczące gwizd i turkot (prebake) albo -1.
## Liczenie w klatce wypuszczenia pociągu zacinało grę (gwizd ~85 ms na PC,
## na Queście kilkaset ms - przegląd etapu 4b).
static var _bake_task := -1


## n_cars - liczba wagonów (bez lokomotywy), freight - towarowy (kolory,
## kształt), dir - +1 / -1 wzdłuż osi X węzła.
func build(n_cars: int, freight: bool, dir: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var loco := BoxMesh.new()
	loco.size = Vector3(17.0, 3.8, GAUGE_W)
	_add(st, loco, Vector3(0.0, 2.3, 0.0), Color(0.75, 0.12, 0.08) if not freight else Color(0.15, 0.25, 0.15))
	_boxes = [[loco.size, Vector3(0.0, 2.3, 0.0)]]
	# Czoło lokomotywy: żółty pas ostrzegawczy i dwa reflektory (widać ją
	# z boku drogi przed przejazdem).
	var band := BoxMesh.new()
	band.size = Vector3(0.1, 0.6, GAUGE_W * 0.9)
	_add(st, band, Vector3(dir * 8.52, 1.3, 0.0), Color(0.95, 0.8, 0.1))
	for lz in [-0.9, 0.9]:
		var lamp := BoxMesh.new()
		lamp.size = Vector3(0.1, 0.3, 0.3)
		_add(st, lamp, Vector3(dir * 8.55, 2.2, lz), Color(1.0, 1.0, 0.85))
	for i in range(n_cars):
		var bm := BoxMesh.new()
		var h := 3.6 if not freight else (2.4 if i % 3 == 0 else 3.2)
		bm.size = Vector3(CAR_LEN - 1.2, h, GAUGE_W)
		var col: Color = Color(0.2, 0.32, 0.55) if not freight else \
				[Color(0.45, 0.25, 0.15), Color(0.3, 0.3, 0.32), Color(0.5, 0.42, 0.2)][i % 3]
		_add(st, bm, Vector3(-dir * (CAR_LEN * (i + 1) + 1.0), 0.6 + h * 0.5, 0.0), col)
		_boxes.append([bm.size, Vector3(-dir * (CAR_LEN * (i + 1) + 1.0), 0.6 + h * 0.5, 0.0)])
	# Podwozia (wózki) - na przejeździe skład stoi na szynach w poziomie
	# drogi i bez nich widać prześwit pod pudłami.
	var under := Color(0.12, 0.12, 0.12)
	var bg := BoxMesh.new()
	bg.size = Vector3(14.0, 0.5, GAUGE_W * 0.8)
	_add(st, bg, Vector3(0.0, 0.25, 0.0), under)
	for i in range(n_cars):
		var cb := BoxMesh.new()
		cb.size = Vector3(CAR_LEN - 3.0, 0.6, GAUGE_W * 0.8)
		_add(st, cb, Vector3(-dir * (CAR_LEN * (i + 1) + 1.0), 0.3, 0.0), under)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.7
	st.set_material(m)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	set_meta("dir", dir)
	length = 17.0 + n_cars * CAR_LEN


var _boxes: Array = []


## Kolizja (przejazd kolejowy): bryła na lokomotywę i każdy wagon, w jednym
## AnimatableBody3D; włączone tylko do COLLIDE_REACH m od przejazdu.
func add_collision() -> void:
	_body = AnimatableBody3D.new()
	_body.name = "TrainBody"
	# sync_to_physics śledzi tylko WŁASNĄ (lokalną) transformację - ciało
	# przesuwane przez rodzica (translate węzła) zostawało w miejscu
	# wypuszczenia, auto przejeżdżało przez skład.
	_body.sync_to_physics = false
	_body.set_meta("surface", "metal")
	_body.set_meta("grip", 0.5)
	_body.set_meta("train", true)
	for b in _boxes:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = b[0]
		cs.shape = bs
		cs.position = b[1]
		cs.disabled = true
		_body.add_child(cs)
		_shapes.append(cs)
	add_child(_body)


## Liczy dźwięki przejazdu w tle (StuntTrack._build_crossing - kawałek
## z przejazdem powstaje dużo wcześniej niż pociąg). Wołać z wątku głównego.
static func prebake() -> void:
	if _bake_task < 0 and _whistle_wav == null:
		_bake_task = WorkerThreadPool.add_task(_bake_all, false, "RailTrain sounds")


static func _bake_all() -> void:
	var w := bake_whistle()
	var r := bake_rumble()
	_rumble_wav = r
	_whistle_wav = w


## Dźwięki gotowe (czeka na zadanie z prebake, gdy jeszcze trwa; bez
## prebake liczy w tej klatce).
static func _sounds_ready() -> void:
	if _bake_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_bake_task)
		_bake_task = -1
	if _whistle_wav == null:
		_bake_all()


## Dźwięki (przejazd): gwizd (whistle(), raz) i turkot kół w pętli.
func add_sound() -> void:
	EnvAudio.ensure_bus()
	_sounds_ready()
	_whistle = AudioStreamPlayer3D.new()
	_whistle.stream = _whistle_wav
	_whistle.bus = EnvAudio.BUS
	_whistle.unit_size = 70.0
	_whistle.max_distance = 2500.0
	_whistle.volume_db = 4.0
	_whistle.position = Vector3(float(get_meta("dir", 1.0)) * 8.0, 4.0, 0.0)
	add_child(_whistle)
	var rum := AudioStreamPlayer3D.new()
	rum.stream = _rumble_wav
	rum.bus = EnvAudio.BUS
	rum.unit_size = 18.0
	rum.max_distance = 900.0
	rum.autoplay = true
	add_child(rum)


func whistle() -> void:
	whistled = true
	if _whistle:
		_whistle.play()


## Gwizd lokomotywy (Rp1 "baczność"): dwa sygnały dwutonowego syreny
## (akord 311 + 370 Hz z harmonicznymi), 1,6 s i 2,2 s z przerwą 0,5 s.
static func bake_whistle() -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 4.6)
	var data := PackedInt32Array()
	data.resize(n)                     # zera - cisza między sygnałami
	for blast in [[0.0, 1.6], [2.1, 4.3]]:
		var a: float = blast[0]
		var b: float = blast[1]
		for i in range(int(a * rate), mini(int(b * rate), n)):
			var t := float(i) / rate
			var env := minf(minf((t - a) / 0.06, 1.0), minf((b - t) / 0.15, 1.0))
			var p1 := TAU * 311.0 * t
			var p2 := TAU * 370.0 * t
			var x := sin(p1) + 0.45 * sin(2.0 * p1) + 0.2 * sin(3.0 * p1) \
					+ sin(p2) + 0.45 * sin(2.0 * p2) + 0.2 * sin(3.0 * p2)
			data[i] = int(tanh(x * 0.45) * env * 26000.0)
	return AudioUtil.wav(data, rate, 16, false)


## Turkot: szum dolnoprzepustowy i stukot kół na złączach szyn (para
## uderzeń co 0,7 s), pętla 1,4 s.
static func bake_rumble() -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 1.4)
	var data := PackedInt32Array()
	data.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4711
	var lp := 0.0
	for i in n:
		var t := float(i) / rate
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.04
		var k := 0.0
		for c in [0.0, 0.12, 0.7, 0.82]:
			var u := t - float(c)
			if u >= 0.0 and u < 0.08:
				k += exp(-u * 60.0) * sin(TAU * 95.0 * u)
		data[i] = int(clampf(lp * 3.0 + k * 0.8, -1.0, 1.0) * 20000.0)
	return AudioUtil.wav(data, rate, 16, true)


func _add(st: SurfaceTool, mesh: Mesh, at: Vector3, col: Color) -> void:
	var arr := mesh.surface_get_arrays(0)
	var n: int = (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var cols := PackedColorArray()
	cols.resize(n)
	cols.fill(col)
	arr[Mesh.ARRAY_COLOR] = cols
	var tmp := ArrayMesh.new()
	tmp.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	st.append_from(tmp, 0, Transform3D(Basis(), at))


func _physics_process(delta: float) -> void:
	var step := speed * delta
	translate(Vector3(float(get_meta("dir", 1.0)) * step, 0.0, 0.0))
	travelled += step
	front_left -= step
	if _body:
		# Bryły tylko przy przejeździe (oś X węzła = oś toru).
		var cx := float(get_meta("dir", 1.0)) * (8.5 + front_left)
		for i in _shapes.size():
			var on := absf(_shapes[i].position.x - cx) < COLLIDE_REACH
			if _shapes[i].disabled == on:
				_shapes[i].disabled = not on
	if travelled > run:
		queue_free()
