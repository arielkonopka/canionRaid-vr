@tool
extends Node3D
class_name StuntTrack

## Generator toru kaskaderskiego: wstęga zawieszona na słupach.
##
## Tor to wstęga zawieszona w powietrzu na słupach, opisana listą odcinków.
## Nic tu nie jest modelowane ręcznie - cała geometria powstaje z liczb.
##
## Każdy odcinek to słownik z kluczami (wszystkie opcjonalne poza "len"):
##   len    - długość odcinka w metrach
##   curve  - skręt w stopniach na metr, dodatni w prawo (0 = prosta)
##   pitch  - nachylenie w stopniach, dodatnie pod górę
##   bank   - przechyłka w stopniach, dodatnia = prawa krawędź niżej.
##            Na zakręcie w prawo (curve > 0) dawaj bank > 0, w lewo bank < 0 -
##            odwrotna przechyłka wyrzuca auto z toru.
##   width  - szerokość jezdni w metrach
##   gap    - true: dziura w torze, czyli miejsce do przeskoczenia
##   finish - true: początek tego odcinka to linia mety. Za metą zostaw
##            prostą na wyhamowanie (~100 m) - auto zatrzymuje się po mecie.
##            Bez odcinka z "finish" meta jest 100 m przed końcem toru.
##   surface - nawierzchnia: "dry" (domyślnie), "wet", "ice". Patrz SURFACES.
##            Nie przechodzi na następny odcinek - każdy podaje swoją.
##
## pitch, bank i width są płynnie interpolowane od wartości poprzedniego
## odcinka, więc nie trzeba definiować osobnych odcinków przejściowych.
##
## UWAGA: tor jest otwarty, nie zamyka się w pętlę. Domknięcie obwodu
## wymaga dobrania ostatnich odcinków tak, by wrócić do punktu startu -
## to osobny problem, na później.

## Nawierzchnie. "grip" mnoży współczynnik tarcia opony (StuntCar.tire_mu).
## Wartości względem suchego asfaltu, z typowych pomiarów dla opon drogowych:
## mokry asfalt ~0,7 suchego, lód ~0,12 (czarny lód potrafi mniej).
## Kolizja każdej nawierzchni to osobne StaticBody3D z metadaną "grip",
## którą koło odczytuje z obiektu, w który trafiło.
const SURFACES := {
	"dry": {"label": "sucha", "grip": 1.0},
	"wet": {"label": "mokra", "grip": 0.7},
	"ice": {"label": "lód", "grip": 0.12},
	# Rozbieg i stół wielkiej skoczni: jak sucha, ale w biało-czerwone pasy
	# poprzeczne (road.gdshader layout 3) - widoczna z daleka przy 400 km/h
	# (przegląd renderów 2026-11-10: "wygląda jak zwykła droga").
	"kicker": {"label": "skocznia", "grip": 1.0},
	# Plama na jezdni (etap 4, pułapka 12): "patch_<rodzaj><poziom>" - wygląd
	# z rodzaju (frezowana, olej, koleiny, żwir - zapowiedź mówi prawdę),
	# przyczepność z poziomu (TrapPlan.PATCH_GRIP; przegląd PR #116).
	"patch_milled0": {"label": "frezowana", "grip": 0.85}, "patch_milled1": {"label": "frezowana", "grip": 0.75},
	"patch_milled2": {"label": "frezowana", "grip": 0.6}, "patch_milled3": {"label": "frezowana", "grip": 0.5},
	"patch_oil0": {"label": "olej", "grip": 0.85}, "patch_oil1": {"label": "olej", "grip": 0.75},
	"patch_oil2": {"label": "olej", "grip": 0.6}, "patch_oil3": {"label": "olej", "grip": 0.5},
	"patch_ruts0": {"label": "koleiny", "grip": 0.85}, "patch_ruts1": {"label": "koleiny", "grip": 0.75},
	"patch_ruts2": {"label": "koleiny", "grip": 0.6}, "patch_ruts3": {"label": "koleiny", "grip": 0.5},
	"patch_gravel0": {"label": "żwir", "grip": 0.85}, "patch_gravel1": {"label": "żwir", "grip": 0.75},
	"patch_gravel2": {"label": "żwir", "grip": 0.6}, "patch_gravel3": {"label": "żwir", "grip": 0.5},
}
## Wygląd plamy wg rodzaju: [kolor asfaltu, połysk (wetness w road.gdshader)].
const PATCH_LOOK := {"milled": [Color("#4c4842"), 0.0], "oil": [Color("#1e1c1a"), 0.35],
		"ruts": [Color("#2c2a28"), 0.15], "gravel": [Color("#5e5548"), 0.0]}

const DEFAULT_TRACK: Array[Dictionary] = [
	{"len": 60.0, "width": 9.0},
	{"len": 40.0, "curve": 1.2},
	{"len": 25.0, "pitch": 14.0},                          # rampa w górę
	# Przerwa. Oś toru w przerwie schodzi w dół, więc lądowisko leży niżej
	# niż wybicie - inaczej auto uderza nosem w krawędź po drugiej stronie.
	{"len": 18.0, "gap": true, "pitch": -12.0},
	# Lądowisko musi być długie: w powietrzu nie da się hamować, więc
	# zakręt tuż za skokiem jest nie do przejechania.
	{"len": 50.0, "pitch": -8.0},                          # lądowanie na zjeździe
	# Długi łuk w lewo, przechyłka do środka. Mokry - ~70% przyczepności.
	{"len": 55.0, "curve": -1.5, "bank": -18.0, "surface": "wet"},
	{"len": 35.0, "pitch": -18.0},                         # ostry zjazd
	{"len": 45.0, "curve": 2.2, "bank": 26.0, "width": 7.0},  # ciasny, wąski wiraż
	{"len": 30.0, "pitch": 4.0, "bank": 0.0, "width": 9.0},
	# Oblodzony fragment prostej: gaz i hamulec delikatnie, skręt prawie nic nie daje.
	{"len": 25.0, "pitch": 4.0, "surface": "ice"},
	{"len": 15.0, "pitch": 4.0},
	{"len": 20.0, "pitch": 0.0},
	# Meta, za nią prosta na wyhamowanie.
	{"len": 100.0, "finish": true},
]

## Długość linii startu i mety (szachownica na jezdni) wzdłuż toru [m].
const LINE_DEPTH := 1.5

@export_group("Budowanie")
## Przestaw na true, żeby przebudować tor w edytorze.
@export var rebuild: bool = false:
	set(value):
		rebuild = false
		if is_inside_tree():
			build()

## Pusta lista = użyj DEFAULT_TRACK.
@export var segments: Array[Dictionary] = []

@export_group("Parametry")
## Co ile metrów próbkowana jest linia środkowa. Mniej = gładziej, więcej trójkątów.
@export_range(0.25, 5.0, 0.25) var sample_step: float = 1.0
## Grubość płyty jezdni.
@export_range(0.05, 2.0, 0.05) var road_thickness: float = 0.3
## Co ile metrów stawiany jest słup podporowy.
@export_range(4.0, 60.0, 1.0) var pillar_spacing: float = 14.0
@export_range(0.2, 3.0, 0.1) var pillar_size: float = 0.7
## Wysokość punktu startowego nad poziomem zero.
@export var start_height: float = 30.0
@export var generate_collision: bool = true
## Drzewa i głazy wokół toru (Scenery).
@export var scenery: bool = true
## Tryb Autostrada: plan trasy - po _build_highway kawałek dokłada słupki,
## obiekty biomów i zabudowę miast (HighwayScenery), tablice miejscowości.
var hwy_plan: HighwayPlan
var hwy_sections: SectionPlan        # przekroje (etap 2): pachołki, znaki
var hwy_structures: StructurePlan    # budowle (etap 3): mosty, tunele, wiadukty
var hwy_traps: TrapPlan              # pułapki (etap 4): znaki, zapowiedzi
## Wąwóz: tor biegnie dnem między ścianami z łupku (z kolizją), bez filarów.
@export var canyon: bool = false
## Odcinek autostrady (TrackGenerator.is_highway): druga jezdnia, bariery,
## nasyp, wiadukty - _build_highway. Numer odcinka mówi kawałkowi wąwozu,
## czy sąsiad jest autostradą (wtedy ściany "otwierają się" przy styku).
var highway := false
var section_index := 0
## Wysokość ścian wąwozu nad jezdnią [m] (średnia; zmienia się z dystansem).
@export var canyon_height: float = 30.0
## Linie startu i mety (pokazowa trasa). Trasa bez końca je wyłącza.
@export var build_lines: bool = true

@export_group("Materiały")
## Materiał suchej jezdni. Mokra i lód dostają własne, wyprowadzone z niego,
## jeśli nie podano ich jawnie.
@export var road_material: Material
@export var wet_material: Material
@export var ice_material: Material
@export var pillar_material: Material

var _samples: Array[Dictionary] = []
## Dystanse próbek (rosnąco) - wyszukiwanie binarne zamiast przeglądania
## wszystkich próbek (na Queście liniowe szukanie botów "po szynie" zjadało
## ~25% procesora).
var _dists := PackedFloat64Array()


func _ready() -> void:
	if get_child_count() == 0:
		build()
	elif _samples.is_empty():
		# Geometria zapisana w scenie z edytora - próbki trzeba odtworzyć,
		# bo API dla samochodu na nich polega.
		_sample_path()


# --------------------------------------------------------------------------
# Budowa
# --------------------------------------------------------------------------

## Punkty profilu ściany (z 13) objęte kolizją - patrz _build_canyon.
const CANYON_COLLIDE_K := 7
const TERRAIN_STRIP := 60.0   # pas kolizji terenu za nasypem autostrady [m]
## Budowa rozłożona na klatki (odcinki dobudowywane w trakcie jazdy): na
## Queście budowa odcinka w jednym kawałku to ~0,5 s zamrożenia obrazu.
## Próbki i jezdnia z kolizją powstają od razu, reszta (ściany, znaki,
## tunele, zjazdy) w kolejnych klatkach - odcinek powstaje dwa odcinki przed
## autem, więc zdąży.
var slice_build := false
var _built := false


## Przerwa w budowie do następnej klatki. false = kawałek usunięty w trakcie
## budowy (przerwać).
func _slice() -> bool:
	if not slice_build or Engine.is_editor_hint() or not is_inside_tree():
		return true
	await get_tree().process_frame
	return is_inside_tree()


func build() -> void:
	_built = false
	_clear_children()
	_socks.clear()
	_sample_path()
	if _samples.size() < 2:
		push_warning("StuntTrack: za mało próbek, sprawdź definicję toru.")
		return
	# Kawałki dobudowywane w jeździe: próbkowanie, siatka jezdni i kolizja
	# w osobnych klatkach (razem do ~22 ms na PC przy kawałku autostrady
	# ~1,1 km - na Queście szarpnięcie co ~1 km; długi test 2026-11-10).
	if not await _slice():
		return

	# Ściany do kolizji, osobno dla każdej nawierzchni.
	var road_faces := {}
	_road_layout = 1 if hwy_plan else 0
	var mesh := _build_mesh(road_faces)

	var mi := MeshInstance3D.new()
	mi.name = "TrackMesh"
	mi.mesh = mesh
	_adopt(mi)
	if not await _slice():
		return
	_build_road_collision(road_faces)

	# Linie startu i mety; nad metą brama z banerem. Kawałki trasy bez końca
	# mają własne bramy (punkty kontrolne) - wyłączają to przez build_lines.
	if build_lines:
		_build_line("StartLine", START_DISTANCE, false)
		_build_line("FinishLine", finish_distance(), true)
	if not await _slice():
		return
	if canyon:
		_build_canyon()
		if not await _slice():
			return
	if highway:
		_build_highway()
		if not await _slice():
			return
	if hwy_plan:
		var t0 := Time.get_ticks_usec()
		var hrng := RandomNumberGenerator.new()
		hrng.seed = hash([hwy_plan.seed_value, int(float(_samples[0]["dist"]))])
		for n in HighwayScenery.build(_samples, hwy_plan, hrng,
				HighwayScenery.edges_for(float(_samples[0]["width"])), hwy_structures, hwy_traps):
			_adopt(n)
		Perf.add("hwy_scenery", t0)
		if not await _slice():
			return
		_build_section_items()
		if not await _slice():
			return
		_build_structures()
		if not await _slice():
			return
	if scenery and not canyon:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(name) ^ int(float(_samples[0]["dist"]))
		# Bez drzew i głazów nad rzeką pod mostem (etap 3a).
		var sc_samples := _samples
		if hwy_structures:
			sc_samples = []
			for sm in _samples:
				var st := int(hwy_structures.zone_at(float(sm["dist"])).get("structure", 0))
				if st == 6:
					sm = (sm as Dictionary).merged({"drop": hwy_structures.drop_lin(float(sm["dist"]))})
				if st != 2:
					sc_samples.append(sm)
		for node in Scenery.scatter(sc_samples, rng, 16.0,
				HighwayGenerator.ROAD_Y if hwy_structures and hwy_structures.slopes else NAN):
			_adopt(node)
	# Bramy punktów kontrolnych i znaki przed skokami (trasa generowana).
	var n_meta := 0
	for smp in _samples:
		var meta: Dictionary = smp["meta"]
		if not meta.is_empty():
			n_meta += 1
			if n_meta % 6 == 0 and not await _slice():
				return
		if meta.has("city_start"):
			_town_sign(float(smp["dist"]) - 40.0, HighwayPlan.city_name(int(meta["city_start"]["name_seed"])).to_upper())
		if meta.has("city_end"):
			_town_sign(float(smp["dist"]) + 10.0, HighwayPlan.city_name(int(meta["city_end"]["name_seed"])).to_upper(), true)
		if meta.has("checkpoint"):
			# Zielony znak "miejscowości" zamiast bramownicy (prośba użytkownika);
			# tuż przed nim koniec poprzedniego odcinka - przekreślony (E-18a).
			# Bez oznaczeń mety i końca odcinka - trasa bez końca (jak River
			# Raid); tylko tablica nowego odcinka.
			var n: int = meta["checkpoint"]
			_town_sign(float(smp["dist"]) + 12.0, "ODCINEK %d" % n)
		if meta.has("tunnel_len"):
			_build_tunnel(float(smp["dist"]), float(meta["tunnel_len"]), meta.get("twin", {}))
		if meta.has("island"):
			var isl: Dictionary = meta["island"]
			_build_island(float(smp["dist"]) + float(isl["start"]), float(isl["len"]), float(isl["w"]))
			_island_front(float(smp["dist"]) + float(isl["start"]))
		# Skocznie i sztuczki: bez tabliczek z napisami - ograniczenie przed
		# (B-33 z pętli niżej) i koniec ograniczenia za (B-34).
		if meta.has("grade"):
			# A-23 stromy podjazd / A-22 niebezpieczny zjazd, z procentem.
			var g: int = meta["grade"]
			_road_sign(float(smp["dist"]) + 6.0, "climb" if g > 0 else "descent", absi(g), "", 0.0)
		if meta.has("curve_len"):
			# U-3: czerwono-białe tablice kierujące co 12 m po zewnętrznej łuku.
			var n_ch := int(float(meta["curve_len"]) / 12.0)
			for k in range(1, n_ch):
				_chevron(float(smp["dist"]) + k * 12.0, int(meta["curve_sign"]))
		if meta.has("curve_sign"):
			# A-1 / A-2 niebezpieczny zakręt - 45 m przed łukiem (jeśli się mieści).
			var cd := float(smp["dist"]) - 45.0
			if cd > float(_samples[0]["dist"]) + 2.0:
				_road_sign(cd, "curve_r" if meta["curve_sign"] > 0 else "curve_l")
		if meta.has("service_ahead"):
			# Znak zjazdu (stacja / warsztat) >= 800 m przed zjazdem.
			_road_sign(float(smp["dist"]) + 20.0, "fuel" if meta["service_ahead"] == "station" else "repair")
		if meta.has("service"):
			_build_service(float(smp["dist"]), meta["service"])
		# Znak drogowy z generatora (autostrada / koniec) - "sign" to już
		# napis z prędkością przed skocznią (inne znaczenie).
		if meta.has("road_sign"):
			_road_sign(float(smp["dist"]) + 8.0, meta["road_sign"], 0, str(meta.get("road_plate", "")))
		if meta.get("overpass", false):
			_build_overpass(float(smp["dist"]) + 50.0)
	# Ograniczenia prędkości: B-33 przy każdym nowym ograniczeniu, B-34
	# "koniec ograniczenia" przy powrocie na otwartą drogę (zamiast "100").
	# A-15 śliska jezdnia przed mokrym fragmentem i lodem. Plama pułapki 12
	# ("patch0-3") ma własny znak A-15 z TrapPlan.items w odległości wg
	# poziomu (drabina zapowiedzi) - drugi znak 30 m przed nią zdradzałby
	# plamę także na poziomie 3, więc plama liczy się tu jak sucha jezdnia.
	var prev_slick := false
	for smp in _samples:
		var sf: String = smp["surface"]
		var slick := sf != "dry" and sf != "kicker" and not sf.begins_with("patch")
		if slick and not prev_slick:
			_road_sign(maxf(float(smp["dist"]) - 30.0, float(_samples[0]["dist"]) + 1.0), "slippery")
		prev_slick = slick
	# Kontynuacja: ograniczenie z końca poprzedniego kawałka (bez zbędnego
	# znaku na każdym łączeniu odcinków).
	var prev_lim: float = start_state.get("limit", -1.0)
	for smp in _samples:
		var lim: float = smp.get("limit", -1.0)
		if lim > 0.0 and not is_equal_approx(lim, prev_lim):
			var open_road := is_equal_approx(lim, TrackGenerator.LIMIT_OPEN)
			if open_road and prev_lim > 0.0 and prev_lim < lim:
				_road_sign(float(smp["dist"]) + 1.0, "limit_end", int(prev_lim))
			elif not open_road or prev_lim < 0.0:
				_road_sign(float(smp["dist"]) + 1.0, "limit", int(lim))
		prev_lim = lim

	_built = true


## Kolizja jezdni (osobne ciało na każdą nawierzchnię) - od razu z siatką,
## przed jakąkolwiek przerwą w budowie.
func _build_road_collision(road_faces: Dictionary) -> void:
	if not generate_collision:
		return
	for surf in road_faces:
		var faces: PackedVector3Array = road_faces[surf]
		if faces.is_empty():
			continue
		var body := StaticBody3D.new()
		# Nazwa "TrackBody" dla suchej zostaje dla zgodności z testami.
		body.name = "TrackBody" if surf == "dry" or surf == "kicker" else "TrackBody_" + surf
		body.set_meta("surface", surf)
		body.set_meta("grip", SURFACES[surf]["grip"])
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(faces)
		var cs := CollisionShape3D.new()
		cs.name = "TrackShape"
		cs.shape = shape
		_adopt(body)
		body.add_child(cs)
		cs.owner = body.owner


## Stan na początku toru. Domyślnie: początek świata, kierunek -Z.
## EndlessTrack ustawia go tak, żeby kolejne kawałki toru łączyły się
## bez szwu (pozycja, kierunek, nachylenie, przechyłka, szerokość, dystans).
var start_state: Dictionary = {}


## Całkuje opis odcinków wzdłuż toru i zapisuje próbki linii środkowej
## razem z lokalnym układem współrzędnych w każdym punkcie.
func _sample_path() -> void:
	var track: Array = segments if segments.size() > 0 else DEFAULT_TRACK
	var st := start_state.duplicate()
	if not st.has("pos"):
		st["pos"] = Vector3(0.0, start_height, 0.0)
	_samples = sample_segments(track, st, sample_step)
	_dists.resize(_samples.size())
	for i in range(_samples.size()):
		_dists[i] = float(_samples[i]["dist"])


