extends RefCounted
class_name HighwayGenerator

## Generator jezdni trybu "Autostrada": kawałki po ~CHUNK_LEN metrów
## w formacie odcinków StuntTrack (len, curve, pitch, bank, width, limit,
## meta), według planu HighwayPlan (miasta, ograniczenia, objazdy).
##
## Różnice względem TrackGenerator (wąwóz):
##   - 2 pasy w każdą stronę na całej długości (WIDTH = nasza jezdnia, druga
##     jezdnia jak dziś w StuntTrack._build_highway);
##   - płasko (pitch 0) na stałej wysokości ROAD_Y - teren to dziś płaszczyzna
##     y = 0; garby dojdą razem z terenem gór (spec, etap 2);
##   - szerokie łuki (R 900-2500 m, przechyłka 2,5°), w mieście ciaśniej
##     i wolniej;
##   - każda zmiana ograniczenia (miasto, stopniowanie 70/50) wypada DOKŁADNIE
##     na granicy odcinka - StuntTrack stawia znak B-33 / B-34 przy zmianie
##     klucza "limit".
##
## WSPÓŁRZĘDNE LOKALNE: każdy kawałek zaczyna się w (0, ROAD_Y, 0) swojego
## węzła (`localize`), a węzeł stoi w miejscu końca poprzedniego. Dzięki
## temu wierzchołki i próbki kawałka nie przekraczają ~2 km, a precyzja
## float32 (Vector3) nie spada z dystansem - patrz WorldOrigin i spec
## docs/AUTOSTRADA.md. Dystans ("dist") i kurs ("yaw") są w stanie jako
## float GDScriptu (64 bity), więc się nie psują.
##
## Moduł odizolowany: nic go jeszcze nie używa. Test na płasko:
##   godot --headless --xr-mode off -s res://tests/highway_gen_test.gd -- [ziarno] [km] </dev/null

const LANE_W := 3.75
const LANES := 2
const SHOULDER_R := 3.0          # pas awaryjny
const SHOULDER_L := 0.75         # opaska przy pasie rozdziału
const WIDTH := LANES * LANE_W + SHOULDER_R + SHOULDER_L     # 11,25 m
const MAX_SLOPE := 0.0797        # sin nachylenia: 8% (zgoda użytkownika), z korektą dryfu
const ROAD_Y := 1.0              # jezdnia nad terenem [m] (niski nasyp)
const CHUNK_LEN := 1000.0
const STEP := 2.0                # krok próbkowania jak w TrackGenerator
## Największe odchylenie kursu od początkowego - trasa nie zawraca (ten sam
## powód co TrackGenerator.MAX_YAW), więc współrzędne rosną liniowo.
const MAX_YAW := deg_to_rad(40.0)
const R_MIN := 900.0
const R_MAX := 2500.0
const R_MIN_CITY := 250.0
const R_MAX_CITY := 600.0
const BANK := 2.5                # przechyłka na łukach autostrady [°]
const BANK_CITY := 0.0
const EASE := 60.0               # wejście / wyjście z przechyłki [m]
## Moduł krótszy niż to przed najbliższym znacznikiem -> prosta do znacznika.
const MIN_MODULE := 120.0
const SLOPE_PIECE := 40.0        # [m] kawałek odcinka z pochyleniem (etap 3d)
const HUMP_STEP := 0.5           # [m] próbki na garbie przejazdu (pułapka 8)

var plan: HighwayPlan
## Przekroje jezdni (etap 2 urozmaiceń): ograniczenie w strefach
## i szerokość w skosach. null - zawsze 2+2 (testy generatora).
var sections: SectionPlan
## Budowle (etap 3): granice stref dzielą odcinki, ograniczenie (tunel 100,
## zjazd 80), meta "structure" na pierwszym odcinku budowli.
var structures: StructurePlan
## Pułapki (etap 4): łuk po prostej (0, 14), plama (12), skosy wąskiego
## mostu (10).
var traps: TrapPlan
## Pogoda (WeatherPlan): mokra jezdnia w strefach opadu - odcinki dzielone
## w punktach zmiany nawierzchni (zlecenie warstwa-pogody). null = sucho.
var weather: WeatherPlan
var rng := RandomNumberGenerator.new()
var chunks := 0


func _init(p: HighwayPlan, seed_v := 1) -> void:
	plan = p
	rng.seed = hash([seed_v, "highway_gen"])


