extends Node
class_name BotDriver

## Sterownik bota - pustego, zdalnie sterowanego auta. Dziecko auta-bota.
##
## SPOKÓJ: prawy pas, prędkość = obowiązujące ograniczenie (z wyprzedzeniem
##   zwalnia przed niższym limitem i przed łukami), jak przepisowy kierowca.
## SZAŁ DROGOWY: po zderzeniu z autem gracza. Przyspiesza ponad limit,
##   celuje w auto gracza i taranuje; przednie światła pulsują na czerwono.
##   Uspokaja go wyłącznie przepisowa jazda gracza (prędkość <= limit +
##   5 km/h) - szał opada w ~6 s takiej jazdy, inaczej trwa.
## Zderzenia to zwykła fizyka dwóch brył - nic tu nie jest udawane.

## Parametry szału z menu "Szał drogowy botów" (GameSettings, czytane
## w _ready): ile sekund przepisowej jazdy gracza gasi szał, najkrótszy
## pościg po zderzeniu (dopiero potem przepisowa jazda uspokaja; <0 = szał
## nie mija nigdy), o ile km/h bot może przekroczyć ograniczenie (0 = bez
## limitu) i strategia.
var calm_time := 6.0
var min_rage_time := 10.0
var overspeed := 50.0
var strategy := "mixed"
## Strategie:
##   "block" - wyprzedza gracza innym pasem, zajeżdża mu drogę i gwałtownie
##             hamuje przed nim (impulsami co kilka sekund);
##   "ram"   - gwałtownie dojeżdża od tyłu i stuka w zderzak; gdy jest przed
##             graczem, zwalnia i zjeżdża z jego linii, żeby być za nim;
##   "pit"   - podjeżdża równolegle i uderza w tylny bok (manewr PIT);
##   "zigzag" - jedzie przed graczem od krawędzi do krawędzi, nie da się
##             go wyprzedzić;
##   "ambush" - wyprzedza, staje na poboczu i wyjeżdża graczowi przed maskę;
##   "pincer" - dwa boty w szale biorą gracza w kleszcze z obu boków
##             (bez partnera - jak "pit");
##   "mixed" - co 8-14 s losuje jedną z powyższych (domyślnie).
## Posiłki (rage_reinforce): gdy bot wpada w szał, boty w promieniu 400 m
## też wpadają.
const TACTICS := ["block", "ram", "pit", "zigzag", "ambush", "pincer"]
var reinforce := true
## Furia po wyprzedzeniu (użytkownik): bot wyprzedzony blisko (w poprzek
## < 6 m) z tym prawdopodobieństwem wpada w szał bez zderzenia; posiłki
## wzywa dopiero przy pierwszym kontakcie (_reinforced).
var overtake_chance := 0.25
var _reinforced := false
## Punktacja (ScoreKeeper w scenie jazdy): fazy ataku i obrażenia zadane.
## Liczone tylko w szale, ~10 Hz.
var _score_t := 0.0
var _attacking := false
var _atk_hit := false
var _atk_min_gap := INF
var _atk_tactic := ""
var _struct_before := 0.0
var _dmg_check_t := 0.0
var _prev_ahead := 0.0
## Daleko od gracza i bez szału bot jedzie "po szynie": zamrożony,
## przesuwany po torze z prędkością przepisową (bez fizyki - przy 20 autach
## Quest by nie wydolił). Fizyka wraca bliżej niż LOD_NEAR.
const LOD_FAR := 380.0
const LOD_NEAR := 320.0
var on_rail := false
## Waśń z innym botem (FeudDirector, inbox wasnie-na-autostradzie): cel
## pościgu zamiast gracza. null = gracz. Bez punktów i bez podbijania
## silnika - to nie jest pościg gracza.
var foe: StuntCar = null
## Żeton pościgu (xr_main, K = CHASE_TOKENS): fizykę w szale wymusza tylko
## bot z żetonem. Bez żetonu bot w szale może jechać po szynie (tempem
## pościgu) i dostaje żeton, gdy któryś się zwolni. Bez xr_main (testy)
## zawsze true.
var has_token := true
var _rage_on_player := false
## Pas na autostradzie (0 prawy, 1 lewy) - tryb Autostrada (TrafficZone).
var lane := 0
## Poziom szczegółowości z xr_main (BotLod.NEAR/MID/RAIL). -1 = bez BotLod
## (testy) - wtedy jak dawniej: szyna z progów LOD_FAR / LOD_NEAR.
var lod := -1
var _mid_acc := 0.0
var _mid_n := 0
var _rail_v := 0.0
var _rail_acc := 0.0                   # szyna liczona 30 razy na sekundę, nie 240
var _lane_off := 0.0
var _side := 1.0                       # strona dla kleszczy/PIT (-1 lewa, 1 prawa)
var _tactic := "ram"
var _tactic_t := 0.0
var _brake_pulse := 0.0                # >0: trwa hamowanie przed graczem
var _brake_cd := 0.0
const WINDOW_AHEAD := 180.0

var car: StuntCar
var player: StuntCar
var track
var main                               # scena jazdy (player_compliant(), lane info)
var dist := 0.0                        # dystans bota na trasie
var rage := 0.0                        # 0 = spokój, 1 = pełny szał
## Bot "ekstremista" (pomysł użytkownika 2026-11-12, inbox bot-ekstremista):
## jedzie maksymalną prędkością, trąbi i mruga długimi, nie zwalnia przed
## autami. Logika w ExtremistBrain; tu tylko wejścia i wyjścia.
var persona := ""
## Zdarzenia odcinka (SegmentEvents, inbox urozmaicenia-plan-i-kod-odcinka):
## speed_k - stały mnożnik prędkości spokojnej jazdy (korek, blokada,
## ciężarówka; wcześniej prędkość ze spawnu po chwili wracała do limitu),
## hold - stoi i czeka (zasadzka; zamrożony, bez szyny), event - nazwa
## zdarzenia (ruch TrafficZone go nie usuwa i nie liczy do gęstości).
var speed_k := 1.0
## Auto przed botem na jego drodze (spokojna jazda trzyma odstęp; bez tego
## w zwężeniu do jednego pasa boty najeżdżały na siebie): odstęp [m]
## i prędkość [m/s]; INF - wolno.
var _lead_gap := INF
var _lead_v := 0.0
## Auto obok na pasie, na który bot zjeżdża - czeka z ruchem w bok.
var _side_block := false
## Skocznia wąwozu przed botem: dystans początku rampy i prędkość potrzebna
## u jej podstawy (meta.jump.v_bottom) [m/s]; INF - brak w oknie.
var _jump_d := INF
var _jump_v := 0.0
var hold := false
var event := ""
var brain: ExtremistBrain
var _x_lanes_t := 0.0
var _x_ctx := {}
var _x_out := {}
var _x_horn := false
const EXTREMIST_RAIL_V := 70.0        # [m/s] na szynie (poza wzrokiem) - jego maks.
var flipped_time := 0.0
var rage_time := 0.0                   # od ostatniego zderzenia [s]
## Wychodzenie z utknięcia (np. obrócony po zderzeniu, przodem w ścianie):
## cofanie z kołami skręconymi przeciwnie, potem znów do przodu.
var _stuck_t := 0.0
var _reverse_t := 0.0
var _reverse_steer := 0.0
var _horn: AudioStreamPlayer3D
var _horn_timer := 0.0

var _window: Array = []
## Profil prędkości okna, liczony raz przy odświeżeniu (było: dwie prawie
## identyczne pętle po słownikach co krok - _calm_speed i _curve_speed).
## Co PROF_STEP próbek: [dystans, limit² (m/s)², vc² przy 0,6 g, vc² przy 0,7 g].
var _prof := PackedFloat32Array()
const PROF_STEP := 4
const PROF_SPAN := 12            # próbki do kąta łuku (~12 m)
## Indeks najbliższej próbki z poprzedniego kroku (szukanie lokalne).
var _win_hint := 0
var _lights_on := false
var _window_timer := 0.0