## Liczy próbki dla listy odcinków od stanu początkowego `start`
## ({pos, yaw, pitch, bank, width, dist} - brakujące klucze = zero / 9 m).
## Statyczna: generator tras używa jej do sprawdzania geometrii skoków
## przed zbudowaniem toru.
##
## Kierunek liczony jest z kątów yaw i pitch, a nie z ramy Freneta.
## Rama Freneta degeneruje się na prostych odcinkach (normalna krzywej
## jest wtedy nieokreślona) i tor zaczyna się obracać wokół własnej osi.
##
## Każda próbka ma też "yaw", "pitch", "bank" (rad) - stan, od którego
## można kontynuować tor - i "meta" pierwszej próbki odcinka (klucz "meta"
## odcinka, np. informacja o skoku).
static func sample_segments(track: Array, start: Dictionary, step: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if track.is_empty():
		return out
	var pos: Vector3 = start.get("pos", Vector3.ZERO)
	var yaw: float = start.get("yaw", 0.0)
	var prev_pitch: float = start.get("pitch", 0.0)
	var prev_bank: float = start.get("bank", 0.0)
	var prev_width: float = start.get("width", track[0].get("width", 9.0))
	var dist: float = start.get("dist", 0.0)
	# Ograniczenie prędkości [km/h] - obowiązuje do następnej zmiany.
	var limit: float = start.get("limit", 100.0)

	for seg in track:
		var seg_len: float = seg.get("len", 20.0)
		var curve: float = deg_to_rad(seg.get("curve", 0.0))   # radiany na metr
		var pitch: float = deg_to_rad(seg.get("pitch", 0.0))
		var bank: float = deg_to_rad(seg.get("bank", 0.0))
		var width: float = seg.get("width", prev_width)
		var gap: bool = seg.get("gap", false)
		var surface: String = seg.get("surface", "dry")
		limit = seg.get("limit", limit)
		if not SURFACES.has(surface):
			push_warning("StuntTrack: nieznana nawierzchnia '%s', przyjmuję suchą." % surface)
			surface = "dry"

		# Garb (przejazd kolejowy, pułapka 8): gęstsze próbki ("step")
		# i wysokość garbu dodana do próbek - stan dalej bez zmian.
		var hump: Dictionary = seg.get("hump", {})
		var steps := maxi(1, int(ceil(seg_len / float(seg.get("step", step)))))
		var ds := seg_len / float(steps)

		for i in range(steps):
			var t := smoothstep(0.0, 1.0, float(i) / float(steps))
			var p := lerpf(prev_pitch, pitch, t)
			var b := lerpf(prev_bank, bank, t)
			var w := lerpf(prev_width, width, t)

			# Kierunek jazdy z yaw i pitch. Przy yaw = 0 jedziemy w -Z.
			var fwd := Vector3(sin(yaw) * cos(p), sin(p), -cos(yaw) * cos(p)).normalized()
			# Poziome "w prawo", potem obie osie przechylane o bank wokół kierunku jazdy.
			var right := fwd.cross(Vector3.UP).normalized()
			var up := right.cross(fwd).normalized()
			right = right.rotated(fwd, b)
			up = up.rotated(fwd, b)

			out.append({
				"pos": pos if hump.is_empty() else pos + Vector3.UP * TrapPlan.hump_y(hump, dist),
				"fwd": fwd,
				"right": right,
				"up": up,
				"width": w,
				"gap": gap,
				"finish": seg.get("finish", false) and i == 0,
				"surface": surface,
				"rain": int(seg.get("rain", 0)),
				"roof": bool(seg.get("roof", false)),
				"roof_twin": bool(seg.get("roof_twin", false)),     # dwie rury (wąwóz)
				"dist": dist,
				"yaw": yaw, "pitch": p, "bank": b,
				"meta": seg.get("meta", {}) if i == 0 else {},
				"limit": limit,
			})

			pos += fwd * ds
			yaw += curve * ds
			dist += ds

		prev_pitch = pitch
		prev_bank = bank
		prev_width = width

	# Próbka końcowa dokładnie w punkcie styku z następnym kawałkiem - bez
	# niej jezdnia i ściany kończyły się ~1 krok wcześniej i na łączeniach
	# odcinków zostawały prześwity.
	if not out.is_empty():
		var last: Dictionary = out[-1]
		var fwd_e := Vector3(sin(yaw) * cos(prev_pitch), sin(prev_pitch), -cos(yaw) * cos(prev_pitch)).normalized()
		var right_e := fwd_e.cross(Vector3.UP).normalized()
		var up_e := right_e.cross(fwd_e).normalized()
		out.append({
			"pos": pos, "fwd": fwd_e,
			"right": right_e.rotated(fwd_e, prev_bank), "up": up_e.rotated(fwd_e, prev_bank),
			"width": prev_width, "gap": last["gap"], "finish": false,
			"surface": last["surface"], "rain": last["rain"], "roof": last["roof"],
			"roof_twin": last.get("roof_twin", false), "dist": dist,
			"yaw": yaw, "pitch": prev_pitch, "bank": prev_bank, "meta": {}, "limit": limit,
		})
	# Stan końcowy jako ostatnia, "wirtualna" informacja - do łączenia kawałków.
	if not out.is_empty():
		out[-1]["end_state"] = {"pos": pos, "yaw": yaw, "pitch": prev_pitch, "limit": limit,
				"bank": prev_bank, "width": prev_width, "dist": dist}
	return out


## Stan na końcu toru - początek następnego kawałka (EndlessTrack).
func end_state() -> Dictionary:
	if _samples.is_empty():
		return {}
	var e: Dictionary = _samples[-1]["end_state"].duplicate()
	# Pozycja w układzie świata (tor może nie stać w zerze).
	e["pos"] = to_global(e["pos"]) if is_inside_tree() else e["pos"]
	return e


func _build_mesh(road_faces: Dictionary) -> ArrayMesh:
	# Wierzch jezdni: jedna powierzchnia na nawierzchnię (shader asfaltu
	# z parametrami mokrej / lodu). Boki i spód płyty: beton.
	var tools := {}
	for surf in SURFACES:
		var t := SurfaceTool.new()
		t.begin(Mesh.PRIMITIVE_TRIANGLES)
		tools[surf] = t
		road_faces[surf] = PackedVector3Array()
	var deck := SurfaceTool.new()
	deck.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any_deck := false

	# --- jezdnia ---
	for i in range(_samples.size() - 1):
		var a: Dictionary = _samples[i]
		var b: Dictionary = _samples[i + 1]
		if a["gap"] or b["gap"]:
			continue
		var surf: String = a["surface"]
		var st: SurfaceTool = tools[surf]

		var aw := float(a["width"])
		var bw := float(b["width"])
		var a_half: Vector3 = a["right"] * (aw * 0.5)
		var b_half: Vector3 = b["right"] * (bw * 0.5)
		var a_down: Vector3 = -a["up"] * road_thickness
		var b_down: Vector3 = -b["up"] * road_thickness

		var al: Vector3 = a["pos"] - a_half
		var ar: Vector3 = a["pos"] + a_half
		var bl: Vector3 = b["pos"] - b_half
		var br: Vector3 = b["pos"] + b_half
		var ad := float(a["dist"])
		var bd := float(b["dist"])

		# góra (po niej się jeździ) - UV dla shadera: poprzecznie [m], wzdłuż [m],
		# UV2.x = szerokość (linie pasów zależą od niej).
		var ca := hwy_sections.road_color(ad) if (_road_layout == 1 and hwy_sections) else Color(0, 0, 0)
		var cb := hwy_sections.road_color(bd) if (_road_layout == 1 and hwy_sections) else Color(0, 0, 0)
		# UV2.y: pod dachem (tunel) - przyciemnienie i lampy w road.gdshader
		# (nigdzie nie ustawiane do 2026-11-14 - także w wąwozie; przegląd
		# PR #104). Dwie nitki wąwozu ("roof_twin"): ujemne - shader stawia
		# lampy nad osiami obu rur, nie nad osią całej drogi (wyspą).
		var ea := (-1.0 if a.get("roof_twin", false) else 1.0) if a.get("roof", false) else 0.0
		var eb := (-1.0 if b.get("roof_twin", false) else 1.0) if b.get("roof", false) else 0.0
		_quad_uv(st, [al, bl, br, ar],
				[Vector2(-aw * 0.5, ad), Vector2(-bw * 0.5, bd), Vector2(bw * 0.5, bd), Vector2(aw * 0.5, ad)],
				[aw, bw, bw, aw], [ca, cb, cb, ca], [ea, eb, eb, ea])
		road_faces[surf].append_array(_quad_faces(al, bl, br, ar))
		# spód i krawędzie boczne - beton (widać je przy spadaniu z toru)
		_quad(deck, al + a_down, ar + a_down, br + b_down, bl + b_down)
		_quad(deck, al, al + a_down, bl + b_down, bl)
		_quad(deck, ar, br, br + b_down, ar + a_down)
		any_deck = true

	var mesh := ArrayMesh.new()
	for surf in SURFACES:
		if road_faces[surf].is_empty():
			continue
		var st: SurfaceTool = tools[surf]
		st.generate_normals()
		st.set_material(_surface_material(surf))
		st.commit(mesh)
	if any_deck:
		deck.generate_normals()
		deck.set_material(_concrete_material())
		deck.commit(mesh)

	# --- filary jak w wiadukcie: stopa, słup, poprzecznica pod płytą ---
	# (w wąwozie jezdnia leży na dnie - bez filarów)
	if canyon:
		return mesh
	var ps := SurfaceTool.new()
	ps.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any_pillar := false
	var next_pillar := 0.0
	for smp in _samples:
		if smp["gap"]:
			continue
		if float(smp["dist"]) < next_pillar:
			continue
		next_pillar = float(smp["dist"]) + pillar_spacing
		var pos: Vector3 = smp["pos"]
		var up: Vector3 = smp["up"]
		var right: Vector3 = smp["right"]
		var hw := float(smp["width"]) * 0.5
		# Poprzecznica pozioma, pod najniższym punktem płyty (przechyłka!).
		var y_l: float = (pos - right * hw * 0.75 - up * road_thickness).y
		var y_r: float = (pos + right * hw * 0.75 - up * road_thickness).y
		var cap_top := minf(y_l, y_r) - 0.02
		if cap_top <= 2.0:
			continue
		var fwd_h: Vector3 = smp["fwd"] * Vector3(1, 0, 1)
		if fwd_h.length() < 0.1:
			continue
		fwd_h = fwd_h.normalized()
		var right_h := fwd_h.cross(Vector3.UP).normalized()
		var base := Vector3(pos.x, 0.0, pos.z)
		var cap_h := 0.7
		obox(ps, Vector3(pos.x, cap_top - cap_h * 0.5, pos.z), right_h, fwd_h,
				Vector3(hw * 1.55, cap_h, 1.3))
		# Słup jak w prawdziwym wiadukcie: ~2,4 x 1,6 m, u góry węższy
		# (dwa człony), na stopie fundamentowej.
		var col_h := cap_top - cap_h - 0.6
		var low_h := col_h * 0.55
		obox(ps, base + Vector3.UP * (0.6 + low_h * 0.5), right_h, fwd_h,
				Vector3(2.4, low_h, 1.7))
		obox(ps, base + Vector3.UP * (0.6 + low_h + (col_h - low_h) * 0.5), right_h, fwd_h,
				Vector3(2.0, col_h - low_h, 1.4))
		obox(ps, base + Vector3.UP * 0.3, right_h, fwd_h, Vector3(4.2, 0.6, 3.2))
		any_pillar = true
	if any_pillar:
		ps.generate_normals()
		ps.set_material(pillar_material if pillar_material is ShaderMaterial else _concrete_material())
		ps.commit(mesh)
	return mesh


## Prostopadłościan o dowolnej orientacji poziomej: oś X = right, Z = fwd,
## Y w górę. size = pełne wymiary. Jedyna implementacja pudła z 6 ścian
## (StuntTrack._box, HighwayScenery._box - przegląd chmury D4).
static func obox(st: SurfaceTool, c: Vector3, right: Vector3, fwd: Vector3, size: Vector3) -> void:
	var x := right * size.x * 0.5
	var y := Vector3.UP * size.y * 0.5
	var z := fwd * size.z * 0.5
	var v := [
		c - x - y - z, c + x - y - z, c + x - y + z, c - x - y + z,
		c - x + y - z, c + x + y - z, c + x + y + z, c - x + y + z,
	]
	# Kolejność jak w _box (tam: -z = fwd ujemny). Tu oś Z = fwd, więc
	# orientacja ścian jest taka sama jak dla prostopadłościanu z osiami świata.
	_quad(st, v[4], v[5], v[6], v[7])
	_quad(st, v[3], v[2], v[1], v[0])
	_quad(st, v[0], v[1], v[5], v[4])
	_quad(st, v[1], v[2], v[6], v[5])
	_quad(st, v[2], v[3], v[7], v[6])
	_quad(st, v[3], v[0], v[4], v[7])


func _quad_uv(st: SurfaceTool, p: Array, uv: Array, w: Array, cols := [], encs := []) -> void:
	for idx in [0, 1, 2, 0, 2, 3]:
		st.set_uv(uv[idx])
		st.set_uv2(Vector2(w[idx], encs[idx] if not encs.is_empty() else 0.0))
		# COLOR: przekrój dla road.gdshader (SectionPlan.road_color: r roboty,
		# g zwykła droga 1+1 / 2+1, b granica kierunków).
		st.set_color(cols[idx] if not cols.is_empty() else Color(0, 0, 0))
		st.add_vertex(p[idx])


## Materiały wspólne dla wszystkich torów (i kawałków trasy bez końca) -
## jeden zestaw shaderów, a nie kopia na każdy kawałek.
static var _shared_mats := {}


## Materiał wierzchu jezdni: shader asfaltu (linie, krawężniki, ziarno),
## mokra i lód jako parametry. Jawnie podane wet_material / ice_material
## mają pierwszeństwo.
## Układ pasów w road.gdshader dla budowanej właśnie siatki jezdni:
## 0 wąwóz, 1 autostrada (nasza jezdnia), 2 autostrada z naprzeciwka.
var _road_layout := 0


func _surface_material(surf: String) -> Material:
	if surf == "wet" and wet_material and _road_layout == 0:
		return wet_material
	if surf == "ice" and ice_material and _road_layout == 0:
		return ice_material
	var key := "road_%s_%d" % [surf, _road_layout]
	if not _shared_mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/road.gdshader")
		m.set_shader_parameter("layout", 3 if surf == "kicker" else _road_layout)
		m.set_shader_parameter("wetness", 1.0 if surf == "wet" else 0.0)
		m.set_shader_parameter("ice", 1.0 if surf == "ice" else 0.0)
		# Kolory ustalone z użytkownikiem: sucha #404040, mokra #101010,
		# oblodzona #304070.
		var colors := {"dry": Color("#404040"), "wet": Color("#101010"), "ice": Color("#304070"),
				"kicker": Color("#404040")}
		if surf.begins_with("patch_"):
			var look: Array = PATCH_LOOK[surf.substr(6, surf.length() - 7)]
			m.set_shader_parameter("asphalt", look[0])
			m.set_shader_parameter("wetness", look[1])     # olej / woda w koleinach: połysk
		else:
			m.set_shader_parameter("asphalt", colors[surf])
		_shared_mats[key] = m
	return _shared_mats[key]


func _concrete_material() -> Material:
	if not _shared_mats.has("concrete"):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/concrete.gdshader")
		_shared_mats["concrete"] = m
	return _shared_mats["concrete"]


## Jednolity kolor, jeden materiał na klucz dla wszystkich kawałków
## (przegląd chmury A7: tablice, słupki, warsztaty dostawały nowy
## materiał na każdy obiekt). Domyślna szorstkość jak StandardMaterial3D.
func _flat_mat(key: String, color: Color, rough := 1.0) -> Material:
	if not _shared_mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = rough
		_shared_mats[key] = m
	return _shared_mats[key]


# --------------------------------------------------------------------------
# Pomocnicze
# --------------------------------------------------------------------------

func _cfg(d: Dictionary, key: String, fallback: Variant) -> Variant:
	return d[key] if d.has(key) else fallback


## Czworokąt podany ZGODNIE z ruchem wskazówek zegara, patrząc z przodu.
## Tak Godot definiuje przednią ścianę - zarówno przy renderowaniu
## (tylne ściany są odrzucane), jak i w kolizji ConcavePolygonShape3D
## (tylne ściany są dla fizyki przezroczyste).
static func _quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3) -> void:
	st.add_vertex(p0); st.add_vertex(p1); st.add_vertex(p2)
	st.add_vertex(p0); st.add_vertex(p2); st.add_vertex(p3)


func _quad_faces(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3) -> PackedVector3Array:
	return PackedVector3Array([p0, p1, p2, p0, p2, p3])


func _box(st: SurfaceTool, center: Vector3, size: Vector3) -> void:
	obox(st, center, Vector3.RIGHT, Vector3.BACK, size)


func _clear_children() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()


func _adopt(node: Node) -> void:
	add_child(node)
	if Engine.is_editor_hint():
		var o := owner if owner else self
		node.owner = o


# --------------------------------------------------------------------------
# API dla samochodu (przyda się w etapie 3)
# --------------------------------------------------------------------------

## Odległość startu od początku toru - tu stawiane jest auto.
const START_DISTANCE := 8.0


## Odległość linii mety od początku toru.
func finish_distance() -> float:
	for s in _samples:
		if s["finish"]:
			return float(s["dist"])
	return maxf(total_length() - 100.0, 0.0)


## Szachownica w poprzek jezdni (2 rzędy) i - dla mety - brama z banerem.
func _build_line(node_name: String, dist: float, gate: bool, text := "META") -> void:
	var root := _node_at(node_name, dist)
	var s := _sample_near(dist)
	var width: float = s["width"]
	var white := _flat_mat("line_white", Color(0.95, 0.95, 0.95))
	var black := _flat_mat("line_black", Color(0.05, 0.05, 0.05))
	var n := 12
	var sq := width / n
	for row in range(2):
		for col in range(n):
			var b := BoxMesh.new()
			b.size = Vector3(sq, 0.02, LINE_DEPTH * 0.5)
			b.material = white if (row + col) % 2 == 0 else black
			var m := MeshInstance3D.new()
			m.mesh = b
			# Układ linii: X w prawo, Y w górę, -Z do przodu. Lekko nad jezdnią.
			m.position = Vector3(-width * 0.5 + sq * (col + 0.5), 0.012, (row - 0.5) * LINE_DEPTH * 0.5)
			root.add_child(m)
	if not gate:
		return
	var post_mat := _flat_mat("gate_post", Color(0.85, 0.15, 0.1))
	for side in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		var pb := BoxMesh.new()
		pb.size = Vector3(0.3, 5.5, 0.3)
		pb.material = post_mat
		post.mesh = pb
		post.position = Vector3(side * (width * 0.5 + 0.4), 2.75, 0.0)
		root.add_child(post)
	# Baner w szachownicę nad jezdnią, 4,5 m nad nią - auto przejeżdża pod spodem.
	var bn := 16
	var bw := (width + 0.8) / bn
	for row in range(2):
		for col in range(bn):
			var b := BoxMesh.new()
			b.size = Vector3(bw, 0.35, 0.08)
			b.material = white if (row + col) % 2 == 0 else black
			var m := MeshInstance3D.new()
			m.mesh = b
			m.position = Vector3(-(width + 0.8) * 0.5 + bw * (col + 0.5), 4.6 + row * 0.35, 0.0)
			root.add_child(m)
	var label := Label3D.new()
	label.text = text
	label.font_size = 160
	label.pixel_size = 0.01
	label.position = Vector3(0.0, 5.75, 0.05)
	label.modulate = Color(1.0, 0.85, 0.2)
	label.outline_size = 20
	root.add_child(label)


## Ściany wąwozu z łupku. Profil po każdej stronie, od krawędzi jezdni:
## pobocze ze żwiru 1,8 m, pięć stopni (pionowa ściana z lekkim
## odchyleniem na zewnątrz + półka - łupek łupie się na płaskie płyty),
## płaskowyż na górze. Wysokość i półki zmieniają się płynnie z dystansem
## (gładka funkcja dystansu, więc sąsiednie próbki się zgadzają).
## Ściany pionowe względem świata, także przy przechylonej jezdni.
## Kolizja: StaticBody3D z metadanymi nawierzchni "rock" (grip 0,55) -
## uderzenie w ścianę to uszkodzenia auta.
func _build_canyon() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	var no_faces := PackedVector3Array()
	# Przekrój co 3 próbki (6 m; było co 4 m) - ściany są gładkie, a budowa
	# ścian to ~60% czasu budowy odcinka (na Queście ~0,5 s szarpnięcia).
	var step := 3
	var prev := {}
	var idxs := range(0, _samples.size(), step)
	if idxs[-1] != _samples.size() - 1:
		idxs.append(_samples.size() - 1)       # do samego styku z następnym kawałkiem
	for i in idxs:
		var smp: Dictionary = _samples[i]
		var prof := {}
		for side in [-1, 1]:
			prof[side] = _canyon_profile(smp, side)
		if not prev.is_empty():
			for side in [-1, 1]:
				var a: Array = prev[side]
				var b: Array = prof[side]
				for k in range(a.size() - 1):
					# Ściana ma patrzeć do środka wąwozu (i w górę na półkach).
					var inward: Vector3 = (smp["right"] * Vector3(1, 0, 1)).normalized() * -side
					# Kolizja tylko dolnej części ściany (do ~3. półki, ~18 m nad
					# jezdnią) - wyżej auto nie doleci, a siatka kolizji całych
					# ścian z płaskowyżem była droga w budowie.
					var f_out := faces if k < CANYON_COLLIDE_K else no_faces
					_quad_facing(st, f_out, a[k], b[k], b[k + 1], a[k + 1], inward + Vector3.UP * 0.3)
					if k >= CANYON_COLLIDE_K:
						no_faces.clear()
		prev = prof
	# Początek trasy: wąwóz zamknięty skalną ścianą za linią startu - inaczej
	# za startem była otwarta przestrzeń i dało się wyjechać na trawę.
	if float(_samples[0]["dist"]) < 0.5:
		var s0: Dictionary = _samples[0]
		var c0: Vector3 = s0["pos"] - (s0["fwd"] as Vector3) * 2.0
		var r0: Vector3 = ((s0["right"] as Vector3) * Vector3(1, 0, 1)).normalized()
		var fwd0: Vector3 = (s0["fwd"] as Vector3) * Vector3(1, 0, 1)
		var w0 := float(s0["width"]) * 0.5 + 40.0
		_quad_facing(st, faces, c0 - r0 * w0 + Vector3.DOWN * 2.0, c0 + r0 * w0 + Vector3.DOWN * 2.0,
				c0 + r0 * w0 + Vector3.UP * 45.0, c0 - r0 * w0 + Vector3.UP * 45.0, fwd0)
	st.generate_normals()
	st.set_material(_rock_material("cavern"))
	_build_sea()
	var mi := MeshInstance3D.new()
	mi.name = "CanyonWalls"
	mi.mesh = st.commit()
	_adopt(mi)
	if generate_collision and not faces.is_empty():
		var body := StaticBody3D.new()
		body.name = "CanyonBody"
		body.set_meta("surface", "rock")
		body.set_meta("grip", 0.55)
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(faces)
		var cs := CollisionShape3D.new()
		cs.shape = shape
		_adopt(body)
		body.add_child(cs)
		cs.owner = body.owner


## Widok na morze (prośba użytkownika): mniej więcej raz na SEA_EVERY m
## jedna ściana na ~SEA_LEN m obniża się do skalnego progu, za nim stok do
## morza po horyzont. Położenie i strona z dystansu (hash numeru okna), więc
## kawałki toru zgadzają się na styku bez wymiany danych. W tunelu nie ma
## (tunel ma własną górę).
const SEA_EVERY := 5000.0
const SEA_LEN := 100.0
const SEA_RAMP := 40.0
const SEA_Y := 0.3                     # poziom morza (ziemia z trawą: 0)
const PARAPET_H := 0.5                 # niski próg: widok na morze; przeskoczenie = upadek, strata auta


static func _hash1(k: float, salt: float) -> float:
	return fposmod(sin(k * 127.1 + salt * 311.7) * 43758.5453, 1.0)


## Obniżenie ściany po stronie `side` (-1 lewa, 1 prawa) na dystansie d: 0..1.
static func sea_factor(d: float, side: int) -> float:
	var k := floorf(d / SEA_EVERY)
	var ws := k * SEA_EVERY + 1000.0 + _hash1(k, 1.0) * (SEA_EVERY - 1400.0 - SEA_LEN)
	var sea_side := 1 if _hash1(k, 2.0) > 0.5 else -1
	if sea_side != side:
		return 0.0
	var a := clampf((d - (ws - SEA_RAMP)) / SEA_RAMP, 0.0, 1.0)
	var b := clampf(((ws + SEA_LEN + SEA_RAMP) - d) / SEA_RAMP, 0.0, 1.0)
	var t := minf(a, b)
	return t * t * (3.0 - 2.0 * t)


## Morze za obniżoną ścianą: jedna wielka płaszczyzna na poziomie SEA_Y,
## wysunięta w stronę morza (przykrywa trawę po tej stronie; pod torem jej
## nie widać, bo zasłaniają ją ściany). Tylko w kawałku, który ma okno.
func _build_sea() -> void:
	for side in [-1, 1]:
		var best := {}
		var best_t := 0.5
		for smp in _samples:
			var t := sea_factor(float(smp["dist"]), side)
			if t > best_t and not smp.get("roof", false):
				best_t = t
				best = smp
		if best.is_empty():
			continue
		var out: Vector3 = ((best["right"] as Vector3) * Vector3(1, 0, 1)).normalized() * side
		var size := 9000.0
		var pm := PlaneMesh.new()
		pm.size = Vector2(size, size)
		pm.subdivide_width = 0
		pm.subdivide_depth = 0
		pm.material = _ocean_material()
		var mi := MeshInstance3D.new()
		mi.name = "Sea"
		mi.mesh = pm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var c: Vector3 = best["pos"] + out * (float(best["width"]) * 0.5 + 25.0 + size * 0.5)
		mi.position = Vector3(c.x, SEA_Y, c.z)
		mi.basis = Basis(Vector3.UP, atan2(out.x, out.z))
		_adopt(mi)


