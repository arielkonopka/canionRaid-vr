extends RefCounted
class_name TrapPlan

## Pułapki złej inżynierii ruchu z kodu odcinka (bajt b2 SegmentCode) - etap 4
## urozmaiceń (zlecenie: docs/agent/inbox/2026-11-16-etap4-pulapki.md).
##
## Czysta logika jak StructurePlan / SectionPlan: gdzie jest pułapka, jak
## silna i jak zapowiedziana - funkcja ziarna i dystansu, bez sceny.
## Odpowiednik w Pythonie: tools/trap_plan_sim.py (bez HighwayPlan).
##
## POZIOM (trap_level 0-3, z SegmentCode: do km 30 najwyżej 1, do km 100
## najwyżej 2, w build/fade najwyżej 1) to dwie rzeczy naraz:
##   - zapowiedź: znak SIGN_DIST[poziom] m przed pułapką (300 / 150 / 60 m),
##     na poziomie 3 też znak, ale późno - SIGN_LATE 60 m (SIGN_AT_3 = true,
##     decyzja użytkownika 2026-11-17: "zawsze znak, najwyżej późno");
##     do tego naturalna zapowiedź, która jest ZAWSZE (rękaw wiatru, widoczny szczyt i światła
##     awaryjne, ciemna plama, pachołki, belka z wysokością);
##   - siła: tabele niżej (promień łuku, odstęp drzew, podmuch...).
##
## Pułapki 4a (HANDLED): 0 łuk po prostej, 1 zwężenie za tunelem, 6 korek
## za szczytem, 7 niski wiadukt, 9 drzewa przy jezdni, 10 wąski most,
## 11 boczny wiatr, 12 zmiana nawierzchni, 13 roboty (trudniejsze),
## 14 znak kłamie. 4b: 8 przejazd kolejowy (na 1+1). 2-5 węzły - 4c (tu: brak).
## Pułapka, której budowla / przekrój nie powstały (biom, miasto, odstęp),
## przepada.

const SEG_LEN := SegmentCode.SEG_LEN
const WIDTH := HighwayGenerator.WIDTH
const SIGN_DIST := [300.0, 150.0, 60.0, -1.0]
## true = na poziomie 3 znak późno (SIGN_LATE) zamiast braku znaku.
const SIGN_AT_3 := true
const SIGN_LATE := 60.0
const HANDLED := [0, 1, 6, 7, 8, 9, 10, 11, 12, 13, 14]

