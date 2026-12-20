class_name SegmentEvents
extends RefCounted

## Zdarzenia odcinków (bajt b3 kodu SegmentCode; inbox
## 2026-11-13-urozmaicenia-plan-i-kod-odcinka, etap 1). Kod odcinka jest
## ukryty przed graczem (ustalenie użytkownika) - tylko log "ODCINEK ...".
##
## Najważniejsze: auto nie może pojawić się w polu widzenia, a przed autem
## gracza widać do TrafficZone.FAR_VIEW_DIST (2 km). Wolna przeszkoda
## postawiona 2 km przed graczem jest doganiana dopiero po kilku km, więc
## zdarzenie wyzwala się wg PRZEWIDYWANEGO SPOTKANIA: przeszkoda o prędkości
## s (ułamek prędkości gracza; ujemna = jedzie na gracza) postawiona HIDE_DIST
## przed graczem spotka go po HIDE_DIST / (1 - s) metrach jazdy gracza -
## wyzwalamy, gdy to wypada MEET_IN m w głąb odcinka (lead_for).
## Pościg od tyłu startuje przy wjeździe w odcinek (za graczem, poza
## lusterkiem), korek to okno gęstości w TrafficZone.
##
## Scena (xr_main) udostępnia: _spawn_bot, _spawn_oncoming, _bots,
## _oncoming, _drv, _can_vanish, feud, _bot_gang, _gang_paint, hwy_lane_bridge,
## _traffic, _score_pay, score, race_time, camera, car.

const HIDE_DIST := 2100.0             # > TrafficZone.FAR_VIEW_DIST
const MEET_IN := 300.0                # [m] spotkanie w głąb odcinka
const LOOKAHEAD := 8                  # ile odcinków naprzód sprawdzać
const EVENT_BOT_CAP := 16             # więcej botów - zdarzenie przepada
const AMBUSH_TRIGGER := 60.0          # [m] gracz tak blisko - zasadzka rusza
const BLOCK_TRIGGER := 35.0           # [m] gracz za blokadą - zajeżdżanie
const WRONG_WARN := 600.0             # [m] zapowiedź pod prąd (>= 4 s przy 140 km/h)
## Ile aut zdarzenie potrzebuje (miejsce robione kosztem zwykłego ruchu).
const NEED := {3: 2, 4: 2, 5: 2, 6: 4, 7: 3}
## Prędkość przeszkody jako ułamek limitu (spotkanie i speed_k bota).
const SPEED := {1: 0.6, 2: -1.0, 3: 0.0, 5: 0.6, 6: 0.75, 7: 0.5}

var code: SegmentCode
var main
var rng := RandomNumberGenerator.new()
## k -> wynik ("ok", "przepadło: ...") - do testów i logu.
var done := {}
## Zdarzenie wymuszone w teście: k -> [event, ev_level].
var forced := {}
var _cur_k := -1
var _jam_k := -1
## Waśń zdarzenia: [ga, gb, k] - wrogość cofana po wyjściu z odcinka
## (chyba że para była wroga wcześniej; przegląd PR #90).
var _feud_ev: Array = []
## Boty zepchnięte na prawy pas przed kierowcą pod prąd: bot -> dawny pas.
var _yielded := {}
var _horn_t := 0.0

## Korek za szczytem (pułapka 6, TrapPlan): stoi od queue_end w stronę
## queue_start na wszystkich pasach naszej jezdni, postawiony poza wzrokiem
## (> FAR_VIEW_DIST przed graczem), zanim gracz zobaczy cokolwiek zza
## szczytu. Zamrożony (bez kosztu fizyki), dopóki gracz nie podjedzie na
## JAM_WAKE; potem pełzanie JAM_CRAWL, a za queue_start (zator) rusza
## z limitem - korek rozładowuje się od czoła. Tył miga awaryjnymi
## (tr.hazards), tak jak auta, które do korka dojeżdżają.
const JAM_LOOK := 2600.0              # [m] tył korka tyle przed graczem - stawiamy
const JAM_GAP := 9.0                  # [m] między autami na pasie (stoją)
const JAM_CARS := 12
const JAM_WAKE := 150.0               # [m] gracz tak blisko tyłu - korek ożywa
const JAM_CRAWL := 15.0               # [km/h] pełzanie w korku
const JAM_JOIN := 250.0               # [m] spokojne auto tak blisko tyłu dołącza
## k pułapki -> wynik (jak `done`).
var trap_done := {}
## Auta korka: {"b", "tr", "hazard"} (tablica - przegląd od końca
## z remove_at, bez kopii kluczy co krok).
var _jam: Array = []
## k pułapki -> najmniejszy dist auta korka (tył) / plan pułapki; trwałe
## słowniki - co krok tylko nadpisywane (bez alokacji).
var _jam_rear := {}
var _jam_tr := {}