## Wejście w szał jak u kierowcy, a nie skok sterowania (użytkownik
## 2026-11-11: po klaksonie boty często traciły panowanie, czasem rozbijały
## się same). Przyczyny: rage = 1 od razu przestawiało cel w poprzek drogi
## o pas albo więcej i prędkość docelową o +30..45 km/h, a wzmocnienie
## odchyłki toru (0,22 /m) nie zależało od prędkości - przy 100 km/h 1 m
## błędu dawał skręt na ~2 g. Teraz: czas reakcji, narastanie agresji,
## płynny cel toru i skręt toru ograniczony przyczepnością. To umiejętność
## kierowcy, nie ukryta pomoc w oponach (te są takie same jak u gracza).
const RAGE_REACT := 0.5          # [s] czas reakcji przed manewrem
const RAGE_RAMP := 1.5           # [s] narastanie od spokoju do pełnego szału
## Najszybsze przesuwanie celu w poprzek drogi [m/s]: zmiana pasa 3,5 m
## w ~1,8 s (szczyt ~0,7 g przy sinusoidzie) - ostro, ale do opanowania.
const LAT_RATE := 2.0
## Ułamek przyczepności (μ·g) na zmianę toru ponad to, co bierze łuk drogi.
const LAT_GRIP := 0.5
var _onset_t := INF              # czas od wejścia w szał [s]
var _aggr := 1.0                 # 0..1: jak bardzo plan szału już steruje
var _tgt_off_s := 0.0            # wygładzony cel w poprzek drogi [m]
var _tgt_ok := false