const CURVE_R := [450.0, 350.0, 280.0, 220.0]
const CURVE_TIGHTEN := 0.7
const STRAIGHT_BEFORE := 1500.0
## Łuk pułapki: kurs do MAX_YAW + tyle od startu (kierunek ze znaku), kąt
## co najmniej CURVE_MIN_ANG, każda połowa (r i r_end) co najmniej
## CURVE_MIN_LEN, między nimi przejściówka do CURVE_EASE_MID m (połowa
## sumy krzywizn - bez skoku r -> r_end, przegląd PR #116).
const CURVE_YAW_EXTRA := 20.0
const CURVE_MIN_ANG := 10.0
const CURVE_MIN_LEN := 10.0
const CURVE_EASE_MID := 30.0
const LIE_R := 180.0
const LIE_TABLET := 120.0
const DROP_GAP := [300.0, 200.0, 120.0, 60.0]
const QUEUE_GAP := [400.0, 250.0, 150.0, 80.0]
const QUEUE_LEN := [150.0, 200.0, 250.0, 300.0]
const CLEAR := [4.6, 4.4, 4.2, 4.0]
const TREE_OFF := [3.0, 2.0, 1.2, 0.8]
const TREE_STEP := 12.0
const BRIDGE_LANE := [3.75, 3.5, 3.25, 3.0]
## Skos zwężenia przed wąskim mostem i za nim: L = W * S (SectionPlan.taper_len)
## dla przesunięcia krawędzi przy 140 km/h (most poza miastem) - 163-228 m.
const BRIDGE_V := 140.0
const GUST := [6.0, 9.0, 12.0, 15.0]
const PATCH_LEN := [30.0, 50.0, 80.0, 120.0]
const PATCH_GRIP := [0.85, 0.75, 0.6, 0.5]
const PATCH_KIND := ["milled", "oil", "ruts", "gravel"]
const WORKS_TAPER := [1.0, 0.8, 0.6, 0.45]
const WINDSOCK_STEP := 300.0
## traps(): tyle odcinków wstecz - korek (6) za szczytem podjazdu z odcinka k
## leży do ~4,5 km dalej (podjazd do 3,6 km).
const LOOKBACK := 4
## Zapas gust_zone [m] (traps() widzi pułapki do 400 m przed d).
const GUST_REACH := 350.0
## 8 przejazd kolejowy (etap 4b; rozpoznanie outbox 2026-12-18-etap4bc,
## decyzje inbox 2026-12-18-etap4bc-decyzje). Na drodze 1+1 (strefa 4),
## w pełnym przekroju: XING_IN za skosem wejścia, XING_OUT przed skosem
## wyjścia (kolejka aut z naprzeciwka), XING_FREE bez budowli wokół.
## Ograniczenie wg poziomu (-1 = bez zmiany, 90 strefy) od XING_LIMIT_AT
## przed torem do XING_EDGE za nim.
const XING_LIMIT := [50.0, 70.0, -1.0, -1.0]
const XING_LIMIT_AT := 250.0
const XING_EDGE := 30.0
const XING_IN := 350.0
const XING_OUT := 200.0
const XING_FREE := 400.0
const XING_GAP := 1000.0
## Garb (łuk pionowy, kosinus) [m]: odrywa auto przy limicie tylko na
## poziomach 2-3 (decyzja: na 0-1 łagodny). 10 cm na 16 m przy 70 km/h
## to ~3 m/s² w pionie; 20-30 cm na 8 m przy 90 km/h - kilka g.
const XING_HUMP := [0.0, 0.10, 0.20, 0.30]
const XING_HUMP_LEN := [0.0, 16.0, 8.0, 8.0]
## Kąt toru do osi drogi [°] (90 = prostopadle).
const XING_ANGLE := [90.0, 75.0, 60.0, 45.0]
## Zapory: "full" pełne (obie strony całej jezdni), "half" półzapory
## (tylko prawy pas każdego kierunku - da się objechać slalomem; bez
## sztucznych blokad i punktów), "" brak.
const XING_GATES := ["full", "half", "", ""]
const XING_LIGHTS := [true, true, true, false]
## Czoło pociągu na drodze tyle sekund po włączeniu świateł (poziom 3: bez
## świateł, tylko gwizd XING_WHISTLE s przed).
const XING_WARN := [25.0, 18.0, 12.0, 0.0]
const XING_WHISTLE := 8.0
## Widoczność toru: 0 otwarta, 1 budka przy torze, 2 budka i zarośla 40 m
## od toru (szczyt przed przejazdem z rozpoznania - odłożony: zmiana
## profilu terenu), 3 zarośla do 20 m od toru.
const XING_BUSH := [-1.0, -1.0, 40.0, 20.0]
## Pociąg na przejeździe w tylu % przypadków (decyzja: deterministycznie
## z kodu odcinka), zgrany z graczem jak na wiadukcie.
const TRAIN_P := [50, 70, 85, 100]
## Przejazd z odcinka zaczynającego się przed SegmentCode.XING_FIRST km zawsze
## z pociągiem - pierwsze spotkanie ma pokazać pociąg (scalenie z gęstością
## 2026-12-20). Liczone od początku odcinka, jak wymuszenie w SegmentCode, bo
## tor może stanąć na końcu pełnego przekroju już za XING_FIRST km.
## Słupki G-1a/b/c przed przejazdem [m] (poziomy 0-2).
const G1_AT := [150.0, 100.0, 50.0]
## Geometria przejazdu (scena, boty): pół szerokości jezdni 1+1 w pełnym
## przekroju, szerokość płyt przejazdu w poprzek toru, zapas linii zapór.
const XING_HW := 4.0
const XING_PLATE := 3.2
const XING_GATE_GAP := 3.0
## Znak zapowiedzi pułapki ("" = bez znaku; 0 i 14: A-1 w prawo / A-2 w lewo).
const SIGN := {1: "A-12", 6: "A-30", 7: "B-16", 8: "A-9", 9: "", 10: "A-12c", 11: "A-19", 12: "A-15", 13: ""}

var code: SegmentCode
var structures: StructurePlan
var sections: SectionPlan
var _cache := {}
## Wąskie mosty (10) zachodzące skosem na odcinek k: k -> [pułapki] (bridge_w
## co klatkę bez alokacji - lanes_at, pozy aut).
var _nb_k := {}
## Pułapki skreślone przez generator (łuk się nie zmieścił przy
## rzeczywistym kursie) - bez znaków i tablic (przegląd PR #116: "znak bez łuku").
var _dropped := {}