## Środek pasu `lane` [m w prawo od osi NASZEJ jezdni]: lane 0 = prawy
## (wolny), 1 = lewy (szybki). `oncoming` = pas jezdni z naprzeciwka (jej
## oś w -(width + median), lustrzanie: jej prawy pas jest dalej od pasa
## rozdziału). Pas awaryjny (SHOULDER_R) zostaje wolny - dzisiejszy wzór
## (w - 1) / 3 z trzech pasów kładłby auta na nim (spec, docs/AUTOSTRADA.md).
## Węższa jezdnia niż WIDTH (wąski most, pułapka 10, i jego skos): najpierw
## znikają pobocza (proporcjonalnie), potem zwężają się pasy - ten sam
## rozkład rysuje road.gdshader, więc wystarczy sama szerokość.
static func lane_center(lane: int, oncoming := false, width := WIDTH,
		median := TrackGenerator.HIGHWAY_MEDIAN) -> float:
	var lw := LANE_W
	var sh := 1.0
	if width < WIDTH - 0.01:
		sh = clampf((width - LANES * LANE_W) / (SHOULDER_L + SHOULDER_R), 0.0, 1.0)
		lw = minf(LANE_W, width / LANES)
	var from_left := SHOULDER_L * sh + lw * (float(LANES - 1 - clampi(lane, 0, LANES - 1)) + 0.5)
	var x := -width * 0.5 + from_left            # nasza jezdnia: lewa krawędź + ...
	if oncoming:
		return -(width + median) - x             # lustro względem osi drugiej jezdni
	return x


## Stan startu pierwszego kawałka (w układzie kawałka).
static func first_state() -> Dictionary:
	return {"pos": Vector3(0.0, ROAD_Y, 0.0), "yaw": 0.0, "pitch": 0.0, "bank": 0.0,
			"width": WIDTH, "dist": 0.0, "limit": HighwayPlan.LIMIT_HIGHWAY}


## Rozdziela stan końca poprzedniego kawałka (pozycja w układzie świata,
## StuntTrack.end_state) na stan lokalny nowego kawałka i położenie jego
## węzła: {"state": {...pos = (0, y, 0)}, "origin": Vector3(x, 0, z)}.
static func localize(global_state: Dictionary) -> Dictionary:
	var st := global_state.duplicate()
	var p: Vector3 = st.get("pos", Vector3.ZERO)
	st["pos"] = Vector3(0.0, p.y, 0.0)
	return {"state": st, "origin": Vector3(p.x, 0.0, p.z)}


## Odcinki kolejnego kawałka od stanu `start` (lokalnego). Kawałek kończy się
## na granicy modułu, gdy przekroczy CHUNK_LEN (zwykle 1,0-1,6 km).
func next_chunk(start: Dictionary) -> Array:
	chunks += 1
	var out: Array = []
	var state := start.duplicate()
	var d0: float = state.get("dist", 0.0)
	var first := true
	while float(state["dist"]) - d0 < CHUNK_LEN:
		var meta := {}
		if first:
			var bl := plan.biome_blend(d0)
			meta["autostrada"] = {"chunk": chunks, "biome": bl["a"], "blend": bl}
			first = false
		_module(out, state, meta)
	return out