func _init(p_code: SegmentCode, p_main, seed_v := 1) -> void:
	code = p_code
	main = p_main
	rng.seed = seed_v


## Odcinek k z ewentualnym wymuszeniem (test).
func seg(k: int) -> Dictionary:
	var s: Dictionary = code.segment(k)
	if forced.has(k):
		s = s.duplicate()
		s["event"] = int(forced[k][0])
		s["ev_level"] = int(forced[k][1])
	return s


## Faza odcinka gracza: w "rest" nic wrogiego nowego (ekstremista, waśnie,
## scenki z naprzeciwka).
func calm_at(d: float) -> bool:
	return seg(code.index_at(d))["phase"] == "rest"


## Droga gracza do spotkania z przeszkodą `gap` m przed nim, gdy przeszkoda
## jedzie s x prędkości gracza (s < 0: na gracza). INF - nie dogoni.
static func lead_for(s: float, gap: float) -> float:
	var rel := 1.0 - s
	return INF if rel <= 0.05 else gap / rel


func step(delta: float) -> void:
	var p: float = main._last_safe_dist
	var k := code.index_at(p)
	if k != _cur_k:
		_cur_k = k
		print("ODCINEK ", code.describe(k), (" [wymuszone zdarzenie %s]" % SegmentCode.EVENTS[int(forced[k][0])]) if forced.has(k) else "")
	for kk in range(k, k + LOOKAHEAD):
		if done.has(kk):
			continue
		var s := seg(kk)
		var ev := int(s["event"])
		if ev == 0:
			continue
		var start := kk * SegmentCode.SEG_LEN
		var end := start + SegmentCode.SEG_LEN
		if p > end:
			done[kk] = "przepadło: odcinek minięty"
			continue
		if _due(ev, p, start):
			var r := _start(kk, ev, int(s["ev_level"]), start, end)
			if r != "":
				done[kk] = r
				print("ZDARZENIE k %d %s: %s" % [kk, SegmentCode.EVENTS[ev], r])
	_trap_jams(p)
	_update_active(delta)
	_update_jams(p)


## Czy już pora postawić zdarzenie (gracz w p, odcinek od `start`).
func _due(ev: int, p: float, start: float) -> bool:
	match ev:
		1:   # korek: okno gęstości, zanim ruch zacznie dokładać auta (700-1500 m)
			return p >= start - TrafficZone.AHEAD
		4:   # pościg od tyłu: przy wjeździe w odcinek
			return p >= start
	var lead := lead_for(float(SPEED.get(ev, 0.6)), HIDE_DIST)
	return p + minf(lead, 20000.0) >= start + MEET_IN


## Postawienie zdarzenia. "" = jeszcze nie (np. miejsce widoczne) - próba
## w następnym kroku; inny tekst = wynik (ok / przepadło).
func _start(k: int, ev: int, lvl: int, start: float, end: float) -> String:
	var p: float = main._last_safe_dist
	if ev == 1:
		main._traffic_ensure()
		main._traffic.jam_from = start
		main._traffic.jam_to = end
		_jam_k = k
		return "ok (korek %.0f-%.0f m)" % [start, end]
	if ev != 2:
		_make_room(NEED.get(ev, 2))
		if main._bots.size() >= EVENT_BOT_CAP:
			return "przepadło: limit botów"
	match ev:
		2:
			return _wrong_way(p, lvl)
		3:
			return _ambush(p, lvl)
		4:
			return _chase(p, lvl)
		5:
			return _blockade(p, lvl)
		6:
			return _feud(p, lvl)
		7:
			return _truck(p, lvl)
	return "przepadło: nieznane"