func _init(p_code: SegmentCode, p_structures: StructurePlan, p_sections: SectionPlan) -> void:
	code = p_code
	structures = p_structures
	sections = p_sections


static func sign_dist(level: int) -> float:
	if level == 3 and SIGN_AT_3:
		return SIGN_LATE
	return float(SIGN_DIST[level])


## Pułapka odcinka k albo {}. Pola: k, trap, level, d (miejsce pułapki) +
## pola rodzaju: 0/14 r, r_end, dir (+1 w prawo), angle [°], tablet (14);
## 1 drop_start (początek skosu zwężenia), glare; 6 queue_end (tył korka),
## queue_start, hazards; 7 clear; 9 end, tree_off; 10 end, lane_w,
## shoulder, taper (skos przed d i za end); 11 end, gust; 12 end, grip,
## kind; 13 end, taper_k, late_arrow, ghost_lines; 8 limit (-1 bez zmiany),
## hump, hump_len, angle (kąt toru [°], skew +1/-1 - w którą stronę),
## gates, lights, warn, whistle, bush, train, freight, train_dir.
func trap(k: int) -> Dictionary:
	if _dropped.has(k):
		return {}
	return _raw(k)


## Pułapka k bez skreśleń generatora - do reguł sąsiedztwa w _make, żeby
## plan nie zależał od tego, czy sąsiad został już skreślony (kolejność
## budowy kawałków, cache); jak w tools/trap_plan_sim.py.
func _raw(k: int) -> Dictionary:
	if not _cache.has(k):
		_cache[k] = _make(k)
	return _cache[k]


## Generator skreśla pułapkę k (łuk 0 / 14 nie mieści się przy kursie, jaki
## trasa ma na prostej przed nim). Wołane na początku prostej
## STRAIGHT_BEFORE - przed budową kawałka ze znakiem.
func drop(k: int) -> void:
	_dropped[k] = true


## Kształt łuku pułapki 0 / 14 przy kursie `yaw` [rad] na jego początku:
## {"ang", "l", "mid", "len"} albo {} (nie mieści się). Odcinki: wejście
## EASE (połowa k1), l (k1), mid (średnia k1 i k2), l (k2), wyjście EASE
## (połowa k2); druga połowa łuku (po długości) ciaśniej.
static func curve_shape(tr: Dictionary, yaw := 0.0) -> Dictionary:
	var dir := float(tr["dir"])
	var ang := minf(deg_to_rad(float(tr["angle"])),
			HighwayGenerator.MAX_YAW + deg_to_rad(CURVE_YAW_EXTRA) - dir * yaw)
	var ks := 1.0 / float(tr["r"]) + 1.0 / float(tr["r_end"])
	var half := ang / ks - HighwayGenerator.EASE * 0.5        # l + mid / 2
	var mid := 0.0
	if not is_equal_approx(float(tr["r"]), float(tr["r_end"])):
		mid = clampf(2.0 * (half - CURVE_MIN_LEN), 0.0, CURVE_EASE_MID)
	var l := half - mid * 0.5
	if ang < deg_to_rad(CURVE_MIN_ANG) or l < CURVE_MIN_LEN:
		return {}
	return {"ang": ang, "l": l, "mid": mid, "len": 2.0 * l + mid + 2.0 * HighwayGenerator.EASE}


func _structure_in(k: int, kind: int) -> Dictionary:
	for z in structures.zones(float(k) * SEG_LEN, float(k + 1) * SEG_LEN):
		if int(z["structure"]) == kind and float(z["start"]) >= float(k) * SEG_LEN \
				and float(z["start"]) < float(k + 1) * SEG_LEN:
			return z
	return {}