## Najbliższy znacznik (zmiana ograniczenia, granica miasta, objazd) za `d`.
func _next_mark(d: float) -> Dictionary:
	var best := {"dist": INF}
	for m in plan.limit_changes(d + 0.5, d + 6000.0):
		if float(m[0]) < float(best["dist"]):
			best = {"dist": float(m[0]), "kind": "limit"}
	if sections:
		for m in sections.limit_marks(d + 0.5, d + 6000.0):
			if float(m[0]) < float(best["dist"]):
				best = {"dist": float(m[0]), "kind": "limit"}
		# Punkty zmiany szerokości strefy (2c-2e: skos wejścia i wyjścia) -
		# szerokość odcinka liczona na jego końcu (_seg).
		for m in sections.width_marks(d + 0.5, d + 6000.0):
			if m < float(best["dist"]):
				best = {"dist": m, "kind": "section"}
	if structures:
		for z in structures.zones(d + 0.5, d + 6000.0):
			for m in [float(z["start"]), float(z["end"])]:
				if m > d + 0.5 and m < float(best["dist"]):
					best = {"dist": m, "kind": "structure"}
	if traps:
		for tr in traps.traps(d + 0.5, d + 6000.0):
			var tk := int(tr["trap"])
			var ms: Array = []
			if tk == 0 or tk == 14:
				# Początek prostej przed łukiem też: tam generator sprawdza, czy
				# łuk się zmieści (kurs już się nie zmieni), zanim powstanie znak.
				ms = [float(tr["d"]) - TrapPlan.STRAIGHT_BEFORE, float(tr["d"])]
			elif tk == 12:
				ms = [float(tr["d"]), float(tr["end"])]
			elif tk == 10:
				# Wąski most: szerokość (SectionPlan.lanes_at) liniowa na skosach
				# - odcinek kończy się na ich początku (d, end to granice mostu).
				ms = [float(tr["d"]) - float(tr["taper"]), float(tr["end"]) + float(tr["taper"])]
			elif tk == 8:
				# Przejazd kolejowy: ograniczenie, obszar i garb (osobny odcinek
				# z gęstszym próbkowaniem).
				ms = TrapPlan.crossing_marks(tr)
			for m in ms:
				if m > d + 0.5 and m < float(best["dist"]):
					best = {"dist": m, "kind": "trap"}
	for j in plan.jumps_between(d + 0.5, d + 6000.0):
		if float(j["start"]) > d + 0.5 and float(j["start"]) < float(best["dist"]):
			best = {"dist": float(j["start"]), "kind": "detour", "jump": j}
	for st in plan.stations_between(d + 0.5, d + 6000.0) + plan.workshops_between(d + 0.5, d + 6000.0):
		var sign_d := float(st["start"]) - TrackGenerator.SERVICE_SIGN_DIST
		for m in [sign_d, float(st["start"])]:
			if m > d + 0.5 and m < float(best["dist"]):
				best = {"dist": m, "kind": "service"}
	return best