## Zdarzenie ma pierwszeństwo przed tłem: przy limicie spokojne auta
## ruchu (nie zdarzenia, nie w szale) za graczem i poza wzrokiem wracają do
## puli - liczba aut zostaje w limicie (budżet fizyki Questa).
func _make_room(need: int) -> void:
	var over: int = main._bots.size() + need - EVENT_BOT_CAP
	if over <= 0:
		return
	var p: float = main._last_safe_dist
	var cands: Array = []
	for b in main._bots:
		var drv: BotDriver = main._drv(b)
		if drv.event == "" and drv.rage < 0.05 and drv.persona == "" and drv.dist < p - 50.0 \
				and main._can_vanish(b.global_position):
			cands.append(b)
	cands.sort_custom(func(a, b): return main._drv(a).dist < main._drv(b).dist)
	for i in range(mini(over, cands.size())):
		main._bots.erase(cands[i])
		main._retire_bot(cands[i])


## Miejsce przed graczem poza wzrokiem (-1 = brak: trasy jeszcze nie ma albo
## widać - spróbujemy w następnym kroku).
func _hidden_ahead(p: float, lane: int) -> float:
	var d := p + HIDE_DIST + rng.randf_range(0.0, 150.0)
	if main.track.is_gap_at(d) or d > main.track.total_length() - 30.0:
		return -1.0
	var xf: Transform3D = main.track.transform_at_distance(d)
	if not main._can_vanish(xf.origin + xf.basis.x * main.hwy_lane_bridge(lane, d)):
		return -1.0
	return d


func _limit(d: float) -> float:
	var smp: Dictionary = main.track.sample_at(d)
	return 110.0 if smp.is_empty() else float(smp["limit"])


## Bot zdarzenia: spawn i ustawienia kierowcy; null - nie wyszło.
func _bot(d: float, lane: int, k_speed: float, ev_name: String) -> StuntCar:
	var n: int = main._bots.size()
	# Limit w pętli zdarzenia (waśń stawia kilka aut naraz; przegląd PR #90).
	if n >= EVENT_BOT_CAP:
		return null
	main._spawn_bot(d, lane, _limit(d) * maxf(k_speed, 0.05))
	if main._bots.size() == n:
		return null
	var b: StuntCar = main._bots[-1]
	var drv: BotDriver = main._drv(b)
	drv.speed_k = k_speed
	drv.event = ev_name
	return b


func _wrong_way(p: float, _lvl: int) -> String:
	var d := _hidden_ahead(p, 1)
	if d < 0.0:
		return ""
	var v := _limit(d) * rng.randf_range(0.95, 1.1)
	var n: int = main._oncoming.size()
	main._spawn_oncoming(d, 0, v)
	if main._oncoming.size() == n:
		return ""
	var o: OncomingCar = main._oncoming[-1]
	o.wrong_way = true
	o.car.global_transform = main._wrong_way_pose(main.track.transform_at_distance(d), o.car.wheel_radius, NAN, d)
	return "ok (pod prąd %.0f m przed graczem, %.0f km/h)" % [d - p, v]


func _ambush(p: float, lvl: int) -> String:
	var d := _hidden_ahead(p, 0)
	if d < 0.0:
		return ""
	var nb := 1 + (1 if lvl >= 2 else 0)
	for i in range(nb):
		var di := d + i * 25.0
		var b := _bot(di, 0, 0.0, "ambush")
		if b == null:
			break
		var drv: BotDriver = main._drv(b)
		# Na pasie awaryjnym, stoi (zamrożony - bez kosztu fizyki).
		var xf: Transform3D = main.track.transform_at_distance(di)
		b.global_transform = Transform3D(xf.basis, xf.origin + xf.basis.x * drv._x_shoulder_off() + xf.basis.y * 0.9)
		b.linear_velocity = Vector3.ZERO
		b.freeze = true
		drv.hold = true
	return "ok (zasadzka, %d aut, %.0f m przed graczem)" % [nb, d - p]


func _chase(p: float, lvl: int) -> String:
	var n := 0
	for i in range(1 + lvl):
		var d := p - rng.randf_range(350.0, 500.0) - i * 40.0
		var xf: Transform3D = main.track.transform_at_distance(d)
		if not main._can_vanish(xf.origin + xf.basis.x * main.hwy_lane_bridge(1, d)):
			continue
		var b := _bot(d, 1, 1.2, "chase")
		if b == null:
			continue
		main._drv(b).enrage("chase")
		n += 1
	return "ok (pościg, %d aut)" % n if n > 0 else ""