func _make(k: int) -> Dictionary:
	var seg := code.segment(k)
	var t := int(seg["trap"])
	var lvl := int(seg["trap_level"])
	var v := int(seg["variant"])
	if not (t in HANDLED):
		return {}
	var base := (float(k) + (float(seg["trap_at"]) + 0.5) / 4.0) * SEG_LEN
	# Łuk (0, 14) i plama (12): pierwsze wolne miejsce z czterech ćwiartek
	# odcinka, od trap_at (zawsze to samo dla kodu).
	var bases: Array[float] = []
	for i in 4:
		bases.append((float(k) + (float((int(seg["trap_at"]) + i) % 4) + 0.5) / 4.0) * SEG_LEN)
	var tr := {"k": k, "trap": t, "level": lvl}
	match t:
		1:
			var z := _structure_in(k, 1)
			if z.is_empty():
				return {}
			# Strefa zwężenia mogła przepaść (plan trasy: stacja, miasto) - bez
			# niej to nie pułapka (trasa 32, 2026-12-19: znak A-12 bez zwężenia).
			# Bez StructurePlan w SectionPlan (Python, testy) strefa nie zna
			# tunelu - tam bez sprawdzenia, jak w tools/trap_plan_sim.py.
			if sections.structures != null:
				var sz := sections.zone(k)
				if sz.is_empty() or int(sz.get("trap", -1)) != 1:
					return {}
			tr["d"] = float(z["end"])
			tr["drop_start"] = float(z["end"]) + float(DROP_GAP[lvl])
			tr["glare"] = true
		6:
			# Podjazd odcinka k (SegmentCode wymusza go pułapką 6, 2026-12-19;
			# wcześniej tylko podjazd, który przypadkiem kończył się w k - 5%
			# korków powstawało). Jeden na odcinek, więc bez dwóch korków
			# w jednym miejscu (przegląd PR #114).
			var z := _structure_in(k, 4)
			if z.is_empty():
				return {}
			var q_end := float(z["end"]) + float(QUEUE_GAP[lvl])
			tr["d"] = float(z["end"])
			tr["queue_end"] = q_end
			tr["queue_start"] = q_end + float(QUEUE_LEN[lvl])
			tr["hazards"] = lvl <= 2
		7:
			var z := _structure_in(k, 3)
			if z.is_empty():
				return {}
			tr["d"] = float(z["start"])
			tr["clear"] = CLEAR[lvl]
		10:
			var z := _structure_in(k, 2)
			if z.is_empty():
				return {}
			var tp := SectionPlan.taper_len((WIDTH - 2.0 * float(BRIDGE_LANE[lvl])) * 0.5, BRIDGE_V)
			# Skos i pomost poza strefami przekrojów (inaczej szerokość jezdni
			# skakałaby na granicy strefy, a znak by kłamał) - przepada.
			var a := float(z["start"]) - tp - 50.0
			var b := float(z["end"]) + tp + 50.0
			for sz in sections.zones(a, b):
				if float(sz["end"]) > a and float(sz["start"]) < b:
					return {}
			tr["d"] = float(z["start"])
			tr["end"] = float(z["end"])
			tr["lane_w"] = BRIDGE_LANE[lvl]
			tr["shoulder"] = false
			tr["taper"] = tp
		11:
			var z := _structure_in(k, 6)
			if z.is_empty():
				return {}
			tr["d"] = float(z["start"])
			tr["end"] = float(z["end"])
			tr["gust"] = GUST[lvl]
		8:
			# Strefa 1+1 zachodząca na odcinek k, tor w jej pełnym przekroju
			# najbliżej miejsca pułapki (base); budowla w pobliżu (most,
			# tunel) albo przejazd z odcinka wcześniej bliżej niż XING_GAP -
			# przepada.
			var z := {}
			var k0 := float(k) * SEG_LEN
			for c in sections.zones(k0, k0 + SEG_LEN):
				if int(c["section"]) == 4 and float(c["end"]) > k0 and float(c["start"]) < k0 + SEG_LEN:
					z = c
			if z.is_empty():
				return {}
			var lo := float(z["start"]) + float(z["t_in"]) + XING_IN
			var hi := float(z["end"]) - float(z["t_out"]) - XING_OUT
			if lo > hi:
				return {}
			# Miejsce pułapki, a gdy przy nim budowla albo poprzedni przejazd -
			# początek, koniec i środek pełnego przekroju (scalenie z gęstością
			# 2026-12-20: z samym miejscem pułapki ~60% przejazdów przepadało).
			var pv := _raw(k - 1) if k >= 1 else {}
			var dx := NAN
			for x in [clampf(base, lo, hi), lo, hi, (lo + hi) * 0.5]:
				var free := true
				for c in structures.zones(x - XING_FREE, x + XING_FREE):
					if float(c["end"]) > x - XING_FREE and float(c["start"]) < x + XING_FREE:
						free = false
				if free and not (not pv.is_empty() and int(pv["trap"]) == 8 and x - float(pv["d"]) < XING_GAP):
					dx = x
					break
			if is_nan(dx):
				return {}
			tr["d"] = dx
			tr["limit"] = XING_LIMIT[lvl]
			tr["hump"] = XING_HUMP[lvl]
			tr["hump_len"] = XING_HUMP_LEN[lvl]
			tr["angle"] = XING_ANGLE[lvl]
			tr["skew"] = 1 if (v & 1) != 0 else -1
			tr["gates"] = XING_GATES[lvl]
			tr["lights"] = XING_LIGHTS[lvl]
			tr["warn"] = XING_WARN[lvl]
			tr["whistle"] = XING_WHISTLE
			tr["bush"] = XING_BUSH[lvl]
			tr["train"] = SegmentCode._mix(0x7A1B0A8D, int(seg["code"])) % 100 < int(TRAIN_P[lvl]) \
					or float(k) * SEG_LEN < SegmentCode.XING_FIRST * 1000.0
			tr["freight"] = (v & 2) != 0
			tr["train_dir"] = 1 if (v & 4) != 0 else -1
		9, 13:
			var z := sections.zone(k)
			if z.is_empty() or int(z["section"]) != (4 if t == 9 else 6):
				return {}
			if t == 9:
				tr["d"] = float(z["start"]) + float(z["t_in"])
				tr["end"] = float(z["end"]) - float(z["t_out"])
				tr["tree_off"] = TREE_OFF[lvl]
			else:
				tr["d"] = float(z["start"])
				tr["end"] = float(z["end"])
				tr["taper_k"] = WORKS_TAPER[lvl]
				tr["late_arrow"] = lvl >= 1
				tr["ghost_lines"] = lvl >= 2
		0, 14:
			base = NAN
			for b in bases:
				if not _busy(b - STRAIGHT_BEFORE, b + 500.0) and not _plan_busy(b - STRAIGHT_BEFORE, b + 550.0):
					base = b
					break
			if is_nan(base):
				return {}
			# Łuk wcześniej niż prosta przed tym (+ długość łuku) - ten przepada.
			for j in [1, 2]:
				var pr := _raw(k - j) if k >= j else {}
				if not pr.is_empty() and int(pr["trap"]) in [0, 14] \
						and float(pr["d"]) > base - STRAIGHT_BEFORE - 500.0:
					return {}
			var r: float = CURVE_R[lvl] if t == 0 else LIE_R
			tr["d"] = base
			tr["r"] = r
			tr["r_end"] = r * CURVE_TIGHTEN if t == 0 else r
			tr["dir"] = 1 if (v & 4) != 0 else -1
			tr["angle"] = 25.0 + 5.0 * float(v & 3)
			if t == 14:
				tr["tablet"] = LIE_TABLET
			# Nie mieści się nawet przy kursie 0 (przegląd PR #116: znak bez
			# łuku) - bez pułapki. Kurs na trasie sprawdza generator (drop).
			if curve_shape(tr).is_empty():
				return {}
		12:
			base = NAN
			for b in bases:
				# Nie w mieście ani w stopniowaniu przed nim (przegląd gęstości:
				# plama ze znakiem A-15 w strefie 30-70 km/h - tam to nie
				# pułapka). Bez planu (Python, testy) jak dotąd.
				if not _busy(b - 100.0, b + 200.0) \
						and not _slow_zone(b - sign_dist(lvl) - 300.0, b + float(PATCH_LEN[lvl]) + 300.0):
					base = b
					break
			if is_nan(base):
				return {}
			# Plama tuż za łukiem pułapki z odcinka wcześniej - przepada.
			var pc := _raw(k - 1) if k >= 1 else {}
			if not pc.is_empty() and int(pc["trap"]) in [0, 14] and float(pc["d"]) + 500.0 > base - 100.0:
				return {}
			tr["d"] = base
			tr["end"] = base + float(PATCH_LEN[lvl])
			tr["grip"] = PATCH_GRIP[lvl]
			tr["kind"] = PATCH_KIND[v & 3]
	return tr