func _module(out: Array, state: Dictionary, meta: Dictionary) -> void:
	var d: float = state["dist"]
	# Prosta przed łukiem pułapki: kurs do łuku już się nie zmieni, znaczniki
	# za nim też są znane. Łuk się nie mieści (kąt przy tym kursie albo
	# miejsce do następnego znacznika za td) -> pułapka skreślona, zanim
	# powstanie kawałek ze znakiem i tablicami U-3 (przegląd PR #116: "znak
	# bez łuku"), dalej zwykła trasa. Skreślenie zależy tylko od trasy do
	# tego miejsca, a ta od ziarna - ta sama kolejność przy każdym przejeździe;
	# plan sąsiednich pułapek go nie widzi (TrapPlan._raw).
	if traps:
		for tr in traps.traps(d - 1.0, d + TrapPlan.STRAIGHT_BEFORE + 10.0):
			var td := float(tr["d"])
			if (int(tr["trap"]) == 0 or int(tr["trap"]) == 14) and td > d + 0.5 \
					and td - d <= TrapPlan.STRAIGHT_BEFORE + 10.0 \
					and not _trap_fits(tr, float(state.get("yaw", 0.0))):
				traps.drop(int(tr["k"]))
	var mark := _next_mark(d)
	var room: float = float(mark["dist"]) - d
	# Objazd zaczyna się tutaj: prosta przez całą jego długość (rampa stoi
	# na równoległym pasie, jezdnia główna zostaje prosta i płaska).
	for j in plan.jumps_between(d, d + 1.0):
		if absf(float(j["start"]) - d) < 0.5:
			# Na razie wielka skocznia (do 400 km/h, użytkownik 2026-11-09) na
			# jezdni głównej; objazd z równoległym pasem - etap 4 spec.
			meta["detour"] = j
			# Skocznia (rozbieg, rampa, stół) zawsze sucha - także w deszczu
			# (pogoda dzieli tylko odcinki z _seg).
			TrackGenerator._big_jump(out, state, meta.duplicate())
			meta.clear()
			_seg(out, state, float(j["end"]) - float(state["dist"]), 0.0, 0.0, meta)
			return
	# Stacja paliw: znak zjazdu SERVICE_SIGN_DIST przed, potem pas zjazdu
	# jak w wąwozie (StuntTrack._build_service, tankowanie w xr_main).
	# Warsztat w każdym mieście (tier 0: xr_main proponuje próg o jeden
	# wyżej niż obecny), ograniczenie z planu (30 w mieście).
	var svcs := []
	for st in plan.stations_between(d - 1.0, d + TrackGenerator.SERVICE_SIGN_DIST + 1.0):
		svcs.append([st, "station", 70.0])
	for ws in plan.workshops_between(d - 1.0, d + TrackGenerator.SERVICE_SIGN_DIST + 1.0):
		svcs.append([ws, "workshop", -1.0])
	for sv in svcs:
		var st: Dictionary = sv[0]
		if absf(float(st["start"]) - TrackGenerator.SERVICE_SIGN_DIST - d) < 0.5:
			meta["service_ahead"] = sv[1]
		elif absf(float(st["start"]) - d) < 0.5:
			var w_ext := WIDTH + TrackGenerator.SERVICE_EXTRA_W
			var lim: float = sv[2]
			_seg(out, state, 40.0, 0.0, 0.0, meta, w_ext, lim)
			_seg(out, state, TrackGenerator.SERVICE_LEN, 0.0, 0.0, {"service": {"kind": sv[1],
					"len": TrackGenerator.SERVICE_LEN, "road_w": WIDTH, "tier": 0}}, w_ext, lim)
			_seg(out, state, 40.0, 0.0, 0.0, {}, WIDTH, lim)
			return
	var city := plan.city_at(d + 0.5)       # +0,5: dist po próbkowaniu bywa o 1e-9 przed znacznikiem
	if not city.is_empty() and absf(float(city["start"]) - d) < 0.5:
		meta["city_start"] = city
	var prev_city := plan.city_at(d - 1.0)
	if not prev_city.is_empty() and absf(float(prev_city["end"]) - d) < 0.5:
		meta["city_end"] = prev_city
	# Pułapka "łuk po długiej prostej" (0, 14): tutaj łuk, a STRAIGHT_BEFORE
	# przed nim tylko prosta (żadnych losowych łuków). Przed skrótem "mało
	# miejsca" niżej - łuk sam sprawdza, czy się mieści.
	if traps:
		for tr in traps.traps(d - 1.0, d + TrapPlan.STRAIGHT_BEFORE + 10.0):
			var tk := int(tr["trap"])
			if tk != 0 and tk != 14:
				continue
			var td := float(tr["d"])
			if absf(td - d) < 0.5:
				if _trap_curve(out, state, meta, room, tr):
					return
				# Awaryjnie (nie powinno się zdarzyć: _trap_fits na początku
				# prostej liczy to samo); znak mógł już stanąć.
				push_warning("pułapka %d: łuk nie zmieścił się w td" % int(tr["k"]))
				traps.drop(int(tr["k"]))
			elif td > d and td - d <= TrapPlan.STRAIGHT_BEFORE + 10.0:
				_seg(out, state, room, 0.0, 0.0, meta)
				return
	if room < MIN_MODULE * 2.0:
		_seg(out, state, room, 0.0, 0.0, meta)
		return
	var in_city := not city.is_empty()
	var roll := rng.randf()
	# Tunel (3b): "curved" - jeden łuk od wlotu dopasowany do długości rury,
	# inne tunele proste (wcześniej łuk w tunelu wypadał losowo).
	var tz: Dictionary = structures.zone_at(d + 0.5) if structures else {}
	if not tz.is_empty() and int(tz["structure"]) == 1:
		if bool(tz.get("curved", false)) and absf(float(tz["start"]) - d) < 0.5:
			_curve(out, state, meta, room, false, true)
		else:
			_seg(out, state, room, 0.0, 0.0, meta)
		return
	if roll < (0.5 if in_city else 0.45):
		_curve(out, state, meta, room, in_city)
	else:
		var length := rng.randf_range(150.0, 400.0) if in_city else rng.randf_range(300.0, 900.0)
		_seg(out, state, minf(length, room), 0.0, 0.0, meta)