func _ocean_material() -> Material:
	if not _shared_mats.has("ocean"):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/ocean.gdshader")
		_shared_mats["ocean"] = m
	return _shared_mats["ocean"]


## Punkty profilu ściany wąwozu dla próbki (układ toru).
func _canyon_profile(smp: Dictionary, side: int) -> Array:
	var d := float(smp["dist"])
	var hw := float(smp["width"]) * 0.5
	var right: Vector3 = smp["right"]
	var edge: Vector3 = smp["pos"] + right * hw * side
	var out := (right * Vector3(1, 0, 1)).normalized() * side
	# Gładkie "szumy" z dystansu - różne dla stron.
	var ph := 0.0 if side < 0 else 17.0
	var hscale := 1.0 + 0.25 * sin(d * 0.006 + ph) + 0.12 * sin(d * 0.023 + ph * 2.0)
	var total_h := canyon_height * hscale
	var sea := 0.0 if smp.get("roof", false) else sea_factor(d, side)
	# Wąwóz otwiera się przy styku z autostradą: ściany schodzą do niskiego
	# progu, płaskowyż do terenu (zamiast ucięcia ściany na styku kawałków).
	var openf := _open_factor(d)
	total_h = lerpf(total_h, PARAPET_H, maxf(sea, openf))
	var pts := [edge - Vector3.UP * 0.02]
	var x := 1.8
	var y := 0.1
	pts.append(edge + out * x + Vector3.UP * y)
	for k in range(5):
		var sh := total_h / 5.0 * (0.8 + 0.4 * (0.5 + 0.5 * sin(d * 0.011 + k * 1.7 + ph)))
		x += 0.12 * sh
		y += sh
		pts.append(edge + out * x + Vector3.UP * y)
		x += 0.6 + 1.0 * (0.5 + 0.5 * sin(d * 0.017 + k * 2.3 + ph))
		y += 0.05
		pts.append(edge + out * x + Vector3.UP * y)
	# Płaskowyż - daleko, żeby z dna nie było widać jego końca. Nad morzem
	# zamiast niego stok od progu w dół, pod lustro wody.
	var plateau := edge + out * (x + 300.0) + Vector3.UP * y
	if sea > 0.0 or openf > 0.0:
		var to_y := SEA_Y - 3.0 if sea >= openf else -0.5
		var drop := edge + out * (x + 4.0 + 1.2 * maxf(edge.y + y - to_y, 0.0)) \
				+ Vector3.UP * (to_y - edge.y)
		plateau = plateau.lerp(drop, maxf(sea, openf))
	pts.append(plateau)
	return pts


## 0..1 - jak bardzo wąwóz jest "otwarty" na dystansie d (styk z odcinkiem
## autostrady przed albo za tym kawałkiem; przejście na 150 m).
func _open_factor(d: float) -> float:
	if section_index <= 0 or _dists.is_empty():
		return 0.0
	var f := 0.0
	if TrackGenerator.is_highway(section_index - 1):
		f = maxf(f, 1.0 - smoothstep(0.0, 150.0, d - _dists[0]))
	if TrackGenerator.is_highway(section_index + 1):
		f = maxf(f, 1.0 - smoothstep(0.0, 150.0, _dists[_dists.size() - 1] - d))
	return f


## Czworokąt nawinięty tak, żeby jego przód patrzył w stronę `facing`
## (front w Godocie: zgodnie z ruchem wskazówek zegara). Dokłada też ściany
## do listy kolizji w tej samej kolejności.
func _quad_facing(st: SurfaceTool, faces: PackedVector3Array, p0: Vector3, p1: Vector3,
		p2: Vector3, p3: Vector3, facing: Vector3) -> void:
	var n := (p2 - p0).cross(p1 - p0)
	if n.dot(facing) < 0.0:
		var t := p1
		p1 = p3
		p3 = t
	_quad(st, p0, p1, p2, p3)
	faces.append_array(_quad_faces(p0, p1, p2, p3))


## Skała z tekstur (shaders/rock.gdshader): "cavern" - ściany wąwozu
## i wyspy (cavern walls), "ocean" - góry nad tunelami (ocean rock). Mech
## na zboczach w cieniu w obu (mossy rock, textures/derived).
const ROCK_TEXTURES := {
	"cavern": ["res://textures/cavern-walls-bl/cavern-walls_albedo.png",
			"res://textures/cavern-walls-bl/cavern-walls_normal-ogl.png", 1.0 / 6.0],
	"ocean": ["res://textures/ocean-rock-bl/ocean-rock_albedo.png",
			"res://textures/ocean-rock-bl/ocean-rock_normal-ogl.png", 1.0 / 10.0],
}


const MOSS_TEX := ["res://textures/derived/moss_albedo.png", "res://textures/derived/moss_normal.png"]


func _rock_material(kind := "cavern") -> Material:
	var key := "rock_" + kind
	if not _shared_mats.has(key):
		var t: Array = ROCK_TEXTURES[kind]
		var m := ShaderMaterial.new()
		# Tekstury (freepbr.com) są tylko w lokalnych buildach - nie ma ich
		# w publicznym repo. Bez nich proceduralny łupek (shale.gdshader).
		if not (ResourceLoader.exists(t[0]) and ResourceLoader.exists(MOSS_TEX[0])):
			m.shader = load("res://shaders/shale.gdshader")
			_shared_mats[key] = m
			return m
		m.shader = load("res://shaders/rock.gdshader")
		m.set_shader_parameter("rock_albedo", load(t[0]))
		m.set_shader_parameter("rock_normal", load(t[1]))
		m.set_shader_parameter("rock_scale", t[2])
		m.set_shader_parameter("moss_albedo", load(MOSS_TEX[0]))
		m.set_shader_parameter("moss_normal", load(MOSS_TEX[1]))
		if not Bench.on("rock_simple"):
			# Pomiar A/B: skała bez map normalnych i bez mchu.
			m.set_shader_parameter("normal_dist", 0.0)
			m.set_shader_parameter("moss_amount", 0.0)
		_shared_mats[key] = m
	return _shared_mats[key]


## Znak drogowy wg polskich wzorów, przy prawej krawędzi jezdni:
##   "limit"   - B-33 ograniczenie prędkości (czerwone koło, liczba)
##   "curve_r" / "curve_l" - A-1 / A-2 niebezpieczny zakręt
##   "bump"    - A-11 nierówna droga
##   "danger"  - A-30 inne niebezpieczeństwo (wykrzyknik)
## Ostrzegawcze: trójkąt z czerwonym obrzeżem i żółtym polem. Opcjonalna
## tabliczka z tekstem pod znakiem. `lift` podnosi znak (np. gdy dwa stoją
## w tym samym miejscu).
## Węzeł dziecko toru na osi w dystansie `dist` (znaki, bramy, stacje...).
## transform_at_distance daje układ globalny - tu lokalny toru. Jedno
## miejsce zamiast 8 kopii (przegląd chmury D5).
func _node_at(node_name: String, dist: float) -> Node3D:
	var root := Node3D.new()
	root.name = node_name
	_adopt(root)
	root.transform = global_transform.affine_inverse() * transform_at_distance(dist)
	return root


func _road_sign(dist: float, kind: String, value := 0, plate := "", lift := 0.0) -> void:
	var root := _node_at("RoadSign", dist)
	root.set_meta("sign", kind)           # dla testów (trap_drive_test)
	root.set_meta("d", dist)
	# Znak stoi pionowo, także przy przechylonej i pochylonej jezdni:
	# zostaje tylko kierunek w poziomie, a słupek zaczyna się na krawędzi
	# jezdni (na jej wysokości).
	var fwd_h := (-root.basis.z * Vector3(1, 0, 1)).normalized()
	var edge_pt := root.transform * Vector3(float(_sample_near(dist)["width"]) * 0.5, 0, 0)
	root.basis = Basis.looking_at(fwd_h, Vector3.UP)
	root.position = edge_pt - root.basis.x * (float(_sample_near(dist)["width"]) * 0.5)
	var s := _sample_near(dist)
	var x: float = s["width"] * 0.5 + 0.9
	var top := 2.3 + lift
	var mats := _sign_mats()
	_sign_box(root, Vector3(0.07, top, 0.07), Vector3(x, top * 0.5, -0.04), mats["post"])
	var face := Vector3(x, top, 0.0)
	match kind:
		"limit":
			_sign_disc(root, face, 0.38, mats["red"], 0.0)
			_sign_disc(root, face, 0.30, mats["white"], 0.012)
			_sign_text(root, str(value), face + Vector3(0, 0, 0.03), 0.0035, Color.BLACK)
		"limit_end":
			# B-34: biała tarcza, szara liczba, ukośne czarne pasy.
			_sign_disc(root, face, 0.36, mats["white"], 0.0)
			_sign_text(root, str(value), face + Vector3(0, 0, 0.02), 0.0035, Color(0.45, 0.45, 0.45))
			for k in [-0.07, 0.0, 0.07]:
				var bar := _sign_box(root, Vector3(0.66, 0.018, 0.01), face + Vector3(k, k, 0.03), mats["black"])
				bar.rotation = Vector3(0, 0, PI * 0.25)
		"fuel":
			# Znak stacji paliw: niebieska tablica, białe pole, dystrybutor.
			_sign_box(root, Vector3(0.6, 0.85, 0.02), face, _flat_mat("sign_blue", Color(0.05, 0.25, 0.65)))
			_sign_box(root, Vector3(0.44, 0.44, 0.02), face + Vector3(0, 0.12, 0.012), mats["white"])
			_sign_box(root, Vector3(0.14, 0.26, 0.01), face + Vector3(-0.03, 0.1, 0.025), mats["black"])
			_sign_box(root, Vector3(0.04, 0.16, 0.01), face + Vector3(0.09, 0.14, 0.025), mats["black"])
			if value == 1:
				_exit_arrow(root, face, mats["white"])
		"highway", "highway_end":
			# Autostrada / koniec autostrady (wzór jak w Polsce): niebieska
			# tablica, biały piktogram - dwie jezdnie pod wiaduktem; koniec -
			# czerwony skos.
			_sign_box(root, Vector3(0.8, 0.8, 0.02), face, _flat_mat("sign_blue", Color(0.05, 0.25, 0.65)))
			_sign_box(root, Vector3(0.56, 0.06, 0.01), face + Vector3(0, 0.12, 0.015), mats["white"])
			for sx in [-1.0, 1.0]:
				var lane := _sign_box(root, Vector3(0.07, 0.36, 0.01), face + Vector3(0.11 * sx, -0.08, 0.015), mats["white"])
				lane.rotation = Vector3(0, 0, 0.35 * sx)
			_sign_box(root, Vector3(0.03, 0.28, 0.01), face + Vector3(0, -0.1, 0.015), mats["white"])
			if kind == "highway_end":
				var bar := _sign_box(root, Vector3(0.95, 0.07, 0.01), face + Vector3(0, 0, 0.025), mats["red"])
				bar.rotation = Vector3(0, 0, -0.75)
		"B-16":
			# B-16 zakaz wjazdu pojazdów wyższych niż: biała tarcza, czerwone
			# obrzeże, liczba (value = dm) między czarnymi grotami (góra, dół).
			_sign_disc(root, face, 0.38, mats["red"], 0.0)
			_sign_disc(root, face, 0.30, mats["white"], 0.012)
			_sign_text(root, "%d,%d m" % [value / 10, value % 10], face + Vector3(0, 0, 0.03), 0.0016, Color.BLACK)
			for k in [-1.0, 1.0]:
				_sign_tri(root, face + Vector3(0, 0.2 * k, 0.025), 0.05, mats["black"], 0.0)
				(root.get_child(root.get_child_count() - 1) as Node3D).rotation = Vector3(0, 0, PI if k > 0.0 else 0.0)
		"repair":
			# Znak warsztatu: niebieska tablica, białe pole, klucz.
			_sign_box(root, Vector3(0.6, 0.85, 0.02), face, _flat_mat("sign_blue", Color(0.05, 0.25, 0.65)))
			_sign_box(root, Vector3(0.44, 0.44, 0.02), face + Vector3(0, 0.12, 0.012), mats["white"])
			var wr := _sign_box(root, Vector3(0.05, 0.3, 0.01), face + Vector3(0, 0.12, 0.025), mats["black"])
			wr.rotation = Vector3(0, 0, 0.8)
			_sign_box(root, Vector3(0.11, 0.07, 0.01), face + Vector3(0.09, 0.22, 0.025), mats["black"])
			if value == 1:
				_exit_arrow(root, face, mats["white"])
		_:
			# Trójkąt wierzchołkiem do góry: walec o 3 bokach patrzący w +Z.
			_sign_tri(root, face, 0.52, mats["red"], 0.0)
			_sign_tri(root, face, 0.40, mats["yellow"], 0.012)
			var sym: Material = mats["black"]
			match kind:
				"curve_r", "curve_l":
					var sg := 1.0 if kind == "curve_r" else -1.0
					_sign_box(root, Vector3(0.035, 0.18, 0.01), face + Vector3(-0.03 * sg, -0.08, 0.03), sym)
					var arm := _sign_box(root, Vector3(0.035, 0.16, 0.01), face + Vector3(0.025 * sg, 0.06, 0.03), sym)
					arm.rotation = Vector3(0, 0, -0.6 * sg)
				"climb", "descent":
					# Pochylnia z liczbą procent (A-23 / A-22).
					var up_dir := 1.0 if kind == "climb" else -1.0
					var ramp := _sign_box(root, Vector3(0.30, 0.03, 0.01), face + Vector3(0.0, -0.13, 0.03), sym)
					ramp.rotation = Vector3(0, 0, 0.35 * up_dir)
					_sign_text(root, "%d%%" % value, face + Vector3(0, 0.0, 0.03), 0.0022, Color.BLACK)
				"slippery":
					# A-15: auto i dwa ślady poślizgu (S) pod nim.
					_sign_box(root, Vector3(0.14, 0.07, 0.01), face + Vector3(0, -0.02, 0.03), sym)
					for k in [-1.0, 1.0]:
						var tr2 := _sign_box(root, Vector3(0.025, 0.12, 0.01), face + Vector3(0.05 * k, -0.13, 0.03), sym)
						tr2.rotation = Vector3(0, 0, 0.5 * k)
				"fork":
					# Rozwidlenie: pień i dwa ramiona rozchodzące się (jak Y).
					_sign_box(root, Vector3(0.035, 0.13, 0.01), face + Vector3(0, -0.12, 0.03), sym)
					for k in [-1.0, 1.0]:
						var arm2 := _sign_box(root, Vector3(0.035, 0.16, 0.01), face + Vector3(0.05 * k, 0.0, 0.03), sym)
						arm2.rotation = Vector3(0, 0, -0.55 * k)
				"bump":
					for k in [-1.0, 1.0]:
						var b := _sign_box(root, Vector3(0.12, 0.035, 0.01), face + Vector3(0.05 * k, -0.05, 0.03), sym)
						b.rotation = Vector3(0, 0, 0.45 * -k)
				"A-12c":
					# Zwężenie dwustronne: krawędzie jezdni z obu stron zbiegają się ku górze.
					for k in [-1.0, 1.0]:
						_sign_box(root, Vector3(0.03, 0.09, 0.01), face + Vector3(0.095 * k, -0.15, 0.03), sym)
						var sl := _sign_box(root, Vector3(0.03, 0.09, 0.01), face + Vector3(0.07 * k, -0.07, 0.03), sym)
						sl.rotation = Vector3(0, 0, 0.6 * k)
						_sign_box(root, Vector3(0.03, 0.1, 0.01), face + Vector3(0.045 * k, 0.03, 0.03), sym)
				"A-9":
					# Przejazd z zaporami: płotek (dwie belki na trzech słupkach).
					for k in [-1.0, 0.0, 1.0]:
						_sign_box(root, Vector3(0.03, 0.2, 0.01), face + Vector3(0.11 * k, -0.07, 0.03), sym)
					for k in [-0.03, -0.11]:
						_sign_box(root, Vector3(0.3, 0.03, 0.01), face + Vector3(0, k, 0.03), sym)
				"A-10":
					# Przejazd bez zapór: parowóz (kocioł, budka, komin, koła).
					_sign_box(root, Vector3(0.2, 0.08, 0.01), face + Vector3(-0.02, -0.08, 0.03), sym)
					_sign_box(root, Vector3(0.07, 0.15, 0.01), face + Vector3(0.1, -0.05, 0.03), sym)
					_sign_box(root, Vector3(0.035, 0.07, 0.01), face + Vector3(-0.09, 0.0, 0.03), sym)
					for k in [-0.08, 0.0, 0.08]:
						_sign_box(root, Vector3(0.045, 0.045, 0.01), face + Vector3(k, -0.15, 0.03), sym)
				"A-11a":
					# Próg / garb: łuk na linii jezdni.
					_sign_box(root, Vector3(0.36, 0.03, 0.01), face + Vector3(0, -0.15, 0.03), sym)
					_sign_box(root, Vector3(0.14, 0.06, 0.01), face + Vector3(0, -0.11, 0.03), sym)
					_sign_box(root, Vector3(0.08, 0.03, 0.01), face + Vector3(0, -0.07, 0.03), sym)
				"A-19":
					# Boczny wiatr: rękaw na maszcie, wydęty w prawo.
					_sign_box(root, Vector3(0.025, 0.3, 0.01), face + Vector3(-0.11, -0.05, 0.03), sym)
					for k in 3:
						var sz := 0.075 - 0.015 * float(k)
						_sign_box(root, Vector3(0.065, sz, 0.01), face + Vector3(-0.06 + 0.068 * float(k), 0.065 - 0.01 * float(k), 0.03), sym)
				_:
					_sign_text(root, "!", face + Vector3(0, -0.06, 0.03), 0.006, Color.BLACK)
	if plate != "":
		var py := top - 0.62
		_sign_box(root, Vector3(0.7, 0.22, 0.02), Vector3(x, py, 0.0), mats["white"])
		_sign_text(root, plate, Vector3(x, py, 0.015), 0.0016, Color.BLACK)


func _sign_mats() -> Dictionary:
	if not _shared_mats.has("sign_red"):
		var defs := {"sign_red": Color(0.8, 0.08, 0.06), "sign_white": Color(0.95, 0.95, 0.93),
				"sign_yellow": Color(0.98, 0.8, 0.1), "sign_black": Color(0.04, 0.04, 0.04),
				"sign_post": Color(0.55, 0.56, 0.58)}
		for k in defs:
			var m := StandardMaterial3D.new()
			m.albedo_color = defs[k]
			m.roughness = 0.5
			_shared_mats[k] = m
	return {"red": _shared_mats["sign_red"], "white": _shared_mats["sign_white"],
			"yellow": _shared_mats["sign_yellow"], "black": _shared_mats["sign_black"],
			"post": _shared_mats["sign_post"]}