func _physics_process(delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	_drive_step(delta)
	Perf.add("bot_ster", t0)


func _drive_step(delta: float) -> void:
	if car == null or track == null:
		return
	if hold:
		car.throttle = 0.0
		car.brake = 1.0
		car.steer = 0.0
		return
	if _update_rail(delta):
		return
	if lod == BotLod.MID:
		# Dalej od gracza sterowanie ~30 Hz, wejścia trzymane między krokami.
		_mid_acc += delta
		_mid_n += 1
		if _mid_n % BotLod.MID_STEER_EVERY != 0:
			return
		delta = _mid_acc
	_mid_acc = 0.0
	_window_timer -= delta
	if _window_timer <= 0.0:
		_window_timer = 0.15
		# Próbki są w układzie trasy (EndlessTrack), a porównujemy je
		# z car.global_position - zakłada, że trasa stoi w zerze świata bez
		# obrotu (tak jest: przesunięcie świata przesuwa kawałki, nie
		# EndlessTrack; przegląd chmury R4). Gdyby to się zmieniło - to_global.
		_window = track.samples_from(dist - 15.0, WINDOW_AHEAD + 15.0)
		_build_profile()
		_find_lead()
		_find_jump()
		_win_hint = mini(15, _window.size() - 1)
	if _window.is_empty():
		return
	# Najbliższa próbka w oknie: krok od poprzedniej w stronę bliższej (auto
	# przesuwa się o < 1 próbkę na krok; było przeszukanie całego okna).
	var here := car.global_position
	var bi := clampi(_win_hint, 0, _window.size() - 1)
	var bd: float = (_window[bi]["pos"] as Vector3).distance_squared_to(here)
	for dir in [1, -1]:
		while bi + dir >= 0 and bi + dir < _window.size():
			var nd: float = (_window[bi + dir]["pos"] as Vector3).distance_squared_to(here)
			if nd >= bd:
				break
			bi += dir
			bd = nd
	# Zabezpieczenie: auto dalej niż 30 m od najbliższej próbki okna - okno
	# nie pasuje (np. po przeskoku); dist od trasy, nie od starego okna.
	if bd > 900.0:
		var ns: Dictionary = track.nearest_sample(car.global_position)
		if not ns.is_empty():
			dist = float(ns["dist"])
		_window_timer = 0.0
		return
	_win_hint = bi
	var best: Dictionary = _window[bi]
	dist = float(best["dist"])
	# Boczny wiatr (pułapka 11): ta sama jawna siła co u gracza.
	if main and main._endless:
		main.car_wind(car, dist, best["right"])

	_check_overtake(best, best["right"])
	_score_step(delta, best)
	if rage > 0.0:
		rage_time += delta
		# Waśń kończy dyrektor (feud_end) - przepisowa jazda gracza jej nie gasi.
		if _foe_valid():
			pass
		elif min_rage_time >= 0.0 and rage_time > min_rage_time and main and main.player_compliant():
			rage = maxf(rage - delta / calm_time, 0.0)
			if rage <= 0.0:
				_reinforced = false
				_rage_on_player = false
				if main and main.has_method("score_chase_close"):
					main.score_chase_close(car, "calmed")

	# Światła szału: zapis materiału tylko w szale albo przy wygaszaniu.
	if rage > 0.0 or _lights_on:
		car.set_rage_lights(rage * (0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012)))
		_lights_on = rage > 0.0

	var right: Vector3 = best["right"]
	var w := float(best["width"])
	var lane_w := StuntTrack.lane_width(w)
	var rel := car.global_position - (best["pos"] as Vector3)
	var offset := rel.dot(right)
	var target_off := lane_w                          # prawy pas
	if main and main._endless and main.track.autostrada:
		# Autostrada 2+2: osie pasów z HighwayGenerator (prawy 0,75 m od osi
		# jezdni, lewy -3,0 m) - 3-pasowe lane_w wąwozu jechałoby poboczem.
		# Przekrój (zwężenie itp.): oś pasu z miejsca ~4 s przed botem -
		# z zamykanego pasa spokojny zjeżdża zawczasu, furiat w ostatniej
		# chwili (~1 s; zlecenie etap2-przekroje pkt 3).
		var look := maxf(car.speed, 10.0) * (1.0 if rage > 0.05 else 4.0)
		_update_slow_lane(float(best.get("limit", 140.0)), dist + look, car.speed)
		target_off = _lane_x(dist + look)
	var kmh := car.speed * 3.6
	var target_kmh := _calm_speed(kmh) * speed_k
	if _lead_gap < INF and rage < 0.05 and not extremist_persona():
		# Odstęp ~1,2 s + 8 m; dojazd do auta przed sobą bez stłuczki.
		var want := 8.0 + 1.2 * maxf(car.speed, 0.0)
		var v_ok := _lead_v + (_lead_gap - want) * 0.4
		target_kmh = minf(target_kmh, maxf(v_ok, 0.0) * 3.6)
	_aggr = 1.0
	var extremist := persona == "extremist" and brain != null
	# Niski wiadukt (pułapka 7): spokojny kierowca wysokiego auta zna B-16 -
	# zwalnia i staje na poboczu przed belką. Furiat jedzie dalej (pułapka).
	# Postój w kolejce: każdy wysoki ma swoje miejsce (_low_slot), a za autem
	# stojącym na poboczu staje jak za przeszkodą (_lead_gap) - bez najazdu.
	var low_stop := false
	if rage < 0.05 and not extremist_persona() and _update_low(delta):
		var ks := maxf(_low_stop_d() - dist, 0.0)
		target_kmh = minf(target_kmh, sqrt(2.0 * LOW_DECEL * ks) * 3.6)
		if ks < LOW_SHOULDER:
			target_off = _x_shoulder_off()
		low_stop = ks < 3.0 or (ks < LOW_SHOULDER and _lead_gap < 15.0 and _lead_v < 0.5)
	# Przejazd kolejowy zamknięty (pułapka 8): spokojny kierowca staje na
	# swoim miejscu w kolejce przed zaporą (main.crossing_slot); furiat
	# i ekstremista jadą dalej (zapora to lekka rura, pociąg ma kolizję).
	if rage < 0.05 and not extremist_persona() and main and main.has_method("crossing_slot"):
		var xs: float = main.crossing_slot(get_instance_id(), dist, car.speed)
		if xs < INF:
			var kx := maxf(xs - dist, 0.0)
			target_kmh = minf(target_kmh, sqrt(2.0 * XING_DECEL * kx) * 3.6)
			if kx < 2.5 or (kx < 60.0 and _lead_gap < 12.0 and _lead_v < 0.5):
				low_stop = true
	if extremist:
		_x_out = _extremist_step(delta, best, right)
		var ln := int(_x_out["lane"])
		target_off = _x_shoulder_off() if ln == ExtremistBrain.SHOULDER else main.hwy_lane_at(ln, dist + maxf(car.speed, 10.0) * 0.5)
	elif rage > 0.05 and _foe():
		_onset_t += delta
		_aggr = clampf((_onset_t - RAGE_REACT) / RAGE_RAMP, 0.0, 1.0)
		var plan := _rage_plan(delta, best, right, w, lane_w, offset)
		target_off = lerpf(target_off, plan.x, _aggr)
		# Limit szału: ograniczenie + przekroczenie z menu; łuki hamują zawsze.
		var cap := 400.0 if overspeed <= 0.0 else float(best["limit"]) + overspeed
		target_kmh = lerpf(target_kmh, clampf(plan.y, 0.0, minf(cap, _curve_speed())), rage * _aggr)
	# Skocznia: u podstawy rampy prędkość ze znaku (v_bottom, +3%), dojazd
	# z hamowaniem 5 m/s²; na rampie i w locie bez dodawania gazu ponad nią.
	if _jump_d < INF and _jump_v > 0.0 and not extremist:
		var kj := maxf(_jump_d - dist, 0.0)
		var vj := _jump_v * 1.03
		target_kmh = minf(target_kmh, sqrt(vj * vj + 2.0 * 5.0 * kj) * 3.6)
	# Wyspa rozwidlenia przed botem (wąwóz: jezdnia rozszerza się o ~w + 5 m,
	# 45 m za początkiem rozszerzenia czoło wyspy na osi). Bot jadący środkiem
	# nie zdążał zjechać (LAT_RATE) i rozbijał się na czole przy ~100 km/h -
	# horn_control_test, trasa 7 (stara niestabilność testu). Cel co najmniej
	# ISLAND_W/2 + 2,2 m od osi po swojej stronie, ~5 s wcześniej.
	if not (main and main._endless and main.track.autostrada) and not extremist:
		var w_lo := INF
		var w_hi := 0.0
		var look_i := maxf(absf(car.speed) * 5.0, 60.0)
		for wi in range(_win_hint, _window.size()):
			if float(_window[wi]["dist"]) - dist > look_i:
				break
			w_lo = minf(w_lo, float(_window[wi]["width"]))
			w_hi = maxf(w_hi, float(_window[wi]["width"]))
		if w_hi - w_lo > TrackGenerator.ISLAND_W + 3.0:
			var side := 1.0 if (target_off if absf(target_off) > 0.5 else offset) >= 0.0 else -1.0
			var need := TrackGenerator.ISLAND_W * 0.5 + 2.2
			if absf(target_off) < need or signf(target_off) != side:
				target_off = side * need
			# Sterowanie boczne przy ~100 km/h jest łagodne (kilka sekund na
			# 3 m) - dopóki nie jest po swojej stronie, zwalnia jak kierowca
			# przed rozwidleniem.
			if absf(offset) < need - 0.6:
				target_kmh = minf(target_kmh, 60.0)
	# Cel w poprzek drogi przesuwa się płynnie (było: skok o pas przy szale,
	# zmianie taktyki albo przejściu gracza na drugą stronę).
	if not _tgt_ok:
		_tgt_off_s = offset
		_tgt_ok = true
	if _side_block and rage < 0.05 and not extremist:
		# Czeka z wjazdem na zajęty pas i odpuszcza, żeby wjechać za tamtym;
		# blisko końca pasa (pachołki ~50 m przed) - mocniej, żeby nie
		# przejechać przez nie (przegląd PR #94).
		var end_near := absf(_lane_x(dist + 50.0) - offset) > 1.5 if main._endless and main.track.autostrada else false
		target_kmh *= 0.4 if end_near else 0.85
	else:
		_tgt_off_s = move_toward(_tgt_off_s, target_off,
				(ExtremistBrain.LAT_RATE if extremist else LAT_RATE) * delta)

	# Błąd kursu w poziomie auta (rzut na płaszczyznę prostopadłą do "góry"
	# auta, jak krzywizna niżej): pełny kąt 3D zawierał różnicę pochylenia
	# auta i toru (ugięcie zawieszenia), a z osi brał tylko znak - na prostej
	# skakał ±0,23° co krok (przegląd PR #116).
	var up := car.global_basis.y
	var fwd := -car.global_basis.z
	var tf := best["fwd"] as Vector3
	tf -= up * tf.dot(up)
	var head_err := fwd.signed_angle_to(tf, up) if tf.length_squared() > 1e-4 else 0.0
	# Do toru liczy się kierunek jazdy, nie osi nadwozia: w łuku nadwozie
	# stoi o kąt znoszenia (β ~1°) do środka, a człon kursu z osi nadwozia
	# kontrował wtedy skręt - spokojny przy limicie zostawał 1,5 m na
	# zewnątrz pasa na łuku pułapki R 245 (trap_drive_test -- luk). Kierowca
	# patrzy, dokąd jedzie. Tylko w szybkiej jeździe (przy wolnej kierunek
	# prędkości jest niepewny); odwrócenie i ekstremista - z osi nadwozia.
	var course_err := head_err
	var vh := car.linear_velocity - up * car.linear_velocity.dot(up)
	if vh.length_squared() > 64.0 and car.speed > 8.0 and tf.length_squared() > 1e-4:
		course_err = vh.signed_angle_to(tf, up)
	# Człon toru: wzmocnienie maleje z prędkością (ten sam błąd w metrach to
	# przy 100 km/h wielokrotnie większe przyspieszenie boczne niż przy 30)
	# i nie przekracza LAT_GRIP przyczepności - kąt kinematyczny δ = L·a/v².
	var v := absf(car.speed)
	var lat := -(offset - _tgt_off_s) * 0.22 * clampf(12.0 / maxf(v, 1.0), 0.25, 1.0)
	if v > 8.0:
		var grip: float = StuntTrack.SURFACES[best["surface"]]["grip"]
		var full := car.max_steer_deg
		if car.steer_assist:
			full = lerpf(car.max_steer_deg, car.high_speed_steer_deg, clampf(v / car.steer_assist_speed, 0.0, 1.0))
		var lg := ExtremistBrain.LAT_GRIP if extremist else LAT_GRIP
		var lat_max := clampf(atan(lg * grip * 9.8 * car._wheelbase / (v * v)) / deg_to_rad(full), 0.05, 1.0)
		lat = clampf(lat, -lat_max, lat_max)
	var ahead_i := mini(_win_hint + 5, _window.size() - 1)
	var f1: Vector3 = _window[ahead_i]["fwd"]
	var span := maxf(float(_window[ahead_i]["dist"]) - dist, 1.0)
	# Kąt w poziomie (rzut na płaszczyznę prostopadłą do "góry" auta):
	# signed_angle_to daje pełny kąt 3D, a z osi tylko znak - na grzbiecie,
	# w dołku i na krawędzi rampy pochylenie dawało impulsy skrętu
	# o losowym znaku (przegląd PR #116).
	var a0 := best["fwd"] as Vector3
	a0 -= up * a0.dot(up)
	var a1 := f1 - up * f1.dot(up)
	var curve := 0.0
	if a0.length_squared() > 1e-4 and a1.length_squared() > 1e-4:
		curve = a0.signed_angle_to(a1, up) / span
	# Krzywizna toru wprost (kąt kinematyczny L/R): bez niej łuk trzymał
	# tylko błąd kursu i położenia - na łuku pułapki R 245 przy 133 km/h bot
	# odjeżdżał 2,9 m na zewnątrz, aż na krawędź (trap_drive_test -- luk).
	var ff := 0.0
	if v > 8.0:
		var full_ff := car.max_steer_deg
		if car.steer_assist:
			full_ff = lerpf(car.max_steer_deg, car.high_speed_steer_deg, clampf(v / car.steer_assist_speed, 0.0, 1.0))
		ff = -atan(car._wheelbase * curve) / deg_to_rad(full_ff)
	car.steer = clampf(lat - course_err * 2.5 + ff, -1.0, 1.0) \
			if car.wheels_on_ground > 0 else 0.0
	if extremist and car.wheels_on_ground > 0:
		# 250-300 km/h: sterowanie botów (stałe wzmocnienia) zjeżdżało na
		# barierę - model rowerowy z tłumieniem (PathSteer) i krzywizną toru.
		car.steer = PathSteer.steer(car, offset - _tgt_off_s, head_err, curve)
	car.throttle = 1.0 if kmh < target_kmh - 1.0 else (0.3 if kmh < target_kmh + 2.0 else 0.0)
	if _aggr < 1.0 and rage > 0.05:
		# Mocniejszy silnik szału (enrage) nie wchodzi od razu pełnym gazem.
		car.throttle = minf(car.throttle, 0.3 + 0.7 * _aggr)
	car.brake = clampf((kmh - target_kmh - 4.0) * 0.12, 0.0, 1.0)
	if _brake_pulse > 0.0 and rage > 0.5 and _aggr >= 1.0:
		# Hamowanie przed graczem: ostro, jak przy "nauczce".
		car.throttle = 0.0
		car.brake = 0.9
	if extremist:
		# Ekstremista: gaz i hamulec tylko z mózgu (nigdy przed autami).
		car.throttle = float(_x_out["throttle"])
		car.brake = float(_x_out["brake"])
	# Postój jak kierowca: hamulec do zatrzymania, potem ręczny i noga
	# z hamulca (automat wrzuca wsteczny po 0,35 s hamulca na postoju -
	# hamulec ruszałby wtedy auto do tyłu).
	if low_stop:
		car.throttle = 0.0
		var parked := absf(car.speed) < 0.5
		car.brake = 0.0 if parked else 1.0
		car.handbrake = 1.0 if parked else 0.0
		_low_hb = true
	elif _low_hb:
		car.handbrake = 0.0
		_low_hb = false

	# Utknięcie: stoi z gazem albo jest odwrócony (> 100° od kierunku drogi).
	var backwards := absf(head_err) > deg_to_rad(100.0)
	if _reverse_t > 0.0:
		_reverse_t -= delta
		# Automat: hamulec na postoju wrzuca wsteczny, potem działa jak gaz.
		car.throttle = 0.0
		car.brake = 0.8
		car.steer = _reverse_steer
		return
	if (absf(kmh) < 3.0 and car.throttle > 0.5) or (backwards and absf(kmh) < 15.0):
		_stuck_t += delta
		if _stuck_t > 1.2:
			_stuck_t = 0.0
			_reverse_t = 1.6
			# Cofając, skręcamy przeciwnie - przód obraca się w stronę drogi.
			_reverse_steer = -signf(car.steer) if absf(car.steer) > 0.1 else 1.0
	else:
		_stuck_t = 0.0
	if car.wheels_on_ground == 0:
		car.throttle = 0.0
		car.brake = 0.0
	flipped_time = flipped_time + delta if car.global_basis.y.y < 0.3 else 0.0