## Łuk: wejście w przechyłkę (EASE), łuk, wyjście (EASE), tak żeby kurs nie
## przekroczył MAX_YAW. Nie mieści się przed znacznikiem -> prosta.
## fit: łuk w całości w `room` (promień dobrany do miejsca; tunel "curved").
func _curve(out: Array, state: Dictionary, meta: Dictionary, room: float, in_city: bool, fit := false) -> void:
	var yaw: float = state.get("yaw", 0.0)
	var dir := -1.0 if rng.randf() < 0.5 else 1.0
	if absf(yaw) > MAX_YAW * 0.4:
		dir = -signf(yaw)              # zakręt w prawo zwiększa yaw (StuntTrack)
	var r := rng.randf_range(R_MIN_CITY, R_MAX_CITY) if in_city else rng.randf_range(R_MIN, R_MAX)
	var ang := deg_to_rad(rng.randf_range(8.0, 30.0) if in_city else rng.randf_range(5.0, 25.0))
	# Nie dalej niż MAX_YAW od kierunku startu.
	ang = minf(ang, MAX_YAW - dir * yaw)
	if fit:
		ang = maxf(ang, deg_to_rad(10.0))
		var avail := room - 2.0 * EASE - 10.0
		r = clampf(avail / ang, R_MIN, R_MAX)
		ang = minf(ang, minf(avail / r, MAX_YAW - dir * yaw))
	var arc := ang * r
	var bank := (BANK_CITY if in_city else BANK) * dir
	var total := arc + 2.0 * EASE
	if ang < deg_to_rad(2.0) or total > room:
		_seg(out, state, minf(rng.randf_range(300.0, 700.0), room), 0.0, 0.0, meta)
		return
	var k := rad_to_deg(1.0 / r) * dir           # stopnie na metr (StuntTrack)
	# Krzywizna stała w odcinku (StuntTrack nie ma klotoid) - połowa
	# krzywizny na wejściu i wyjściu łagodzi skok przyspieszenia bocznego.
	var arc_core := arc - EASE                  # 2 × EASE z połową krzywizny = EASE pełnej
	# Bez "curve_len"/"curve_sign": przy R >= 250 m tablice U-3 co 12 m
	# i znak A-1 byłyby przesadą (StuntTrack stawia je dla wąwozu).
	meta["arc"] = {"r": r, "dir": int(dir)}
	_seg(out, state, EASE, k * 0.5, bank, meta)
	_seg(out, state, arc_core, k, bank, {})
	_seg(out, state, EASE, k * 0.5, 0.0, {})
	_seg(out, state, EASE, 0.0, 0.0, {})


## Czy łuk pułapki 0 / 14 zmieści się w td przy kursie `yaw` (stałym na
## prostej przed nim): kształt i miejsce do następnego znacznika - to samo,
## co sprawdza _trap_curve.
func _trap_fits(tr: Dictionary, yaw: float) -> bool:
	var sh := TrapPlan.curve_shape(tr, yaw)
	if sh.is_empty():
		return false
	var td := float(tr["d"])
	return float(sh["len"]) <= float(_next_mark(td)["dist"]) - td


## Łuk pułapki (TrapPlan 0 / 14): promień r, w drugiej połowie r_end
## (zaciska się, z przejściówką bez skoku krzywizny), kierunek i kąt
## z planu, ograniczenie BEZ zmian (to jest pułapka - ostrzega tylko znak
## i tablice U-3). Kształt: TrapPlan.curve_shape. false = nie mieści się.
func _trap_curve(out: Array, state: Dictionary, meta: Dictionary, room: float, tr: Dictionary) -> bool:
	var sh := TrapPlan.curve_shape(tr, float(state.get("yaw", 0.0)))
	if sh.is_empty() or float(sh["len"]) > room:
		return false
	var dir := float(tr["dir"])
	var k1 := rad_to_deg(1.0 / float(tr["r"])) * dir
	var k2 := rad_to_deg(1.0 / float(tr["r_end"])) * dir
	var l := float(sh["l"])
	var bank := BANK * dir
	meta["arc"] = {"r": float(tr["r_end"]), "dir": int(dir)}
	meta["trap"] = int(tr["trap"])
	_seg(out, state, EASE, k1 * 0.5, bank, meta)
	_seg(out, state, l, k1, bank, {})
	_seg(out, state, float(sh["mid"]), (k1 + k2) * 0.5, bank, {})
	_seg(out, state, l, k2, bank, {})
	_seg(out, state, EASE, k2 * 0.5, 0.0, {})
	return true