func _sign_box(root: Node3D, size: Vector3, pos: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	b.material = m
	mi.mesh = b
	mi.position = pos
	root.add_child(mi)
	return mi


func _sign_disc(root: Node3D, pos: Vector3, r: float, m: Material, dz: float) -> void:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = 0.02
	c.radial_segments = 24
	c.rings = 1
	c.material = m
	mi.mesh = c
	mi.position = pos + Vector3(0, 0, dz)
	mi.rotation = Vector3(PI * 0.5, 0, 0)
	root.add_child(mi)


## Trójkąt wierzchołkiem do góry (graniastosłup), przodem do +Z (do kierowcy).
## Z wierzchołków - CylinderMesh o 3 bokach dawał romb.
func _sign_tri(root: Node3D, pos: Vector3, r: float, m: Material, dz: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var p := [Vector2(0, r), Vector2(r * 0.866, -r * 0.5), Vector2(-r * 0.866, -r * 0.5)]
	var zf := 0.01
	var zb := -0.01
	# Przód (+Z) i tył - zgodnie z ruchem wskazówek zegara patrząc z danej strony.
	st.add_vertex(Vector3(p[0].x, p[0].y, zf)); st.add_vertex(Vector3(p[1].x, p[1].y, zf)); st.add_vertex(Vector3(p[2].x, p[2].y, zf))
	st.add_vertex(Vector3(p[0].x, p[0].y, zb)); st.add_vertex(Vector3(p[2].x, p[2].y, zb)); st.add_vertex(Vector3(p[1].x, p[1].y, zb))
	for k in range(3):
		var a2: Vector2 = p[k]
		var b2: Vector2 = p[(k + 1) % 3]
		st.add_vertex(Vector3(a2.x, a2.y, zf)); st.add_vertex(Vector3(a2.x, a2.y, zb)); st.add_vertex(Vector3(b2.x, b2.y, zb))
		st.add_vertex(Vector3(a2.x, a2.y, zf)); st.add_vertex(Vector3(b2.x, b2.y, zb)); st.add_vertex(Vector3(b2.x, b2.y, zf))
	st.generate_normals()
	st.set_material(m)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.position = pos + Vector3(0, 0, dz)
	root.add_child(mi)


func _sign_text(root: Node3D, t: String, pos: Vector3, px: float, col: Color) -> void:
	var l := Label3D.new()
	l.text = t
	l.font_size = 96
	l.pixel_size = px
	l.modulate = col
	l.outline_size = 0
	# Bez cieniowania: Label3D shaded dostaje wewnętrzny StandardMaterial3D
	# ze Schlick-GGX, którego nie da się przestawić (fp16 normalize(V + L)
	# -> czarna kostka, scripts/material_safe.gd).
	l.shaded = false
	l.position = pos
	root.add_child(l)


## Tunel od `d0` na długości `length`, z kolizją; co 40 m światło punktowe
## bez cieni (Quest). Nad tunelem GÓRA: masyw z łupku, który od wylotu
## wznosi się stokiem do grani ~70-80 m i opada przy drugim wylocie.
## Tunel wiercony (użytkownik: "przekrój koła, jakby wiercony, nie
## wykuwany"): okrągła rura, jezdnia jak pomost poniżej środka koła
## (środek TUNNEL_YC·R nad jezdnią, okrąg przecina poziom jezdni tuż za jej
## krawędziami). Pas jarzeniówek w szczycie. Wyloty: ściana czołowa
## z okrągłym otworem i betonowy pierścień; nad nimi stok góry z łupku.
const TUNNEL_YC := 0.35
const TUNNEL_SEG := 24


func _tunnel_radius(hw: float) -> float:
	return hw / sqrt(1.0 - TUNNEL_YC * TUNNEL_YC)


## Punkty łuku od prawej krawędzi jezdni przez szczyt do lewej (układ toru).
func _tunnel_arc(c: Vector3, r_h: Vector3, rad: float) -> Array:
	var a0 := -asin(TUNNEL_YC)
	var a1 := PI - a0
	var ctr := c + Vector3.UP * (TUNNEL_YC * rad)
	var pts: Array = []
	for k in range(TUNNEL_SEG + 1):
		var a := lerpf(a0, a1, float(k) / TUNNEL_SEG)
		pts.append(ctr + r_h * (cos(a) * rad) + Vector3.UP * (sin(a) * rad))
	return pts


## `twin` (niepusty): dwie nitki - rura nad każdą połową szerokiej jezdni
## (road_w każda, między nimi wyspa island_w); wspólna ściana czołowa
## z dwoma otworami (każda rura domyka ją do osi między nitkami).
## hwy (etap 3b, autostrada): {"off": przesunięcie drugiej jezdni w lewo,
## "a"/"b": prawdziwe końce tunelu (kawałek toru buduje swoją część - wloty
## i stok tylko przy prawdziwych końcach), "peak": grań nad jezdnią,
## "lit": oświetlony (inaczej co trzecie światło)}.
func _build_tunnel(d0: float, length: float, twin := {}, hwy := {}) -> void:
	var PEAK := 74.0                # grań góry nad jezdnią
	const RISE := 45.0              # stok od wylotu do pełnej wysokości [m]
	var t_a := d0
	var t_b := d0 + length
	var hoff := 0.0
	if not hwy.is_empty():
		hoff = float(hwy["off"])
		t_a = float(hwy["a"])
		t_b = float(hwy["b"])
		PEAK = float(hwy.get("peak", PEAK))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mount := SurfaceTool.new()
	mount.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lamp := SurfaceTool.new()
	lamp.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	var dummy := PackedVector3Array()
	var prev := {}
	var first := {}
	var last := {}
	var light_next := d0 + 10.0
	var piece_d0 := d0
	var hp := 0.0                   # górna krawędź ściany czołowej
	for smp in _samples:
		var d := float(smp["dist"])
		if d < d0 or d > d0 + length:
			continue
		var c: Vector3 = smp["pos"]
		var r_h: Vector3 = (smp["right"] * Vector3(1, 0, 1)).normalized()
		var hw := float(smp["width"]) * 0.5 + 1.2
		# Rury: [środek jezdni pod rurą, półszerokość rury].
		var tubes: Array = [[c, hw]]
		if hoff > 0.0:
			# Autostrada: rura nad każdą jezdnią (nasza na osi, druga w lewo).
			tubes = [[c - r_h * hoff, hw], [c, hw]]
		elif not twin.is_empty():
			var rw: float = twin["road_w"]
			var off: float = rw * 0.5 + float(twin["island_w"]) * 0.5
			var thw := rw * 0.5 + 1.0
			tubes = [[c - r_h * off, thw], [c + r_h * off, thw]]
		var rad := _tunnel_radius(float(tubes[0][1]))
		var crown := rad * (1.0 + TUNNEL_YC)
		hp = crown + 2.5
		# Wysokość grani: stok od obu wylotów, trochę nierówna.
		var e := minf(d - t_a, t_b - d)
		var rise := smoothstep(0.0, RISE, e)
		var hc := hp + (PEAK - hp + 8.0 * sin(d * 0.05)) * rise
		var prof: Array = []
		var pts := [[-(hw + 45.0), 0.3], [-(hw + 15.0), 0.75], [0.0, 1.0], [hw + 15.0, 0.8], [hw + 45.0, 0.35]]
		if hoff > 0.0:
			# Zbocze szerokie jak góra wysoka (przy grani 140 m i ±45 m
			# wychodziła "głowa cukru").
			var sw := maxf(45.0, PEAK * 1.3)
			# Skrajne punkty na ziemi (-1: poziom terenu) - inaczej dolna
			# krawędź zbocza wisiała kilkadziesiąt metrów nad ziemią.
			pts = [[-(hoff + hw + sw * 1.6), -1.0], [-(hoff + hw + sw), 0.3], [-(hoff + hw + sw * 0.35), 0.75], [-hoff * 0.5, 1.0],
					[hw + sw * 0.35, 0.8], [hw + sw, 0.35], [hw + sw * 1.6, -1.0]]
		for pt in pts:
			if float(pt[1]) < 0.0:
				prof.append(c + r_h * pt[0] + Vector3.UP * -HighwayGenerator.ROAD_Y)
			else:
				prof.append(c + r_h * pt[0] + Vector3.UP * (hp + (hc - hp) * pt[1]))
		var arcs: Array = []
		for t in tubes:
			arcs.append(_tunnel_arc(t[0], r_h, rad))
		var p := {"d": d, "arcs": arcs, "tubes": tubes, "c": c, "r": r_h, "hw": hw,
				"rad": rad, "crown": crown, "prof": prof}
		if first.is_empty():
			first = p
		last = p
		if not prev.is_empty():
			for ti in range(tubes.size()):
				var center: Vector3 = (tubes[ti][0] as Vector3) + Vector3.UP * (TUNNEL_YC * rad)
				var pa: Array = prev["arcs"][ti]
				var ca: Array = p["arcs"][ti]
				for k in range(TUNNEL_SEG):
					# Ściana rury patrzy do środka koła.
					_quad_facing(st, faces, pa[k], ca[k], ca[k + 1], pa[k + 1], center - (ca[k] as Vector3))
			# Stoki góry między przekrojami.
			for k in range(prof.size() - 1):
				_quad_facing(mount, dummy, prev["prof"][k], p["prof"][k], p["prof"][k + 1],
						prev["prof"][k + 1], Vector3.UP)
			# Autostrada: chodnik (krawężnik) między krawędzią jezdni a ścianą
			# rury - inaczej szczelina 1,2 m do ziemi pod spodem.
			if hoff > 0.0:
				var rw2 := float(smp["width"]) * 0.5
				for ti in range(tubes.size()):
					var tp: Vector3 = prev["tubes"][ti][0]
					var tcur: Vector3 = tubes[ti][0]
					var rp: Vector3 = prev["r"]
					for sgn in [-1.0, 1.0]:
						var a1: Vector3 = tp + rp * (sgn * rw2) + Vector3.UP * 0.15
						var a2: Vector3 = tp + rp * (sgn * float(prev["hw"])) + Vector3.UP * 0.15
						var b1: Vector3 = tcur + r_h * (sgn * rw2) + Vector3.UP * 0.15
						var b2: Vector3 = tcur + r_h * (sgn * hw) + Vector3.UP * 0.15
						_quad_facing(st, faces, a1, b1, b2, a2, Vector3.UP)
						_quad_facing(st, faces, a1 - Vector3.UP * 0.2, b1 - Vector3.UP * 0.2, b1, a1, r_h * -sgn)
			# Pas jarzeniówek: wąski, świecący, w szczycie każdej rury.
			for ti in range(tubes.size()):
				var la: Vector3 = (prev["tubes"][ti][0] as Vector3) + Vector3.UP * (float(prev["crown"]) - 0.08)
				var lb: Vector3 = (tubes[ti][0] as Vector3) + Vector3.UP * (crown - 0.08)
				var lo: Vector3 = prev["r"] * 0.18
				_quad_facing(lamp, dummy, la - lo, lb - lo, lb + lo, la + lo, Vector3.DOWN)
		# Co ~250 m osobna siatka: renderer Mobile liczy najwyżej ~8 świateł
		# na obiekt, a rura 1,5 km to ~19 świateł na jednej siatce (przegląd
		# PR #104).
		if d - piece_d0 > 250.0 and not prev.is_empty():
			_tunnel_flush(st, mount, lamp, faces)
			st = SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			mount = SurfaceTool.new()
			mount.begin(Mesh.PRIMITIVE_TRIANGLES)
			lamp = SurfaceTool.new()
			lamp.begin(Mesh.PRIMITIVE_TRIANGLES)
			faces = PackedVector3Array()
			piece_d0 = d
		if d >= light_next and Bench.on("tunnel_lights"):
			# Co 80 m (było 40): renderer mobilny płaci za każde światło na
			# każdym oświetlanym obiekcie; jarzeniówka i tak świeci.
			# Ciemny tunel autostrady (etap 3b) - co trzecie.
			light_next = d + (80.0 if bool(hwy.get("lit", true)) else 240.0)
			for t in tubes:
				var ol := OmniLight3D.new()
				ol.light_color = Color(0.85, 0.95, 1.0)
				ol.light_energy = 2.2
				ol.omni_range = 30.0
				ol.shadow_enabled = false
				ol.position = (t[0] as Vector3) + Vector3.UP * (crown - 0.6)
				_adopt(ol)
		prev = p
	if first.is_empty():
		return
	# Wyloty: ściana czołowa (prostokąt do hp, szeroki na 45 m w bok) z
	# okrągłym otworem - każdy odcinek łuku łączony z punktem na brzegu
	# prostokąta w tym samym kierunku od środka koła; w rogach dokładane
	# trójkąty do narożnika. Na krawędzi otworu betonowy pierścień.
	var ends := []
	if hwy.is_empty() or absf(float(first["d"]) - t_a) < 3.0:
		ends.append(first)
	if hwy.is_empty() or absf(float(last["d"]) - t_b) < 3.0:
		ends.append(last)
	for end in ends:
		var e: Dictionary = end
		var r: Vector3 = e["r"]
		var fwd_e := Vector3.UP.cross(r)                          # kierunek jazdy
		var out_dir: Vector3 = fwd_e * (1.0 if e == last else -1.0)
		var c: Vector3 = e["c"]
		var rad: float = e["rad"]
		var big: float = float(e["hw"]) + 45.0
		var tubes_e: Array = e["tubes"]
		for ti in range(tubes_e.size()):
			var tc: Vector3 = tubes_e[ti][0]
			var tx := (tc - c).dot(r)                             # środek rury w poprzek
			# Ta rura domyka ścianę od -big do osi (lewa nitka) / od osi do
			# +big (prawa nitka); pojedyncza - całą szerokość.
			var xmin := -big if (tubes_e.size() == 1 or ti == 0) else 0.0
			var xmax := big if (tubes_e.size() == 1 or ti == 1) else 0.0
			if hoff > 0.0:
				# Autostrada: granica między rurami w połowie pasa rozdziału.
				xmin = -(hoff + big) if ti == 0 else -hoff * 0.5
				xmax = -hoff * 0.5 if ti == 0 else big
			_tunnel_facade(st, faces, tc, r, rad, tx, xmin, xmax, hp, (e["arcs"] as Array)[ti], out_dir)
		# Przednia krawędź stoku góry - domyka przekrój od ściany czołowej w górę.
		var lo_l: Vector3 = c - r * (big + hoff)
		var pr: Array = e["prof"]
		for k in range(pr.size() - 1):
			_quad_facing(mount, dummy, lo_l + Vector3.UP * hp if k == 0 else pr[k], pr[k + 1],
					pr[k + 1], pr[k], out_dir)
		if hoff > 0.0:
			# Czoło góry od ziemi do wysokości portalu po obu stronach ściany
			# czołowej (zbocze sięga ziemi dalej niż ściana).
			var g := Vector3.UP * -HighwayGenerator.ROAD_Y
			var gl: Vector3 = c - r * (big + hoff) + g
			var gr: Vector3 = c + r * big + g
			_quad_facing(mount, dummy, pr[0], gl, gl + Vector3.UP * (hp + HighwayGenerator.ROAD_Y), pr[1], out_dir)
			_quad_facing(mount, dummy, gr, pr[pr.size() - 1], pr[pr.size() - 2], gr + Vector3.UP * (hp + HighwayGenerator.ROAD_Y), out_dir)
	_tunnel_flush(st, mount, lamp, faces)


## Siatka i kolizja kawałka rury (beton, stoki góry, pas jarzeniówek).
func _tunnel_flush(st: SurfaceTool, mount: SurfaceTool, lamp: SurfaceTool, faces: PackedVector3Array) -> void:
	# Podział wypadł na ostatniej próbce kawałka bez wlotu - pusto (commit
	# pustego SurfaceTool wypisuje błąd; przegląd PR #106).
	if faces.is_empty():
		return
	st.generate_normals()
	st.set_material(_concrete_material())
	mount.generate_normals()
	mount.set_material(_rock_material("ocean"))
	lamp.generate_normals()
	lamp.set_material(_lamp_material())
	var mesh := st.commit()
	mount.commit(mesh)
	lamp.commit(mesh)
	var mi := MeshInstance3D.new()
	mi.name = "Tunnel"
	mi.mesh = mesh
	_adopt(mi)
	if not faces.is_empty():
		_collision_body("TunnelBody", faces, "rock", 0.55)


## Ściana czołowa z okrągłym otworem dla jednej rury: każdy odcinek łuku
## łączony z punktem na brzegu prostokąta [xmin, xmax] × [0, hp] (w układzie
## jezdni pod środkiem tej rury przesuniętym o tx) w tym samym kierunku od
## środka koła; w narożnikach trójkąty. Na krawędzi otworu betonowy
## pierścień wystający 0,6 m.
func _tunnel_facade(st: SurfaceTool, faces: PackedVector3Array, tc: Vector3, r: Vector3,
		rad: float, tx: float, xmin: float, xmax: float, hp: float, arc: Array,
		out_dir: Vector3) -> void:
	var yc := TUNNEL_YC * rad
	var a0 := -asin(TUNNEL_YC)
	# Granice prostokąta względem środka rury.
	var bx0 := xmin - tx
	var bx1 := xmax - tx
	var outer: Array = []
	var edge_id: Array = []
	for k in range(TUNNEL_SEG + 1):
		var a := lerpf(a0, PI - a0, float(k) / TUNNEL_SEG)
		var dx := cos(a)
		var dy := sin(a)
		var t := INF
		var eid := -1
		if dx > 0.001 and bx1 / dx < t:
			t = bx1 / dx
			eid = 0
		if dx < -0.001 and bx0 / dx < t:
			t = bx0 / dx
			eid = 2
		if dy > 0.001 and (hp - yc) / dy < t:
			t = (hp - yc) / dy
			eid = 1
		if dy < -0.001 and yc / -dy < t:
			t = yc / -dy
			eid = 3
		outer.append(tc + r * (dx * t) + Vector3.UP * (yc + dy * t))
		edge_id.append(eid)
	for k in range(TUNNEL_SEG):
		_quad_facing(st, faces, arc[k], arc[k + 1], outer[k + 1], outer[k], out_dir)
		if edge_id[k] != edge_id[k + 1]:
			# Narożnik górny: prawy przy przejściu bok prawy -> góra, lewy przy
			# góra -> bok lewy.
			var cx := bx1 if (edge_id[k] == 0 or edge_id[k + 1] == 0) else bx0
			var corner: Vector3 = tc + r * cx + Vector3.UP * hp
			_tri_facing(st, outer[k], outer[k + 1], corner, out_dir)
	var ctr: Vector3 = tc + Vector3.UP * yc
	var f := out_dir * 0.6
	for k in range(TUNNEL_SEG):
		var p0: Vector3 = arc[k]
		var p1: Vector3 = arc[k + 1]
		var o0: Vector3 = ctr + (p0 - ctr) * ((rad + 1.2) / rad)
		var o1: Vector3 = ctr + (p1 - ctr) * ((rad + 1.2) / rad)
		_quad_facing(st, faces, p0 + f, p1 + f, o1 + f, o0 + f, out_dir)
		_quad_facing(st, faces, p0, p1, p1 + f, p0 + f, ctr - p0)
		_quad_facing(st, faces, o0, o1, o1 + f, o0 + f, o0 - ctr)


## Trójkąt nawinięty przodem w stronę `facing` (front: zgodnie z zegarem).
func _tri_facing(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, facing: Vector3) -> void:
	if (c - a).cross(b - a).dot(facing) < 0.0:
		var t := b
		b = c
		c = t
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


func _lamp_material() -> Material:
	if not _shared_mats.has("lamp"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.9, 0.97, 1.0)
		m.emission_enabled = true
		m.emission = Color(0.85, 0.95, 1.0)
		m.emission_energy_multiplier = 3.0
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shared_mats["lamp"] = m
	return _shared_mats["lamp"]


## Skalna wyspa rozwidlenia: od `d0` na długości `length`, szerokość `w`,
## zwężona na obu końcach (12 m), wysokość 3,5 m, z kolizją.
## Czoło jest pionową, tępą ścianą pełnej wysokości (ISLAND_NOSE_W szerokości)
## z oznakowaniem (_island_front). Wcześniej dziób zaczynał się od ~1 m
## wysokości i rósł przez 6 m - z auta wyglądał i działał jak rampa
## ("podjazd jak bariera", użytkownik 2026-11-09).
const ISLAND_NOSE_W := 1.4
func _build_island(d0: float, length: float, w: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	var prev := {}
	var first := {}
	var first_fwd := Vector3.FORWARD
	var last_fwd := Vector3.FORWARD
	for smp in _samples:
		var d := float(smp["dist"])
		if d < d0 or d > d0 + length:
			continue
		var t := minf(d - d0, d0 + length - d)
		var half := maxf(w * 0.5 * clampf(t / 12.0, 0.0, 1.0), ISLAND_NOSE_W * 0.5)
		var c: Vector3 = smp["pos"]
		var r_h: Vector3 = (smp["right"] * Vector3(1, 0, 1)).normalized()
		var h := 3.5
		var p := {"l0": c - r_h * half, "r0": c + r_h * half,
				"l1": c - r_h * half * 0.8 + Vector3.UP * h, "r1": c + r_h * half * 0.8 + Vector3.UP * h}
		if prev.is_empty():
			first = p
			first_fwd = (smp["fwd"] * Vector3(1, 0, 1)).normalized()
		else:
			_quad_facing(st, faces, prev["l0"], p["l0"], p["l1"], prev["l1"], -r_h)
			_quad_facing(st, faces, prev["r0"], p["r0"], p["r1"], prev["r1"], r_h)
			_quad_facing(st, faces, prev["l1"], p["l1"], p["r1"], prev["r1"], Vector3.UP)
		last_fwd = (smp["fwd"] * Vector3(1, 0, 1)).normalized()
		prev = p
	if faces.is_empty():
		return
	# Czoło i tył: pionowe ściany zamykające bryłę (z kolizją - auto, które
	# nie wybierze strony, uderza w ścianę, nie wjeżdża na skałę).
	_quad_facing(st, faces, first["l0"], first["r0"], first["r1"], first["l1"], -first_fwd)
	_quad_facing(st, faces, prev["l0"], prev["r0"], prev["r1"], prev["l1"], last_fwd)
	st.generate_normals()
	st.set_material(_rock_material("cavern"))
	var mi := MeshInstance3D.new()
	mi.name = "Island"
	mi.mesh = st.commit()
	_adopt(mi)
	_collision_body("IslandBody", faces, "rock", 0.55)


## Oznakowanie czoła wysepki (użytkownik 2026-11-09): żółto-czarna tablica
## przeszkodowa z pasami skośnymi w obie strony (objazd z obu stron)
## i nad nią niebieski znak C-11 "nakaz jazdy z prawej lub lewej strony
## znaku". Trójkąt A-30 120 m wcześniej stawia generator
## (TrackGenerator._island_warning). Tablice odsunięte 5 cm od ściany.
func _island_front(d0: float) -> void:
	var root := Node3D.new()
	root.name = "IslandFront"
	_adopt(root)
	# Pierwsza próbka >= d0 - na niej _build_island stawia ścianę czoła.
	var smp: Dictionary = _samples[mini(_dists.bsearch(d0, true), _samples.size() - 1)]
	root.transform = _sample_transform(smp)
	var fwd_h := (-root.basis.z * Vector3(1, 0, 1)).normalized()
	var origin := root.position
	root.basis = Basis.looking_at(fwd_h, Vector3.UP)
	root.position = origin
	var mats := _sign_mats()
	var z := 0.05
	# Tablica: tył jak słupek, przód - QuadMesh (UV 0..1; BoxMesh dzieli
	# teksturę na 6 ścian i pasy by się rozjechały).
	_sign_box(root, Vector3(1.2, 1.0, 0.03), Vector3(0, 1.0, z), mats["post"])
	var board := MeshInstance3D.new()
	board.name = "HazardBoard"
	var q := QuadMesh.new()
	q.size = Vector2(1.2, 1.0)
	q.material = _hazard_mat()
	board.mesh = q
	board.position = Vector3(0, 1.0, z + 0.017)
	root.add_child(board)
	# C-11: niebieska tarcza, dwie białe strzałki w dół, w lewo i w prawo.
	var face := Vector3(0, 2.25, z)
	_sign_disc(root, face, 0.42, mats["white"], 0.0)
	_sign_disc(root, face, 0.38, _flat_mat("sign_blue", Color(0.05, 0.25, 0.65)), 0.012)
	for sx in [-1.0, 1.0]:
		var shaft := _sign_box(root, Vector3(0.06, 0.34, 0.01), face + Vector3(0.1 * sx, -0.02, 0.03), mats["white"])
		shaft.rotation = Vector3(0, 0, 0.75 * sx)
		var head := _sign_box(root, Vector3(0.16, 0.16, 0.01), face + Vector3(0.2 * sx, -0.14, 0.03), mats["white"])
		head.rotation = Vector3(0, 0, PI * 0.25)


## Materiał tablicy przeszkodowej: żółto-czarne pasy pod 45°, opadające od
## środka na obie strony (strzałka w dół = objazd z obu stron). Tekstura
## 64x64 liczona raz.
func _hazard_mat() -> Material:
	if _shared_mats.has("hazard"):
		return _shared_mats["hazard"]
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	var yellow := Color(0.98, 0.8, 0.1)
	for y in 64:
		for x in 64:
			var band := int(floor((absf(float(x) - 31.5) + float(y)) / 12.0))
			img.set_pixel(x, y, yellow if band % 2 == 0 else Color(0.04, 0.04, 0.04))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.roughness = 0.5
	_shared_mats["hazard"] = m
	return m


func _collision_body(n: String, faces: PackedVector3Array, surface: String, grip: float) -> void:
	if not generate_collision or faces.is_empty():
		return
	var body := StaticBody3D.new()
	body.name = n
	body.set_meta("surface", surface)
	body.set_meta("grip", grip)
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	_adopt(body)
	body.add_child(cs)
	cs.owner = body.owner


## Zielony znak jak przy wjeździe do miejscowości (E-17a): biały napis,
## biała ramka, na dwóch słupkach przy prawej krawędzi.
func _town_sign(dist: float, text: String, crossed := false) -> void:
	var root := _node_at("TownSign", dist)
	var fwd_h := (-root.basis.z * Vector3(1, 0, 1)).normalized()
	var origin := root.position
	root.basis = Basis.looking_at(fwd_h, Vector3.UP)
	root.position = origin
	# Tablica 1,9 m na poboczu: między krawędzią jezdni (hw) a stopą ściany
	# wąwozu (hw + 1,8, na wysokości tablicy ~hw + 2,1). Wcześniej 2,8 m
	# na środku hw + 1,6 wchodziła w skałę (użytkownik: "znaki toną w ścianie").
	var smp := _sample_near(dist)
	var x: float = float(smp["width"]) * 0.5 + 1.0
	# Podstawa na wysokości krawędzi jezdni (na przechyłce krawędź jest wyżej
	# albo niżej niż środek).
	var y0: float = (smp["right"] as Vector3).y * x
	var mats := _sign_mats()
	_flat_mat("sign_green", Color(0.05, 0.42, 0.2), 0.5)
	for px in [-0.55, 0.55]:
		_sign_box(root, Vector3(0.07, 2.6, 0.07), Vector3(x + px, y0 + 1.0, -0.05), mats["post"])
	var cy := y0 + 2.2
	_sign_box(root, Vector3(1.9, 0.6, 0.04), Vector3(x, cy, 0.0), mats["white"])
	_sign_box(root, Vector3(1.8, 0.5, 0.05), Vector3(x, cy, 0.005), _shared_mats["sign_green"])
	var l := Label3D.new()
	l.text = text
	l.font_size = 96
	l.pixel_size = 0.0023
	l.modulate = Color(0.97, 0.97, 0.95)
	l.outline_size = 0
	l.position = Vector3(x, cy, 0.04)
	root.add_child(l)
	if crossed:
		# Koniec odcinka (jak E-18a koniec miejscowości): czerwony ukos.
		var bar := _sign_box(root, Vector3(1.85, 0.06, 0.01), Vector3(x, cy, 0.06), mats["red"])
		bar.rotation = Vector3(0, 0, -0.26)


## U-3 tablica kierująca: czerwona z białą strzałką w stronę zakrętu,
## po zewnętrznej stronie łuku (dir > 0 = zakręt w prawo).
func _chevron(dist: float, dir: int) -> void:
	var root := _node_at("Chevron", dist)
	var fwd_h := (-root.basis.z * Vector3(1, 0, 1)).normalized()
	var origin := root.position
	root.basis = Basis.looking_at(fwd_h, Vector3.UP)
	root.position = origin
	var x: float = (_sample_near(dist)["width"] * 0.5 + 0.8) * -dir      # zewnętrzna strona
	var mats := _sign_mats()
	_sign_box(root, Vector3(0.06, 1.2, 0.06), Vector3(x, 0.6, -0.04), mats["post"])
	_sign_box(root, Vector3(0.5, 0.6, 0.03), Vector3(x, 1.4, 0.0), mats["red"])
	for k in [-1.0, 1.0]:
		var arm := _sign_box(root, Vector3(0.22, 0.06, 0.01), Vector3(x + 0.03 * dir, 1.4 + 0.07 * k, 0.02), mats["white"])
		arm.rotation = Vector3(0, 0, -0.75 * k * dir)


## Znak drogowy przy prawej krawędzi: tablica na słupku, z tekstem
## (np. prędkość potrzebna do skoku), czytelny z nadjeżdżającego auta.
func _build_sign(dist: float, text: String, board_color := Color(0.95, 0.75, 0.1)) -> void:
	var root := _node_at("Sign", dist)
	var s := _sample_near(dist)
	var x: float = s["width"] * 0.5 + 0.6
	var post_mat := _flat_mat("town_post", Color(0.6, 0.6, 0.62))
	var post := MeshInstance3D.new()
	var pb := BoxMesh.new()
	pb.size = Vector3(0.12, 2.6, 0.12)
	pb.material = post_mat
	post.mesh = pb
	post.position = Vector3(x, 1.3, 0.0)
	root.add_child(post)
	var board_mat := _flat_mat("town_board_" + board_color.to_html(), board_color)
	var board := MeshInstance3D.new()
	var bb := BoxMesh.new()
	bb.size = Vector3(2.6, 0.9, 0.06)
	bb.material = board_mat
	board.mesh = bb
	board.position = Vector3(x, 2.9, 0.0)
	root.add_child(board)
	var label := Label3D.new()
	label.text = text
	label.font_size = 64
	label.pixel_size = 0.006
	label.modulate = Color(0.05, 0.05, 0.05)
	label.outline_size = 0
	label.position = Vector3(x, 2.9, 0.04)
	root.add_child(label)


## Warsztat przy prawej krawędzi: hala z dachem, otwarte wrota, szyld
## "WARSZTAT" i żółta linia postoju w poprzek jezdni na `stop_dist`.
func _build_workshop(stop_dist: float) -> void:
	var root := _node_at("Workshop", stop_dist)
	var s := _sample_near(stop_dist)
	var hw: float = s["width"] * 0.5
	var wall := _flat_mat("ws_wall", Color(0.78, 0.74, 0.66))
	var roof := _flat_mat("ws_roof", Color(0.45, 0.18, 0.12))
	var dark := _flat_mat("ws_dark", Color(0.08, 0.08, 0.09))
	var yellow := _flat_mat("ws_yellow", Color(0.95, 0.8, 0.1))
	# Hala stoi na platformie przy jezdni (na tej samej wysokości).
	var hall_x := hw + 6.0
	var parts := [
		[Vector3(9.0, 0.4, 14.0), Vector3(hall_x, -0.2, 0.0), wall],      # platforma
		[Vector3(0.4, 4.5, 14.0), Vector3(hall_x + 4.3, 2.25, 0.0), wall],  # tylna ściana
		[Vector3(9.0, 4.5, 0.4), Vector3(hall_x, 2.25, -6.8), wall],       # boki
		[Vector3(9.0, 4.5, 0.4), Vector3(hall_x, 2.25, 6.8), wall],
		[Vector3(9.6, 0.3, 14.8), Vector3(hall_x, 4.65, 0.0), roof],       # dach
		[Vector3(0.3, 0.9, 6.0), Vector3(hall_x - 4.5, 5.25, 0.0), yellow], # szyld
		[Vector3(0.1, 3.6, 10.0), Vector3(hall_x + 4.05, 1.9, 0.0), dark],  # ciemne wnętrze
	]
	for part in parts:
		var mi := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = part[0]
		b.material = part[2]
		mi.mesh = b
		mi.position = part[1]
		root.add_child(mi)
	var label := Label3D.new()
	label.text = "WARSZTAT"
	label.font_size = 96
	label.pixel_size = 0.01
	label.modulate = Color(0.1, 0.08, 0.05)
	label.outline_size = 0
	label.position = Vector3(hall_x - 4.67, 5.25, 0.0)
	label.rotation = Vector3(0.0, -PI * 0.5, 0.0)    # przodem do jezdni
	root.add_child(label)
	# Duży napis na ścianie szczytowej - czytelny dla nadjeżdżającego auta
	# (auto jedzie w -Z, więc ta ściana patrzy w +Z, prosto na kierowcę).
	var front := Label3D.new()
	front.text = "WARSZTAT"
	front.font_size = 160
	front.pixel_size = 0.012
	front.modulate = Color(0.95, 0.8, 0.1)
	front.outline_size = 24
	front.outline_modulate = Color(0.1, 0.08, 0.05)
	front.position = Vector3(hall_x, 2.6, 7.02)
	root.add_child(front)
	# Linia postoju.
	var stop := MeshInstance3D.new()
	var sb := BoxMesh.new()
	sb.size = Vector3(hw * 2.0, 0.02, 0.6)
	sb.material = yellow
	stop.mesh = sb
	stop.position = Vector3(0.0, 0.012, 0.0)
	root.add_child(stop)


## Próbki od `dist` na długości `length` (HUD trasy, autopilot).
## Szerokość pasa w 3-pasowym układzie wąwozu (jezdnia minus pobocza
## po 0,5 m) - wspólna dla botów, scen i menu (było 6 kopii wzoru).
static func lane_width(road_w: float) -> float:
	return (road_w - 1.0) / 3.0


## stride > 1: co stride-ta próbka plus każda ze znacznikiem (meta) - mapka
## na desce i ostrzeżenia nie potrzebują próbki co 1 m (było ~1500 kopii
## słowników 4 razy na sekundę, skoki do 20 ms na Queście).
func samples_from(dist: float, length: float, stride := 1) -> Array:
	var i0 := _dists.bsearch(dist, true)
	var i1 := _dists.bsearch(dist + length, false)
	if i1 <= i0:
		return []
	if stride <= 1:
		return _samples.slice(i0, i1)
	var out := []
	var mi := _meta_idx().bsearch(i0)
	var meta := _meta_idx()
	var i := i0
	while i < i1:
		while mi < meta.size() and meta[mi] < i:
			out.append(_samples[meta[mi]])
			mi += 1
		if mi < meta.size() and meta[mi] == i:
			mi += 1
		out.append(_samples[i])
		i += stride
	while mi < meta.size() and meta[mi] < i1:
		out.append(_samples[meta[mi]])
		mi += 1
	return out


## Pierwsza próbka na dystansie >= `dist`, nie dalej niż `within` (pusty
## słownik, gdy brak) - jak `samples_from(dist, within)[0]`, ale jedno
## bsearch bez wycinka (przegląd chmury D1).
func sample_at(dist: float, within := 2.0) -> Dictionary:
	var i := _dists.bsearch(dist, true)
	if i >= _samples.size() or _dists[i] > dist + within:
		return {}
	return _samples[i]


## Indeksy próbek ze znacznikami (meta niepuste) - liczone raz na kawałek.
var _meta_cache := PackedInt32Array()
var _meta_cached_n := -1
func _meta_idx() -> PackedInt32Array:
	if _meta_cached_n != _samples.size():
		_meta_cache = PackedInt32Array()
		for i in range(_samples.size()):
			if not (_samples[i]["meta"] as Dictionary).is_empty():
				_meta_cache.append(i)
		_meta_cached_n = _samples.size()
	return _meta_cache


## Dystans pierwszej i ostatniej próbki (zakres kawałka trasy).
func dist_range() -> Vector2:
	if _dists.is_empty():
		return Vector2(INF, -INF)
	return Vector2(_dists[0], _dists[_dists.size() - 1])


## Zjazd: wysepka (z kolizją) oddzielająca pas zjazdu od głównej drogi,
## po prawej stacja (dystrybutory, ładowarki, zadaszenie) albo warsztat
## (hala z napisem). Tankuje się, jadąc powoli pasem zjazdu; do warsztatu
## trzeba wjechać i stanąć.
## Biała strzałka "zjazd w prawo" w dolnym polu niebieskiego znaku.
func _exit_arrow(root: Node3D, face: Vector3, mat: Material) -> void:
	var shaft := _sign_box(root, Vector3(0.05, 0.2, 0.01), face + Vector3(-0.02, -0.26, 0.025), mat)
	shaft.rotation = Vector3(0, 0, -0.785)
	_sign_box(root, Vector3(0.13, 0.045, 0.01), face + Vector3(0.06, -0.19, 0.025), mat)
	_sign_box(root, Vector3(0.045, 0.13, 0.01), face + Vector3(0.10, -0.23, 0.025), mat)


## Zjazd do warsztatu / na stację. Oprócz znaku na początku odcinka
## (>= 800 m wcześniej) przypomnienia 300 m i 100 m przed zjazdem i znak
## ze strzałką na samym zjeździe (użytkownik nie znalazł zjazdu do warsztatu
## - jedyny znak stał prawie kilometr wcześniej).
func _build_service(d0: float, st: Dictionary) -> void:
	var w0: float = st["road_w"]
	var length: float = st["len"]
	var kind := "fuel" if st["kind"] == "station" else "repair"
	var exit_d := d0 - 40.0              # początek poszerzenia (pas zjazdu)
	for back in [300.0, 100.0]:
		if exit_d - back > float(_samples[0]["dist"]) + 2.0:
			_road_sign(exit_d - back, kind)
	_road_sign(exit_d, kind, 1)
	_build_separator(d0, length, w0 * 0.5 + 0.7)
	if st["kind"] == "station":
		_build_station(d0, st)
	else:
		_build_workshop_bay(d0, st)


## Wysepka między główną drogą a pasem zjazdu: krawężnik z ostrymi końcami.
func _build_separator(d0: float, length: float, x: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	var prev := {}
	for smp in _samples:
		var d := float(smp["dist"])
		if d < d0 or d > d0 + length:
			continue
		var t := minf(d - d0, d0 + length - d)
		var half := 0.5 * clampf(t / 8.0, 0.05, 1.0)
		var c: Vector3 = smp["pos"]
		var r_h: Vector3 = (smp["right"] * Vector3(1, 0, 1)).normalized()
		var base: Vector3 = c + (smp["right"] as Vector3) * x
		var p := {"l": base - r_h * half, "r": base + r_h * half,
				"lt": base - r_h * half + Vector3.UP * 0.25, "rt": base + r_h * half + Vector3.UP * 0.25}
		if not prev.is_empty():
			_quad_facing(st, faces, prev["l"], p["l"], p["lt"], prev["lt"], -r_h)
			_quad_facing(st, faces, prev["r"], p["r"], p["rt"], prev["rt"], r_h)
			_quad_facing(st, faces, prev["lt"], p["lt"], p["rt"], prev["rt"], Vector3.UP)
		prev = p
	st.generate_normals()
	st.set_material(_sign_mats()["white"])
	var mi := MeshInstance3D.new()
	mi.name = "Separator"
	mi.mesh = st.commit()
	_adopt(mi)
	_collision_body("SeparatorBody", faces, "rock", 0.55)


## Warsztat w zatoce zjazdu: hala z otwartym frontem i napisem.
func _build_workshop_bay(d0: float, st: Dictionary) -> void:
	var w0: float = st["road_w"]
	var mid := d0 + float(st["len"]) * 0.5
	var root := _node_at("WorkshopBay", mid)
	var fwd_h := (-root.basis.z * Vector3(1, 0, 1)).normalized()
	var pos0 := root.position
	root.basis = Basis.looking_at(fwd_h, Vector3.UP)
	root.position = pos0
	var mats := _sign_mats()
	var x0 := w0 * 0.5 + 4.6
	_sign_box(root, Vector3(0.4, 5.0, 24.0), Vector3(x0 + 3.0, 2.5, 0.0), mats["white"])
	_sign_box(root, Vector3(3.4, 0.4, 24.0), Vector3(x0 + 1.3, 5.2, 0.0), mats["red"])
	for z in [-12.0, 12.0]:
		_sign_box(root, Vector3(3.4, 5.0, 0.4), Vector3(x0 + 1.3, 2.5, z), mats["white"])
	var l := Label3D.new()
	l.text = "WARSZTAT"
	l.font_size = 96
	l.pixel_size = 0.008
	l.modulate = Color(0.95, 0.8, 0.1)
	l.outline_size = 16
	l.position = Vector3(x0 + 1.3, 6.0, 12.25)
	root.add_child(l)


## Stacja paliw: dystrybutory i ładowarki (kolizja) za pasem zjazdu,
## zadaszenie nad pasem.
func _build_station(d0: float, st: Dictionary) -> void:
	var w0: float = st["road_w"]
	var length: float = st["len"]
	var mid := d0 + length * 0.5
	var root := _node_at("Station", mid)
	var fwd_h := (-root.basis.z * Vector3(1, 0, 1)).normalized()
	var pos0 := root.position
	root.basis = Basis.looking_at(fwd_h, Vector3.UP)
	root.position = pos0
	var mats := _sign_mats()
	var island_x := w0 * 0.5 + 4.6
	var body := StaticBody3D.new()
	root.add_child(body)
	_sign_box(root, Vector3(1.2, 0.2, 50.0), Vector3(island_x, 0.1, 0.0), mats["white"])
	# (pas zjazdu: od wysepki do dystrybutorów)
	for k in range(5):
		var z := -18.0 + k * 9.0
		var is_charger := k >= 3
		var col: Material = mats["red"] if not is_charger else _station_green()
		_sign_box(root, Vector3(0.6, 1.6, 0.5), Vector3(island_x, 1.0, z), col)
		_sign_box(root, Vector3(0.62, 0.3, 0.52), Vector3(island_x, 1.6, z), mats["white"])
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(0.6, 1.8, 0.5)
		cs.shape = bs
		cs.position = Vector3(island_x, 0.9, z)
		body.add_child(cs)
	# Zadaszenie: płyta na czterech słupach, nad wysepką i pasem stacji.
	var roof_x := island_x - 2.2
	_sign_box(root, Vector3(7.0, 0.5, 56.0), Vector3(roof_x, 5.2, 0.0), mats["white"])
	_sign_box(root, Vector3(7.1, 0.25, 56.1), Vector3(roof_x, 4.95, 0.0), mats["red"])
	for cx in [roof_x - 3.0, roof_x + 3.0]:
		for cz in [-25.0, 25.0]:
			_sign_box(root, Vector3(0.3, 5.0, 0.3), Vector3(cx, 2.5, cz), mats["post"])
	var l := Label3D.new()
	l.text = "PALIWO / ŁADOWANIE"
	l.font_size = 96
	l.pixel_size = 0.004
	l.modulate = Color(0.95, 0.1, 0.08)
	l.outline_size = 0
	l.position = Vector3(roof_x, 5.2, 28.06)
	root.add_child(l)


func _station_green() -> Material:
	return _flat_mat("station_green", Color(0.1, 0.6, 0.3))


## Zjazdy danego rodzaju: [{"start", "end" - strefa, "lane_x" - od tej
## odległości od osi w prawo to pas zjazdu, "tier" - próg mocy warsztatu}].
## Wynik zapamiętany na kawałek (scena pyta co 0,2 s; było przejście po
## wszystkich próbkach) - tylko próbki ze znacznikami (_meta_idx).
var _svc_cache := {}
func services(kind: String) -> Array:
	var key := "%s|%d" % [kind, _samples.size()]
	if _svc_cache.has(key):
		return _svc_cache[key]
	var out := []
	for mi in _meta_idx():
		var smp: Dictionary = _samples[mi]
		if smp["meta"].has("service") and smp["meta"]["service"]["kind"] == kind:
			var st: Dictionary = smp["meta"]["service"]
			var d := float(smp["dist"])
			out.append({"start": d + 10.0, "end": d + float(st["len"]) - 10.0,
					"lane_x": float(st["road_w"]) * 0.5 + 1.1, "tier": st["tier"],
					"stop": d + float(st["len"]) - 10.0})
	_svc_cache[key] = out
	return out


func stations() -> Array:
	return services("station")


## Warsztaty (zjazdy) na tym torze.
func workshops() -> Array:
	return services("workshop")


func _sample_near(dist: float) -> Dictionary:
	var i := _dists.bsearch(dist, true)
	return _samples[mini(i, _samples.size() - 1)]


## Całkowita długość toru w metrach.
func total_length() -> float:
	return 0.0 if _samples.is_empty() else float(_samples[-1]["dist"])


## Koniec ostatniej przerwy, która kończy się nie dalej niż `dist`.
## -INF, jeśli przed `dist` nie ma żadnej przerwy.
func last_gap_end_before(dist: float) -> float:
	var end := -INF
	var in_gap := false
	for s in _samples:
		var d := float(s["dist"])
		if d > dist:
			break
		if s["gap"]:
			in_gap = true
		elif in_gap:
			end = d
			in_gap = false
	return end


## Początek rozbiegu (znak z prędkością) skoku, którego auto jeszcze nie
## przeskoczyło, jeśli `dist` leży na rozbiegu, rampie albo w przerwie.
## -1, jeśli nie. Dźwig stawia tam auto, bo 35 m wstecz to za mało, żeby
## rozpędzić się do prędkości skoku.
func runup_start_before(dist: float) -> float:
	var sign_d := -1.0
	var prev_gap := false
	for smp in _samples:
		if float(smp["dist"]) > dist:
			break
		if smp["meta"].has("sign"):
			sign_d = float(smp["dist"])
		elif prev_gap and not smp["gap"]:
			sign_d = -1.0       # koniec przerwy - ten skok już za nami
		prev_gap = smp["gap"]
	return sign_d


## Czy `dist` leży w przerwie.
func is_gap_at(dist: float) -> bool:
	# Pierwsza próbka z dist >= `dist` - bsearch zamiast przejścia od początku
	# kawałka (przegląd chmury A4).
	var i := _dists.bsearch(dist, true)
	return _samples[i]["gap"] if i < _samples.size() else false


## Globalny układ współrzędnych na osi toru w odległości `dist` od startu.
## Oś -Z wskazuje kierunek jazdy, Y prostopadle do jezdni.
## Przeskakuje przerwy - zwraca najbliższą próbkę z jezdnią przed `dist`.
func transform_at_distance(dist: float) -> Transform3D:
	if _samples.is_empty():
		return global_transform
	# Ostatnia próbka nie dalej niż `dist`, która nie jest przerwą.
	var idx := clampi(_dists.bsearch(dist, false) - 1, 0, _samples.size() - 1)
	while idx > 0 and _samples[idx]["gap"]:
		idx -= 1
	return global_transform * _sample_transform(_samples[idx])


func _sample_transform(s: Dictionary) -> Transform3D:
	var b := Basis(s["right"], s["up"], -s["fwd"])
	return Transform3D(b, s["pos"])


## Zwraca próbkę najbliższą podanej pozycji. Pozwala tanio sprawdzić,
## jak daleko od osi toru jest samochód i czy już z niego spadł.
## Najpierw okolica ostatnio znalezionej próbki (auto przesuwa się między
## zapytaniami o kilka metrów); całość tylko, gdy najlepsza wypadła na
## brzegu okna (auto przeskoczyło dalej, np. odrodzenie).
var _near_hint := 0
const NEAR_WINDOW := 40
const FAR_FULL_D2 := 900.0       # (30 m)²

## Licznik pełnych szukań (do testów wydajności - offroad_test).
static var full_scans := 0

## far_full: pełne szukanie także, gdy najlepsza próbka z okna jest > 30 m
## od auta. EndlessTrack pyta najpierw bez tego (sąsiednie kawałki są zawsze
## daleko - skanowałyby wszystkie próbki przy każdym wywołaniu; przegląd
## PR #56) i powtarza z far_full tylko, gdy auto jest daleko od każdego.
func nearest_sample(world_pos: Vector3, far_full := true) -> Dictionary:
	if _samples.is_empty():
		return {}
	var local := to_local(world_pos)
	var lo := maxi(_near_hint - NEAR_WINDOW, 0)
	var hi := mini(_near_hint + NEAR_WINDOW, _samples.size() - 1)
	var bi := _nearest_in(local, lo, hi)
	# Pełne szukanie też, gdy auto jest daleko od jezdni (> 30 m): po zjeździe
	# w pole na łuku okno trzymało się starej próbki jako lokalnego minimum
	# (jazda 2026-11-10: gra "widziała" auto na 14 767 m, a ono jechało
	# 170 km/h w pole - trasa przestała się dobudowywać i "urwała się").
	if (bi == lo and lo > 0) or (bi == hi and hi < _samples.size() - 1) \
			or (far_full and local.distance_squared_to(_samples[bi]["pos"]) > FAR_FULL_D2):
		full_scans += 1
		bi = _nearest_in(local, 0, _samples.size() - 1)
	_near_hint = bi
	return _samples[bi]


func _nearest_in(local: Vector3, lo: int, hi: int) -> int:
	var bi := lo
	var best_d := INF
	for i in range(lo, hi + 1):
		var d: float = local.distance_squared_to(_samples[i]["pos"])
		if d < best_d:
			best_d = d
			bi = i
	return bi


## Odległość od osi toru w poprzek (dodatnia w prawo) oraz informacja,
## czy pozycja mieści się jeszcze w szerokości jezdni.
func lateral_offset(world_pos: Vector3, s := {}) -> Dictionary:
	if s.is_empty():
		s = nearest_sample(world_pos)
	if s.is_empty():
		return {"offset": 0.0, "on_track": false}
	var delta: Vector3 = to_local(world_pos) - s["pos"]
	var offset: float = delta.dot(s["right"])
	var on_track: bool = not s["gap"] and absf(offset) <= float(s["width"]) * 0.5
	return {"offset": offset, "on_track": on_track, "sample": s}



# --------------------------------------------------------------------------
# Autostrada
# --------------------------------------------------------------------------

## Druga jezdnia (przesunięta w lewo o szerokość jezdni + pas rozdziału),
## betonowa bariera środkowa, trawiasty pas rozdziału, bariery
## energochłonne po zewnętrznych krawędziach, nasyp do terenu (y = 0).
## Wszystko z kolizją oprócz trawy na nasypie.
func _build_highway() -> void:
	var med := TrackGenerator.HIGHWAY_MEDIAN
	# Druga jezdnia: te same próbki przesunięte w lewo - siatka i kolizja
	# jak jezdni głównej (ten sam materiał z liniami).
	var shifted: Array[Dictionary] = []
	for smp in _samples:
		var c: Dictionary = smp.duplicate()
		c["pos"] = (smp["pos"] as Vector3) - (smp["right"] as Vector3) * (float(smp["width"]) + med)
		shifted.append(c)
	var keep := _samples
	_samples = shifted
	var opp_faces := {}
	_road_layout = 2 if hwy_plan else 0
	var opp_mesh := _build_mesh(opp_faces)
	_road_layout = 1 if hwy_plan else 0
	_samples = keep
	var omi := MeshInstance3D.new()
	omi.name = "OppositeRoad"
	omi.mesh = opp_mesh
	_adopt(omi)
	_build_road_collision(opp_faces)

	var metal := SurfaceTool.new()
	metal.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grass := SurfaceTool.new()
	grass.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	var none := PackedVector3Array()
	# Kolizja terenu przy drodze (uwagi do PR #108): skarpy nasypu i pas
	# trawy +-TERRAIN_STRIP m za nimi na wysokości terenu ty. Bez tego auto
	# za barierą na podniesionym odcinku spadało przez widoczny teren na
	# płaszczyznę kolizji na najniższym terenie (ta zostaje jako siatka).
	var terrain := PackedVector3Array()
	var prev := {}
	_median_segs.clear()
	_median_mid.clear()
	_median_blocks.clear()
	_median_bodies.clear()
	_median_mi = null
	var idxs := range(0, _samples.size(), 2)
	if idxs[-1] != _samples.size() - 1:
		idxs.append(_samples.size() - 1)
	for i in idxs:
		var smp: Dictionary = _samples[i]
		var c: Vector3 = smp["pos"]
		var r: Vector3 = smp["right"]
		var rh := (r * Vector3(1, 0, 1)).normalized()
		var hw := float(smp["width"]) * 0.5
		var mid := c - r * (hw + med * 0.5)               # środek pasa rozdziału
		# Wąski most (pułapka 10): bez poboczy balustrada tuż przy pasie
		# (0,15 m zamiast 0,6 m), także od pasa rozdziału; na skosie płynnie.
		var narrow: bool = hwy_traps != null and not is_nan(hwy_traps.bridge_w(float(smp["dist"])))
		var sh := clampf((hw * 2.0 - 2.0 * HighwayGenerator.LANE_W) / (HighwayGenerator.SHOULDER_L + HighwayGenerator.SHOULDER_R), 0.0, 1.0) if narrow else 1.0
		var gap := 0.15 + 0.45 * sh
		var gm := lerpf(0.15, med * 0.5, sh)
		var out_r := c + r * (hw + gap)                     # bariera prawa
		var out_l := c - r * (hw + med + 2.0 * hw + gap)    # bariera lewa (druga jezdnia)
		# Teren pod jezdnią (etap 3d: z pochyleniem teren idzie z drogą,
		# ROAD_Y niżej) - wcześniej zawsze y = 0.
		var ty: float = c.y - HighwayGenerator.ROAD_Y if hwy_structures and hwy_structures.slopes else 0.0
		var st_here := int(hwy_structures.zone_at(float(smp["dist"])).get("structure", 0)) if hwy_structures else 0
		var drop: float = hwy_structures.drop_lin(float(smp["dist"])) if st_here == 6 and hwy_structures.slopes else 0.0
		var h_r := maxf(out_r.y - ty, 0.0)
		var h_l := maxf(out_l.y - ty, 0.0)
		var p := {
			"d": float(smp["dist"]),
			# Bariera betonowa (New Jersey): podstawa 0,6 m, góra 0,2 m, 0,85 m.
			"jb_l0": mid - rh * 0.3, "jb_l1": mid - rh * 0.1 + Vector3.UP * 0.85,
			"jb_r0": mid + rh * 0.3, "jb_r1": mid + rh * 0.1 + Vector3.UP * 0.85,
			# Trawa w pasie rozdziału (między krawędziami jezdni).
			"md_r": c - r * hw + Vector3.DOWN * 0.03, "md_l": c - r * (hw + med) + Vector3.DOWN * 0.03,
			# Bariery energochłonne: taśma 0,5-0,85 m.
			"gr0": out_r + Vector3.UP * 0.5, "gr1": out_r + Vector3.UP * 0.85,
			"gl0": out_l + Vector3.UP * 0.5, "gl1": out_l + Vector3.UP * 0.85,
			# Nasyp 1:2 do terenu.
			"er0": out_r + Vector3.DOWN * 0.05, "er1": Vector3(out_r.x, ty, out_r.z) + rh * (2.0 * h_r + 2.0),
			"el0": out_l + Vector3.DOWN * 0.05, "el1": Vector3(out_l.x, ty, out_l.z) - rh * (2.0 * h_l + 2.0),
			"tr": Vector3(out_r.x, ty, out_r.z) + rh * (2.0 * h_r + 2.0 + TERRAIN_STRIP),
			"tl": Vector3(out_l.x, ty, out_l.z) - rh * (2.0 * h_l + 2.0 + TERRAIN_STRIP),
			# Dno doliny pod estakadą (3e) - pas kolizji w poprzek całej drogi.
			"vr": Vector3(out_r.x, ty - drop, out_r.z) + rh * TERRAIN_STRIP,
			"vl": Vector3(out_l.x, ty - drop, out_l.z) - rh * TERRAIN_STRIP,
			# Pobocze między jezdnią a barierą.
			"sr0": c + r * hw + Vector3.DOWN * 0.03, "sl0": c - r * (hw + med + 2.0 * hw) + Vector3.DOWN * 0.03,
			# Wąski most: balustrady od pasa rozdziału (nasza i druga jezdnia).
			"nr": narrow, "nl0": c - r * (hw + gm) + Vector3.UP * 0.5, "nl1": c - r * (hw + gm) + Vector3.UP * 0.85,
			"no0": c - r * (hw + med - gm) + Vector3.UP * 0.5, "no1": c - r * (hw + med - gm) + Vector3.UP * 0.85,
		}
		# W zabudowie miasta (tryb Autostrada) zamiast barier energochłonnych,
		# trawy i nasypu - chodnik z krawężnikiem (HighwayScenery._sidewalks);
		# bariera w pasie rozdziału zostaje (spec. pkt 4).
		var in_city := hwy_plan != null and not hwy_plan.city_at(float(smp["dist"])).is_empty()
		if not prev.is_empty() and in_city:
			var q2 := prev
			_median_seg(q2, p, rh)
			_quad_facing(grass, faces, q2["md_r"], p["md_r"], p["md_l"], q2["md_l"], Vector3.UP)
		elif not prev.is_empty() and hwy_structures and int(hwy_structures.zone_at(float(smp["dist"])).get("structure", 0)) == 1:
			# Tunel (3b): bez barier, pasa rozdziału i nasypu - jezdnie w rurach.
			pass
		elif not prev.is_empty():
			var q := prev
			# Przerwa w barierce: przejazd aut z naprzeciwka na roboty (2b).
			# Przejazd kolejowy (pułapka 8): bez barier przy torze.
			var xgap := _xing_gap(float(smp["dist"])) or _xing_gap(float(q["d"]))
			if not (hwy_sections and hwy_sections.median_gap(float(smp["dist"]))) and not xgap:
				_median_seg(q, p, rh)
			# Pas rozdziału i pobocza z kolizją (przegląd PR #7: bez niej auto
			# zepchnięte ~0,5 m za krawędź spadało pod nasyp); nasyp w "terrain".
			_quad_facing(grass, faces, q["md_r"], p["md_r"], p["md_l"], q["md_l"], Vector3.UP)
			# Aleja drzew (pułapka 9): bez barierki po prawej - drzewa tuż
			# za poboczem to właśnie ta pułapka.
			if not _tree_trap_at(float(smp["dist"])) and not xgap:
				_quad_facing(metal, faces, q["gr0"], p["gr0"], p["gr1"], q["gr1"], -rh)
				_quad_facing(metal, none, q["gr0"], p["gr0"], p["gr1"], q["gr1"], rh)
			if not xgap:
				_quad_facing(metal, faces, q["gl0"], p["gl0"], p["gl1"], q["gl1"], rh)
				_quad_facing(metal, none, q["gl0"], p["gl0"], p["gl1"], q["gl1"], -rh)
			if p["nr"] or q["nr"]:
				_quad_facing(metal, faces, q["nl0"], p["nl0"], p["nl1"], q["nl1"], rh)
				_quad_facing(metal, none, q["nl0"], p["nl0"], p["nl1"], q["nl1"], -rh)
				_quad_facing(metal, faces, q["no0"], p["no0"], p["no1"], q["no1"], -rh)
				_quad_facing(metal, none, q["no0"], p["no0"], p["no1"], q["no1"], rh)
			_quad_facing(grass, faces, q["sr0"], p["sr0"], p["er0"], q["er0"], Vector3.UP)
			# Pod mostem (etap 3a) i estakadą (3e) bez nasypu - pod pomostem
			# rzeka albo dolina i filary.
			# Przy końcach estakady dolina płytka (sinus) - tam zwykły nasyp.
			var on_bridge := st_here == 2 or (st_here == 6 and drop > 1.0)
			if st_here == 6 and drop > 1.0:
				terrain.append_array(_quad_faces(q["vl"], p["vl"], p["vr"], q["vr"]))
			if not on_bridge:
				_quad_facing(grass, terrain, q["er0"], p["er0"], p["er1"], q["er1"], Vector3.UP + rh)
			_quad_facing(grass, faces, q["sl0"], p["sl0"], p["el0"], q["el0"], Vector3.UP)
			if not on_bridge:
				_quad_facing(grass, terrain, q["el0"], p["el0"], p["el1"], q["el1"], Vector3.UP - rh)
				if hwy_structures and hwy_structures.slopes:
					terrain.append_array(_quad_faces(q["er1"], p["er1"], p["tr"], q["tr"]))
					terrain.append_array(_quad_faces(q["el1"], p["el1"], p["tl"], q["tl"]))
			none.clear()
		prev = p
	metal.generate_normals()
	metal.set_material(_metal_material())
	grass.generate_normals()
	grass.set_material(_grass_material())
	var mesh := metal.commit()
	grass.commit(mesh)
	var mi := MeshInstance3D.new()
	mi.name = "HighwaySides"
	mi.mesh = mesh
	_adopt(mi)
	_collision_body("HighwayBarriers", faces, "rock", 0.55)
	_collision_body("HighwayTerrain", terrain, "grass", 0.45)
	_build_median_barrier()


# --------------------------------------------------------------------------
# Bariera w pasie rozdziału - osobna siatka i kolizja, żeby dało się ją
# chwilowo otworzyć (auto gracza na złej jezdni, WrongSide; decyzja
# użytkownika 2026-11-17, inbox zla-jezdnia-decyzja).
# --------------------------------------------------------------------------

## Kawałki bariery: [d początku, d końca, 8 punktów (lewa/prawa ściana,
## dół i góra na obu końcach), rh, trójkąty, normalne, stały]. Stałe
## przerwy (roboty, median_gap) i tunele nie mają kawałków; "stały" (wąski
## most, pułapka 10 - tam pas rozdziału zamykają też balustrady) nigdy się
## nie otwiera. Kawałek należy do zakresu dystansu, gdy jego środek leży
## w [d0, d1) - sąsiednie zakresy dzielą kawałki bez nakładania.
var _median_segs: Array = []
## Środki kawałków (d), rosnąco - wyszukiwanie zakresu przez bsearch.
var _median_mid := PackedFloat64Array()
## Chwilowo otwarte zakresy dystansu (Vector2 d0, d1) - bez siatki i kolizji.
var _median_open: Array[Vector2] = []
## Kolizja w blokach po MEDIAN_BLOCK m (przy otwarciu przebudowa tylko
## bloków w zakresie); siatka jedna na kawałek (jedno wywołanie rysowania),
## z tablic bez SurfaceTool.generate_normals - otwarcie luki to
## przebudowa siatki ~800 kawałków (z SurfaceTool 6 ms na PC, teraz ~1 ms).
const MEDIAN_BLOCK := 100.0
var _median_blocks: Array = []        # blok -> PackedInt32Array indeksów kawałków
var _median_bodies: Array = []        # blok -> StaticBody3D albo null
var _median_mi: MeshInstance3D


func _median_seg(q: Dictionary, p: Dictionary, rh: Vector3) -> void:
	var seg := [float(q["d"]), float(p["d"]), PackedVector3Array([
		q["jb_l0"], p["jb_l0"], p["jb_l1"], q["jb_l1"],
		q["jb_r0"], p["jb_r0"], p["jb_r1"], q["jb_r1"]]), rh]
	# Trójkąty od razu (przebudowa przy otwarciu luki tylko je skleja).
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	_median_tris(verts, normals, seg)
	seg.append(verts)
	seg.append(normals)
	seg.append(bool(q.get("nr", false)) or bool(p.get("nr", false)))
	_median_segs.append(seg)
	_median_mid.append((float(q["d"]) + float(p["d"])) * 0.5)


func _median_seg_open(i: int) -> bool:
	if _median_segs[i][6]:
		return false
	var m := _median_mid[i]
	for r in _median_open:
		if m >= r.x and m < r.y:
			return true
	return false


## Indeksy kawałków [od, do) o środku w [d0, d1).
func _median_span(d0: float, d1: float) -> Vector2i:
	return Vector2i(_median_mid.bsearch(d0), _median_mid.bsearch(d1))


## Trójkąty kawałka bariery `seg` (te same wierzchołki dla siatki i kolizji;
## przód zgodnie z ruchem wskazówek zegara jak w _quad_facing). Normalne na
## górnych krawędziach uśrednione (ściana + wierzch), jak dawniej
## z generate_normals - zaokrąglona krawędź zamiast ostrej.
func _median_tris(verts: PackedVector3Array, normals: PackedVector3Array, seg: Array) -> void:
	var v: PackedVector3Array = seg[2]
	var rh: Vector3 = seg[3]
	var nl := _face_n(v[0], v[1], v[2], -rh)
	var nr := _face_n(v[4], v[5], v[6], rh)
	var nt := _face_n(v[3], v[2], v[6], Vector3.UP)
	var el := (nl + nt).normalized()
	var er := (nr + nt).normalized()
	_median_quad(verts, normals, [v[0], v[1], v[2], v[3]], [nl, nl, el, el], -rh)
	_median_quad(verts, normals, [v[4], v[5], v[6], v[7]], [nr, nr, er, er], rh)
	_median_quad(verts, normals, [v[3], v[2], v[6], v[7]], [el, el, er, er], Vector3.UP)


func _face_n(a: Vector3, b: Vector3, c: Vector3, fc: Vector3) -> Vector3:
	var n := (b - a).cross(c - a).normalized()
	return -n if n.dot(fc) < 0.0 else n


func _median_quad(verts: PackedVector3Array, normals: PackedVector3Array, pts: Array, ns: Array, fc: Vector3) -> void:
	var o := [0, 1, 2, 0, 2, 3]
	var p0: Vector3 = pts[0]
	if (pts[2] - p0).cross(pts[1] - p0).dot(fc) < 0.0:
		o = [0, 3, 2, 0, 2, 1]
	for k in o:
		verts.append(pts[k])
		normals.append(ns[k])


## Kawałki z listy `idx` poza otwartymi zakresami. Wynik [wierzchołki, normalne].
func _median_fill(idx: PackedInt32Array) -> Array:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	for i in idx:
		if _median_seg_open(i):
			continue
		var seg: Array = _median_segs[i]
		verts.append_array(seg[4])
		normals.append_array(seg[5])
	return [verts, normals]


func _median_mesh(vn: Array) -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vn[0]
	arr[Mesh.ARRAY_NORMAL] = vn[1]
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, _concrete_material())
	return m


func _median_all() -> PackedInt32Array:
	var all := PackedInt32Array()
	all.resize(_median_segs.size())
	for i in range(all.size()):
		all[i] = i
	return all


## Siatka całego kawałka i kolizja bloków nakładających się na `changed`
## (przy budowie - wszystkich).
func _build_median_barrier(changed := Vector2(-INF, INF)) -> void:
	if _median_segs.is_empty():
		return
	if _median_blocks.is_empty():
		var base := float(_median_segs[0][0])
		for i in range(_median_segs.size()):
			var b := int((float(_median_segs[i][0]) - base) / MEDIAN_BLOCK)
			while _median_blocks.size() <= b:
				_median_blocks.append(PackedInt32Array())
				_median_bodies.append(null)
			_median_blocks[b].append(i)
	var vn := _median_fill(_median_all())
	if not is_instance_valid(_median_mi):
		_median_mi = MeshInstance3D.new()
		_median_mi.name = "MedianBarrier"
		_adopt(_median_mi)
	_median_mi.mesh = _median_mesh(vn) if not (vn[0] as PackedVector3Array).is_empty() else null
	if not generate_collision:
		return
	for b in range(_median_blocks.size()):
		var idx: PackedInt32Array = _median_blocks[b]
		if idx.is_empty():
			continue
		var b0 := float(_median_segs[idx[0]][0])
		var b1 := float(_median_segs[idx[idx.size() - 1]][1])
		if b1 <= changed.x or b0 >= changed.y:
			continue
		var old = _median_bodies[b]
		if is_instance_valid(old):
			remove_child(old)
			old.queue_free()
		_median_bodies[b] = null
		var faces: PackedVector3Array = _median_fill(idx)[0]
		if faces.is_empty():
			continue
		# Nazwa z "HighwayBarriers" - testy rozpoznają barierki po nazwie
		# (powtórzona nazwa rodzeństwa dostaje od Godota "@StaticBody3D@n").
		_collision_body("HighwayBarriersMedian%d" % b, faces, "rock", 0.55)
		_median_bodies[b] = get_child(get_child_count() - 1)


## Otwiera (open = true) albo zamyka zakres [d0, d1] bariery pasa rozdziału:
## przebudowa siatki kawałka i kolizji bloków w zakresie (raz na
## otwarcie / zamknięcie). Otwarte zakresy nie mogą się nakładać (WrongSide
## przycina nową lukę do starych).
func set_median_open(d0: float, d1: float, open: bool) -> void:
	var r := Vector2(d0, d1)
	if open:
		if r in _median_open:
			return
		_median_open.append(r)
	else:
		if not (r in _median_open):
			return
		_median_open.erase(r)
	_build_median_barrier(r)


## Oś bariery (środek podstawy, układ kawałka) w [d0, d1) - linia, przy
## której auto "stoi w luce" (WrongSide nie zamyka wtedy przerwy).
func median_line(d0: float, d1: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var sp := _median_span(d0, d1)
	for i in range(sp.x, sp.y):
		var v: PackedVector3Array = _median_segs[i][2]
		if out.is_empty():
			out.append((v[0] + v[4]) * 0.5)
		out.append((v[1] + v[5]) * 0.5)
	return out


## Czy w [d0, d1) jest bariera do otwarcia (bez kawałków stałych).
func median_has(d0: float, d1: float) -> bool:
	var sp := _median_span(d0, d1)
	for i in range(sp.x, sp.y):
		if not _median_segs[i][6]:
			return true
	return false


## Kawałek bariery z zakresu [d0, d1) jako osobny węzeł (siatka + ciało
## kolizji "HighwayBarriersGap") - widoczne znikanie i powrót (WrongSide
## przesuwa go w dół i miga, podmieniając material_override siatki).
## Bez kawałków stałych (wąski most). null = brak bariery do otwarcia.
func median_piece(d0: float, d1: float) -> Node3D:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var sp := _median_span(d0, d1)
	for i in range(sp.x, sp.y):
		var seg: Array = _median_segs[i]
		if seg[6]:
			continue
		verts.append_array(seg[4])
		normals.append_array(seg[5])
	if verts.is_empty():
		return null
	var root := Node3D.new()
	root.name = "MedianGapPiece"
	var mi := MeshInstance3D.new()
	mi.mesh = _median_mesh([verts, normals])
	root.add_child(mi)
	var body := StaticBody3D.new()
	body.name = "HighwayBarriersGap"
	body.set_meta("surface", "rock")
	body.set_meta("grip", 0.55)
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(verts)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	root.add_child(body)
	add_child(root)
	return root


## Wiadukt nad autostradą na dystansie `dist`: poziomy pomost 10 m szeroki,
## 6,5 m nad jezdnią, nad obiema jezdniami i nasypami, filary na poboczu,
## w pasie rozdziału i za drugą jezdnią, przyczółki do terenu. Z kolizją.
## rail (etap 3c): {"clear": prześwit [m]} - wiadukt kolejowy: pomost
## 14 m wzdłuż drogi, dwa tory na wierzchu (pociąg - RailTrain z xr_main).
func _build_overpass(dist: float, rail := {}) -> void:
	if dist > float(_samples[-1]["dist"]) - 10.0:
		return
	var smp := _sample_near(dist)
	var c: Vector3 = smp["pos"]
	var rh := ((smp["right"] as Vector3) * Vector3(1, 0, 1)).normalized()
	var fh := Vector3(-rh.z, 0.0, rh.x) * -1.0           # kierunek jazdy w poziomie
	var hw := float(smp["width"]) * 0.5
	var med := TrackGenerator.HIGHWAY_MEDIAN
	# Wysokości części liczone od podstawy (base.y - teren; etap 3d), więc
	# pomost = droga nad terenem + prześwit.
	var base_y: float = (c.y - HighwayGenerator.ROAD_Y) if hwy_structures and hwy_structures.slopes else 0.0
	var deck_y := (c.y - base_y) + (float(rail["clear"]) if not rail.is_empty() else 6.5)
	var deck_len := 14.0 if not rail.is_empty() else 10.0
	var x_r := hw + 14.0
	var x_l := -(hw + med + 2.0 * hw + 14.0)
	var mid_x := (x_r + x_l) * 0.5
	var span := x_r - x_l
	var root := Node3D.new()
	root.name = "Overpass"
	_adopt(root)
	var b := Basis(rh, Vector3.UP, -fh)
	var base := Vector3(c.x, base_y, c.z)
	var shapes := PackedVector3Array()
	var parts := [
		# [środek (x w poprzek, y), rozmiar (w poprzek, w górę, wzdłuż)]
		[Vector2(mid_x, deck_y + 0.6), Vector3(span, 1.2, deck_len)],
		[Vector2(hw + 3.0, deck_y * 0.5), Vector3(1.2, deck_y, 1.2)],
		[Vector2(-(hw + med * 0.5), deck_y * 0.5), Vector3(1.0, deck_y, 1.0)],
		[Vector2(-(hw + med + 2.0 * hw + 3.0), deck_y * 0.5), Vector3(1.2, deck_y, 1.2)],
		[Vector2(x_r - 1.5, deck_y * 0.5), Vector3(3.0, deck_y, deck_len)],
		[Vector2(x_l + 1.5, deck_y * 0.5), Vector3(3.0, deck_y, deck_len)],
	]
	# Jedna siatka (SurfaceTool) i jedno ciało z kształtami - przegląd PR #7
	# (było 6 MeshInstance3D + 6 StaticBody3D na wiadukt).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body := StaticBody3D.new()
	body.name = "OverpassBody"
	body.set_meta("surface", "concrete")
	body.set_meta("grip", 0.6)
	for pt in parts:
		var size: Vector3 = pt[1]
		var at: Vector2 = pt[0]
		var xf := Transform3D(b, base + rh * at.x + Vector3.UP * at.y)
		var bm := BoxMesh.new()
		bm.size = size
		st.append_from(bm, 0, xf)
		var bs := BoxShape3D.new()
		bs.size = size
		var cs := CollisionShape3D.new()
		cs.shape = bs
		cs.transform = xf
		body.add_child(cs)
	st.set_material(_concrete_material())
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	root.add_child(mi)
	root.add_child(body)
	if not rail.is_empty():
		# Tory: dwie pary szyn wzdłuż pomostu (w poprzek drogi), ciągnięte
		# daleko w obie strony na nasypie kolejowym (do horyzontu ~600 m).
		var rails := SurfaceTool.new()
		rails.begin(Mesh.PRIMITIVE_TRIANGLES)
		var reach := 600.0
		for tz in [-2.5, 2.5]:
			for rz in [-0.75, 0.75]:
				var rb := BoxMesh.new()
				rb.size = Vector3(reach * 2.0, 0.18, 0.12)
				rails.append_from(rb, 0, Transform3D(b, base + rh * mid_x + Vector3.UP * (deck_y + 1.29) - fh * (tz + rz)))
			var bed := BoxMesh.new()
			bed.size = Vector3(reach * 2.0, 0.1, 2.8)
			rails.append_from(bed, 0, Transform3D(b, base + rh * mid_x + Vector3.UP * (deck_y + 1.22) - fh * tz))
		rails.set_material(_metal_material())
		var rmi := MeshInstance3D.new()
		rmi.mesh = rails.commit()
		rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(rmi)
		# Nasyp kolejowy poza wiaduktem (do ziemi) - wąski wał po obu stronach.
		for sx in [1.0, -1.0]:
			var emb := BoxMesh.new()
			emb.size = Vector3(reach - span * 0.5, deck_y + 1.2, 9.0)
			var ex: float = mid_x + sx * (span * 0.5 + (reach - span * 0.5) * 0.5)
			var ei := MeshInstance3D.new()
			emb.material = _flat_mat("rail_bank", Color(0.42, 0.38, 0.3), 1.0)
			ei.mesh = emb
			ei.transform = Transform3D(b, base + rh * ex + Vector3.UP * ((deck_y + 1.2) * 0.5))
			ei.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(ei)


func _metal_material() -> Material:
	if not _shared_mats.has("metal"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.72, 0.74, 0.76)
		m.metallic = 0.7
		m.roughness = 0.35
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_shared_mats["metal"] = m
	return _shared_mats["metal"]


func _grass_material() -> Material:
	# Autostrada: paleta biomu kawałka (pustynia - piasek, nie trawa),
	# w przejściu między biomami zmieszana (udział co 0,1 - wspólne materiały).
	var bl := hwy_plan.biome_blend(float(_samples[0]["dist"])) if hwy_plan and not _samples.is_empty() else {}
	var key := "grass"
	var t := 0.0
	if not bl.is_empty():
		t = snappedf(float(bl["t"]), 0.1)
		key = "grass_%s_%s_%.1f" % [bl["a"], bl["b"], t] if t > 0.0 else "grass_" + str(bl["a"])
	if not _shared_mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/ground.gdshader")
		if not bl.is_empty():
			var pa: Array = HighwayScenery.BIOME_GROUND.get(bl["a"], HighwayScenery.BIOME_GROUND["meadow"])
			var pb: Array = HighwayScenery.BIOME_GROUND.get(bl["b"], HighwayScenery.BIOME_GROUND["meadow"])
			m.set_shader_parameter("grass_a", (pa[0] as Color).lerp(pb[0], t))
			m.set_shader_parameter("grass_b", (pa[1] as Color).lerp(pb[1], t))
			m.set_shader_parameter("dirt", (pa[2] as Color).lerp(pb[2], t))
		_shared_mats[key] = m
	return _shared_mats[key]


# --------------------------------------------------------------------------
# Przekroje (etap 2 urozmaiceń, SectionPlan.items): pachołki i słupki jako
# MultiMesh na kawałek toru (najwyżej ~200 sztuk), tablica ze strzałką
# z kolizją (wjazd w nią to wypadek), znaki z _road_sign. Pachołki bez
# kolizji fizycznej - pachołek waży kilka kg (zlecenie etap2-przekroje
# pkt 3); przejechany odlatuje i kładzie się obok (knock_item).
# --------------------------------------------------------------------------

var _cones: MultiMeshInstance3D
var _cone_bands: MultiMeshInstance3D
var _posts_mm: MultiMeshInstance3D
## Elementy do przewracania: [d, x, rodzaj, indeks, przewrócony, pozycja
## w układzie toru] (pozycja dla dźwięku - w headless MultiMesh nie zwraca
## transformacji instancji).
var _knock: Array = []


func _build_section_items() -> void:
	if hwy_sections == null or _samples.is_empty():
		return
	var d0 := float(_samples[0]["dist"])
	var d1 := float(_samples[-1]["dist"])
	var its: Array = hwy_sections.items(d0, d1)
	# Pułapki (etap 4): znaki i naturalne zapowiedzi. Tabliczka pod znakiem
	# ("tablet_N") dokleja się do znaku w tym samym miejscu.
	var plates := {}
	if hwy_traps:
		for it in hwy_traps.items(d0, d1):
			var kd: String = it["kind"]
			if kd.begins_with("tablet_"):
				plates[snappedf(float(it["d"]), 0.1)] = kd.substr(7) + " km/h"
			else:
				its.append(it)
	if its.is_empty():
		return
	var inv := global_transform.affine_inverse()
	var cones: Array[Transform3D] = []
	var posts: Array[Transform3D] = []
	var trees: Array[Transform3D] = []
	for it in its:
		var d: float = it["d"]
		var x: float = it["x"]
		var kind: String = it["kind"]
		var xf := inv * transform_at_distance(d)
		var p := xf.origin + xf.basis.x * x
		# Stoi pionowo (jezdnia bywa przechylona), obrócony wzdłuż drogi.
		var fwd_h := (-xf.basis.z * Vector3(1, 0, 1)).normalized()
		var up_xf := Transform3D(Basis.looking_at(fwd_h, Vector3.UP), p)
		match kind:
			"cone":
				_knock.append([d, x, "cone", cones.size(), false, p])
				cones.append(_item_xf("cone", up_xf))
			"post":
				_knock.append([d, x, "post", posts.size(), false, p])
				posts.append(_item_xf("post", up_xf))
			"arrow_board":
				_arrow_board(up_xf, x)
			"A-12", "A-14":
				_road_sign(d, kind)
			"D-10":
				_road_sign(d, "highway_end")
			"carriageway_closed":
				_closed_barrier(up_xf)
			"A-1", "A-2":
				_road_sign(d, "curve_r" if kind == "A-1" else "curve_l", 0, String(plates.get(snappedf(d, 0.1), "")))
			"A-15":
				_road_sign(d, "slippery")
			"A-12c", "A-19", "A-30", "A-9", "A-10", "A-11a":
				_road_sign(d, kind)
			"G-1a", "G-1b", "G-1c":
				_g1_post(d, 3 - "abc".find(kind.substr(3)))
			"crossing":
				_build_crossing(d)
			"B-16":
				_road_sign(d, "B-16", int(round(_low_clear(d + 400.0) * 10.0)))
			"clearance_bar":
				_clearance_bar(d)
			"U-3":
				_chevron_board(up_xf, x)
			"windsock":
				_windsock(up_xf, d)
			"hazard_lights":
				pass                       # miga tył korka (boty, SegmentEvents._update_jams)
			"patch_milled", "patch_oil", "patch_ruts", "patch_gravel":
				pass                       # plama to nawierzchnia "patch_<rodzaj><poziom>" (generator)
			"tree":
				# Tylko po prawej: z lewej w 1+1 jest pas rozdziału 3 m z barierą
				# betonową (drzewa stałyby w niej albo na drugiej jezdni).
				if x > 0.0:
					# Na skarpie nasypu (1:2 od krawędzi pobocza, najwyżej ROAD_Y).
					var hw_t := float(_sample_near(d)["width"]) * 0.5
					var tx := up_xf
					tx.origin.y -= clampf((x - hw_t - 0.6) * 0.5, 0.0, HighwayGenerator.ROAD_Y)
					trees.append(tx)
	if not cones.is_empty():
		_cones = _mm("Cones", _cone_mesh(), cones)
		_cone_bands = _mm("ConeBands", _cone_band_mesh(), cones)
	if not posts.is_empty():
		_posts_mm = _mm("Posts", _post_mesh(), posts)
	if not trees.is_empty():
		_tree_alley(trees)


## Aleja drzew (pułapka 9): liściaste z Scenery jako MultiMesh, pnie
## z kolizją (ośmiokątny graniastosłup r 0,3 m, 3 m) w jednym ciele -
## uderzenie w drzewo to twarda przeszkoda, jak w realu.
func _tree_alley(xfs: Array[Transform3D]) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(name) ^ 0x7EE5
	var shown: Array[Transform3D] = []
	var faces := PackedVector3Array()
	for xf in xfs:
		var sc := rng.randf_range(1.0, 1.35)
		shown.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc, sc)), xf.origin))
		var o := xf.origin
		for i in 8:
			var a0 := TAU * float(i) / 8.0
			var a1 := TAU * float(i + 1) / 8.0
			var p0 := o + Vector3(cos(a0), 0, sin(a0)) * 0.3
			var p1 := o + Vector3(cos(a1), 0, sin(a1)) * 0.3
			faces.append_array(_quad_faces(p0 + Vector3.DOWN * 0.5, p1 + Vector3.DOWN * 0.5, p1 + Vector3.UP * 3.0, p0 + Vector3.UP * 3.0))
			faces.append_array(_quad_faces(p1 + Vector3.DOWN * 0.5, p0 + Vector3.DOWN * 0.5, p0 + Vector3.UP * 3.0, p1 + Vector3.UP * 3.0))
	if not _shared_mats.has("alley_tree"):
		_shared_mats["alley_tree"] = Scenery.broadleaf()
	var mi := _mm("TreeAlley", _shared_mats["alley_tree"], shown)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_collision_body("TreeTrunks", faces, "rock", 0.55)