## Budowla albo strefa przekroju w [d0, d1] (tam łuk / plama się nie mieści).
func _busy(d0: float, d1: float) -> bool:
	if not structures.zones(d0, d1).is_empty():
		return true
	for z in sections.zones(d0, d1):
		if float(z["end"]) > d0 and float(z["start"]) < d1:
			return true
	return false


## Plan trasy (bez niego - Python, testy): zmiana ograniczenia, stacja
## i warsztat (ze znakiem zjazdu SERVICE_SIGN_DIST przed), skocznia
## w [d0, d1]. Tam generator dzieli odcinki albo kładzie moduł przez
## znacznik łuku. Także miasto: łuk pułapki to zakręt autostrady przy
## 140 km/h, w mieście (30 km/h) nie jest pułapką. Małe miasto (1 km)
## łapały już zmiany ograniczenia, duże (5 km) mieściło całe okno łuku
## bez zmiany - łuk poziomu 3 w km 102 trasy 997 (trap_drive_test -- luk3).
func _plan_busy(d0: float, d1: float) -> bool:
	var p: HighwayPlan = structures.plan if structures else null
	if p == null:
		return false
	var d1s := d1 + TrackGenerator.SERVICE_SIGN_DIST
	return not (p.limit_changes(d0, d1).is_empty() and p.stations_between(d0, d1s).is_empty()
			and p.workshops_between(d0, d1s).is_empty() and p.jumps_between(d0, d1).is_empty()
			and p.cities_between(d0, d1).is_empty())