## Dokłada odcinek i przesuwa stan przez prawdziwe próbkowanie (jak
## TrackGenerator._push) - stan zgadza się co do milimetra z torem.
func _seg(out: Array, state: Dictionary, length: float, curve: float, bank: float, meta: Dictionary,
		width := WIDTH, limit := -1.0) -> void:
	if length < 0.5:
		return
	var d: float = state["dist"]
	# Pochylenie (etap 3d, zgoda użytkownika do 8%): kawałki <= SLOPE_PIECE m,
	# każdy z pochyleniem trafiającym w wysokość planu na swoim końcu (od
	# rzeczywistej wysokości stanu - błąd się nie kumuluje).
	if structures and structures.slopes and length > SLOPE_PIECE + 0.5:
		var n := int(ceil(length / SLOPE_PIECE))
		var piece := length / float(n)
		for i in range(n):
			_seg(out, state, piece, curve, bank, meta if i == 0 else {}, width, limit)
			meta = {}
		return
	# Zmiana nawierzchni w środku odcinka: dzielimy (krzywizna i przechył są
	# na metr / stałe, więc geometria się nie zmienia).
	if weather:
		for ch in weather.surface_changes(d + 0.5, d + length - 0.5):
			var cut: float = float(ch["d"]) - d
			if cut > 0.5 and cut < length - 0.5:
				_seg(out, state, cut, curve, bank, meta, width, limit)
				_seg(out, state, length - cut, curve, bank, {}, width, limit)
				return
	var surf := weather.surface(d + 0.25) if weather else "dry"
	# Plama (pułapka 12): nawierzchnia "patch_<rodzaj><poziom>" - wygląd
	# z rodzaju, przyczepność z poziomu (granice to znaczniki z _next_mark,
	# więc odcinek leży w całości w plamie albo poza nią).
	if traps:
		var pt := traps.surface_at(d + 0.25)
		if not pt.is_empty():
			surf = "patch_%s%d" % [pt["kind"], maxi(TrapPlan.PATCH_GRIP.find(float(pt["grip"])), 0)]
	# Przekrój (etap 2c-2e): szerokość na końcu odcinka (StuntTrack przechodzi
	# płynnie od poprzedniej), odcinki dzielone w punktach strefy.
	if sections and is_equal_approx(width, WIDTH):
		width = float(sections.lanes_at(d + length - 0.25)["width"])
	var lim := limit if limit > 0.0 else plan.limit_at(d + 0.25)
	if sections and limit <= 0.0:
		lim = minf(lim, sections.limit_at(d + 0.25))
	if structures and limit <= 0.0:
		lim = minf(lim, structures.limit_at(d + 0.25))
	if traps and limit <= 0.0:
		lim = minf(lim, traps.limit_at(d + 0.25))
	var pitch := 0.0
	if structures and structures.slopes:
		# Pochylenie z planu w środku kawałka + łagodna korekta dryfu
		# wysokości. Rozwiązywanie wysokości dokładnie na końcu każdego
		# kawałka (sin p = 2 dh/len - sin p_prev) oscylowało: pochylenia na
		# przemian za duże i za małe - jezdnia falowała co 40 m, boty
		# podskakiwały na 8% i stawały (structure_drive_test -- podjazd).
		# sample_segments przechodzi od poprzedniego pochylenia płynnie, więc
		# przewidywany koniec to średnia z poprzedniego i tego.
		var y_now: float = (state["pos"] as Vector3).y
		var target := HighwayGenerator.ROAD_Y + structures.height_at(d + length)
		var sp_prev := sin(float(state.get("pitch", 0.0)))
		var g := structures.grade_at(d + length * 0.5)
		var sp_plan := g / sqrt(1.0 + g * g)
		var predicted := y_now + length * (sp_prev + sp_plan) * 0.5
		var sp := clampf(sp_plan + 0.3 * (target - predicted) / length, -MAX_SLOPE, MAX_SLOPE)
		pitch = rad_to_deg(asin(sp))
	var seg := {"len": length, "curve": curve, "pitch": pitch, "bank": bank,
			"width": width, "surface": surf, "limit": lim}
	# Tunel (etap 3b): pod dachem sucho i bez deszczu (StuntTrack "roof").
	if structures and int(structures.zone_at(d + 0.25).get("structure", 0)) == 1:
		seg["roof"] = true
		seg["surface"] = "dry"
	# Garb przejazdu kolejowego (pułapka 8): odcinek między znacznikami garbu
	# z próbkami co HUMP_STEP; StuntTrack.sample_segments podnosi próbki
	# (stan końca odcinka bez zmian - garb kończy się na zerze).
	if traps:
		var hp := traps.hump_at(d + length * 0.5)
		if not hp.is_empty():
			seg["hump"] = hp
			seg["step"] = HUMP_STEP
	if not meta.is_empty():
		seg["meta"] = meta.duplicate()
		meta.clear()
	out.append(seg)
	var smp := StuntTrack.sample_segments([seg], state, STEP)
	var e: Dictionary = smp[-1]["end_state"]
	for key in e:
		state[key] = e[key]