## Prześwit niskiego wiaduktu (pułapka 7) najbliżej przed d (do 400 m)
## albo 0.
func _low_clear(d: float) -> float:
	if hwy_traps == null:
		return 0.0
	for tr in hwy_traps.traps(d - 400.0, d):
		if int(tr["trap"]) == 7 and float(tr["d"]) <= d + 1.0 and float(tr["d"]) > d - 400.0:
			return float(tr["clear"])
	return 0.0


## Belka z wysokością (pułapka 7, zapowiedź naturalna): żółto-czarne pasy
## na czole pomostu wiaduktu nad naszą jezdnią i tablica z prześwitem.
## Czoło pomostu = początek strefy (d); pomost leży poziomo na prześwicie.
func _clearance_bar(d: float) -> void:
	var clear := _low_clear(d)
	if clear <= 0.0:
		return
	var root := _node_at("ClearanceBar", d)
	root.set_meta("clear", clear)
	var fwd_h := (-root.basis.z * Vector3(1, 0, 1)).normalized()
	root.basis = Basis.looking_at(fwd_h, Vector3.UP)
	var w := float(_sample_near(d)["width"])
	var mats := _sign_mats()
	# Żółta listwa na całą szerokość jezdni (1,2 m wysokości pomostu) i czarne
	# skośne pasy co 1,2 m - pasy w jednej siatce (SurfaceTool): 2 wywołania
	# rysowania na wiadukt, nie ~20.
	var plate := _sign_box(root, Vector3(w, 1.1, 0.02), Vector3(0.0, clear + 0.6, 0.02), mats["yellow"])
	plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bm := BoxMesh.new()
	bm.size = Vector3(0.42, 1.0, 0.01)
	var n := int((w - 1.1) / 1.2) + 1        # skos nie wystaje za listwę
	for i in n:
		var x := -w * 0.5 + 0.6 + 1.2 * float(i)
		st.append_from(bm, 0, Transform3D(Basis(Vector3.BACK, 0.6), Vector3(x, clear + 0.6, 0.035)))
	st.set_material(mats["black"])
	var stripes := MeshInstance3D.new()
	stripes.mesh = st.commit()
	stripes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(stripes)
	# Tablica z prześwitem nad prawym pasem (jak B-16, tylko liczba).
	var px := w * 0.25
	_sign_box(root, Vector3(1.3, 0.5, 0.02), Vector3(px, clear + 0.6, 0.05), mats["white"])
	_sign_text(root, "%d,%d m" % [int(round(clear * 10.0)) / 10, int(round(clear * 10.0)) % 10],
			Vector3(px, clear + 0.6, 0.07), 0.004, Color.BLACK)