## Miasto albo ograniczenie przed nim w [d0, d1] (bez planu - nie).
## Stopniowanie maleje w stronę miasta, więc wystarczą oba końce.
func _slow_zone(d0: float, d1: float) -> bool:
	var p: HighwayPlan = structures.plan if structures else null
	return p != null and (not p.cities_between(d0, d1).is_empty()
			or p.limit_at(d0) < HighwayPlan.LIMIT_HIGHWAY or p.limit_at(d1) < HighwayPlan.LIMIT_HIGHWAY)


## Pułapki, których zapowiedź albo treść wypada w [d0, d1).
func traps(d0: float, d1: float) -> Array:
	var out := []
	for k in range(maxi(int(floor(d0 / SEG_LEN)) - LOOKBACK, 0), int(floor(d1 / SEG_LEN)) + 2):
		var tr := trap(k)
		# Najdalszy punkt pułapki (przegląd PR #114: światła korka i skos
		# zwężenia leżą za "d" / "end").
		if tr.is_empty():
			continue
		var far := maxf(float(tr.get("end", tr["d"])), maxf(float(tr.get("queue_start", 0.0)), float(tr.get("drop_start", 0.0))))
		# Najbliższy: skos wąskiego mostu (10) przed "d", znak przed skosem.
		var near := float(tr["d"]) - float(tr.get("taper", 0.0))
		if int(tr["trap"]) == 8:
			far = float(tr["d"]) + XING_EDGE
			near = float(tr["d"]) - XING_LIMIT_AT
		if far >= d0 - 400.0 and near - 400.0 < d1:
			out.append(tr)
	return out


## Znaki i naturalne zapowiedzi [{"d", "x", "kind"}] posortowane po d.
## kind: znak ("A-1", "A-2", "A-12", "A-12c", "A-15", "A-19", "A-30",
## "B-16"), "tablet_120" (tabliczka z prędkością pod znakiem), "U-3"
## (tablice kierujące na łuku), "clearance_bar" (belka z wysokością na
## pomoście), "hazard_lights" (tył korka miga), "windsock", "patch_<kind>"
## (widoczna plama), "tree" (z kolizją); 8: "A-9" (z zaporami) / "A-10"
## (bez), "A-11a" (garb), "G-1a/b/c" (słupki), "crossing" (przejazd:
## tor, płyty, zapory, światła, krzyże G-3). x jak SectionPlan.lanes_at.
func items(d0: float, d1: float) -> Array:
	var out := []
	for tr in traps(d0, d1):
		for it in _items(tr):
			if float(it["d"]) >= d0 and float(it["d"]) < d1:
				out.append(it)
	out.sort_custom(func(a, b):
		return float(a["d"]) < float(b["d"]) or (float(a["d"]) == float(b["d"]) and float(a["x"]) < float(b["x"])))
	return out


