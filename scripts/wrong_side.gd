extends RefCounted
class_name WrongSide
## Auto gracza na złej jezdni (decyzja użytkownika 2026-11-17, inbox
## `zla-jezdnia-decyzja`): gdy auto stoi na kołach na jezdni z naprzeciwka
## dłużej niż DETECT s, bariera w pasie rozdziału przy aucie znika na
## odcinku BEHIND..AHEAD m (po kierunku jazdy auta), żeby dało się wrócić.
##
## Jawne i widoczne (stała zasada - bez ukrytych pomocy): bariera miga na
## żółto BLINK s, potem opada w pas rozdziału (SINK s, kolizja znika na
## początku opadania); HUD pokazuje "ZŁA JEZDNIA" ze strzałką w stronę
## naszej jezdni. Wraca tak samo widocznie (miga i rośnie, RISE s; kolizja
## dopiero na górze) po OPEN_TIME s albo gdy gracz wrócił na swoją jezdnię
## (BACK_T s) - nigdy, gdy przy osi luki stoi jakiekolwiek auto (gracz,
## boty, auta z naprzeciwka). OPEN_TIME nie mija, póki gracz stoi na złej
## jezdni przy luce (±50 m) - bez tego bariera wracała i po 1 s otwierała
## się znowu w tym samym miejscu. Gracz, który odjechał po złej jezdni
## dalej, dostaje nową lukę tam, gdzie jest (przyciętą do starych - luki
## nigdy się nie nakładają, inaczej nowa wstawiałaby barierę z kolizją
## w już otwarty odcinek), a stara wraca po czasie. Na wąskim moście
## (pułapka 10) bariera zostaje - pas rozdziału zamykają tam też
## balustrady; luka obejmuje resztę zakresu. Boty jadą jak dotąd; nikt nie
## omija luki.
## Bez kary i bez stałych przejazdów. Dystans: xr_main nie liczy jazdy
## po złej jezdni (`seen`).

const DETECT := 1.0           # [s] na kołach na złej jezdni przed otwarciem
const BEHIND := 100.0         # [m] luka za autem (po kierunku jego jazdy)
const AHEAD := 200.0          # [m] luka przed autem
const BLINK := 1.0            # [s] miganie przed zniknięciem
const SINK := 1.2             # [s] opadanie
const RISE := 1.5             # [s] powrót (miga i rośnie)
const DROP := 0.95            # [m] o ile opada (bariera 0,85 m - cała pod trawą)
const OPEN_TIME := 20.0       # [s] po tylu wraca (jeśli gracz nie stoi przy niej na złej jezdni)
const BACK_T := 1.5           # [s] gracz na swojej jezdni - bariera może wracać
const OCC_R := 3.0            # [m] auto bliżej osi bariery = "w luce"
const OCC_PERIOD := 0.25      # [s] sprawdzanie luki
const RETRY := 2.0            # [s] przerwa po nieudanym otwarciu (brak bariery w zakresie)

var track                     # EndlessTrack
var car: StuntCar
## Wszystkie auta (Node3D) do sprawdzenia luki przed zamknięciem.
var cars_fn: Callable
## Auto gracza na złej jezdni dłużej niż DETECT (HUD).
var on_wrong := false
## Auto było na kołach na złej jezdni od ostatniego "bezpiecznego" punktu
## na naszej jezdni - xr_main nie dolicza wtedy przyrostu dystansu.
var seen := false
## Otwarte luki: {d0, d1 (zasięg), ranges: [Vector2] (zakresy bez innych
## luk), parts: [[kawałek, a, b, węzeł kawałka bariery, oś
## PackedVector3Array]], state: "blink"/"sink"/"open"/"rise", t, age, k}
var gaps: Array = []
## Dziennik zdarzeń (testy): "open d0 d1", "close d0 d1", "hold ...".
var log_lines: PackedStringArray = []

var _wrong_t := 0.0
var _back_t := 0.0
var _occ_t := 0.0
var _player_d := 0.0
var _retry_t := 0.0
var _cars: Array = []
var _cars_f := -1
var _mat: StandardMaterial3D
var _blink_t := 0.0
var _label: Label3D
## Odłożone przebudowy bariery kawałków trasy (Callable), po jednej na klatkę.
var _jobs: Array = []
## Czas przebudowy w logu (wrong_side_test).
var job_log := false


func _init() -> void:
	# Żółty z poświatą na przemian z betonem (material_override = null).
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color(1.0, 0.8, 0.05)
	_mat.emission_enabled = true
	_mat.emission = Color(0.9, 0.65, 0.0)
	# Kawałek do znikania leży dokładnie na barierze kawałka trasy, póki ta
	# nie zostanie przebudowana (klatka-dwie) - żółty odrobinę na wierzchu.
	_mat.grow = true
	_mat.grow_amount = 0.01
	# Przypisywany w step() węzłom, które już są w drzewie - MatGuard
	# (node_added) go nie zobaczy; bez Schlick-GGX w fp16 (czarna kostka,
	# scripts/material_safe.gd).
	MaterialSafe.fix_material(_mat)