## Najbliższa rampa skoczni w oknie (od 40 m za botem - jest jeszcze na
## rampie). Spokojny bot jechał rozbiegiem z ograniczeniem (znak + 10 km/h),
## lądował za zeskokiem na płaskim i dachował (horn_control_test,
## seed=71877 track=67412).
func _find_jump() -> void:
	_jump_d = INF
	for smp in _window:
		var m: Dictionary = smp.get("meta", {})
		if m.has("jump") and float(smp["dist"]) > dist - 40.0:
			_jump_d = float(smp["dist"])
			_jump_v = float((m["jump"] as Dictionary).get("v_bottom", 0.0))
			return


## Pas dla wolnych (SectionPlan, przekrój 1 na podjeździe): spokojny bot
## z prawego pasa, który jedzie wyraźnie poniżej limitu (ciężarówka,
## wolny z ruchu albo słabe auto na stromiźnie), zjeżdża na niego; wraca,
## gdy się rozpędzi albo pas się kończy (lanes_at "slow" = NAN przed skosem).
var _slow_lane := false
func _update_slow_lane(limit_kmh: float, d: float, v: float) -> void:
	if not (main and main._endless and main.track.autostrada and main.track.sections):
		_slow_lane = false
		return
	var sx: float = main.track.sections.lanes_at(d)["slow"]
	if is_nan(sx) or rage > 0.05 or extremist_persona() or lane != 0:
		_slow_lane = false
		return
	var kmh := v * 3.6
	if not _slow_lane and (speed_k < 0.85 or kmh < 0.75 * limit_kmh):
		_slow_lane = true
	elif _slow_lane and speed_k >= 0.85 and kmh > 0.92 * limit_kmh:
		_slow_lane = false


## Oś pasa bota w d: jego pas przekroju albo pas dla wolnych.
func _lane_x(d: float) -> float:
	if _slow_lane:
		var sx: float = main.track.sections.lanes_at(d)["slow"]
		if not is_nan(sx):
			return sx
	return main.hwy_lane_at(lane, d)


func extremist_persona() -> bool:
	return persona == "extremist"


## Najbliższe auto przed botem (boty i gracz) na jego pasie albo na pasie,
## do którego zjeżdża (zwężenie), do 120 m. Co 0,15 s z oknem trasy.
func _find_lead() -> void:
	_lead_gap = INF
	_side_block = false
	if main == null or rage > 0.05 or _window.is_empty():
		return
	var right: Vector3 = _window[mini(_win_hint, _window.size() - 1)]["right"]
	var fwd := -car.global_basis.z
	var my_x := car.global_position.dot(right)
	var tgt_x := my_x + (_tgt_off_s - (car.global_position - (_window[mini(_win_hint, _window.size() - 1)]["pos"] as Vector3)).dot(right))
	# Boty i gracz bez kopiowania listy (co 0,15 s na każdego bota).
	var n_bots: int = main._bots.size()
	for oi in range(n_bots + 1):
		var o = player if oi == n_bots else main._bots[oi]
		if o == null or o == car or not is_instance_valid(o) or not (o as Node3D).visible:
			continue
		var rel: Vector3 = (o as Node3D).global_position - car.global_position
		var ahead := rel.dot(fwd)
		var ox: float = (o as Node3D).global_position.dot(right)
		# Zjazd na zajęty pas: auto obok (od 6 m za do 8 m przed) tam,
		# dokąd bot zjeżdża, a nie na jego pasie.
		if absf(tgt_x - my_x) > 0.8 and ahead > -6.0 and ahead < 8.0 \
				and absf(ox - tgt_x) < 2.2 and absf(ox - my_x) > 1.6:
			_side_block = true
		if ahead < 2.0 or ahead > 120.0 or ahead >= _lead_gap:
			continue
		if absf(ox - my_x) > 2.2 and absf(ox - tgt_x) > 2.2:
			continue
		_lead_gap = ahead - 4.5
		_lead_v = (o as RigidBody3D).linear_velocity.dot(fwd)