## Czy w d stoi aleja drzew (pułapka 9) - wtedy bez barierki po prawej.
func _tree_trap_at(d: float) -> bool:
	if hwy_traps == null:
		return false
	for tr in hwy_traps.traps(d, d + 0.001):
		if int(tr["trap"]) == 9 and d >= float(tr["d"]) - 20.0 and d < float(tr["end"]) + 20.0:
			return true
	return false


## Tablica U-3 (kierująca na łuku): czerwona z białym grotem w stronę
## łuku, na słupku przy zewnętrznej krawędzi (x < 0 - grot w prawo).
func _chevron_board(xf: Transform3D, x: float) -> void:
	var root := Node3D.new()
	root.name = "U3"
	root.set_meta("u3", true)
	root.transform = xf
	_adopt(root)
	var mats := _sign_mats()
	_sign_box(root, Vector3(0.07, 1.2, 0.07), Vector3(0, 0.6, -0.04), mats["post"])
	_sign_box(root, Vector3(0.5, 0.6, 0.02), Vector3(0, 1.45, 0), mats["red"])
	var sg := 1.0 if x < 0.0 else -1.0
	for k in [-1.0, 1.0]:
		var arm := _sign_box(root, Vector3(0.06, 0.3, 0.01), Vector3(0.0, 1.45 + 0.09 * k, 0.015), mats["white"])
		arm.rotation = Vector3(0, 0, 0.75 * k * sg)