## Napis "ZŁA JEZDNIA" ze strzałką przed kierowcą (dziecko auta, bez testu głębi).
func build_hud(parent: Node3D, pos: Vector3) -> void:
	_label = Label3D.new()
	_label.name = "WrongSide"
	_label.font_size = 64
	_label.pixel_size = 0.0011
	_label.outline_size = 14
	_label.modulate = Color(1.0, 0.25, 0.15)
	_label.no_depth_test = true
	_label.render_priority = 6
	_label.position = pos
	_label.visible = false
	parent.add_child(_label)


func reset() -> void:
	while not _jobs.is_empty():
		_run_job()
	for g in gaps:
		for p in g["parts"]:
			_close_part(p)
	gaps.clear()
	_wrong_t = 0.0
	_back_t = 0.0
	_retry_t = 0.0
	on_wrong = false
	seen = false
	if _label:
		_label.visible = false


## Koniec jazdy: observe już nie działa - napis nie wisi nad wynikami.
func clear_hud() -> void:
	on_wrong = false
	_wrong_t = 0.0
	if _label:
		_label.visible = false


## Co PERIOD s z xr_main._watch_track: info z track.lateral_offset auta.
func observe(dt: float, info: Dictionary) -> void:
	if not info.has("sample") or track == null:
		return
	var s: Dictionary = info["sample"]
	var d := float(s["dist"])
	_player_d = d
	var hw := float(s["width"]) * 0.5
	var med := TrackGenerator.HIGHWAY_MEDIAN
	var off := float(info.get("offset", 0.0))
	var hwy: bool = track.is_highway_at(d) and not bool(s.get("roof", false))
	# Rzut na oś: za środkiem pasa rozdziału, najdalej do bariery za drugą jezdnią.
	var wrong_pos := hwy and off < -(hw + med * 0.5) and off > -(3.0 * hw + med + 3.0)
	# Na kołach i w pionie - w locie i przy koziołkowaniu nic się nie dzieje.
	var grounded := car.wheels_on_ground >= 3 and car.global_basis.y.y > 0.7
	if wrong_pos and grounded:
		_wrong_t += dt
		seen = true
	elif not wrong_pos:
		_wrong_t = 0.0
	on_wrong = wrong_pos and _wrong_t >= DETECT
	_back_t = _back_t + dt if off > -hw else 0.0
	_retry_t -= dt
	if on_wrong and grounded and _retry_t <= 0.0 and _gap_at(d) == null and not _open(d, s):
		# Brak bariery do otwarcia (przejazd, wąski most) - nie przeszukuj
		# kawałków co PERIOD.
		_retry_t = RETRY
	_update_label(s)


func _update_label(s: Dictionary) -> void:
	if _label == null:
		return
	_label.visible = on_wrong
	if not on_wrong:
		return
	# Nasza jezdnia leży w prawo od osi drugiej (s["right"]); strzałka
	# w tę stronę względem auta.
	var right_of_car := car.global_basis.x.dot(s["right"]) >= 0.0
	_label.text = "ZŁA JEZDNIA  >>>" if right_of_car else "<<<  ZŁA JEZDNIA"


func _gap_at(d: float):
	for g in gaps:
		for r in g["ranges"]:
			if d >= r.x and d <= r.y:
				return g
	return null


## Zakres `r` bez zakresów `cuts` (lista Vector2, rosnąco albo nie).
static func subtract(r: Vector2, cuts: Array) -> Array:
	var out := [r]
	for c in cuts:
		var nxt := []
		for x in out:
			if c.y <= x.x or c.x >= x.y:
				nxt.append(x)
				continue
			if c.x > x.x:
				nxt.append(Vector2(x.x, c.x))
			if c.y < x.y:
				nxt.append(Vector2(c.y, x.y))
		out = nxt
	return out