## Prędkość przepisowa: najniższy limit w oknie, z drogą hamowania (5 m/s²),
## i bezpieczna prędkość na łukach (pozioma krzywizna, przyczepność).
func _calm_speed(_kmh: float) -> float:
	var target := 200.0 / 3.6
	var i := 0
	while i < _prof.size():
		var k := _prof[i] - dist
		if k >= -2.0:
			var brake := 2.0 * 5.0 * maxf(k, 0.0)
			target = minf(target, sqrt(minf(_prof[i + 1], _prof[i + 2]) + brake))
		i += 4
	return target * 3.6


## Profil prędkości okna (_prof): limit i bezpieczna prędkość na łuku (pozioma
## krzywizna, przyczepność nawierzchni) - wspólne dla jazdy spokojnej (0,6 g)
## i szału (0,7 g).
func _build_profile() -> void:
	_prof.resize(0)
	for i in range(0, _window.size() - PROF_SPAN, PROF_STEP):
		var a0: Dictionary = _window[i]
		var a1: Dictionary = _window[i + PROF_SPAN]
		var lim := float(a0["limit"]) / 3.6
		var f0: Vector3 = (a0["fwd"] as Vector3) * Vector3(1, 0, 1)
		var f1: Vector3 = (a1["fwd"] as Vector3) * Vector3(1, 0, 1)
		var ang := f0.angle_to(f1)
		var vc2_calm := INF
		var vc2_rage := INF
		if ang > 0.01:
			var span := float(a1["dist"]) - float(a0["dist"])
			var grip: float = StuntTrack.SURFACES[a0["surface"]]["grip"]
			vc2_calm = 0.6 * grip * 9.8 * span / ang
			# 0,7 g (było 0,8): z BotDriveModel bot przyspiesza mocniej i przy 0,8 g
			# obracał się w łuku przy pełnym gazie (bot_rage_test 2026-11-09).
			vc2_rage = 0.7 * grip * 9.8 * span / ang
		_prof.append_array([float(a0["dist"]), lim * lim, vc2_calm, vc2_rage])


## Plan szału na ten krok: x = docelowe przesunięcie w poprzek drogi,
## y = docelowa prędkość [km/h] (przed limitem z menu).
func _rage_plan(delta: float, best: Dictionary, right: Vector3, w: float,
		lane_w: float, offset: float) -> Vector2:
	_tactic_t -= delta
	if strategy == "mixed":
		if _tactic_t <= 0.0:
			var nxt: String = TACTICS[randi() % TACTICS.size()]
			while nxt == _tactic:
				nxt = TACTICS[randi() % TACTICS.size()]
			_tactic = nxt
			_tactic_t = randf_range(8.0, 14.0)
	else:
		_tactic = strategy
	_brake_pulse = maxf(_brake_pulse - delta, 0.0)
	_brake_cd = maxf(_brake_cd - delta, 0.0)
	var lim := w * 0.5 - 1.0
	var tgt := _foe()
	var prel := tgt.global_position - (best["pos"] as Vector3)
	var p_off := clampf(prel.dot(right), -lim, lim)
	var ahead := prel.dot(best["fwd"] as Vector3)     # >0: gracz przed botem
	var pk := tgt.speed * 3.6
	var tactic := _tactic
	if _foe_valid() and (tactic == "pincer" or tactic == "ambush"):
		tactic = "ram"                    # kleszcze i zasadzka - tylko na gracza
	if tactic == "pincer" and (main == null or main.rage_partner(car) == null):
		tactic = "pit"                    # kleszcze wymagają drugiego bota
	if tactic == "pit" or tactic == "pincer":
		_brake_pulse = 0.0
		# Pas obok gracza (strona stała dla bota); przy kleszczach drugi bot
		# bierze przeciwną.
		var sd := _side
		if tactic == "pincer":
			var partner: StuntCar = main.rage_partner(car)
			sd = -1.0 if car.get_instance_id() < partner.get_instance_id() else 1.0
		var beside := clampf(p_off + sd * lane_w * 0.9, -lim, lim)
		if ahead > 4.0:
			return Vector2(beside, pk + 25.0)           # dogania bokiem
		if ahead > -1.0:
			# Przód bota przy tylnym kole gracza: skręt w bok auta.
			var squeeze := 1.9 if tactic == "pincer" else 1.2
			return Vector2(clampf(p_off + sd * squeeze, -lim, lim), pk + 6.0)
		return Vector2(beside, pk - 15.0)               # wyprzedził - zwalnia
	if tactic == "zigzag":
		_brake_pulse = 0.0
		if ahead > -6.0:
			var side_z := 1.0 if p_off < 0.0 else -1.0
			return Vector2(clampf(p_off + side_z * lane_w * 1.2, -lim, lim), pk + 30.0)
		# Przed graczem: zygzak przez całą szerokość, tempo gracza.
		var zz := sin(Time.get_ticks_msec() * 0.0013 + float(car.get_instance_id() % 7)) * lim * 0.85
		return Vector2(zz, pk + (2.0 if -ahead > 10.0 else -4.0))
	if tactic == "ambush":
		_brake_pulse = 0.0
		if ahead > -60.0 and not (ahead < 0.0 and car.speed < 3.0):
			# Wyprzedza z dużym zapasem.
			var side_a := 1.0 if p_off < 0.0 else -1.0
			return Vector2(clampf(p_off + side_a * lane_w * 1.2, -lim, lim), pk + 45.0)
		if -ahead > 28.0:
			# Czeka na poboczu.
			return Vector2(_side * lim, 0.0)
		# Gracz blisko: wyjeżdża mu przed maskę.
		return Vector2(p_off, maxf(pk * 0.4, 25.0))
	if tactic == "ram":
		_brake_pulse = 0.0
		if ahead > -3.0:
			# Za graczem: gwałtowny dojazd i stuknięcie (szybciej niż gracz).
			return Vector2(p_off, pk + (35.0 if ahead > 12.0 else 18.0))
		# Przed graczem: zwalnia i zjeżdża z jego linii, żeby być za nim.
		return Vector2(clampf(p_off + (lane_w if p_off < 0.0 else -lane_w), -lim, lim), pk - 25.0)
	# "block": wyprzedzanie sąsiednim pasem, zajechanie drogi, hamowanie.
	if ahead > -6.0:
		var side := 1.0 if p_off < 0.0 else -1.0
		return Vector2(clampf(p_off + side * lane_w * 1.2, -lim, lim), pk + 30.0)
	# Przed graczem: wjeżdża na jego tor, trzyma się tuż przed nim i co
	# kilka sekund gwałtownie hamuje.
	var gap := -ahead
	if gap < 18.0 and absf(offset - p_off) < 1.2 and _brake_cd <= 0.0:
		_brake_pulse = 1.2
		_brake_cd = randf_range(3.0, 5.0)
	return Vector2(p_off, pk + (5.0 if gap > 12.0 else -3.0))


## Prędkość bezpieczna na łukach w oknie (bez znaków ograniczenia).
func _curve_speed() -> float:
	var target := 400.0 / 3.6
	var i := 0
	while i < _prof.size():
		var k := _prof[i] - dist
		if k >= -2.0 and _prof[i + 3] < INF:
			target = minf(target, sqrt(_prof[i + 3] + 2.0 * 6.0 * maxf(k, 0.0)))
		i += 4
	return target * 3.6