## Rękaw wiatrowy (pułapka 11, zapowiedź naturalna): maszt 5 m, pomarańczowo-
## biały stożek na przegubie; windsocks_step wychyla go wg porywu.
var _socks: Array = []                 # [przegub, d porywu, pułapka 11]


func _windsock(xf: Transform3D, d: float) -> void:
	var root := Node3D.new()
	root.name = "Windsock"
	root.transform = xf
	_adopt(root)
	_sign_box(root, Vector3(0.08, 5.0, 0.08), Vector3(0, 2.5, 0), _sign_mats()["post"])
	var c := CylinderMesh.new()
	c.top_radius = 0.12
	c.bottom_radius = 0.3
	c.height = 1.4
	c.radial_segments = 8
	c.rings = 1
	c.material = _flat_mat("windsock", Color(1.0, 0.45, 0.1), 0.7)
	var pivot := Node3D.new()
	pivot.name = "SockPivot"
	pivot.position = Vector3(0, 4.8, 0)
	root.add_child(pivot)
	var mi := MeshInstance3D.new()
	mi.name = "Sock"
	mi.mesh = c
	mi.transform = Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0.75, 0, 0))
	pivot.add_child(mi)
	var tr: Dictionary = hwy_traps.gust_zone(d) if hwy_traps else {}
	if tr.is_empty():
		return
	# Rękaw na brzegu strefy pokazuje poryw z jej wnętrza (gust_in łagodzi
	# 100 m przy brzegach - pierwszy rękaw wisiałby zawsze).
	var mid := (float(tr["d"]) + float(tr["end"])) * 0.5
	var gd := clampf(d, minf(float(tr["d"]) + 100.0, mid), maxf(float(tr["end"]) - 100.0, mid))
	_socks.append([pivot, gd, tr])
	windsocks_step(0.0)


## Wychylenie rękawów: z wiatrem w stronę porywu (+ w prawo drogi), przy
## ~8 m/s poziomo, przy ciszy zwisa. Tylko blisko gracza (xr_main).
func windsocks_step(t: float) -> void:
	for s in _socks:
		var g := TrapPlan.gust_in(s[2], s[1], t)
		var droop := 1.3 * (1.0 - clampf(absf(g) / 8.0, 0.0, 1.0))
		(s[0] as Node3D).basis = Basis(Vector3.UP, 0.0 if g >= 0.0 else PI) * Basis(Vector3.BACK, -droop)


func _mm(n: String, mesh: Mesh, xfs: Array[Transform3D]) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in range(xfs.size()):
		mm.set_instance_transform(i, xfs[i])
	var mi := MultiMeshInstance3D.new()
	mi.name = n
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_adopt(mi)
	return mi


func _cone_mesh() -> Mesh:
	if not _shared_mats.has("cone_mesh"):
		var c := CylinderMesh.new()
		c.top_radius = 0.03
		c.bottom_radius = 0.17
		c.height = 0.72
		c.radial_segments = 10
		c.rings = 1
		c.material = _flat_mat("cone_orange", Color(1.0, 0.35, 0.05), 0.6)
		_shared_mats["cone_mesh"] = c
	return _shared_mats["cone_mesh"]


## Biały pas odblaskowy pachołka (ten sam MultiMesh transformów).
func _cone_band_mesh() -> Mesh:
	if not _shared_mats.has("cone_band"):
		var c := CylinderMesh.new()
		c.top_radius = 0.085
		c.bottom_radius = 0.11
		c.height = 0.14
		c.radial_segments = 10
		c.rings = 1
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.95, 0.95, 0.95)
		m.emission_enabled = true
		m.emission = Color(0.5, 0.5, 0.5)
		c.material = m
		_shared_mats["cone_band"] = c
	return _shared_mats["cone_band"]


func _post_mesh() -> Mesh:
	if not _shared_mats.has("post_mesh"):
		var c := CylinderMesh.new()
		c.top_radius = 0.05
		c.bottom_radius = 0.07
		c.height = 1.0
		c.radial_segments = 8
		c.rings = 1
		c.material = _flat_mat("post_red", Color(0.85, 0.12, 0.08), 0.6)
		_shared_mats["post_mesh"] = c
	return _shared_mats["post_mesh"]


## Siatki pachołka mają środek w połowie wysokości - przesunięcie w górę.
func _item_xf(kind: String, xf: Transform3D) -> Transform3D:
	var h := 0.36 if kind == "cone" else 0.5
	return xf.translated_local(Vector3(0, h, 0))


## Tablica ze strzałką na przyczepie (kolizja: wjazd w nią to wypadek).
func _arrow_board(xf: Transform3D, x: float) -> void:
	var root := Node3D.new()
	root.name = "ArrowBoard"
	_adopt(root)
	root.transform = xf
	var mats := _sign_mats()
	_sign_box(root, Vector3(1.8, 0.6, 2.4), Vector3(0, 0.5, 0), _flat_mat("trailer", Color(0.85, 0.75, 0.1), 0.7))
	_sign_box(root, Vector3(1.9, 1.4, 0.08), Vector3(0, 1.6, 1.15), mats["black"])
	# Strzałka w stronę otwartego pasa (pas zamknięty z prawej -> w lewo).
	var dir := -1.0 if x > -1.0 else 1.0
	var shaft := _sign_box(root, Vector3(0.9, 0.16, 0.02), Vector3(-0.1 * dir, 1.6, 1.2), mats["yellow"])
	for k in [-1.0, 1.0]:
		var head := _sign_box(root, Vector3(0.42, 0.13, 0.02), Vector3(0.38 * dir, 1.6 + 0.12 * k, 1.2), mats["yellow"])
		head.rotation = Vector3(0, 0, 0.8 * k * dir)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.9, 2.2, 2.4)
	cs.shape = bs
	cs.position = Vector3(0, 1.1, 0)
	body.add_child(cs)
	root.add_child(body)


## Zapora zamkniętej drugiej jezdni (biało-czerwona belka, bez kolizji).
func _closed_barrier(xf: Transform3D) -> void:
	var root := Node3D.new()
	root.name = "ClosedBarrier"
	_adopt(root)
	root.transform = xf
	var mats := _sign_mats()
	for i in range(5):
		_sign_box(root, Vector3(1.6, 0.3, 0.12), Vector3(-3.2 + i * 1.6, 0.9, 0), mats["red"] if i % 2 == 0 else mats["white"])
	for sx in [-4.0, 4.0]:
		_sign_box(root, Vector3(0.1, 1.0, 0.1), Vector3(sx, 0.5, 0), mats["post"])


# --------------------------------------------------------------------------
# Przejazd kolejowy (pułapka 8, etap 4b; TrapPlan.crossing_at). Tor w poziomie
# jezdni przez obie jezdnie 1+1 (druga zamknięta), płyty przejazdu, nasyp
# i słupy trakcyjne do XING_REACH m (zapowiedź naturalna z daleka), zapory
# i światła wg poziomu (ruch: RailCrossing, stan: xr_main), krzyże G-3,
# budka i zarośla zasłaniające tor. Prawie wszystko w jednej siatce
# z kolorami wierzchołków (Quest: mało wywołań rysowania).
# --------------------------------------------------------------------------

const XING_REACH := 1000.0             # tor w obie strony od drogi [m]
const XING_SLEEPERS := 60.0            # podkłady do tylu m od drogi
const XING_POLE_STEP := 55.0