func _open(d: float, s: Dictionary) -> bool:
	# Kierunek jazdy auta wzdłuż drogi (przy postoju - kierunek maski).
	var fwd: Vector3 = s["fwd"]
	var v := car.linear_velocity
	var dirn := v.dot(fwd) if v.length() > 3.0 else -car.global_basis.z.dot(fwd)
	var d0 := d - BEHIND if dirn >= 0.0 else d - AHEAD
	var d1 := d + AHEAD if dirn >= 0.0 else d + BEHIND
	var t0 := Time.get_ticks_usec()
	# Bez odcinków innych luk (także tej, z której gracz właśnie wyjechał
	# po złej jezdni) - zakresy otwarte nigdy się nie nakładają.
	var cuts := []
	for g in gaps:
		cuts.append_array(g["ranges"])
	var ranges := subtract(Vector2(d0, d1), cuts)
	var parts := []
	for r in ranges:
		for pr in track.median_parts(r.x, r.y):
			var c: StuntTrack = pr[0]
			var a := float(pr[1])
			var b := float(pr[2])
			if not c.median_has(a, b):
				continue
			parts.append([c, a, b, null, PackedVector3Array()])
	Perf.add("zla_jezdnia", t0)
	if parts.is_empty():
		return false
	var lo: float = ranges[0].x
	var hi: float = ranges[ranges.size() - 1].y
	var g := {"d0": lo, "d1": hi, "ranges": ranges, "parts": parts, "state": "blink", "t": 0.0, "age": 0.0, "k": 0.0}
	gaps.append(g)
	# Kawałek do znikania i przebudowa bariery kawałka trasy w następnych
	# klatkach (po jednej rzeczy na klatkę, ~0,3-2 ms na PC każda); kawałek
	# powstaje przed przebudową, więc bariera nie znika przed miganiem.
	for p in parts:
		_jobs.append(_build_part.bind(g, p))
		_jobs.append(_open_part.bind(g, p))
	log_lines.append("open %.0f %.0f" % [lo, hi])
	print("ZŁA JEZDNIA: auto na %.0f m, przerwa w barierze %.0f-%.0f m (kawałki %.1f ms)" % [d, lo, hi, (Time.get_ticks_usec() - t0) / 1000.0])
	return true