## Jazda "po szynie" daleko od gracza. Zwraca true, gdy bot jest na
## szynie (fizyka i sterowanie pominięte).
func _update_rail(delta: float) -> bool:
	if main == null:
		return false
	var gap := absf(dist - float(main._last_safe_dist))
	# Z BotLod: szyna, gdy poziom RAIL (dystans albo budżet fizyki); bez
	# BotLod - progi LOD_FAR / LOD_NEAR jak dawniej.
	var want_rail := (lod == BotLod.RAIL) if lod >= 0 else gap >= LOD_FAR
	var want_phys := (lod != BotLod.RAIL) if lod >= 0 else gap < LOD_NEAR
	if not on_rail:
		if (rage > 0.0 and has_token) or not want_rail or car.wheels_on_ground < 4:
			return false
		on_rail = true
		_rail_v = maxf(car.speed, 5.0)
		var smp: Dictionary = track.sample_at(dist, 1.0)
		if smp.is_empty():
			on_rail = false
			return false
		_lane_off = (car.global_position - track.to_global(smp["pos"])).dot(smp["right"])
		car.freeze = true
	elif want_phys or (rage > 0.0 and has_token):
		# Z powrotem fizyka, z prędkością, jaką miał na szynie.
		on_rail = false
		car.freeze = false
		var fwd := -car.global_basis.z
		car.linear_velocity = fwd * _rail_v
		car.angular_velocity = Vector3.ZERO
		for w in car.wheels:
			w.omega = _rail_v / car.wheel_radius
		_tgt_ok = false                   # cel toru od miejsca, gdzie stoi
		# Okno trasy jest sprzed szyny (na szynie się nie odświeża, a dist
		# rósł o setki metrów) - od razu nowe. Inaczej najbliższa próbka
		# starego okna cofała dist, cel w poprzek wychodził ~ -1200 m i bot
		# jechał na ślepo prosto (section_drive_test, 1+1; obroty botów
		# 400-600 m za graczem po zejściu z szyny).
		_window_timer = 0.0
		return false
	# Daleko od gracza 30 Hz wystarcza (szukanie na trasie jest drogie).
	_rail_acc += delta
	if _rail_acc < 1.0 / 30.0:
		return true
	delta = _rail_acc
	_rail_acc = 0.0
	# Prędkość przepisowa w tym miejscu, płynnie.
	var smp2: Dictionary = track.sample_at(dist, 1.0)
	if smp2.is_empty():
		return true
	var v_goal := float(smp2["limit"]) / 3.6 * speed_k
	if persona == "extremist":
		v_goal = EXTREMIST_RAIL_V              # ograniczenia go nie obchodzą
	elif rage > 0.05 and player and not _foe_valid():
		# Szał bez żetonu: pościg poza wzrokiem - dogania gracza od tyłu.
		v_goal = clampf(player.speed + (12.0 if dist < float(main._last_safe_dist) else -5.0), 10.0, 70.0)
	var low := _update_low(delta) and rage < 0.05 and persona != "extremist"
	var ks := maxf(_low_stop_d() - dist, 0.0) if low else INF
	if low:
		v_goal = minf(v_goal, sqrt(2.0 * LOW_DECEL * ks))
	# Przejazd kolejowy zamknięty: na szynie boty się nie widzą - każdy ma
	# swoje miejsce w kolejce (main.crossing_slot).
	var xs2 := INF
	if rage < 0.05 and persona != "extremist" and main.has_method("crossing_slot"):
		xs2 = main.crossing_slot(get_instance_id(), dist, _rail_v)
		if xs2 < INF:
			v_goal = minf(v_goal, sqrt(2.0 * XING_DECEL * maxf(xs2 - dist, 0.0)))
	_rail_v = move_toward(_rail_v, v_goal, 5.0 * delta)
	var d_prev := dist
	dist += _rail_v * delta
	if xs2 < INF and dist > xs2 and d_prev <= xs2 + 0.01:
		dist = xs2
		_rail_v = 0.0
	if d_prev <= _low_hit - LOW_HIT_BACK and dist > _low_hit - LOW_HIT_BACK:
		# Wysoki na szynie (bez kolizji) dojechał do belki - furiat albo
		# za późno zauważony. Fizyki tu nie włączamy (poza budżetem Questa,
		# kawałek bez gracza bywa bez kolizji): rozbija się o pomost -
		# main usuwa go poza wzrokiem, w zasięgu wzroku wybuch (low_crash).
		dist = _low_hit - LOW_HIT_BACK
		_rail_v = 0.0
		low_crash = true
	var xf: Transform3D = track.transform_at_distance(dist)
	var lane := clampf(_lane_off, -float(smp2["width"]) * 0.5 + 1.0, float(smp2["width"]) * 0.5 - 1.0)
	if main._endless and main.track.autostrada and main.track.sections:
		# Na szynie też po otwartych pasach przekroju (płynnie, 3 m/s w bok;
		# także ekstremista - zna otwarte pasy, decyzja użytkownika 2026-11-14).
		_update_slow_lane(float(smp2["limit"]), dist + 60.0, _rail_v)
		_lane_off = move_toward(_lane_off, _x_shoulder_off() if ks < LOW_SHOULDER else _lane_x(dist + 60.0), 3.0 * delta)
		lane = _lane_off
	car.global_transform = Transform3D(xf.basis, xf.origin + xf.basis.x * lane + xf.basis.y * 0.62)
	return true


func _ready() -> void:
	_side = -1.0 if get_instance_id() % 2 == 0 else 1.0
	var gs := get_node_or_null("/root/GameSettings")
	if gs:
		calm_time = float(gs.rage_calm)
		min_rage_time = float(gs.rage_time)
		overspeed = float(gs.rage_overspeed)
		overtake_chance = float(gs.rage_overtake) / 100.0
		strategy = gs.rage_strategy
		reinforce = gs.rage_reinforce
	_tactic = TACTICS[randi() % TACTICS.size()] if strategy == "mixed" else strategy
	# Zderzenie: sygnał body_entered (contact_monitor jest włączony w aucie) -
	# odpytywanie kontaktów w klatce gubiło krótkie uderzenia.
	car.body_entered.connect(_on_body_entered)
	_horn = horn_on(car)


## Zderzenie z autem gracza (fizyka już zadziałała) - bot wpada w szał.
func _on_body_entered(b: Node) -> void:
	if b != player:
		# Kontakt bot-bot: zgłasza bot o mniejszym instance_id (raz na parę).
		if b is StuntCar and (b as Node).has_node("Driver") and main and main.has_method("feud_contact") \
				and car.get_instance_id() < b.get_instance_id() \
				and (car.linear_velocity - (b as StuntCar).linear_velocity).length() > 1.0:
			main.feud_contact(car, b)
		return
	var rel_v := (car.linear_velocity - player.linear_velocity).length()
	if rel_v > 1.0:
		if main and main.has_method("feud_player_hit"):
			main.feud_player_hit(car)
		if rage < 0.5:
			print("Bot w szale drogowym!")
			# Gracz uderzył spokojnego bota - mandat, pościg bez punktów.
			enrage("player_hit")
		else:
			enrage()
		# Kontakt w pościgu; obrażenia zadane liczone chwilę później (fizyka
		# uszkodzeń dolicza je w kolejnych krokach).
		if main and main.has_method("score_contact"):
			main.score_contact(car)
		if _dmg_check_t <= 0.0:
			_struct_before = float(car.damage["structure"])
		_dmg_check_t = 0.2
		# Kontakt otwiera fazę ataku z trafieniem (sprawdzanie strefy jest
		# 10 Hz - inaczej wejście w strefę po zderzeniu kasowałoby trafienie).
		if not _attacking:
			_attacking = true
			_atk_min_gap = 0.0
			_atk_tactic = _tactic
		_atk_hit = true
		# Posiłki przy pierwszym kontakcie - także gdy szał zaczął się od
		# wyprzedzenia.
		if not _reinforced and reinforce and main:
			_reinforced = true
			main.call_reinforcements(car, 400.0)