## Bez barier w d (tor przejazdu przecina pobocza i pas rozdziału).
func _xing_gap(d: float) -> bool:
	if hwy_traps == null:
		return false
	var tr := hwy_traps.crossing_at(d)
	return not tr.is_empty() and absf(d - float(tr["d"])) < TrapPlan.crossing_gap(tr)


func _vcol_mat() -> Material:
	if not _shared_mats.has("vcol"):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.8
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_shared_mats["vcol"] = m
	return _shared_mats["vcol"]


func _vc_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color) -> void:
	st.set_color(col)
	st.set_normal(n)
	st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
	st.add_vertex(a); st.add_vertex(c); st.add_vertex(d)


## Prostopadłościan z kolorem wierzchołków (materiał bez odrzucania ścian -
## kolejność wierzchołków bez znaczenia, normalne jawnie).
func _vc_box(st: SurfaceTool, xf: Transform3D, size: Vector3, col: Color) -> void:
	var h := size * 0.5
	var bx := xf.basis.x.normalized()
	var by := xf.basis.y.normalized()
	var bz := xf.basis.z.normalized()
	for ax in [[bx, by, bz, h.x, h.y, h.z], [by, bz, bx, h.y, h.z, h.x], [bz, bx, by, h.z, h.x, h.y]]:
		var n: Vector3 = ax[0]
		var u: Vector3 = ax[1]
		var v: Vector3 = ax[2]
		var hn: float = ax[3]
		var hu: float = ax[4]
		var hv: float = ax[5]
		for sg in [-1.0, 1.0]:
			var c: Vector3 = xf.origin + n * hn * sg
			_vc_quad(st, c - u * hu - v * hv, c + u * hu - v * hv, c + u * hu + v * hv, c - u * hu + v * hv, n * sg, col)


## Słupek wskaźnikowy G-1a/b/c (3, 2, 1 czerwone skośne pasy) po prawej.
func _g1_post(d: float, stripes: int) -> void:
	var root := _node_at("G1", d)
	root.set_meta("sign", "G-1")
	root.set_meta("d", d)
	var fwd_h := (-root.basis.z * Vector3(1, 0, 1)).normalized()
	root.basis = Basis.looking_at(fwd_h, Vector3.UP)
	var x := float(_sample_near(d)["width"]) * 0.5 + 1.2
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_vc_box(st, Transform3D(Basis(), Vector3(x, 0.6, -0.03)), Vector3(0.08, 1.2, 0.05), Color(0.55, 0.56, 0.58))
	_vc_box(st, Transform3D(Basis(), Vector3(x, 1.45, 0.0)), Vector3(0.3, 1.0, 0.03), Color(0.95, 0.95, 0.93))
	for i in stripes:
		var y := 1.45 + 0.3 - 0.3 * float(i)
		_vc_box(st, Transform3D(Basis(Vector3.BACK, 0.5), Vector3(x, y, 0.02)), Vector3(0.33, 0.08, 0.01), Color(0.8, 0.08, 0.06))
	st.set_material(_vcol_mat())
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


## Punkt na jezdni (układ kawałka): dystans dd, x w prawo od osi naszej
## jezdni, dy w górę.
func _xing_pt(inv: Transform3D, dd: float, x: float, dy: float) -> Vector3:
	var t := inv * transform_at_distance(dd)
	return t.origin + t.basis.x * x + Vector3.UP * dy


func _build_crossing(d: float) -> void:
	if hwy_traps == null:
		return
	var tr := hwy_traps.crossing_at(d)
	if tr.is_empty() or absf(float(tr["d"]) - d) > 0.01:
		return
	# Gwizd i turkot pociągu liczone w tle teraz, nie w klatce wypuszczenia.
	RailTrain.prebake()
	var inv := global_transform.affine_inverse()
	var lvl := int(tr["level"])
	var xf0 := inv * transform_at_distance(d)
	var c0 := xf0.origin
	var fh := (-xf0.basis.z * Vector3(1, 0, 1)).normalized()
	var rh := fh.cross(Vector3.UP).normalized()
	var th := deg_to_rad(float(tr["angle"]))
	var sk := float(tr["skew"])
	var cot := cos(th) / sin(th)
	var rdir := (rh * sin(th) + fh * cos(th) * sk).normalized()
	var perp := rdir.cross(Vector3.UP).normalized()
	var hw := float(_sample_near(d)["width"]) * 0.5
	var med := TrackGenerator.HIGHWAY_MEDIAN
	var x_r := hw + 0.6
	var x_l := -(hw + med + 2.0 * hw + 0.6)
	var rb := Basis(rdir, Vector3.UP, rdir.cross(Vector3.UP))
	var root := RailCrossing.new()
	root.name = "RailCrossing"
	root.set_meta("k", int(tr["k"]))
	root.set_meta("d", d)
	root.add_to_group(RailCrossing.GROUP)
	_adopt(root)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c_plate := Color(0.5, 0.5, 0.47)
	var c_rail := Color(0.32, 0.3, 0.28)
	var c_ballast := Color(0.45, 0.42, 0.38)
	var c_bank := Color(0.42, 0.38, 0.3)
	var c_sleeper := Color(0.3, 0.24, 0.18)
	var c_pole := Color(0.5, 0.52, 0.5)
	# Płyty i szyny na jezdni (za profilem drogi z garbem) - od prawej
	# krawędzi naszej jezdni do lewej drugiej.
	var e := TrapPlan.XING_PLATE * 0.5 / sin(th)
	var x0 := x_r - 0.4
	var x1 := x_l + 0.4
	var n := int(ceil((x0 - x1) / 1.0))
	for i in n:
		var xa := x0 - (x0 - x1) * float(i) / float(n)
		var xb := x0 - (x0 - x1) * float(i + 1) / float(n)
		var da := d + sk * xa * cot
		var db := d + sk * xb * cot
		_vc_quad(st, _xing_pt(inv, da - e, xa, 0.03), _xing_pt(inv, db - e, xb, 0.03),
				_xing_pt(inv, db + e, xb, 0.03), _xing_pt(inv, da + e, xa, 0.03), Vector3.UP, c_plate)
		for r_off in [-0.72, 0.72]:
			var o: float = r_off / sin(th)
			var w := 0.04 / sin(th)
			_vc_quad(st, _xing_pt(inv, da + o - w, xa, 0.08), _xing_pt(inv, db + o - w, xb, 0.08),
					_xing_pt(inv, db + o + w, xb, 0.08), _xing_pt(inv, da + o + w, xa, 0.08), Vector3.UP, c_rail)
	# Poza jezdnią: szyny, podsypka, nasyp, podkłady, słupy i sieć trakcyjna.
	var y_r := c0.y + 0.08
	var base_y := c0.y - float(tr["hump"]) - HighwayGenerator.ROAD_Y - 1.0
	var ground := Vector3(c0.x, 0.0, c0.z)
	for side in [1.0, -1.0]:
		var s0: float = (x0 + 0.4) / sin(th) if side > 0.0 else (x1 - 0.4) / sin(th)
		var s1: float = XING_REACH * side
		var len_s := absf(s1 - s0)
		var sm: float = (s0 + s1) * 0.5
		var at := ground + rdir * sm
		for r_off in [-0.72, 0.72]:
			_vc_box(st, Transform3D(rb, at + perp * r_off + Vector3.UP * (y_r - 0.075)), Vector3(len_s, 0.15, 0.07), c_rail)
		_vc_box(st, Transform3D(rb, at + Vector3.UP * (y_r - 0.31)), Vector3(len_s, 0.3, 3.2), c_ballast)
		var top := y_r - 0.46
		if top > base_y:
			_vc_box(st, Transform3D(rb, at + Vector3.UP * ((top + base_y) * 0.5)), Vector3(len_s, top - base_y, 7.0), c_bank)
		var ss: float = s0
		while absf(ss - s0) < XING_SLEEPERS:
			_vc_box(st, Transform3D(rb, ground + rdir * ss + Vector3.UP * (y_r - 0.2)), Vector3(0.25, 0.1, 2.5), c_sleeper)
			ss += 0.65 * side
		var sp: float = s0 + side * 20.0
		while absf(sp) < XING_REACH:
			var pp := ground + rdir * sp + perp * 3.6
			_vc_box(st, Transform3D(rb, pp + Vector3.UP * (y_r + 3.4)), Vector3(0.3, 8.0, 0.3), c_pole)
			_vc_box(st, Transform3D(rb, pp - perp * 1.7 + Vector3.UP * (y_r + 6.9)), Vector3(0.12, 0.12, 3.6), c_pole)
			sp += XING_POLE_STEP * side
	_vc_box(st, Transform3D(rb, Vector3(c0.x, y_r + 6.6, c0.z)), Vector3(XING_REACH * 2.0, 0.05, 0.05), Color(0.2, 0.2, 0.2))
	# Budka przy torze (poziomy 1-2) od strony nadjeżdżającego pociągu.
	var from_x := -1.0 if int(tr["train_dir"]) > 0 else 1.0
	var gate := TrapPlan.crossing_gate(tr)
	if lvl == 1 or lvl == 2:
		var hx: float = (hw + 8.0) if from_x > 0.0 else (x_l - 8.0)
		var hp := _xing_pt(inv, d + sk * hx * cot - 7.0, hx, 0.0)
		var hb := Basis.looking_at(fh, Vector3.UP)
		_vc_box(st, Transform3D(hb, hp + Vector3.UP * 0.8), Vector3(3.0, 3.2, 3.6), Color(0.55, 0.47, 0.38))
		_vc_box(st, Transform3D(hb, hp + Vector3.UP * 2.5), Vector3(3.5, 0.3, 4.1), Color(0.3, 0.2, 0.15))
	# Maszty: krzyż G-3 i (poziomy 0-2) tarcza z dwoma światłami, po prawej
	# każdego kierunku (nasz: x > 0 przed torem; z naprzeciwka: w pasie
	# rozdziału za torem, przodem do nich).
	var lamp_a := SurfaceTool.new()
	lamp_a.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lamp_b := SurfaceTool.new()
	lamp_b.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lights := bool(tr["lights"])
	var gates := String(tr["gates"])
	for a in [1.0, -1.0]:
		var dd: float = d - a * gate
		var mx: float = (hw + 2.0) if a > 0.0 else -(hw + 1.5)
		var mp := _xing_pt(inv, dd, mx, 0.0)
		var zm: Vector3 = -fh * a
		var mb := Basis(Vector3.UP.cross(zm), Vector3.UP, zm)
		_vc_box(st, Transform3D(mb, mp + Vector3.UP * 1.7), Vector3(0.12, 3.4, 0.12), c_pole)
		for rot in [PI * 0.25, -PI * 0.25]:
			var cb := mb * Basis(Vector3.BACK, rot)
			_vc_box(st, Transform3D(cb, mp + mb.y * 3.0 + mb.z * 0.07), Vector3(1.3, 0.26, 0.02), Color(0.8, 0.08, 0.06))
			_vc_box(st, Transform3D(cb, mp + mb.y * 3.0 + mb.z * 0.085), Vector3(1.2, 0.16, 0.02), Color(0.95, 0.95, 0.93))
		if lights:
			_vc_box(st, Transform3D(mb, mp + mb.y * 2.2 + mb.z * 0.07), Vector3(1.0, 0.42, 0.06), Color(0.04, 0.04, 0.04))
			for lx in [-0.3, 0.3]:
				var lst: SurfaceTool = lamp_a if lx < 0.0 else lamp_b
				_vc_box(lst, Transform3D(mb, mp + mb.y * 2.2 + mb.x * lx + mb.z * 0.11), Vector3(0.24, 0.24, 0.03), Color.WHITE)
			if a > 0.0:
				root.add_bell(mp + Vector3.UP * 2.5)
		if gates != "":
			# Ramię od prawej krawędzi kierunku do osi drogi; pełne zapory -
			# też od lewej (cała jezdnia).
			var posts := [1.0] if gates == "half" else [1.0, -1.0]
			for ps in posts:
				var px: float = a * ps * (hw + 1.0)
				var gp := _xing_pt(inv, dd, px, 0.0)
				var arm_x := -rh * signf(px)
				var hold := Node3D.new()
				hold.transform = Transform3D(Basis(arm_x, Vector3.UP, arm_x.cross(Vector3.UP)), gp + Vector3.UP * 1.0)
				root.add_child(hold)
				_vc_box(st, Transform3D(Basis(), gp + Vector3.UP * 0.5), Vector3(0.3, 1.0, 0.3), Color(0.85, 0.85, 0.82))
				var pv := Node3D.new()
				pv.rotation.z = RailCrossing.ARM_OPEN
				hold.add_child(pv)
				var arm_len := hw + 1.0 - 0.3
				var ast := SurfaceTool.new()
				ast.begin(Mesh.PRIMITIVE_TRIANGLES)
				var seg := 0.0
				var white := true
				while seg < arm_len - 0.01:
					var sl := minf(0.6, arm_len - seg)
					_vc_box(ast, Transform3D(Basis(), Vector3(seg + sl * 0.5, 0.0, 0.0)), Vector3(sl, 0.09, 0.09),
							Color(0.95, 0.95, 0.93) if white else Color(0.8, 0.08, 0.06))
					seg += sl
					white = not white
				_vc_box(ast, Transform3D(Basis(), Vector3(-0.45, 0.0, 0.0)), Vector3(0.5, 0.25, 0.2), Color(0.2, 0.2, 0.2))
				ast.set_material(_vcol_mat())
				var ami := MeshInstance3D.new()
				ami.mesh = ast.commit()
				ami.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				pv.add_child(ami)
				root.arms.append([pv, arm_len, false])
	st.set_material(_vcol_mat())
	var mi := MeshInstance3D.new()
	mi.name = "CrossingMesh"
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	if lights:
		for i in 2:
			var lm := StandardMaterial3D.new()
			lm.albedo_color = Color(0.45, 0.06, 0.04)
			lm.cull_mode = BaseMaterial3D.CULL_DISABLED      # _vc_box bez kolejności wierzchołków
			lm.emission_enabled = true
			lm.emission = Color(1.0, 0.12, 0.05)
			lm.emission_energy_multiplier = 0.0
			var lst2: SurfaceTool = lamp_a if i == 0 else lamp_b
			lst2.set_material(lm)
			var lmi := MeshInstance3D.new()
			lmi.mesh = lst2.commit()
			lmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(lmi)
			if i == 0:
				root.lamp_a = lm
			else:
				root.lamp_b = lm
	# Zarośla zasłaniające tor (poziom 2: do 40 m od toru, 3: do 20 m) po obu
	# stronach drogi przed przejazdem.
	var bush := float(tr["bush"])
	if bush > 0.0:
		var rng := RandomNumberGenerator.new()
		rng.seed = int(tr["k"]) * 7919 + 17
		var xfs: Array[Transform3D] = []
		for side in [1.0, -1.0]:
			for i in 26:
				var bx: float = (hw + 3.0 + rng.randf_range(0.0, 22.0)) if side > 0.0 else (x_l - 3.0 - rng.randf_range(0.0, 22.0))
				var d_rail: float = d + sk * bx * cot
				var bd := rng.randf_range(d_rail - 170.0, d_rail - bush / sin(th))
				# Przed początkiem kawałka: prosto wstecz od przejazdu.
				var bp := _xing_pt(inv, bd, bx, -0.6) if bd > float(_samples[0]["dist"]) + 1.0 \
						else c0 + fh * (bd - d) + rh * bx + Vector3.DOWN * 0.6
				var sc := rng.randf_range(0.7, 1.1)
				xfs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc * 1.3, sc, sc * 1.3)), bp))
		if not _shared_mats.has("alley_tree"):
			_shared_mats["alley_tree"] = Scenery.broadleaf()
		_mm("CrossingBushes", _shared_mats["alley_tree"], xfs)


## Przejechanie pachołków / słupków: auto w d, w poprzek x (od osi naszej
## jezdni), pół szerokości half_w, długość ~4,5 m. Zwraca ile przewrócono;
## do out dopisuje {"kind", "pos" (globalna), "key"} każdego (dźwięk, ConeAudio).
func knock_items(d: float, x: float, half_w: float, speed: float, side: float, out: Array) -> int:
	var n := 0
	for it in _knock:
		if it[4] or absf(float(it[0]) - d) > 2.4 or absf(float(it[1]) - x) > half_w + 0.15:
			continue
		it[4] = true
		n += 1
		out.append({"kind": it[2], "pos": global_transform * ((it[5] as Vector3) + Vector3(0, 0.3, 0)), "key": knock_key(it)})
		var mi: MultiMeshInstance3D = _cones if it[2] == "cone" else _posts_mm
		var idx: int = it[3]
		var from: Transform3D = mi.multimesh.get_instance_transform(idx)
		# Leży obok, kilka metrów dalej, obrócony - lot ~0,6 s po łuku.
		var fly := clampf(speed * 0.12, 1.5, 9.0)
		var off := Vector3(signf(float(it[1]) - x + 0.01) * 1.2 + side * 0.5, 0.0, -fly)
		var to_b := from.basis * Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, randf() * TAU)
		var to := Transform3D(to_b, from.origin + from.basis * off - Vector3(0, 0.25, 0))
		var tw := create_tween()
		var bands := _cone_bands if it[2] == "cone" else null
		tw.tween_method(func(t: float):
			var xf := from.interpolate_with(to, t)
			xf.origin.y += sin(t * PI) * 1.2
			if is_instance_valid(mi):
				mi.multimesh.set_instance_transform(idx, xf)
			if bands and is_instance_valid(bands):
				bands.multimesh.set_instance_transform(idx, xf), 0.0, 1.0, 0.6)
	return n


## Klucz pachołka (ten sam na każdym kawałku i po przebudowie): wariant
## dźwięku i test "dokładnie raz".
static func knock_key(it: Array) -> String:
	return "%s@%.1f/%.2f" % [it[2], float(it[0]), float(it[1])]


# --------------------------------------------------------------------------
# Budowle (etap 3, StructurePlan). 3a most nad rzeką: filary z piers() pod
# obiema jezdniami, woda i ściany brzegów (ziemia ma pod mostem dziurę -
# ground_river.gdshader, włącza xr_main), bez nasypu pod pomostem
# (_build_highway). Pułapka "wąski most" - etap 4.
# --------------------------------------------------------------------------

const RIVER_REACH := 700.0           # [m] rzeka w poprzek drogi w każdą stronę


func _build_structures() -> void:
	if hwy_structures == null or _samples.is_empty():
		return
	var d0 := float(_samples[0]["dist"])
	var d1 := float(_samples[-1]["dist"])
	var inv := global_transform.affine_inverse()
	var med := TrackGenerator.HIGHWAY_MEDIAN
	var concrete := _concrete_material()
	for pr in hwy_structures.piers(d0, d1):
		var d: float = pr["d"]
		var xf := inv * transform_at_distance(d)
		var w := float(_sample_near(d)["width"])
		var hgt := maxf(float(pr["top"]) - float(pr["bottom"]), 1.0)
		# Dwa filary pod każdą jezdnią (nasza: oś toru; druga: w lewo).
		for cx in [0.0, -(w + med)]:
			for sx in [-0.3, 0.3]:
				var mi := MeshInstance3D.new()
				# Wspólna siatka na wysokość (co 0,5 m) - 20 filarów na most
				# to 20 osobnych BoxMesh (przegląd PR #101).
				var hk := "pier_%d" % int(round(hgt * 2.0))
				if not _shared_mats.has(hk):
					var b := BoxMesh.new()
					b.size = Vector3(1.4, round(hgt * 2.0) * 0.5, 1.4)
					b.material = concrete
					_shared_mats[hk] = b
				mi.mesh = _shared_mats[hk]
				hgt = round(hgt * 2.0) * 0.5          # pozycja z tej samej wysokości co siatka
				mi.transform = Transform3D(Basis.looking_at((-xf.basis.z * Vector3(1, 0, 1)).normalized(), Vector3.UP),
						xf.origin + xf.basis.x * (cx + sx * w) + Vector3.DOWN * (hgt * 0.5 + 0.6))
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_adopt(mi)
	for z in hwy_structures.zones(d0, d1):
		if int(z["structure"]) == 3:
			# Wiadukt kolejowy (3c) - w kawałku z jego środkiem.
			var vd := (float(z["start"]) + float(z["end"])) * 0.5
			if vd >= d0 and vd < d1:
				_build_overpass(vd, {"clear": float(z.get("clear", 6.5))})
			continue
		if int(z["structure"]) == 1:
			# Tunel (3b): ta część, która wypada w kawałku.
			var ta := maxf(float(z["start"]), d0)
			var tb := minf(float(z["end"]), d1)
			if tb - ta > 1.0:
				var w0 := float(_sample_near(ta)["width"])
				_build_tunnel(ta, tb - ta, {}, {"off": w0 + med, "a": float(z["start"]), "b": float(z["end"]),
						"peak": maxf(float(z.get("cover", 60.0)), 20.0), "lit": bool(z.get("lit", true))})
			continue
		if int(z["structure"]) != 2:
			continue
		var r0 := float(z["start"]) + StructurePlan.BRIDGE_BANK
		var r1 := r0 + float(z["river"])
		var mid := (r0 + r1) * 0.5
		if mid < d0 or mid >= d1:
			continue                       # woda w kawałku ze środkiem rzeki
		var gy := float(hwy_structures.ground_at(mid)["y"])
		var xf := inv * transform_at_distance(mid)
		var fwd := (-xf.basis.z * Vector3(1, 0, 1)).normalized()
		var right := fwd.cross(Vector3.UP).normalized()
		var road_y: float = xf.origin.y
		var water_y := road_y - (float(hwy_structures.height_at(mid)) - gy)
		var c := Vector3(xf.origin.x, water_y, xf.origin.z) - right * ((float(_sample_near(mid)["width"]) + med) * 0.5)
		var water := MeshInstance3D.new()
		water.name = "River"
		var pm := PlaneMesh.new()
		pm.size = Vector2(RIVER_REACH * 2.0, r1 - r0 + 2.0)
		water.mesh = pm
		var wm := StandardMaterial3D.new()
		wm.albedo_color = Color(0.12, 0.22, 0.26)
		wm.roughness = 0.08
		wm.metallic = 0.2
		water.material_override = wm
		water.transform = Transform3D(Basis(right, Vector3.UP, -fwd), c)
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_adopt(water)
		# Ściany brzegów: od ziemi (y terenu przy drodze ~ ROAD_Y - 1) do wody.
		var ground_y := road_y - HighwayGenerator.ROAD_Y
		var bank := _flat_mat("river_bank", Color(0.36, 0.30, 0.22), 1.0)
		for side in [-1.0, 1.0]:
			var wall := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(RIVER_REACH * 2.0, ground_y - water_y + 0.5, 0.4)
			bm.material = bank
			wall.mesh = bm
			wall.transform = Transform3D(Basis(right, Vector3.UP, -fwd),
					c + fwd * (side * (r1 - r0) * 0.5) + Vector3.UP * ((ground_y - water_y) * 0.5 - 0.25))
			wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_adopt(wall)