## Jedna przebudowa bariery na klatkę (~1-2 ms na PC na kawałek trasy).
func _run_job() -> void:
	if _jobs.is_empty():
		return
	var j: Callable = _jobs.pop_front()
	if not j.is_valid():
		return
	var t0 := Time.get_ticks_usec()
	j.call()
	Perf.add("zla_jezdnia", t0)
	if job_log:
		print("ZŁA JEZDNIA: przebudowa bariery %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))


func _build_part(g: Dictionary, p: Array) -> void:
	var c: StuntTrack = p[0]
	if not is_instance_valid(c) or not (g in gaps):
		return
	var piece := c.median_piece(float(p[1]), float(p[2]))
	if piece == null:
		return
	p[3] = piece
	p[4] = c.median_line(float(p[1]), float(p[2]))
	piece.position = Vector3.DOWN * DROP * float(g["k"])
	_set_solid_part(p, g["state"] == "blink")


func _open_part(g: Dictionary, p: Array) -> void:
	var c: StuntTrack = p[0]
	# Bez kawałka do znikania (luka już usunięta) bariery nie otwieramy.
	if is_instance_valid(c) and is_instance_valid(p[3]) and g in gaps:
		c.set_median_open(float(p[1]), float(p[2]), true)


func _close_part(p: Array) -> void:
	var c: StuntTrack = p[0]
	if is_instance_valid(p[3]):
		(p[3] as Node).queue_free()
	if is_instance_valid(c):
		c.set_median_open(float(p[1]), float(p[2]), false)


## Co krok fizyki: miganie, opadanie i powrót bariery, decyzja o zamknięciu.
func step(delta: float) -> void:
	_run_job()
	if gaps.is_empty():
		return
	_blink_t += delta
	var on := fmod(_blink_t, 0.25) < 0.125
	_occ_t -= delta
	var check := _occ_t <= 0.0
	if check:
		_occ_t = OCC_PERIOD
	# Wstecz - usuwanie w miejscu, bez kopii tablic w każdej klatce.
	var gi := gaps.size()
	while gi > 0:
		gi -= 1
		var g: Dictionary = gaps[gi]
		# Kawałki trasy za autem znikają razem z kawałkiem bariery.
		var parts: Array = g["parts"]
		var pj := parts.size()
		while pj > 0:
			pj -= 1
			# p[3] == null: kawałek jeszcze w kolejce (_build_part).
			if not is_instance_valid(parts[pj][0]) or (parts[pj][3] != null and not is_instance_valid(parts[pj][3])):
				parts.remove_at(pj)
		if parts.is_empty():
			gaps.remove_at(gi)
			continue
		g["t"] = float(g["t"]) + delta
		match g["state"]:
			"blink":
				if g["t"] >= BLINK:
					_set_state(g, "sink")
			"sink":
				g["k"] = minf(float(g["k"]) + delta / SINK, 1.0)
				if g["k"] >= 1.0:
					_set_state(g, "open")
			"open":
				g["age"] = float(g["age"]) + delta
				if check and _may_close(g):
					if _occupied(g):
						if not g.get("held", false):
							g["held"] = true
							log_lines.append("hold %.0f %.0f" % [g["d0"], g["d1"]])
					else:
						_set_state(g, "rise")
			"rise":
				g["k"] = maxf(float(g["k"]) - delta / RISE, 0.0)
				if (check or g["k"] <= 0.0) and (_occupied(g) or (on_wrong and _near(g))):
					# Ktoś wjechał w lukę w trakcie powrotu (albo gracz znów
					# na złej jezdni przy niej) - z powrotem w dół.
					log_lines.append("hold %.0f %.0f" % [g["d0"], g["d1"]])
					_set_state(g, "sink")
				elif g["k"] <= 0.0:
					# Kawałek stoi i ma kolizję, aż bariera kawałka trasy
					# zostanie przebudowana (po jednym na klatkę).
					_set_solid(g, true)
					for p in g["parts"]:
						if p[3] == null:
							continue
						(p[3] as Node3D).position = Vector3.ZERO
						(p[3].get_child(0) as MeshInstance3D).material_override = null
						_jobs.append(_close_part.bind(p))
					gaps.remove_at(gi)
					log_lines.append("close %.0f %.0f" % [g["d0"], g["d1"]])
					print("ZŁA JEZDNIA: bariera wróciła %.0f-%.0f m" % [g["d0"], g["d1"]])
					continue
		for p in g["parts"]:
			var piece: Node3D = p[3]
			if piece == null:
				continue
			piece.position = Vector3.DOWN * DROP * float(g["k"])
			piece.visible = g["state"] != "open"
			(piece.get_child(0) as MeshInstance3D).material_override = _mat if on else null


func _set_state(g: Dictionary, st: String) -> void:
	g["state"] = st
	g["t"] = 0.0
	g["held"] = false
	# Kolizja kawałka tylko, gdy stoi i miga przed zniknięciem. Rośnie bez
	# kolizji (wjazd w lukę w trakcie cofa ją w dół), pełna kolizja wraca
	# z przebudową bariery kawałka trasy po sprawdzeniu, że luka pusta.
	_set_solid(g, st == "blink")


func _set_solid(g: Dictionary, solid: bool) -> void:
	for p in g["parts"]:
		_set_solid_part(p, solid)


func _set_solid_part(p: Array, solid: bool) -> void:
	if not is_instance_valid(p[3]):
		return
	for ch in (p[3] as Node).get_children():
		if ch is StaticBody3D:
			(ch as StaticBody3D).process_mode = Node.PROCESS_MODE_INHERIT if solid else Node.PROCESS_MODE_DISABLED
			for cs in ch.get_children():
				(cs as CollisionShape3D).disabled = not solid


func _near(g: Dictionary) -> bool:
	return _player_d >= float(g["d0"]) - 50.0 and _player_d <= float(g["d1"]) + 50.0


func _may_close(g: Dictionary) -> bool:
	if _back_t >= BACK_T:
		return true
	return float(g["age"]) >= OPEN_TIME and not (on_wrong and _near(g))


## Czy przy osi luki (bliżej niż OCC_R w poziomie) stoi jakiekolwiek auto.
func _occupied(g: Dictionary) -> bool:
	# Lista aut raz na krok (kilka luk sprawdzanych w tym samym kroku).
	if _cars_f != Engine.get_physics_frames():
		_cars_f = Engine.get_physics_frames()
		_cars = cars_fn.call() if cars_fn.is_valid() else [car]
	var cars := _cars
	for p in g["parts"]:
		var c: StuntTrack = p[0]
		var line: PackedVector3Array = p[4]
		if line.size() < 2:
			continue
		var mid := c.to_global(line[line.size() / 2])
		var reach := c.to_global(line[0]).distance_to(c.to_global(line[line.size() - 1])) * 0.5 + 30.0
		for n in cars:
			if not is_instance_valid(n):
				continue
			var wp: Vector3 = (n as Node3D).global_position
			if wp.distance_squared_to(mid) > reach * reach:
				continue
			if near_line(c.to_local(wp), line, OCC_R):
				return true
	return false


## Punkt `p` bliżej niż r w poziomie (i do 4 m w pionie) od łamanej `line`.
static func near_line(p: Vector3, line: PackedVector3Array, r: float) -> bool:
	var p2 := Vector2(p.x, p.z)
	for i in range(line.size() - 1):
		var a := Vector2(line[i].x, line[i].z)
		var b := Vector2(line[i + 1].x, line[i + 1].z)
		var ab := b - a
		var t := clampf((p2 - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
		if (a + ab * t).distance_squared_to(p2) < r * r and absf(p.y - lerpf(line[i].y, line[i + 1].y, t)) < 4.0:
			return true
	return false