func _items(tr: Dictionary) -> Array:
	var t := int(tr["trap"])
	var lvl := int(tr["level"])
	var d := float(tr["d"])
	var sd := sign_dist(lvl)
	var right := WIDTH * 0.5 + 1.0
	var out := []
	var sign := ""
	if t == 0 or t == 14:
		sign = "A-1" if int(tr["dir"]) > 0 else "A-2"
	elif t == 8:
		sign = "A-9" if String(tr["gates"]) != "" else "A-10"
	else:
		sign = String(SIGN.get(t, ""))
	if t == 14:
		out.append({"d": d - float(SIGN_DIST[0]), "x": right, "kind": sign})
		out.append({"d": d - float(SIGN_DIST[0]), "x": right, "kind": "tablet_%d" % int(tr["tablet"])})
		return out
	if sign != "" and sd >= 0.0:
		# Przed skosem zwężenia (1, 10), nie przed samym zwężeniem.
		var at := float(tr["drop_start"]) if t == 1 else float(tr.get("queue_end", d)) - float(tr.get("taper", 0.0))
		out.append({"d": at - sd, "x": right, "kind": sign})
	match t:
		8:
			if float(tr["hump"]) > 0.0:
				out.append({"d": d - sd - 20.0, "x": right, "kind": "A-11a"})
			if lvl <= 2:
				for i in G1_AT.size():
					out.append({"d": d - float(G1_AT[i]), "x": right, "kind": "G-1" + "abc"[i]})
			out.append({"d": d, "x": 0.0, "kind": "crossing"})
		7:
			out.append({"d": d, "x": 0.0, "kind": "clearance_bar"})
		0:
			for i in 6:
				out.append({"d": d + 20.0 + 25.0 * float(i), "x": -right if int(tr["dir"]) > 0 else right, "kind": "U-3"})
		6:
			if bool(tr["hazards"]):
				out.append({"d": float(tr["queue_end"]), "x": 0.0, "kind": "hazard_lights"})
		11:
			var dd := d
			while dd < float(tr["end"]):
				out.append({"d": dd, "x": right + 1.0, "kind": "windsock"})
				dd += WINDSOCK_STEP
		12:
			out.append({"d": d, "x": 0.0, "kind": "patch_" + String(tr["kind"])})
		9:
			var dd := d
			while dd < float(tr["end"]):
				for x in [-1.0, 1.0]:
					out.append({"d": dd, "x": x * (4.0 + float(tr["tree_off"])), "kind": "tree"})
				dd += TREE_STEP
	return out


## Plama (pułapka 12) w miejscu d: {"kind", "grip"} albo {}.
func surface_at(d: float) -> Dictionary:
	for tr in traps(d, d + 0.001):
		if int(tr["trap"]) == 12 and d >= float(tr["d"]) and d < float(tr["end"]):
			return {"kind": tr["kind"], "grip": tr["grip"]}
	return {}


## Szerokość jezdni na wąskim moście (pułapka 10) w miejscu d albo NAN:
## na pomoście 2 x lane_w (bez poboczy), na skosie (taper przed i za)
## smoothstep od WIDTH - jak StuntTrack wewnątrz odcinka (generator dzieli
## w punktach skosu). Rozkład pasów z szerokości - HighwayGenerator.lane_center.
func bridge_w(d: float) -> float:
	var k := int(floor(d / SEG_LEN))
	if not _nb_k.has(k):
		var lst := []
		for t in traps(k * SEG_LEN, (k + 1) * SEG_LEN):
			if int(t["trap"]) == 10 and float(t["d"]) - float(t["taper"]) < (k + 1) * SEG_LEN \
					and float(t["end"]) + float(t["taper"]) > k * SEG_LEN:
				lst.append(t)
		_nb_k[k] = lst
	for tr in _nb_k[k]:
		var tp := float(tr["taper"])
		var a := float(tr["d"]) - tp
		var b := float(tr["end"]) + tp
		if d >= a and d < b:
			var f := smoothstep(0.0, 1.0, minf((d - a) / tp, (b - d) / tp))
			return WIDTH - (WIDTH - 2.0 * float(tr["lane_w"])) * f
	return NAN


## Wiatr boczny [m/s, + w prawo względem kierunku jazdy] na estakadzie
## z pułapką 11 w chwili t [s]; 0 gdzie indziej. Porywy: dwa sinusy (7 i 2,3 s)
## z fazą z hasha, zawsze 0..gust, łagodnie na brzegach (100 m).
func gust(d: float, t: float) -> float:
	for tr in traps(d, d + 0.001):
		if int(tr["trap"]) == 11 and d >= float(tr["d"]) and d < float(tr["end"]):
			return gust_in(tr, d, t)
	return 0.0


## Jak gust(), ale dla znanej pułapki 11 (bez szukania - bez alokacji; do
## kroku fizyki). Poza [d, end) pułapki 0.
static func gust_in(tr: Dictionary, d: float, t: float) -> float:
	if d < float(tr["d"]) or d >= float(tr["end"]):
		return 0.0
	var ph := float(SegmentCode._mix(0x51ED270B, int(tr["k"]))) / 4294967296.0 * TAU
	var s := 0.5 + 0.35 * sin(TAU * t / 7.0 + ph) + 0.15 * sin(TAU * t / 2.3 + 2.0 * ph)
	var edge := minf(1.0, minf((d - float(tr["d"])) / 100.0, (float(tr["end"]) - d) / 100.0))
	var side := 1.0 if int(tr["k"]) % 2 == 0 else -1.0
	return side * float(tr["gust"]) * maxf(s, 0.0) * edge