func _blockade(p: float, _lvl: int) -> String:
	var d := _hidden_ahead(p, 1)
	if d < 0.0:
		return ""
	var k := float(SPEED[5])
	var a := _bot(d, 0, k, "blockade")
	var b := _bot(d + 3.0, 1, k, "blockade")
	if a == null or b == null:
		return "przepadło: spawn"
	return "ok (blokada %.0f m przed graczem)" % (d - p)


func _feud(p: float, lvl: int) -> String:
	var d := _hidden_ahead(p, 0)
	if d < 0.0:
		return ""
	var ga: int = rng.randi() % main.GANGS
	var gb: int = (ga + 1 + rng.randi() % (main.GANGS - 1)) % main.GANGS
	if not main.feud.gangs_hostile(ga, gb):
		_feud_ev.append([ga, gb, code.index_at(d)])
	main.feud.set_hostile(ga, gb, true)
	var n := 0
	for i in range(1 + lvl):
		for g in [ga, gb]:
			var b := _bot(d + n * 30.0, n % 2, float(SPEED[6]), "feud")
			if b == null:
				continue
			var id := b.get_instance_id()
			main.feud.remove_bot(id, main.race_time, false)
			main._bot_gang[id] = g
			main.feud.add_bot(id, g)
			if main._gs:
				b.set_paint(main._gs.PAINTS[main._gang_paint(g)])
			n += 1
	return "ok (waśń gangów %d i %d, %d aut)" % [ga, gb, n]


func _truck(p: float, lvl: int) -> String:
	var d := _hidden_ahead(p, 0)
	if d < 0.0:
		return ""
	var t := _bot(d, 0, float(SPEED[7]), "truck")
	if t == null:
		return "przepadło: spawn"
	# Za nią 1-2 auta, które ją wyprzedzają lewym pasem.
	for i in range(1 + mini(lvl, 1)):
		_bot(d - 60.0 - i * 45.0, 1, 0.95, "truck_follow")
	return "ok (wolne auto %.0f m przed graczem)" % (d - p)


## Zdarzenia w toku: zasadzka rusza, blokada zajeżdża, pod prąd ostrzega
## i daje punkty za minięcie, korek się kończy.
func _update_active(delta: float) -> void:
	var p: float = main._last_safe_dist
	for fe in _feud_ev.duplicate():
		if p > (int(fe[2]) + 1) * SegmentCode.SEG_LEN:
			main.feud.set_hostile(int(fe[0]), int(fe[1]), false)
			_feud_ev.erase(fe)
	if _jam_k >= 0 and p > (_jam_k + 1) * SegmentCode.SEG_LEN + TrafficZone.BEHIND:
		main._traffic.jam_from = INF
		main._traffic.jam_to = -INF
		_jam_k = -1
	for b in main._bots:
		var drv: BotDriver = main._drv(b)
		if drv.event == "":
			continue
		var gap: float = drv.dist - p
		if drv.hold and drv.event == "ambush" and gap < AMBUSH_TRIGGER:
			drv.hold = false
			b.freeze = false
			drv.enrage("ambush")
			print("ZASADZKA: rusza %.0f m przed graczem" % gap)
		elif drv.event == "blockade" and drv.rage < 0.05 and gap > 0.0 and gap < BLOCK_TRIGGER:
			drv.enrage("blockade")
	_horn_t -= delta
	for o in main._oncoming:
		if not o.wrong_way or not is_instance_valid(o.car):
			continue
		var c: StuntCar = o.car
		var ahead: float = o.dist - p
		if ahead < WRONG_WARN and ahead > -20.0:
			# Zapowiedź: miga długimi, trąbi; spokojne auta przed graczem
			# zjeżdżają na prawy pas.
			c.set_high_beam(1.0 if fmod(main.race_time, 0.5) < 0.25 else 0.0)
			if _horn_t <= 0.0:
				_horn_t = 1.2
				BotDriver.horn_on(c).play()
			for b in main._bots:
				var drv: BotDriver = main._drv(b)
				if drv.event == "" and drv.rage < 0.05 and drv.dist > p and drv.dist < o.dist:
					if not _yielded.has(b):
						_yielded[b] = drv.lane
					drv.lane = 0
		if absf(ahead) < 15.0:
			var lat := absf((c.global_position - main.car.global_position).dot(main.car.global_basis.x)) - 1.8
			o.min_gap = minf(o.min_gap, maxf(lat, 0.0))
		if not o.passed and ahead < -6.0:
			o.passed = true
			c.set_high_beam(0.0)
			# Zepchnięte boty wracają na swoje pasy.
			for b in _yielded:
				if is_instance_valid(b) and main._bots.has(b):
					main._drv(b).lane = int(_yielded[b])
			_yielded.clear()
			# Bez kontaktu (odstęp boków > 5 cm; po zbliżeniu auto i tak
			# przechodzi na fizykę - loose nie znaczy zderzenia).
			if o.min_gap < INF and o.min_gap > 0.05:
				var pts := ExtremistBrain.pass_points(o.min_gap)
				main._score_pay(main.score.award_free("wrongway_pass", pts, main.race_time, "MINĄŁEŚ KIEROWCĘ POD PRĄD"))