## Wyprzedzenie: gracz był za botem, a jest przed nim, blisko w poprzek
## i szybszy. Losowo szał (bez posiłków - patrz _on_body_entered).
func _check_overtake(best: Dictionary, right: Vector3) -> void:
	if player == null or overtake_chance <= 0.0:
		return
	var rel := player.global_position - car.global_position
	var ahead := rel.dot(best["fwd"] as Vector3)
	var side := absf(rel.dot(right))
	if _prev_ahead < -1.0 and ahead >= 0.0 and side < 6.0 and player.speed > car.speed + 2.0 \
			and rage < 0.5 and randf() < overtake_chance:
		print("Bot wyprzedzony - furia drogowa!")
		enrage("overtake")
	_prev_ahead = ahead


## Wejście w szał (zderzenie albo wezwanie posiłków). Trąbi raz, przy
## wybuchu szału. Oszustwo: zdalnie sterowane auto nagle dostaje mocniejszy
## silnik - co najmniej 350 kW i nie słabszy niż auto gracza.
## Cel pościgu: bot z waśni albo gracz.
func _foe() -> StuntCar:
	return foe if _foe_valid() else player


func _foe_valid() -> bool:
	return foe != null and is_instance_valid(foe) and foe.visible


## Potyczka z innym botem (FeudDirector "skirmish"): szał na `other`, bez
## punktów i bez mocniejszego silnika.
func feud_with(other: StuntCar) -> void:
	foe = other
	if rage < 0.5:
		_onset_t = 0.0                    # reakcja i narastanie (RAGE_REACT)
	rage = 1.0
	rage_time = 0.0
	if on_rail:
		_update_rail(0.0)
	if _horn:
		_horn.play()


## Koniec waśni: bot wraca do pościgu gracza, jeśli w nim był, inaczej spokój.
func end_feud() -> void:
	foe = null
	if not _rage_on_player:
		rage = 0.0


## Wejścia mózgu ekstremisty (pasy przed nim, ~10 Hz), krok decyzji,
## klakson i długie. Pasy: najbliższe auto przed nim na każdym pasie naszej
## jezdni (gracz + boty), auto obok (< CAR_LEN) zajmuje pas.
func _extremist_step(delta: float, best: Dictionary, right: Vector3) -> Dictionary:
	var fwd: Vector3 = best["fwd"]
	_x_lanes_t -= delta
	if _x_lanes_t <= 0.0 or _x_ctx.is_empty():
		_x_lanes_t = 0.1
		var lanes := [{"gap": INF, "v": 0.0}, {"gap": INF, "v": 0.0}]
		var shoulder := {"gap": INF, "v": 0.0}
		var others: Array = [main.car] + main._bots
		var x0: float = main.hwy_lane_bridge(0, dist)
		var mid: float = (x0 + main.hwy_lane_bridge(1, dist)) * 0.5
		var sh_edge: float = x0 + HighwayGenerator.LANE_W * 0.5
		for o in others:
			if o == car or not is_instance_valid(o):
				continue
			var d: Vector3 = o.global_position - car.global_position
			var ahead := d.dot(fwd)
			if ahead < -ExtremistBrain.CAR_LEN or ahead > 400.0:
				continue
			var x: float = (o.global_position - (best["pos"] as Vector3)).dot(right)
			var e: Dictionary
			if x > sh_edge:
				e = shoulder
			else:
				# Pas 0 prawy (x większe), 1 lewy.
				e = lanes[0] if x > mid else lanes[1]
			var gap := 0.0 if absf(ahead) < ExtremistBrain.CAR_LEN else ahead
			if gap < float(e["gap"]):
				e["gap"] = gap
				e["v"] = (o as RigidBody3D).linear_velocity.dot(fwd)
		var sh: Dictionary = shoulder if main.track.autostrada else {}
		# Przekroje (decyzja użytkownika 2026-11-14: "Tak, zna otwarte pasy"):
		# pas, który w ciągu 400 m wypada z otwartych, to dla mózgu stojąca
		# przeszkoda w miejscu zamknięcia - zjedzie albo wepchnie się (TTC,
		# klakson, długie). Zamknięty prawy pas odcina też pobocze.
		if main.track.autostrada and main.track.sections:
			var sp: SectionPlan = main.track.sections
			var k := 0.0
			while k <= 400.0:
				var la: Dictionary = sp.lanes_at(dist + k)
				# Wąski most (pułapka 10): oba pasy otwarte (węższe, przesunięte),
				# pobocza brak - balustrada.
				if bool(la["narrow"]):
					sh = {}
					k += 20.0
					continue
				var fwd_x: Array = la["fwd"]
				for li in range(2):
					if float(lanes[li]["gap"]) <= k:
						continue
					var lx: float = main.hwy_lane_off(li)
					var open := false
					for fx in fwd_x:
						if absf(float(fx) - lx) < 1.3:
							open = true
					var cl: float = la["closing"]
					if not is_nan(cl) and absf(cl - lx) < 1.3:
						open = false
					if not open:
						lanes[li]["gap"] = k
						lanes[li]["v"] = 0.0
						if li == 0:
							sh = {}
				k += 20.0
		_x_ctx = {"lanes": lanes, "shoulder": sh}
	var ctx := _x_ctx.duplicate()
	ctx["v"] = car.speed
	ctx["v_safe"] = ExtremistBrain.v_safe_from_profile(_prof, dist,
			ExtremistBrain.decel_for(brain.curve_mode))
	var r := brain.step(delta, ctx)
	var h := BotDriver.horn_on(car)
	if bool(r["horn"]) != _x_horn:
		_x_horn = bool(r["horn"])
		if _x_horn:
			h.play()
		else:
			h.stop()
	elif _x_horn and not h.playing:
		h.play()                               # ciągły sygnał - od nowa
	car.set_high_beam(float(r["beam"]))
	return r


## Niski wiadukt (pułapka 7) przed autem z wysoką zabudową (StuntCar.cargo_h
## ponad prześwit z TrapPlan): czoło pomostu w _low_hit, co 0,5 s; _low_d -
## to samo, o ile da się jeszcze stanąć (> LOW_MIN). Zwraca, czy _low_d jest.
const XING_DECEL := 3.0                # [m/s²] dojazd do miejsca przed przejazdem
const LOW_STOP := 40.0                 # postój pierwszego przed czołem [m]
const LOW_GAP := 15.0                  # odstęp kolejnych miejsc w kolejce [m]
const LOW_SLOTS := 6                   # miejsc w kolejce (dalej od nowa)
const LOW_DECEL := 2.5                 # [m/s²]
const LOW_SHOULDER := 300.0            # zjazd na pobocze od tylu m przed postojem
const LOW_LOOK := 1000.0
const LOW_MIN := 20.0
const LOW_HIT_BACK := 2.5              # środek auta od czoła przy uderzeniu (szyna)
var _low_d := INF
var _low_hit := INF
var _low_t := 0.0
var _low_hb := false                   # ręczny zaciągnięty przez postój
## Wysoki na szynie uderzył w pomost (main: zniknięcie albo wybuch).
var low_crash := false
## Miejsca w kolejce przed wiaduktem: czoło (int) -> ile aut już je wzięło.
static var _low_queue := {}
var _low_slot_at := -1
var _low_slot := 0
func _update_low(delta: float) -> bool:
	_low_t -= delta
	if _low_t <= 0.0:
		_low_t = 0.5
		_low_hit = INF
		var tp = main.track.get("traps") if car.cargo_h > 0.0 and main and main.track else null
		if tp != null:
			for tr in (tp as TrapPlan).traps(dist, dist + LOW_LOOK):
				if int(tr["trap"]) == 7 and float(tr["d"]) > dist and float(tr["clear"]) < car.cargo_h:
					_low_hit = minf(_low_hit, float(tr["d"]))
		_low_d = _low_hit if _low_hit - dist > LOW_MIN else INF
	return _low_d < INF