## Pułapka 11 do trzymania przez auto (liczy gust_in co krok): ta, w której
## strefie leży d, inaczej najbliższa przed d (do GUST_REACH), inaczej
## najbliższa za d (do GUST_REACH), albo {}.
func gust_zone(d: float) -> Dictionary:
	var ahead := {}
	var behind := {}
	for tr in traps(d, d + 0.001):
		if int(tr["trap"]) != 11:
			continue
		var a := float(tr["d"])
		var e := float(tr["end"])
		if d >= a and d < e:
			return tr
		if d < a and a - d <= GUST_REACH and (ahead.is_empty() or a < float(ahead["d"])):
			ahead = tr
		elif d >= e and d - e < GUST_REACH and (behind.is_empty() or e > float(behind["end"])):
			behind = tr
	return ahead if not ahead.is_empty() else behind


## Przejazd kolejowy (pułapka 8), na którego obszar (od XING_LIMIT_AT przed
## do XING_EDGE za torem) wypada d, albo {}.
func crossing_at(d: float) -> Dictionary:
	for tr in traps(d, d + 0.001):
		if int(tr["trap"]) == 8 and d >= float(tr["d"]) - XING_LIMIT_AT and d < float(tr["d"]) + XING_EDGE:
			return tr
	return {}


## Ograniczenie przed przejazdem (pułapka 8, poziomy 0-1) albo INF.
func limit_at(d: float) -> float:
	var tr := crossing_at(d)
	if tr.is_empty() or float(tr["limit"]) <= 0.0:
		return INF
	return float(tr["limit"])


## Punkty, w których generator dzieli odcinki przy przejeździe: początek
## ograniczenia, krawędzie obszaru przejazdu (garb w środku jednego odcinka
## generatora - kawałek trasy nie kończy się na garbie) i granice garbu.
static func crossing_marks(tr: Dictionary) -> Array:
	var d := float(tr["d"])
	var out := [d - XING_EDGE, d + XING_EDGE]
	if float(tr["limit"]) > 0.0:
		out.append(d - XING_LIMIT_AT)
	if float(tr["hump"]) > 0.0:
		out.append(d - float(tr["hump_len"]) * 0.5)
		out.append(d + float(tr["hump_len"]) * 0.5)
	out.sort()
	return out


## Garb przejazdu w d: {"a" (początek), "len", "h"} albo {}. Profil:
## h * (1 - cos(2 pi u)) / 2, u = (d - a) / len (StuntTrack.sample_segments).
func hump_at(d: float) -> Dictionary:
	var tr := crossing_at(d)
	if tr.is_empty() or float(tr["hump"]) <= 0.0:
		return {}
	var a := float(tr["d"]) - float(tr["hump_len"]) * 0.5
	if d < a or d > a + float(tr["hump_len"]):
		return {}
	return {"a": a, "len": float(tr["hump_len"]), "h": float(tr["hump"])}


## Wysokość garbu [m] w d przy znanym garbie (hump_at).
static func hump_y(hp: Dictionary, d: float) -> float:
	if hp.is_empty():
		return 0.0
	var u := clampf((d - float(hp["a"])) / float(hp["len"]), 0.0, 1.0)
	return float(hp["h"]) * 0.5 * (1.0 - cos(TAU * u))


## Linia zapór (i postoju aut) od osi toru wzdłuż drogi [m]: tor ukośny
## nad jezdnią 1+1, połowa płyt i zapas XING_GATE_GAP.
static func crossing_gate(tr: Dictionary) -> float:
	var a := deg_to_rad(float(tr["angle"]))
	return XING_HW * absf(cos(a) / sin(a)) + XING_PLATE * 0.5 / sin(a) + XING_GATE_GAP


## Bez barier (prawej, środkowej i lewej) do tylu m od osi toru wzdłuż
## drogi: bariera lewa jest ~16 m od osi naszej jezdni (< XING_EDGE).
static func crossing_gap(tr: Dictionary) -> float:
	var a := deg_to_rad(float(tr["angle"]))
	return 16.5 * absf(cos(a) / sin(a)) + 4.0 / sin(a) + 2.0