## Pułapki 6 przed graczem: korek stawiany JAM_LOOK m przed tyłem.
func _trap_jams(p: float) -> void:
	var traps: TrapPlan = main.track.get("traps")
	if traps == null:
		return
	for tr in traps.traps(p, p + JAM_LOOK):
		if int(tr["trap"]) != 6:
			continue
		var qe := float(tr["queue_end"])
		# Odcinek od nowa (_restart_section zabiera boty) przed korkiem -
		# korek stawiany jeszcze raz (pułapka jest zawsze).
		if trap_done.has(int(tr["k"])) and String(trap_done[int(tr["k"])]).begins_with("ok") \
				and p < qe - JAM_WAKE and not _jam_alive(int(tr["k"])):
			trap_done.erase(int(tr["k"]))
		if trap_done.has(int(tr["k"])):
			continue
		if p > qe - JAM_WAKE:
			trap_done[int(tr["k"])] = "przepadło: gracz za blisko"
			continue
		if qe - p > JAM_LOOK:
			continue
		var r := _trap_jam(tr)
		if r != "":
			trap_done[int(tr["k"])] = r
			print("PUŁAPKA k %d korek za szczytem: %s" % [int(tr["k"]), r])


## Postawienie korka; "" = jeszcze nie (miejsce widać albo trasy brak).
func _trap_jam(tr: Dictionary) -> String:
	var qe := float(tr["queue_end"])
	var qs := float(tr["queue_start"])
	if main.track.is_gap_at(qs) or qs > main.track.total_length() - 30.0:
		return ""
	var n_l := _jam_lanes(qe)
	var per := mini(floori(float(JAM_CARS) / float(n_l)), int((qs - qe) / JAM_GAP))
	var spots := []
	for i in range(per):
		for l in range(n_l):
			# Pasy przesunięte o pół odstępu - nie stoją jak od linijki.
			var d := qe + JAM_GAP * (float(i) + 0.5 * float(l % 2))
			# Liczba pasów w miejscu auta (zwężenie w korku - hwy_lane_at
			# przycina pas, dwa auta stałyby w sobie).
			if l >= _jam_lanes(d):
				continue
			var xf: Transform3D = main.track.transform_at_distance(d)
			var pos: Vector3 = xf.origin + xf.basis.x * main.hwy_lane_at(l, d)
			if not main._can_vanish(pos):
				return ""
			spots.append([d, l, i == 0])
	_make_room(spots.size())
	var n := 0
	for sp in spots:
		var b := _bot(float(sp[0]), int(sp[1]), 0.0, "trap_jam")
		if b == null:
			break
		var d := float(sp[0])
		var xf: Transform3D = main.track.transform_at_distance(d)
		# Wysokość jak na szynie (BotDriver, 0,62 m - osiadłe na kołach):
		# zamrożony nie wisi i nie opada przy budzeniu na oczach gracza.
		b.global_transform = Transform3D(xf.basis, xf.origin + xf.basis.x * main.hwy_lane_at(int(sp[1]), d) + xf.basis.y * 0.62)
		b.linear_velocity = Vector3.ZERO
		b.angular_velocity = Vector3.ZERO
		for w in b.wheels:
			w.omega = 0.0
		b.freeze = true
		var drv: BotDriver = main._drv(b)
		drv.hold = true
		drv.speed_k = 0.0
		_jam_add(b, tr, bool(sp[2]))
		n += 1
	if n == 0:
		return "przepadło: spawn"
	return "ok (%d aut, %.0f-%.0f m, %d pasy)" % [n, qe, qs, n_l]


## Pasy naszej jezdni w miejscu d (1-3; bez przekrojów 2).
func _jam_lanes(d: float) -> int:
	if not main.track.sections:
		return 2
	return clampi((main.track.sections.lanes_at(d)["fwd"] as Array).size(), 1, 3)