## Miejsce postoju przed _low_d (dist): pierwszy na LOW_STOP, kolejni co
## LOW_GAP dalej. Miejsce brane raz na wiadukt - także na szynie, gdzie boty
## nie widzą się nawzajem i bez tego stanęłyby jeden w drugim.
func _low_stop_d() -> float:
	var key := int(_low_d)
	if key != _low_slot_at:
		_low_slot_at = key
		_low_slot = int(_low_queue.get(key, 0)) % LOW_SLOTS
		_low_queue[key] = int(_low_queue.get(key, 0)) + 1
	return _low_d - LOW_STOP - LOW_GAP * float(_low_slot)


## Spokojny wysoki w kolejce przed niskim wiaduktem: zjeżdża poboczem na
## swoje miejsce albo już na nim stoi (do LOW_SHOULDER m przed postojem).
## Taki kierowca nie zaczyna waśni gangów (xr_main._feud_scan): w szale
## porzucałby postój i bez odstępu (_find_lead) wjeżdżał z miejsca w tył
## stojącego przed nim w kolejce (trap_drive_test -- wiadukt_niski).
func low_waiting() -> bool:
	if rage >= 0.05 or extremist_persona() or _low_d == INF or _low_slot_at != int(_low_d):
		return false
	return dist > _low_d - LOW_STOP - LOW_GAP * float(_low_slot) - LOW_SHOULDER


## Oś pobocza (pas awaryjny po prawej) - ostateczność ekstremisty.
func _x_shoulder_off() -> float:
	# Wąski most (10) i jego skos: pobocza brak - prawy pas, nie balustrada.
	var x0: float = main.hwy_lane_bridge(0, dist)
	if x0 != main.hwy_lane_off(0):
		return x0
	return main.hwy_lane_off(0) + (HighwayGenerator.LANE_W + HighwayGenerator.SHOULDER_R) * 0.5


func enrage(origin := "self") -> void:
	if persona == "extremist":
		return                                 # już jest na maksimum
	foe = null
	_rage_on_player = true
	var fresh := rage < 0.5
	if fresh:
		_onset_t = 0.0                    # reakcja i narastanie (RAGE_REACT)
		_pick_opening_tactic()
	if fresh and main and main.has_method("score_chase_open"):
		main.score_chase_open(car, origin)
	rage = 1.0
	rage_time = 0.0
	if on_rail:
		_update_rail(0.0)                 # rage > 0 - zejście z szyny
	if fresh:
		if _horn:
			_horn.play()
		var cheat := maxf(350.0, player.engine_power_kw if player else 0.0)
		if car.engine_power_kw < cheat:
			car.apply_engine("petrol", cheat)


## Pierwsza taktyka szału zależy od tego, gdzie jest gracz (użytkownik
## 2026-11-11: bot "musi też wiedzieć, czy gracz jest przed, czy za nim").
## Gracz za botem (trąbi z tyłu): bot zostaje przed nim - blokuje,
## zygzakuje albo zjeżdża na pobocze na zasadzkę. Gracz przed botem: bot
## goni - taran, PIT albo kleszcze. Bez tego taktyka była losowa i bot
## przed graczem potrafił z miejsca ostro hamować i zjeżdżać mu za plecy
## (ram), a to z rozpędzonym autem kończyło się poślizgiem. Tylko przy
## strategii "mixed"; stała strategia z menu zostaje.
const OPEN_BEHIND := ["block", "zigzag", "ambush"]   # gracz za botem
const OPEN_AHEAD := ["ram", "pit", "pincer"]         # gracz przed botem
func _pick_opening_tactic() -> void:
	if strategy != "mixed" or player == null:
		return
	var player_ahead := (player.global_position - car.global_position).dot(-car.global_basis.z) > 0.0
	var pool: Array = OPEN_AHEAD if player_ahead else OPEN_BEHIND
	_tactic = pool[randi() % pool.size()]
	_tactic_t = randf_range(8.0, 14.0)


## Klakson: dwa tony (~420 i ~500 Hz, jak typowy samochodowy), 0,4 s,
## generowany w kodzie.
## Klakson auta: istniejący odtwarzacz "Horn" albo nowy (raz na auto).
## Wspólne dla botów, gracza i scenek (były 3 kopie; nowy BotDriver
## dokładał autu z puli kolejny odtwarzacz przy każdym użyciu).
static func horn_on(c: Node3D) -> AudioStreamPlayer3D:
	var h := c.get_node_or_null("Horn") as AudioStreamPlayer3D
	if h == null:
		h = AudioStreamPlayer3D.new()
		h.name = "Horn"
		h.stream = _make_horn()
		h.unit_size = 8.0
		EnvAudio.ensure_bus()
		h.bus = EnvAudio.BUS
		c.add_child(h)
	return h


## Klakson: jeden dźwięk na grę (był generowany w GDScript dla każdego
## nowego bota - 8820 próbek przy każdym pojawieniu się).
static var _horn_stream: AudioStreamWAV
static func _make_horn() -> AudioStreamWAV:
	if _horn_stream == null:
		_horn_stream = _gen_horn()
	return _horn_stream


static func _gen_horn() -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 0.4)
	var smp := PackedInt32Array()
	smp.resize(n)
	for i in range(n):
		var t := float(i) / rate
		var env := clampf(t / 0.02, 0.0, 1.0) * clampf((0.4 - t) / 0.05, 0.0, 1.0)
		var v: float = (signf(sin(TAU * 420.0 * t)) + signf(sin(TAU * 498.0 * t))) * 0.25 * env
		smp[i] = int(v * 30000.0)
	return AudioUtil.wav(smp, rate)



## Zdarzenia punktowane z perspektywy bota (tylko w szale, ~10 Hz):
## koniec fazy ataku (bot w strefie ataku przy graczu i z niej wychodzi -
## unik, gdy bez kontaktu i minął blisko) i obrażenia zadane przez gracza.
func _score_step(delta: float, best: Dictionary) -> void:
	if main == null or not main.has_method("score_end_attack"):
		return
	if _dmg_check_t > 0.0:
		_dmg_check_t -= delta
		if _dmg_check_t <= 0.0:
			var d := float(car.damage["structure"]) - _struct_before
			if d > 0.002:
				main.score_damage(car, d)
	if rage <= 0.05 or player == null:
		_attacking = false
		return
	_score_t -= delta
	if _score_t > 0.0:
		return
	_score_t = 0.1
	var rel := player.global_position - car.global_position
	var ahead := rel.dot(best["fwd"] as Vector3)
	var side := absf(rel.dot(best["right"] as Vector3))
	# Premie szeryfa (pościg za graczem, nie waśń z innym botem).
	if _foe() == player and main.has_method("score_chase_tick"):
		main.score_chase_tick(car, ahead, side, 0.1)
	# Odstęp boków aut w poprzek (szerokość auta ~1,8 m).
	var gap := maxf(side - 1.8, 0.0)
	var in_zone := absf(ahead) < 6.0 and gap < 3.0
	if in_zone and not _attacking:
		_attacking = true
		_atk_hit = false
		_atk_min_gap = INF
		_atk_tactic = _tactic
	if _attacking:
		if absf(ahead) < 4.0:
			_atk_min_gap = minf(_atk_min_gap, gap)
		if not in_zone:
			_attacking = false
			main.score_end_attack(car, _atk_hit, _atk_min_gap, _atk_tactic)