## Auto do korka; awaryjne tylko z tr.hazards (poziom 3 - bez nich).
func _jam_add(b: StuntCar, tr: Dictionary, rear: bool) -> void:
	# Auto jest najwyżej w jednym korku (wpis z poprzedniego - np. auto
	# z puli użyte ponownie - migałby awaryjnymi starego korka).
	for i in range(_jam.size() - 1, -1, -1):
		if _jam[i]["b"] == b:
			_jam.remove_at(i)
	_jam.append({"b": b, "tr": tr, "hazard": rear and bool(tr["hazards"])})
	var k := int(tr["k"])
	_jam_tr[k] = tr
	if not _jam_rear.has(k):
		_jam_rear[k] = INF


## Spokojne auto (ruch) dojeżdża do korka i staje na końcu - miga
## awaryjnymi jak tył korka, o ile poziom je przewiduje.
func _jam_join(b: StuntCar, tr: Dictionary) -> void:
	var drv: BotDriver = main._drv(b)
	drv.event = "trap_jam"
	drv.speed_k = 0.0                      # pełzanie od następnego kroku
	_jam_add(b, tr, true)


## Korek w toku: budzenie przy graczu, rozładowanie za zatorem, awaryjne,
## dojeżdżające spokojne auta stają na końcu.
func _update_jams(p: float) -> void:
	if _jam.is_empty():
		if not _jam_rear.is_empty():
			_jam_rear.clear()
			_jam_tr.clear()
		return
	var blink := fmod(main.race_time, 0.8) < 0.4
	for k in _jam_rear:
		_jam_rear[k] = INF
	var i := _jam.size() - 1
	while i >= 0:
		var j: Dictionary = _jam[i]
		i -= 1
		var b = j["b"]
		# Auto z puli użyte ponownie ma nowego kierowcę (event "").
		if not is_instance_valid(b) or not main._bots.has(b) or main._drv(b).event != "trap_jam":
			_jam.remove_at(i + 1)
			continue
		var tr: Dictionary = j["tr"]
		var drv: BotDriver = main._drv(b)
		var crawl := JAM_CRAWL / maxf(_limit(drv.dist), 10.0)
		if drv.rage > 0.05:
			b.set_hazard(false)
			_jam.remove_at(i + 1)
			continue
		if drv.hold:
			if p > float(tr["queue_end"]) - JAM_WAKE:
				drv.hold = false
				b.freeze = false
				b.linear_velocity = Vector3.ZERO
				drv.speed_k = crawl
		elif drv.dist > float(tr["queue_start"]):
			if drv.speed_k < 1.0:
				drv.speed_k = 1.0
				b.set_hazard(false)
				j["hazard"] = false
			continue
		else:
			drv.speed_k = crawl if p > float(tr["queue_end"]) - JAM_WAKE else 0.0
		b.set_hazard(bool(j["hazard"]) and blink)
		var k := int(tr["k"])
		if drv.dist < float(_jam_rear[k]):
			_jam_rear[k] = drv.dist
	# Spokojne auta (ruch) dojeżdżające do korka stają za nim - także na
	# szynie, gdzie nie hamują przed autami (przejechałyby przez korek).
	for k in _jam_rear:
		var back := float(_jam_rear[k])
		if back == INF:
			continue
		var tr: Dictionary = _jam_tr[k]
		for b in main._bots:
			var drv: BotDriver = main._drv(b)
			if drv.event != "" or drv.rage > 0.05 or drv.persona != "" \
					or drv.dist >= float(tr["queue_start"]) or drv.dist < back - JAM_JOIN:
				continue
			_jam_join(b, tr)


func _jam_alive(k: int) -> bool:
	for j in _jam:
		var b = j["b"]
		if int(j["tr"]["k"]) == k and is_instance_valid(b) and main._bots.has(b) \
				and main._drv(b).event == "trap_jam":
			return true
	return false


## Ruch (TrafficZone) nie stawia aut w korku ani tuż przed nim - na szynie
## jechałyby przez stojące auta. Za korkiem i przed nim (dalej) - tak.
func jam_blocks(d: float) -> bool:
	for j in _jam:
		var tr: Dictionary = j["tr"]
		if d > float(tr["queue_end"]) - 200.0 and d < float(tr["queue_start"]) + 30.0:
			return true
	return false
