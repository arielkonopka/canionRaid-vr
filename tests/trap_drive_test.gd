extends SceneTree
## Test sceny pułapek (etap 4a, TrapPlan) na autostradzie: autopilot przez
## pułapkę (prędkość ustawiana jak w structure_drive_test), sprawdza
## geometrię, znaki i nawierzchnię w scenie.
##   godot --headless --xr-mode off -s res://tests/trap_drive_test.gd -- luk </dev/null
##   (z oknem i katalogiem: zrzuty)  ... -- luk /katalog
## Rodzaje: luk (0, trasa 18: 1,95 km), plama (12, trasa 74: 3,45 km),
## zw_tunel (1, trasa 60: 14,7 km), roboty (13, trasa 78: 56,9 km, poziom 2),
## drzewa (9, trasa 123: 44,6 km), korek (6, trasa 288: 15,8 km, za szczytem;
## autopilot przenika przez auta - sprawdza obecność, miejsce i światła
## korka, nie hamowanie),
## wiadukt_niski (7, trasa 117: 48,2 km, poziom 2),
## most_waski (10, trasa 258: 15,8 km, poziom 1),
## wiatr (11, trasa 128: estakada 37,4 km, poziom 2). Trasy od gęstości
## pułapek 2026-12-19 (wcześniej zw_tunel 35 - na 32 strefa zwężenia przepada
## przy stacji, wiadukt 109, wiatr 159 - tam pułapka tego rodzaju zniknęła
## albo zmieniła poziom); po scaleniu z 4b 2026-12-20 zw_tunel 60 (na 34
## strefa przepadła), korek, roboty i most_waski w innych miejscach tych tras.
## luk140 (0 poziom 3,
## trasa 1203 od km 97, łuk w km 106,95: drugi przejazd ze spec - fizycznie
## 140 km/h przez łuk, auto ma wypaść albo się ślizgać; trasa startuje od
## START, bo poziom 3 jest za km 100), luk3 (ten sam łuk poziomu 3
## sprawdzany jak luk: kształt, znaki i bot przy limicie na R r_end - punkt 4
## przeglądu PR #116). Trasa 997 miała ten łuk w km 102,15 - w dużym mieście
## (km 100-105, 30 km/h), gdzie łuk pułapki już nie powstaje
## (TrapPlan._plan_busy); przypięte auto jedzie przez to miasto.
## Start km 97 (było 98): od plamy poza miastem (przegląd gęstości
## 2026-12-20) przy starcie z km 98 kurs na prostej przed łukiem był inny
## i generator łuk skreślał (TrapPlan.drop) - test jechał prostą.
## Przejazd kolejowy (8, etap 4b): przejazd (poziom 0), przejazd1 (poziom 1,
## półzapory), przejazd2 (poziom 2, same światła) - przypięte auto z limitem
## staje przed linią zatrzymania, gdy przejazd się zamknie, czeka na pociąg
## i jedzie dalej; przejazd3 (poziom 3, tylko krzyż i gwizd) - kierowca nie
## zwalnia (90 km/h, fizyka): garb odrywa auto albo auto wjeżdża w pociąg.
## Trasy i starty przejazdów (po scaleniu z gęstością 2026-12-20): przejazd
## 1029 od km 77 (tor 81,5 km), przejazd1 1027 od km 5 (10,35 km; na 1030
## przejazd stracił pociąg), przejazd2 1015 od km 31 (35,85 km; na 1003 przed
## nim stanął przejazd poziomu 0), przejazd3 271 od km 102 (106,2 km).

const KINDS := {"luk": [18, 0], "plama": [74, 12], "zw_tunel": [60, 1], "roboty": [78, 13], "drzewa": [123, 9],
		"korek": [288, 6], "wiadukt_niski": [117, 7], "most_waski": [258, 10], "wiatr": [128, 11],
		"luk140": [1203, 0], "luk3": [1203, 0],
		"przejazd": [1029, 8], "przejazd1": [1027, 8], "przejazd2": [1015, 8], "przejazd3": [271, 8]}
const START := {"luk140": 97000.0, "luk3": 97000.0, "przejazd": 77000.0, "przejazd1": 5000.0,
		"przejazd2": 31000.0, "przejazd3": 102000.0}
## Poziom pułapki, której szuka przypadek (bez wpisu: pierwsza z rodzaju).
const LEVEL := {"luk140": 3, "luk3": 3, "przejazd": 0, "przejazd1": 1, "przejazd2": 2, "przejazd3": 3}
## Zrzut z okna (Wayland): ujęcie trzymane tyle klatek (wcześniej bywa poprzednie).
const HOLD := 40

var main
var kind := "luk"
var f := 0
var fails := 0
var out_dir := ""
var tr := {}
var lives_lost := 0
var cam: Camera3D
var shots: Array = []
var shot_i := 0
var pending := ""
var pend_f := 0
# łuk
var min_r := INF
var straight_dev := 0.0
var yaw_in := NAN
var yaw_out := NAN
var signs := {}
var sign_list := []                # [rodzaj, d] - wszystkie znaki (słownik gubi powtórzone)
var u3s := {}
var mid_len := 0.0                 # długość przejściówki r -> r_end (krzywizna pośrednia)
var last_p := NAN
var bot: StuntCar = null           # bot przy limicie na łuku (przegląd PR #116)
var bot_off := 0.0                 # najdalej od osi jezdni [m]
var bot_vmin := INF
var bot_done := false
var bot_rage := 0.0                # najwyższy szał bota na łuku (ma być spokojny)
# luk140
var drv: Node = null               # wejścia auta po xr_main (process_physics_priority)
var free_dev := 0.0                # najdalej od środka pasu [m]
var free_beta := 0.0               # największy kąt znoszenia [°]
var free_road := true
var free_vin := 0.0
# plama
var patch_samples := 0
var patch_ok := 0
var patch_body := false
# zw_tunel / roboty
var sz := {}
var arrow_d := NAN
var ghost_ok := false
# drzewa
var tree_n := 0
var trunks := false
var rail_hits := 0
var rail_probes := 0
# korek
var jam_seen := -1
var jam_lanes := {}
var jam_frozen := 0
var jam_in := 0
var hazard_seen := false
var jam_woke := false
var jam_released := 0
var jam_flag_bad := 0
var jam_lvl3 := ""
# wiadukt_niski
var ray_clear := NAN
var ray_what := ""
var bar_clear := 0.0
var calm: StuntCar
var calm_top := NAN
var calm_state := ""
var calm_p0 := Vector3.ZERO           # pozycja na początku okna postoju
var calm_move := -1.0                 # największe przesunięcie w oknie [m]
var calm_vmax := 0.0
var calm_n := 0
var calm_rage := 0.0                  # najwyższy szał spokojnego (ma zostać 0)
var ram_beam := ""                    # uderzenie skrzynią w pomost (ścieżka, y w aucie)
var ram: StuntCar
var ram_free := false
var ram_t := 0.0
var ram_v0 := 0.0
var ram_state := ""
# most_waski
var deck_n := 0
## Bariera w pasie rozdziału na pomoście nie otwiera się (WrongSide): -1 nie sprawdzone.
var deck_median_open := -1
var deck_w_dev := 0.0
var lane_dev := 0.0
var rail_far := 0.0
var rail_miss := 0
var bot_n := 0
var bot_close := 0
var ww_n := 0
var ww_dev := 0.0
var ww_room := INF
var onc_room := INF
# wiatr: przyspieszenie w poprzek (zmierzone z prędkości między krokami)
# wobec siły wiatru / masy; prędkość ustawiona w poprzednim kroku.
var v_set := Vector3.ZERO
var right_set := Vector3.ZERO
var a_meas := 0.0
var a_exp := 0.0
var wind_n := 0
var a_calm := 0.0
var a_calm_n := 0
var wind_sign_bad := 0
var gust_err := 0.0
var f_max := 0.0
var wind_calm_n := 0
var calm_bad := 0
var sock_n := 0
var sock_ok := 0
# wiatr: para swobodnych przejazdów z wiatrem i bez (_free_step).
const FREE_T := 3.0
const PRE_N := 30
var free_kind := ""
var free_t := 0.0
var free_s := Transform3D()
var free_ch: Node3D
var free_sv := Vector3.ZERO
var free_r0 := Vector3.ZERO
var free_off0 := 0.0
var free_g := 0.0
var free_f := 0.0
var free_side := 0.0
var free_gap := 0
var drift := {}                        # rodzaj -> [w prawo od kursu [m], poryw [m/s], siła [N], w prawo od osi drogi [m]]
# przejazd kolejowy
var xing_node: RailCrossing = null
var xing_scene_done := false
var xing_hump := NAN
var xing_limit := -1.0
var xing_gap_ok := false
var xing_train := false
var xing_whistle_t := NAN
var xing_front_t := NAN
var xing_coll := false
var xing_lights_p := NAN               # od linii zatrzymania, gdy zapaliły się światła [m]
var xing_lights_v := 0.0
var xing_max_p := -INF                 # najdalej za linią przy zamkniętym [m]
var xing_wait := 0.0                   # postój przed linią [s]
var xing_passed := false
var xing_slots := 0
var xing_onc := 0
var xing_arm := 0.0
var xing_flash := false
var xing_hit := false
var xing_air := 0.0
var xing_free_t := 0.0
var xing_shot_gates := false
var xing_shot_train := false
var cam_hold := false


func _initialize() -> void:
	var gs = root.get_node("GameSettings")
	gs.persist = false
	gs.track_mode = "autostrada"
	gs.weather = "dry"
	gs.crash_replay = false
	for a in OS.get_cmdline_user_args():
		if KINDS.has(a):
			kind = a
		elif a != "":
			out_dir = a
	EndlessTrack.test_seed = int(KINDS[kind][0])
	EndlessTrack.test_start_dist = float(START.get(kind, 0.0))
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _check(ok: bool, what: String) -> void:
	print(("  OK  " if ok else "  BŁĄD ") + what)
	if not ok:
		fails += 1


func _physics_process(_delta: float) -> bool:
	f += 1
	if f == 5:
		main.race_state = main.Race.RACING
		main.seg_rhythm = false
		var st0 := float(START.get(kind, 0.0))
		main.start_distance = maxf(main.start_distance, st0)
		main.car.place(main._safe_pose(st0 + 300.0))
		main.car._settle_t = 0.0
		main._last_safe_dist = st0 + 300.0
		for t in main.track.traps.traps(st0 + 2000.0, st0 + 60000.0):
			if int(t["trap"]) == int(KINDS[kind][1]) and (not LEVEL.has(kind) or int(t["level"]) == int(LEVEL[kind])):
				tr = t
				break
		if tr.is_empty():
			_check(false, "brak pułapki %s na trasie" % kind)
			return _end()
		print("  pułapka %d poziom %d na %.0f m" % [tr["trap"], tr["level"], tr["d"]])
		var d0 := float(tr["d"])
		shots = [["znak", d0 - 200.0, "road"], ["przed", d0 - 60.0, "road"], ["na", d0 + 40.0, "road"]]
		if kind == "korek":
			shots = [["szczyt", d0 - 60.0, "road"], ["za", d0 + 10.0, "road"], ["tyl", float(tr["queue_end"]) - 60.0, "road"]]
		if kind.begins_with("przejazd"):
			var sdx := TrapPlan.sign_dist(int(tr["level"]))
			shots = [["znak", d0 - sdx - 30.0, "road"], ["przed", d0 - 120.0, "road"]]
			if kind != "przejazd3":
				shots.append(["za", d0 + 30.0, "road"])
	if f < 8:
		return false
	if f > Engine.physics_ticks_per_second * 60 * 20:
		_check(false, "test w limicie czasu (20 min gry)")
		return _end()
	if main.race_state == main.Race.FINISHED:
		# Koniec żyć (zdarzenia odcinków: zasadzka, ekstremista) - bez czekania 20 min.
		_check(false, "koniec jazdy przed końcem testu (dystans %.0f m)" % main._last_safe_dist)
		return _end()
	var p: float = main._last_safe_dist
	var d0 := float(tr["d"])
	var d1 := float(tr.get("end", d0 + 400.0))
	main._grace_t = 1.0
	var v := 90.0 if p < d0 - 2500.0 else 20.0
	var lane_x: float = main.hwy_lane_off(0)
	if kind == "most_waski" and p >= d0 - 2500.0:
		# Wąski most: z ograniczeniem (pułapka bez obniżenia) prawym pasem
		# zwężonej jezdni.
		v = float(main.track.sample_at(p)["limit"]) / 3.6
		lane_x = main.hwy_lane_at(0, p + 2.0)
	if kind == "luk140":
		v = 90.0 if p < d0 - 2500.0 else 140.0 / 3.6
		if p > d0 - 400.0:
			return _free_drive(p, d0)
	if kind.begins_with("przejazd") and p >= d0 - 2500.0:
		if kind == "przejazd3" and p > d0 - 400.0:
			return _xing_free(p, d0)
		v = _xing_v(p, d0)
		_xing_step(p, d0)
	var cxf: Transform3D = main.track.transform_at_distance(p + 2.0)
	var off: float = (main.car.global_position - cxf.origin).dot(cxf.basis.x) - lane_x
	var in_wind := kind == "wiatr" and p > d0 - 300.0 and p < d1 + 100.0
	if in_wind:
		# Sondy tylko przy przypiętym aucie (nie w swobodnej jeździe ani
		# chwilę po niej - strefa wiatru wraca krok później).
		if free_kind == "" and free_gap < 25:
			_wind_probe(p, d0, d1)
		# Z ograniczeniem estakady; bez poprawki toru w poprzek (dryf
		# z jednego kroku to setne części mm), żeby opony nie maskowały wiatru.
		v = float(main.track.sample_at(p).get("limit", 72.0)) / 3.6
		off = 0.0
	if in_wind and _free_step(p, d0, d1):
		right_set = Vector3.ZERO
	else:
		main.car.global_basis = cxf.basis
		main.car.linear_velocity = -cxf.basis.z * v - cxf.basis.x * off * 2.0 + cxf.basis.y * minf(main.car.linear_velocity.dot(cxf.basis.y), 0.0)
		if in_wind:
			v_set = main.car.linear_velocity
			right_set = cxf.basis.x
		main.car.angular_velocity = Vector3.ZERO
	for b in main._bots:
		main.car.add_collision_exception_with(b)
	if p > d0 - 1600.0 and p < d1 + 100.0:
		if main.race_state == main.Race.EXPLODING:
			lives_lost += 1
		main._grace_t = 0.0
	if kind == "luk" or kind == "luk3":
		var y: float = main.track.transform_at_distance(p).basis.get_euler().y
		if p > d0 - TrapPlan.STRAIGHT_BEFORE + 50.0 and p < d0 - 5.0:
			var y2: float = main.track.transform_at_distance(p + 5.0).basis.get_euler().y
			straight_dev = maxf(straight_dev, absf(angle_difference(y, y2)) / 5.0)
		if is_nan(yaw_in) and p > d0 - 5.0:
			yaw_in = y
		if p > d0 + 20.0 and p < d0 + 400.0:
			var y3: float = main.track.transform_at_distance(p + 10.0).basis.get_euler().y
			var k := absf(angle_difference(y, y3)) / 10.0
			if k > 1e-5:
				min_r = minf(min_r, 1.0 / k)
		# Przejściówka r -> r_end: krzywizna pośrednia (bez skoku na granicy).
		if p > d0 and p < d0 + 500.0 and not is_nan(last_p):
			var y4: float = main.track.transform_at_distance(p + 2.0).basis.get_euler().y
			var k2 := absf(angle_difference(y, y4)) / 2.0
			var k_a := 1.0 / float(tr["r"])
			var k_b := 1.0 / float(tr["r_end"])
			if absf(k2 - (k_a + k_b) * 0.5) < (k_b - k_a) * 0.2:
				mid_len += p - last_p
		last_p = p
		_watch_bot(p, d0)
		if p > d0 + 600.0 and is_nan(yaw_out) and (bot_done or p > d0 + 1200.0):
			yaw_out = y
			_scan_items(d0)
			if pending == "":
				return _end()
	if kind == "plama":
		if p > d0 + 1.0 and p < d1 - 1.0:
			var sm: Dictionary = main.track.sample_at(p)
			patch_samples += 1
			if String(sm.get("surface", "")).begins_with("patch"):
				patch_ok += 1
			if not patch_body:
				for n in main.track._chunk_for(p).get_children():
					if String(n.name).begins_with("TrackBody_patch"):
						patch_body = absf(float(n.get_meta("grip")) - float(tr["grip"])) < 0.01
		if p > d1 + 100.0 and pending == "":
			_scan_items(d0)
			return _end()
	if kind == "zw_tunel" or kind == "roboty":
		var at_d := float(tr["drop_start"]) + 5.0 if kind == "zw_tunel" else d0 + 5.0
		if sz.is_empty() and p > at_d - 300.0:
			sz = main.track.sections.zone_at(at_d)
		if kind == "roboty" and not sz.is_empty() and p > d0 and p < d0 + float(sz["t_in"]) - 5.0:
			var c: Color = main.track.sections.road_color(p)
			ghost_ok = ghost_ok or (c.r > 0.0 and c.r < 0.5)
		if p > at_d + 400.0 and pending == "":
			_scan_items(d0)
			for dd in [d0 - 100.0, d0, d0 + 100.0]:
				var ch = main.track._chunk_for(dd)
				if ch == null:
					continue
				for n in ch.get_children():
					if String(n.name).contains("Arrow") and n is Node3D:
						var lo: Dictionary = main.track.lateral_offset((n as Node3D).global_position)
						if lo.has("sample"):
							arrow_d = float(lo["sample"]["dist"])
			return _end()
	if kind == "drzewa":
		if p > d0 + 50.0 and p < d1 - 50.0:
			if tree_n == 0:
				for n in main.track._chunk_for(p).get_children():
					if String(n.name).contains("TreeAlley"):
						tree_n = (n as MultiMeshInstance3D).multimesh.instance_count
					if String(n.name).contains("TreeTrunks"):
						trunks = true
			# Promień w prawo od jezdni na 0,6 m: barierki tu nie ma.
			var rx: Transform3D = main.track.transform_at_distance(p + 10.0)
			var rr := (rx.basis.x * Vector3(1, 0, 1)).normalized()
			var hw := float(main.track.sample_at(p + 10.0)["width"]) * 0.5
			var q := PhysicsRayQueryParameters3D.create(rx.origin + rr * (hw - 0.5) + Vector3.UP * 0.7, rx.origin + rr * (hw + 1.2) + Vector3.UP * 0.7)
			q.exclude = [main.car.get_rid()]
			rail_probes += 1
			var h: Dictionary = main.car.get_world_3d().direct_space_state.intersect_ray(q)
			if not h.is_empty() and String((h["collider"] as Node).name).contains("HighwayBarriers"):
				rail_hits += 1
		if p > d1 + 50.0 and pending == "":
			return _end()
	if kind == "korek":
		var qe := float(tr["queue_end"])
		var qs := float(tr["queue_start"])
		var jb: Array = []
		for b in main._bots:
			if main._drv(b).event == "trap_jam":
				jb.append(b)
		# 300 m przed szczytem (zza szczytu jeszcze nic nie widać): korek stoi.
		if jam_seen < 0 and p > d0 - 300.0:
			jam_seen = 0
			for b in jb:
				var drv: BotDriver = main._drv(b)
				if drv.dist >= qe - 1.0 and drv.dist <= qs:
					jam_in += 1
					jam_lanes[drv.lane] = true
					if b.freeze and drv.hold:
						jam_frozen += 1
			jam_seen = jb.size()
			print("  korek przy graczu %.0f m przed szczytem: %d aut, %d w [%.0f, %.0f], pasy %s" % [d0 - p, jb.size(), jam_in, qe, qs, str(jam_lanes.keys())])
		# Awaryjne tylko z planu (tr.hazards; poziom 3 bez nich) - także
		# auta ruchu dołączające na końcu.
		for j in main.segments._jam:
			if bool(j["hazard"]) and not bool(j["tr"]["hazards"]):
				jam_flag_bad += 1
		if p > d0 - 300.0 and p < qe:
			for b in jb:
				if not b._hazard_stars.is_empty() and b._hazard_stars[0].visible:
					hazard_seen = true
		if p > qe and p < qe + 30.0 and not jb.is_empty():
			jam_woke = true
			for b in jb:
				if main._drv(b).hold:
					jam_woke = false
		if p > qs + 150.0 and pending == "":
			for b in jb:
				if main._drv(b).speed_k >= 1.0:
					jam_released += 1
			_scan_items(d0)
			_scan_items(qe - TrapPlan.sign_dist(int(tr["level"])))
			jam_lvl3 = _jam_lvl3_check(p)
			return _end()
	if kind == "wiadukt_niski":
		_low_step(p, d0)
		if p > d0 + 100.0 and pending == "":
			_scan_items(d0)
			return _end()
	if kind == "most_waski":
		var lw := float(tr["lane_w"])
		var tpl := float(tr["taper"])
		# Znak przed skosem: skan zaraz za początkiem skosu (kawałek ze
		# znakiem zostaje w pamięci tylko jeden za bieżącym).
		if signs.is_empty() and p > d0 - tpl + 5.0:
			_scan_items(d0)
		# Auto pod prąd (segment_events / _update_oncoming) na skosie i pomoście:
		# oś węższego lewego pasa, nie w balustradzie pasa rozdziału; auta
		# z naprzeciwka w obrębie swojej (węższej) jezdni.
		if p > d0 - tpl and p < d1 + tpl:
			var dw := p + 10.0
			var wx: Transform3D = main.track.transform_at_distance(dw)
			var wr := (wx.basis.x * Vector3(1, 0, 1)).normalized()
			var whw := float(main.track.sample_at(dw)["width"]) * 0.5
			var pose: Transform3D = main._wrong_way_pose(wx, 0.33, NAN, dw)
			var px := (pose.origin - wx.origin).dot(wr)
			ww_n += 1
			ww_dev = maxf(ww_dev, absf(px - main.hwy_lane_at(1, dw)))
			ww_room = minf(ww_room, whw - (absf(px) + 0.95))
			for ol in [0.0, 1.0]:
				var ox: float = (main._oncoming_xf(dw, ol).origin - wx.origin).dot(wr)
				var o_in := -(whw + TrackGenerator.HIGHWAY_MEDIAN)
				onc_room = minf(onc_room, minf(o_in - (ox + 0.95), (ox - 0.95) - (o_in - 2.0 * whw)))
		if p > d0 + 10.0 and p < d1 - 10.0:
			deck_n += 1
			if deck_median_open < 0:
				# Zła jezdnia: na wąskim moście pas rozdziału zamykają też
				# balustrady - beton zostaje, luka go omija.
				var mc = main.track._chunk_for(p)
				deck_median_open = 1 if mc and mc.median_has(maxf(d0, mc.dist_range().x), minf(d1, mc.dist_range().y)) else 0
			var hw := float(main.track.sample_at(p + 10.0)["width"]) * 0.5
			deck_w_dev = maxf(deck_w_dev, absf(hw * 2.0 - 2.0 * lw))
			lane_dev = maxf(lane_dev, maxf(absf(main.hwy_lane_at(0, p) - lw * 0.5), absf(main.hwy_lane_at(1, p) + lw * 0.5)))
			# Balustrada z kolizją tuż przy krawędzi pasa, z obu stron.
			var rx: Transform3D = main.track.transform_at_distance(p + 10.0)
			var rr := (rx.basis.x * Vector3(1, 0, 1)).normalized()
			for sg in [-1.0, 1.0]:
				var q := PhysicsRayQueryParameters3D.create(rx.origin + rr * sg * (hw - 0.5) + Vector3.UP * 0.7,
						rx.origin + rr * sg * (hw + 1.0) + Vector3.UP * 0.7)
				q.exclude = [main.car.get_rid()]
				var h: Dictionary = main.car.get_world_3d().direct_space_state.intersect_ray(q)
				if h.is_empty() or not String((h["collider"] as Node).name).contains("HighwayBarriers"):
					rail_miss += 1
				else:
					rail_far = maxf(rail_far, absf(((h["position"] as Vector3) - rx.origin).dot(rr)) - hw)
			# Boty z fizyką na pomoście: nie ocierają o balustradę.
			for b in main._bots:
				if not is_instance_valid(b):
					continue
				var bl: Dictionary = main.track.lateral_offset(b.global_position)
				if not bl.has("sample") or float(bl["sample"]["dist"]) < d0 or float(bl["sample"]["dist"]) > d1:
					continue
				bot_n += 1
				if absf(float(bl["offset"])) > float(bl["sample"]["width"]) * 0.5 - 1.0:
					bot_close += 1
		if p > d1 + 300.0 and pending == "":
			return _end()
	if kind == "wiatr" and p > d1 + 100.0 and pending == "":
		_scan_items(d0)
		return _end()
	if kind.begins_with("przejazd") and p > d0 + 200.0 and pending == "":
		return _end()
	# Zrzuty.
	if out_dir != "":
		if cam == null:
			cam = Camera3D.new()
			cam.fov = 70.0
			cam.far = 3000.0
			cam.set_cull_mask_value(10, false)
			root.add_child(cam)
		cam.current = true
		if shot_i < shots.size() and pending == "" and not cam_hold and p > float(shots[shot_i][1]):
			var sh: Array = shots[shot_i]
			var at: Transform3D = main.track.transform_at_distance(p)
			cam.global_position = main.car.global_position + Vector3.UP * 1.3 + at.basis.z * 0.3
			cam.look_at(main.car.global_position - at.basis.z * 60.0 + Vector3.UP * 1.0, Vector3.UP)
			pending = sh[0]
			pend_f = f + (HOLD if kind.begins_with("przejazd") else 3)
			shot_i += 1
		if pending != "" and f >= pend_f:
			root.get_viewport().get_texture().get_image().save_png("%s/pulapka_%s_%s.png" % [out_dir, kind, pending])
			print("zrzut ", pending)
			pending = ""
			cam_hold = false
	return false


## Niski wiadukt: prześwit promieniem w górę, spokojny wysoki bot staje na
## poboczu przed belką, wysoki bez kierowcy (jak furiat) zatrzymuje się na niej.
## Spokojny zostaje w grze gangów: w kolejce nie wchodzi w waśń
## (BotDriver.low_waiting) - wcześniej potyczka (on_overtake/on_near) dawała
## jemu albo wysokiemu za nim szał 1.0 i ruszał z miejsca (sam do wiaduktu
## albo w tył spokojnego); stąd sprawdzenie szału w oknie postoju.
func _low_step(p: float, d0: float) -> void:
	var clear := float(tr["clear"])
	if is_nan(ray_clear) and p > d0 - 300.0:
		_measure_clear(d0 + 7.0)
		for n in main.track._chunk_for(d0).get_children():
			if String(n.name).contains("ClearanceBar"):
				bar_clear = float(n.get_meta("clear", 0.0))
	# Spokojny: furgon ze skrzynią 4,7 m 700 m przed wiaduktem (gracz 1,5 km).
	if calm == null and calm_state == "" and p > d0 - 1500.0:
		var n0: int = main._bots.size()
		main._spawn_bot(d0 - 700.0, 0)
		if main._bots.size() > n0:
			calm = main._bots[-1]
			main._bot_style(calm, "furgon")
			calm.set_cargo(4.7)
		else:
			calm_state = "nie powstał"
	# Okno postoju 5 s (gracz 20 m/s od d0-160 do d0-60, bot z fizyką):
	# stoi w miejscu - bez kołysania hamulec/wsteczny automatu.
	if calm != null and calm_state == "" and p > d0 - 160.0 and is_instance_valid(calm) and calm in main._bots:
		if calm_n == 0:
			calm_p0 = calm.global_position
			calm_move = 0.0
		calm_n += 1
		calm_move = maxf(calm_move, calm.global_position.distance_to(calm_p0))
		calm_vmax = maxf(calm_vmax, calm.linear_velocity.length())
		calm_rage = maxf(calm_rage, main._drv(calm).rage)
	if calm != null and calm_state == "" and p > d0 - 60.0:
		if not is_instance_valid(calm) or not (calm in main._bots):
			calm_state = "zniknął"
		else:
			var drv: BotDriver = main._drv(calm)
			var cx: Transform3D = main.track.transform_at_distance(drv.dist)
			var off: float = (calm.global_position - cx.origin).dot(cx.basis.x)
			var stop_d: float = drv._low_stop_d()
			var win := float(calm_n) / Engine.physics_ticks_per_second
			calm_state = "d %.0f m przed czołem (miejsce %d: %.0f m), w oknie %.1f s: v maks. %.2f m/s, przesunięcie %.2f m, bieg %d, szyna %s, %.1f m od osi (pobocze %.1f), rozbity %s, szał %.2f" % [
					d0 - drv.dist, drv._low_slot, d0 - stop_d, win, calm_vmax, calm_move, calm.gear, str(drv.on_rail),
					off, drv._x_shoulder_off(), str(calm.is_wrecked), calm_rage]
			# Na swoim miejscu albo w kolejce za innym wysokim (do 25 m dalej).
			var ok: bool = drv.dist < stop_d + 3.0 and drv.dist > stop_d - 25.0 and d0 - drv.dist > 25.0 \
					and win > 4.5 and calm_vmax < 0.3 and calm_move < 0.3 and calm.gear >= 0 and not drv.on_rail \
					and absf(off - drv._x_shoulder_off()) < 1.0 and not calm.is_wrecked and calm_rage < 0.05
			calm_state = ("OK " if ok else "ZLE ") + calm_state
			# Wierzch skrzyni nad jezdnią (stoi, z fizyką).
			var cs := calm.get_node("CargoShape") as CollisionShape3D
			var top := cs.global_position.y + (cs.shape as BoxShape3D).size.y * 0.5
			var q := PhysicsRayQueryParameters3D.create(calm.global_position + Vector3.UP * 0.5, calm.global_position + Vector3.DOWN * 4.0)
			q.exclude = [calm.get_rid()]
			var h: Dictionary = calm.get_world_3d().direct_space_state.intersect_ray(q)
			if not h.is_empty():
				calm_top = top - (h["position"] as Vector3).y
	# Taran: furgon ze skrzynią 4,7 m bez kierowcy na lewym pasie, 25 m/s
	# prowadzony do 8 m przed czołem, dalej sam (fizyka).
	if ram == null and ram_state == "" and p > d0 - 450.0:
		ram = main._take_bot()
		main._bot_style(ram, "furgon")
		ram.set_cargo(4.7)
		main.car.add_collision_exception_with(ram)
		var xf: Transform3D = main.track.transform_at_distance(d0 - 200.0)
		ram.place(Transform3D(xf.basis, xf.origin + xf.basis.x * main.hwy_lane_at(1, d0 - 200.0) + xf.basis.y * 0.9))
		ram._settle_t = 0.0
		for c in main._bots:
			ram.add_collision_exception_with(c)
	if ram != null and ram_state == "":
		var ns: Dictionary = main.track.nearest_sample(ram.global_position)
		var rd := float(ns.get("dist", 0.0))
		ram.throttle = 0.0
		ram.brake = 0.0
		ram.steer = 0.0
		if not ram_free:
			var rx: Transform3D = main.track.transform_at_distance(rd + 2.0)
			var ro: float = (ram.global_position - rx.origin).dot(rx.basis.x) - main.hwy_lane_at(1, rd)
			ram.global_basis = rx.basis
			ram.linear_velocity = -rx.basis.z * 25.0 - rx.basis.x * ro * 2.0 + rx.basis.y * minf(ram.linear_velocity.dot(rx.basis.y), 0.0)
			ram.angular_velocity = Vector3.ZERO
			if rd > d0 - 8.0:
				ram_free = true
				ram_v0 = ram.linear_velocity.length()
		else:
			ram_t += 1.0 / Engine.physics_ticks_per_second
			# Zatrzymał go pomost: kontakt z wiaduktem skrzynią (wysoko nad
			# kabiną), nie słupem ani jezdnią.
			var lh: Dictionary = ram.last_hit
			if ram_beam == "" and str(lh.get("what", "")).contains("Overpass") and (lh.get("at", Vector3.ZERO) as Vector3).y > 2.0:
				ram_beam = "%s, y %.1f m" % [str(lh["what"]).get_file(), (lh["at"] as Vector3).y]
			if ram_t > 2.0:
				var v := Vector2(ram.linear_velocity.x, ram.linear_velocity.z).length()
				var ok := v < 0.5 * ram_v0 and rd < d0 + 14.0 and ram_beam != ""
				ram_state = ("OK " if ok else "ZLE ") + "z %.0f do %.1f m/s, d %.1f m za czołem, uderzenie skrzynią w pomost: %s (ostatnie %s), konstrukcja %.0f%%" % [
						ram_v0, v, rd - d0, ram_beam if ram_beam != "" else "brak", str(lh.get("what", "-")), float(ram.damage["structure"]) * 100.0]


func _measure_clear(d: float) -> void:
	var xf: Transform3D = main.track.transform_at_distance(d)
	var o: Vector3 = xf.origin + xf.basis.x * main.hwy_lane_off(0)
	var ss: PhysicsDirectSpaceState3D = main.car.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(o + Vector3.UP * 2.0, o + Vector3.DOWN * 3.0)
	q.exclude = [main.car.get_rid()]
	var h: Dictionary = ss.intersect_ray(q)
	if h.is_empty():
		ray_clear = -1.0
		return
	var ry := (h["position"] as Vector3).y
	var q2 := PhysicsRayQueryParameters3D.create(Vector3(o.x, ry + 0.2, o.z), Vector3(o.x, ry + 12.0, o.z))
	q2.exclude = [main.car.get_rid()]
	var h2: Dictionary = ss.intersect_ray(q2)
	if h2.is_empty():
		ray_clear = INF
		return
	ray_what = String((h2["collider"] as Node).name)
	ray_clear = (h2["position"] as Vector3).y - ry
## Wiatr: siła z poprzedniego kroku wobec zmiany prędkości w poprzek;
## cisza poza strefą; rękawy wychylone w stronę porywu.
func _wind_probe(p: float, d0: float, d1: float) -> void:
	var c: StuntCar = main.car
	var dt := 1.0 / float(Engine.physics_ticks_per_second)
	# wind_force to siła z poprzedniego kroku - tego, który zaczął się od v_set.
	# Oś w poprzek auta (zawieszenie pcha wzdłuż osi "w górę"); bez składowej
	# grawitacji na przechyłce.
	if right_set != Vector3.ZERO:
		var a := (c.linear_velocity - v_set).dot(right_set) / dt + 9.81 * right_set.y
		if absf(c.wind_force.dot(right_set)) > 50.0:
			a_meas += a
			a_exp += c.wind_force.dot(right_set) / c.mass
			wind_n += 1
		elif c.wind_force == Vector3.ZERO and p < d0:
			a_calm += a
			a_calm_n += 1
	var g: float = main.track.traps.gust(p, main.race_time)
	if p < d0 - 20.0 or p > d1 + 20.0:
		wind_calm_n += 1
		if c.wind_force != Vector3.ZERO:
			calm_bad += 1
	elif p > d0 + 20.0 and p < d1 - 20.0:
		gust_err = maxf(gust_err, absf(absf(c.wind.length()) - absf(g)))
		var fl := c.wind_force.dot(c.global_basis.x)
		f_max = maxf(f_max, absf(fl))
		if absf(g) > 1.0 and signf(fl) != signf(g):
			wind_sign_bad += 1
	if p > d0 + 50.0 and p < d1 - 50.0 and sock_n == 0:
		var cx: Transform3D = main.track.transform_at_distance(p)
		var seen := {}
		for dd in [d0 - 100.0, d0 + 200.0, d1]:
			var ch = main.track._chunk_for(dd)
			if seen.has(ch):
				continue
			seen[ch] = true
			for sk in ch._socks:
				var gs := TrapPlan.gust_in(sk[2], float(sk[1]), main.race_time)
				if absf(gs) < 2.0:
					continue
				sock_n += 1
				if signf((sk[0] as Node3D).global_basis.x.dot(cx.basis.x)) == signf(gs):
					sock_ok += 1


## Wiatr: swobodna jazda (true - test sam ustawia auto w tym kroku). Para
## przejazdów FREE_T s z tego samego stanu S (położenie względem toru,
## prędkość): z wiatrem (start, gdy poryw na całe okno jest silny), potem
## powrót do S i to samo bez wiatru (test co krok czyści strefę auta -
## car_wind daje wtedy 0). Różnica znoszenia to sam wiatr, nie łuk czy
## przechyłka estakady. Przed każdym przejazdem PRE_N kroków przypięcia w S
## (koła i zawieszenie jak przy jeździe). Kierowca trzyma prędkość i kierunek
## drogi, bez poprawki położenia w poprzek. Znoszenie: przesunięcie w bok
## względem własnego kursu (całka prędkości w osi x auta) - to robi sama
## siła boczna; względem osi drogi tylko do wydruku (auto ze środkiem naporu
## za środkiem masy obraca nos pod wiatr i kierowca P to nadrabia z opóźnieniem).
## Auto liczy krok przed xr_main
## (priorytet), więc gaz z testu nie jest nadpisywany wejściem z klawiatury.
func _free_step(p: float, d0: float, d1: float) -> bool:
	var c: StuntCar = main.car
	var lo: Dictionary = main.track.lateral_offset(c.global_position)
	if not lo.has("sample"):
		return false
	if free_kind == "":
		free_gap -= 1
		if drift.has("calm") or not drift.has("wind") and not (p > d0 + 120.0 and p < d1 - 300.0 and _gust_window(p) > 0.7 * float(tr["gust"])):
			return false
		if not drift.has("wind"):
			# Względem kawałka toru: kawałki przesuwa WorldOrigin, korzeń trasy stoi.
			free_ch = main.track._chunk_for(p)
			free_s = free_ch.global_transform.affine_inverse() * c.global_transform
			free_sv = c.linear_velocity
		free_kind = "calm" if drift.has("wind") else "wind"
		free_t = -float(PRE_N) / float(Engine.physics_ticks_per_second)
		free_r0 = (c.global_basis.x * Vector3(1, 0, 1)).normalized()
		free_g = 0.0
		free_f = 0.0
		free_side = 0.0
		main.process_physics_priority = 1
	var dt := 1.0 / float(Engine.physics_ticks_per_second)
	free_t += dt
	if free_kind == "calm":
		c.wind_zone = {}
		c.wind_zone_d = main._wind_d
	if free_t <= 0.0:
		var xf: Transform3D = free_ch.global_transform * free_s
		PhysicsServer3D.body_set_state(c.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, xf)
		c.global_transform = xf
		c._iv_valid = false                # skok to nie uderzenie (jak StuntCar.place)
		c.linear_velocity = free_sv
		c.angular_velocity = Vector3.ZERO
		free_off0 = float(lo["offset"])
	else:
		free_g += float(main.track.traps.gust(float(lo["sample"]["dist"]), main.race_time)) * dt
		free_f += c.wind_force.dot(free_r0) * dt
		free_side += c.linear_velocity.dot(c.global_basis.x) * dt
	if free_t >= FREE_T:
		drift[free_kind] = [free_side, free_g / free_t, free_f / free_t, float(lo["offset"]) - free_off0]
		if free_kind == "calm":
			c.wind_zone_d = -INF
		free_kind = ""
		free_gap = 30
		main.process_physics_priority = 0
		return false
	var sp := c.linear_velocity.length()
	c.throttle = 1.0 if sp < free_sv.length() - 0.2 else 0.0
	c.brake = clampf((sp - free_sv.length() - 0.5) * 0.3, 0.0, 1.0)
	var tf: Vector3 = main.track.global_basis * (lo["sample"]["fwd"] as Vector3)
	c.steer = clampf(-(-c.global_basis.z).signed_angle_to(tf, c.global_basis.y) * 2.5, -1.0, 1.0)
	c.handbrake = 0.0
	return true


## Średni |poryw| w oknie jazdy swobodnej (po przypięciu), przy stałej prędkości.
func _gust_window(p: float) -> float:
	var v: float = main.car.linear_velocity.length()
	var t0: float = main.race_time + float(PRE_N) / float(Engine.physics_ticks_per_second)
	var sum := 0.0
	for i in 20:
		var tau := FREE_T * (float(i) + 0.5) / 20.0
		sum += absf(float(main.track.traps.gust(p + v * tau, t0 + tau)))
	return sum / 20.0
## Bot spokojny przy limicie wjeżdża w łuk przed graczem (lewy pas, gracz
## jedzie 20 m/s - bot zostaje w zasięgu fizyki). Ma się wyrobić: hamuje
## z profilu krzywizny (BotDriver._calm_speed), bez skoku krzywizny r -> r_end.
## Poza waśniami gangów (FeudDirector): bot w potyczce nie jest spokojny -
## gonił wroga 160 km/h i wjechał mu w tył na łuku (4,6-6,0 m od osi);
## to inny test (feud_play_test), tu sterowanie spokojnego przy limicie.
func _watch_bot(p: float, d0: float) -> void:
	if bot == null and p > d0 - 250.0 and not bot_done:
		main._spawn_bot(p + 60.0, 1, -1.0)
		if not main._bots.is_empty():
			bot = main._bots[-1]
			main.feud.remove_bot(bot.get_instance_id(), main.race_time, false)
		return
	if bot == null or bot_done:
		return
	if not is_instance_valid(bot) or not main._bots.has(bot):
		bot_done = true
		bot_off = INF
		return
	var bd: BotDriver = main._drv(bot)
	if bd.dist > d0 - 20.0 and bd.dist < d0 + 420.0:
		var bx: Transform3D = main.track.transform_at_distance(bd.dist)
		bot_off = maxf(bot_off, absf((bot.global_position - bx.origin).dot(bx.basis.x)))
		bot_vmin = minf(bot_vmin, bot.speed * 3.6)
		bot_rage = maxf(bot_rage, bd.rage)
	if bd.dist > d0 + 420.0:
		bot_done = true


## luk140: auto jedzie samo (fizyka), kierownica jak u bota (PathSteer),
## gaz trzyma 140 km/h, bez hamowania - kierowca zignorował znak i U-3.
func _free_drive(p: float, d0: float) -> bool:
	if drv == null:
		var gd := GDScript.new()
		gd.source_code = "extends Node\nvar car\nvar thr := 0.0\nvar steer := 0.0\n" \
				+ "func _physics_process(_d):\n\tcar.throttle = thr\n\tcar.brake = 0.0\n\tcar.steer = steer\n\tcar.handbrake = 0.0\n"
		gd.reload()
		drv = Node.new()
		drv.set_script(gd)
		drv.set("car", main.car)
		# Po xr_main (który czyta wejście gracza), przed autem.
		drv.process_physics_priority = 5
		main.car.process_physics_priority = 10
		main.add_child(drv)
		free_vin = main.car.speed * 3.6
	main._grace_t = 1.0
	for b in main._bots:
		main.car.add_collision_exception_with(b)
	var info: Dictionary = main.track.lateral_offset(main.car.global_position)
	if info.is_empty() or not info.has("sample"):
		free_road = false
		return _end()
	var sm: Dictionary = info["sample"]
	# Dystans z próbki pod autem (_last_safe_dist bywał zamrożony w swobodnej jeździe).
	p = maxf(p, float(sm["dist"]))
	var lane: float = main.hwy_lane_off(0)
	var off := float(info["offset"]) - lane
	var tf: Vector3 = main.track.global_basis * (sm["fwd"] as Vector3)
	var head_err: float = (-main.car.global_basis.z).signed_angle_to(tf, main.car.global_basis.y)
	var a: Transform3D = main.track.transform_at_distance(p)
	var b: Transform3D = main.track.transform_at_distance(p + 10.0)
	var curve := (-a.basis.z).signed_angle_to(-b.basis.z, Vector3.UP) / 10.0
	drv.set("steer", PathSteer.steer(main.car, off, head_err, curve))
	drv.set("thr", 1.0 if main.car.speed * 3.6 < 140.0 else 0.0)
	if p > d0 - 5.0 and p < d0 + 450.0:
		free_dev = maxf(free_dev, absf(off))
		free_beta = maxf(free_beta, absf(PathSteer.beta_deg(main.car)))
		if absf(float(info["offset"])) > float(sm["width"]) * 0.5 + 0.5:
			free_road = false
		if main.race_state == main.Race.EXPLODING:
			free_road = false
	if p > d0 + 450.0 or f > Engine.physics_ticks_per_second * 60 * 20 or not free_road:
		return _end()
	return false


func _xing_end() -> void:
	var d0 := float(tr["d"])
	var lvl := int(tr["level"])
	var sd := TrapPlan.sign_dist(lvl)
	var want := "A-9" if String(tr["gates"]) != "" else "A-10"
	print("  przejazd: poziom %d, kąt %.0f°, zapory '%s', garb %.2f m (zmierzony %.3f m), limit przed %.0f, pociąg %s" % [
			lvl, tr["angle"], tr["gates"], tr["hump"], xing_hump, xing_limit, str(tr["train"])])
	print("  przejazd: światła %.0f m przed linią przy %.1f m/s, postój %.1f s, najdalej %.2f m za linią, ramiona %.2f, miganie %s, pociąg przejechał przy postoju %s, kolizja pociągu %s" % [
			xing_lights_p, xing_lights_v, xing_wait, xing_max_p, xing_arm, str(xing_flash), str(xing_passed), str(xing_coll)])
	print("  przejazd: gwizd %.1f s przed czołem na drodze; kolejka botów %d, z naprzeciwka stoi %d; garb w powietrzu %.2f s, uderzenie w pociąg %s, złamane ramiona %d" % [
			xing_front_t - xing_whistle_t, xing_slots, xing_onc, xing_air, str(xing_hit), main.xing_arms_hit])
	_check(xing_node != null, "przejazd w scenie (RailCrossing)")
	_check(signs.has(want) and absf(float(signs[want]) - (d0 - sd)) < 5.0, "znak %s %.0f m przed torem (%s)" % [want, sd, str(signs)])
	if float(tr["hump"]) > 0.0:
		_check(absf(xing_hump - float(tr["hump"])) < 0.04, "garb %.2f m na torze (zmierzony %.3f m)" % [tr["hump"], xing_hump])
		_check(signs.has("A-11a"), "znak garbu A-11a")
	else:
		_check(absf(xing_hump) < 0.02, "bez garbu (%.3f m)" % xing_hump)
	if float(tr["limit"]) > 0.0:
		_check(absf(xing_limit - float(tr["limit"])) < 0.5, "ograniczenie %.0f przed przejazdem (%.0f)" % [tr["limit"], xing_limit])
	_check(xing_gap_ok, "bez barier przy torze, bariera 60 m przed")
	_check(xing_train and xing_coll, "pociąg na przejeździe z kolizją przy drodze")
	_check(not is_nan(xing_whistle_t) and not is_nan(xing_front_t) and xing_front_t - xing_whistle_t >= 6.0,
			"gwizd >= 6 s przed czołem na drodze (%.1f s)" % (xing_front_t - xing_whistle_t))
	if lvl <= 2:
		_check(not is_nan(xing_lights_p) and xing_lights_p > 0.0 and xing_flash, "światła migają, zanim gracz dojedzie do linii (%.0f m)" % xing_lights_p)
		_check(xing_wait > 3.0 and xing_max_p < 1.5, "postój przed linią zatrzymania (%.1f s, najdalej %.2f m za nią)" % [xing_wait, xing_max_p])
		_check(xing_passed, "pociąg przejechał, gdy auto stało; potem przejazd otwarty")
		if String(tr["gates"]) != "":
			_check(xing_arm > 0.99, "zapory opuszczone (%.2f)" % xing_arm)
		_check(int(main.xing_arms_hit) == 0, "żadne ramię nie złamane")
	else:
		_check(xing_air > 0.08 or xing_hit, "poziom 3 z limitem: oderwanie od drogi (%.2f s) albo uderzenie w pociąg (%s)" % [xing_air, str(xing_hit)])


## Znaki w kawałkach wokół pułapki (RoadSign_*, U3).
func _scan_items(d0: float) -> void:
	for dd in [d0 - 600.0, d0 - 400.0, d0 - 150.0, d0, d0 + 200.0]:
		var ch = main.track._chunk_for(dd)
		if ch == null:
			continue
		for n in ch.get_children():
			var nm := String(n.name)
			if n.has_meta("u3"):
				u3s[n.get_instance_id()] = true
			elif nm.begins_with("RoadSign") or n.has_meta("sign"):
				# Drugi znak w kawałku dostaje nazwę "@Node3D@n" (powtórzona nazwa).
				signs[String(n.get_meta("sign", ""))] = float(n.get_meta("d", 0.0))
				sign_list.append([String(n.get_meta("sign", "")), float(n.get_meta("d", 0.0))])


## Korek poziomu 3 (bez awaryjnych) na tej trasie nie wypada - sprawdzenie
## na kopii planu: spokojne auto dołącza do korka z hazards false/true,
## miga tylko przy true. "" = dobrze.
func _jam_lvl3_check(p: float) -> String:
	var se = main.segments
	var got := []
	for hz in [false, true]:
		var n: int = main._bots.size()
		main._spawn_bot(p + 400.0, 0, 30.0)
		if main._bots.size() == n:
			return "(spawn nie wyszedł)"
		var b: StuntCar = main._bots[-1]
		var t2: Dictionary = tr.duplicate()
		t2["k"] = -10 - int(hz)
		t2["hazards"] = hz
		t2["queue_end"] = p + 350.0
		t2["queue_start"] = p + 900.0
		se._jam_join(b, t2)
		var on := false
		for t in [0.1, 0.5, 0.9]:        # obie fazy mrugania
			main.race_time = t
			se._update_jams(p)
			on = on or (not b._hazard_stars.is_empty() and b._hazard_stars[0].visible)
		got.append(on)
	return "" if got == [false, true] else "(false->%s, true->%s)" % [got[0], got[1]]


func _end() -> bool:
	if not tr.is_empty() and kind == "luk140":
		var sh := TrapPlan.curve_shape(tr)
		print("  luk140: R %.0f -> %.0f m, kąt %.0f°, wjazd %.0f km/h; najdalej od pasa %.1f m, znoszenie %.1f°, na jezdni %s" \
				% [tr["r"], tr["r_end"], rad_to_deg(float(sh.get("ang", 0.0))), free_vin, free_dev, free_beta, str(free_road)])
		_check(not free_road or free_dev > 1.75 or free_beta > 4.0,
				"140 km/h na łuku poziomu 3: auto wypada z pasa albo się ślizga (dowód, że pułapka działa)")
	elif not tr.is_empty():
		if kind != "przejazd3":
			_check(lives_lost == 0, "przejazd przez pułapkę bez utraty życia")
		if kind.begins_with("przejazd"):
			_xing_end()
		if kind == "luk" or kind == "luk3":
			_check(straight_dev < 1e-3, "prosta %.0f m przed łukiem (maks. krzywizna %.5f 1/m)" % [TrapPlan.STRAIGHT_BEFORE, straight_dev])
			var turn := absf(rad_to_deg(angle_difference(yaw_in, yaw_out)))
			_check(turn > 15.0, "łuk skręca (%.1f°, plan %.0f°)" % [turn, tr["angle"]])
			_check(absf(min_r - float(tr["r_end"])) < float(tr["r_end"]) * 0.2,
					"najciaśniej R %.0f m (plan r_end %.0f)" % [min_r, tr["r_end"]])
			_check(u3s.size() >= 6, "tablice U-3 na łuku (%d)" % u3s.size())
			var mid := float(TrapPlan.curve_shape(tr).get("mid", 0.0))
			if mid > 10.0:
				_check(mid_len > mid * 0.4, "przejściówka r -> r_end bez skoku krzywizny (%.0f m, plan %.0f m)" % [mid_len, mid])
			# Całe auto (pół szerokości ~0,95 m) na jezdni. Bez krzywizny
			# w sterowaniu bota (BotDriver, przed przeglądem PR #116) 5,9 m.
			_check(bot_done and bot_rage < 0.05 and bot_off + 0.95 < float(HighwayGenerator.WIDTH) * 0.5,
					"bot przy limicie wyrabia się na łuku (najdalej %.1f m od osi, najwolniej %.0f km/h, szał %.2f)" % [bot_off, bot_vmin, bot_rage])
			var want := "curve_r" if int(tr["dir"]) > 0 else "curve_l"
			var sd := TrapPlan.sign_dist(int(tr["level"]))
			_check(signs.has(want) and absf(float(signs[want]) - (float(tr["d"]) - sd)) < 5.0,
					"znak %s %.0f m przed łukiem (%s)" % [want, sd, str(signs)])
		if kind == "plama":
			_check(patch_samples > 0 and patch_ok == patch_samples, "nawierzchnia plamy na całej długości (%d z %d)" % [patch_ok, patch_samples])
			_check(patch_body, "kolizja plamy z przyczepnością %.2f" % float(tr["grip"]))
			var sd2 := TrapPlan.sign_dist(int(tr["level"]))
			# Lista, nie słownik: druga plama tuż za tą (gęstość 2026-12-19,
			# trasa 74) ma swój znak A-15 i nadpisywała klucz.
			var sl_ok := false
			for sg in sign_list:
				sl_ok = sl_ok or (sg[0] == "slippery" and absf(float(sg[1]) - (float(tr["d"]) - sd2)) < 5.0)
			_check(sl_ok,
					"znak A-15 %.0f m przed plamą (%s)" % [sd2, str(signs)])
		var sd3 := TrapPlan.sign_dist(int(tr["level"]))
		var d0 := float(tr["d"])
		if kind == "zw_tunel":
			var ds := float(tr["drop_start"])
			_check(not sz.is_empty() and int(sz["section"]) == 7 and absf(float(sz["start"]) - ds) < 1.0,
					"zwężenie zaczyna skos %.0f m za wylotem (strefa %s)" % [ds - float(tr["d"]), str(sz.get("start", "-"))])
			_check(signs.has("A-12") and absf(float(signs["A-12"]) - (ds - sd3)) < 5.0,
					"znak A-12 %.0f m przed skosem, nie 400 m (%s)" % [sd3, str(signs)])
		if kind == "roboty":
			var want_t := SectionPlan.taper_len(SectionPlan.LANE_W, 80.0) * float(tr["taper_k"])
			_check(not sz.is_empty() and absf(float(sz["t_in"]) - want_t) < 1.0, "skos robót x%.2f (%.0f m)" % [tr["taper_k"], want_t])
			if bool(tr["late_arrow"]):
				_check(not is_nan(arrow_d) and arrow_d > d0, "tablica ze strzałką na skosie (%.0f m za początkiem)" % (arrow_d - d0))
			if bool(tr["ghost_lines"]):
				_check(ghost_ok, "stare białe linie na skosie")
		if kind == "most_waski":
			var lw2 := float(tr["lane_w"])
			_check(deck_n > 0 and deck_w_dev < 0.05, "jezdnia na pomoście 2 x %.2f m bez pobocza (odchyłka %.3f m)" % [lw2, deck_w_dev])
			_check(lane_dev < 0.05, "osie pasów botów na pomoście +-%.2f m (odchyłka %.3f m)" % [lw2 * 0.5, lane_dev])
			_check(deck_median_open == 0, "zła jezdnia: bariera pasa rozdziału na pomoście się nie otwiera (%d)" % deck_median_open)
			_check(rail_miss == 0 and rail_far <= 0.3, "balustrada z kolizją przy krawędzi pasa (%.2f m dalej, %d braków)" % [rail_far, rail_miss])
			var tpl2 := float(tr["taper"])
			_check(signs.has("A-12c") and absf(float(signs["A-12c"]) - (d0 - tpl2 - sd3)) < 5.0
					and float(signs["A-12c"]) < d0 - tpl2,
					"znak A-12c %.0f m przed skosem (%.0f m), nie na nim (%s)" % [sd3, tpl2, str(signs)])
			_check(ww_n > 0 and ww_dev < 0.05 and ww_room > 0.0,
					"pod prąd na lewym pasie mostu (odchyłka %.3f m, zapas do krawędzi %.2f m)" % [ww_dev, ww_room])
			_check(onc_room > 0.0, "z naprzeciwka w obrębie swojej jezdni (zapas %.2f m)" % onc_room)
			_check(bot_n == 0 or bot_close * 20 <= bot_n, "boty na pomoście z dala od balustrady (%d z %d próbek bliżej niż 0,25 m)" % [bot_close, bot_n])
		if kind == "drzewa":
			_check(tree_n > 0 and trunks, "aleja drzew z pniami z kolizją (%d drzew w kawałku)" % tree_n)
			_check(rail_probes > 0 and rail_hits == 0, "bez barierki po prawej w alei (%d z %d)" % [rail_hits, rail_probes])
		if kind == "korek":
			var qe := float(tr["queue_end"])
			_check(jam_seen >= 6 and jam_in >= 6, "korek stoi w [queue_end, queue_start] 300 m przed szczytem (%d aut, %d w miejscu)" % [jam_seen, jam_in])
			_check(jam_lanes.size() >= 2, "korek na wszystkich pasach (%s)" % str(jam_lanes.keys()))
			_check(jam_frozen == jam_in, "korek stoi zamrożony przed graczem (%d z %d)" % [jam_frozen, jam_in])
			_check(hazard_seen == bool(tr["hazards"]), "światła awaryjne tyłu korka (%s, plan %s)" % [hazard_seen, tr["hazards"]])
			_check(jam_woke, "korek ożywa przy graczu (fizyka, pełzanie)")
			print("  rozładowane za zatorem: %d aut" % jam_released)
			_check(jam_flag_bad == 0, "awaryjne w korku tylko z tr.hazards (%d naruszeń)" % jam_flag_bad)
			_check(jam_lvl3 == "", "dołączające auto bez awaryjnych przy hazards=false, z nimi przy true %s" % jam_lvl3)
			_check(signs.has("A-30") and absf(float(signs["A-30"]) - (qe - sd3)) < 5.0,
					"znak A-30 %.0f m przed końcem korka (%s)" % [sd3, str(signs)])
		if kind == "wiadukt_niski":
			var cl := float(tr["clear"])
			_check(absf(ray_clear - cl) < 0.05 and ray_what.contains("Overpass"),
					"prześwit pod pomostem %.2f m = plan %.1f m (%s)" % [ray_clear, cl, ray_what])
			_check(signs.has("B-16") and absf(float(signs["B-16"]) - (d0 - sd3)) < 5.0,
					"znak B-16 %.0f m przed wiaduktem (%s)" % [sd3, str(signs)])
			_check(absf(bar_clear - cl) < 0.01, "belka z wysokością %.1f m na pomoście" % bar_clear)
			_check(not is_nan(calm_top) and absf(calm_top - 4.7) < 0.15,
					"wierzch skrzyni wysokiego bota %.2f m nad jezdnią (zabudowa 4,7 m)" % calm_top)
			_check(calm_state.begins_with("OK"), "spokojny wysoki bot stoi 5 s na poboczu przed belką (%s)" % calm_state)
			_check(ram_state.begins_with("OK"), "wysoki bez kierowcy zatrzymany przez pomost (%s)" % ram_state)
		if kind == "wiatr":
			_check(signs.has("A-19") and absf(float(signs["A-19"]) - (d0 - sd3)) < 5.0,
					"znak A-19 %.0f m przed estakadą (%s)" % [sd3, str(signs)])
			var m := float(main.car.mass)
			var fw := 0.5 * StuntCar.AIR_RHO * StuntCar.SIDE_CD * float(main.car._side_area) * pow(float(tr["gust"]), 2.0)
			print("  wiatr: A_bok %.2f m², maks. %.0f N przy %.0f m/s (%.3f g); zmierzone %.3f m/s², z siły %.3f m/s² (%d kroków), bez wiatru %.3f m/s² (%d)" % [
					main.car._side_area, f_max, tr["gust"], fw / m / 9.81, a_meas / maxf(wind_n, 1), a_exp / maxf(wind_n, 1), wind_n,
					a_calm / maxf(a_calm_n, 1), a_calm_n])
			_check(wind_n > 100 and absf(a_meas - a_exp) < 0.25 * absf(a_exp) + 0.02 * wind_n,
					"przyspieszenie w poprzek = F/m (±25 % + 0,02 m/s²)")
			_check(f_max > 0.5 * fw and f_max < 1.05 * fw, "siła wiatru do ½ρ·Cd·A·v² (%.0f z %.0f N)" % [f_max, fw])
			_check(wind_sign_bad == 0, "siła w stronę porywu (%d niezgodnych)" % wind_sign_bad)
			_check(gust_err < 1.5, "wiatr auta = TrapPlan.gust (odchyłka %.2f m/s)" % gust_err)
			_check(wind_calm_n > 100 and calm_bad == 0, "bez wiatru poza strefą (%d z %d)" % [calm_bad, wind_calm_n])
			_check(sock_n > 0 and sock_ok == sock_n, "rękawy wychylone z wiatrem (%d z %d)" % [sock_ok, sock_n])
			var dc: Array = drift.get("calm", [NAN, 0.0, 0.0, NAN])
			var dw: Array = drift.get("wind", [NAN, 0.0, 0.0, NAN])
			print("  wiatr: swobodnie %.0f s, poryw %.1f m/s, siła %.0f N - w prawo od kursu z wiatrem %.3f m, bez %.3f m; od osi drogi %.3f / %.3f m" % [
					FREE_T, dw[1], dw[2], dw[0], dc[0], dw[3], dc[3]])
			_check(drift.has("calm") and drift.has("wind") and absf(float(dw[1])) > 1.0
					and (float(dw[0]) - float(dc[0])) * signf(float(dw[1])) > 0.05,
					"swobodne auto znosi w stronę porywu (o ponad 5 cm wobec jazdy bez wiatru)")
	print("trap_drive_test: ", "OK (0 błędów)" if fails == 0 else "BŁĄD (%d błędów)" % fails)
	return true


## Przejazd kolejowy (pułapka 8): prędkość przypiętego auta - limit, a przy
## zamkniętym przejeździe dojazd do linii zatrzymania (5 m/s²) i postój.
func _xing_line(d0: float) -> float:
	return d0 - TrapPlan.crossing_gate(tr) - 2.5          # środek auta przed linią


func _xing_v(p: float, d0: float) -> float:
	var v := float(main.track.sample_at(p).get("limit", 90.0)) / 3.6
	var x: Dictionary = main.xing_state(int(tr["k"]))
	var line := _xing_line(d0)
	# _last_safe_dist idzie skokami (~1 m) - zapas 3 m, żeby stojące auto
	# nie ruszyło przy zamkniętym.
	if not x.is_empty() and bool(x["closed"]) and p < line + 3.0:
		v = minf(v, sqrt(2.0 * 5.0 * maxf(line - p, 0.0)))
	return v


## Pomiary przejazdu co krok (oba tryby: przypięty i swobodny).
func _xing_step(p: float, d0: float) -> void:
	var x: Dictionary = main.xing_state(int(tr["k"]))
	var line := _xing_line(d0)
	if xing_node == null:
		for n in main.get_tree().get_nodes_in_group(RailCrossing.GROUP):
			if int(n.get_meta("k", -1)) == int(tr["k"]):
				xing_node = n
	if not xing_scene_done and p > d0 - 300.0 and xing_node != null:
		xing_scene_done = true
		_scan_items(d0)
		# Garb: wysokość jezdni nad torem wobec 30 m przed (promień w dół).
		xing_hump = _road_y(d0) - _road_y(d0 - 30.0)
		xing_limit = float(main.track.sample_at(d0 - 100.0).get("limit", -1.0))
		# Bez barier przy torze (w prawo od pasa), z barierą 60 m przed.
		xing_gap_ok = not _rail_right(d0) and _rail_right(d0 - 60.0)
	if x.is_empty():
		return
	var tn: RailTrain = x["train"] if is_instance_valid(x["train"]) else null
	if tn:
		xing_train = true
		if tn.whistled and is_nan(xing_whistle_t):
			xing_whistle_t = main.race_time
		if tn.front_left <= 0.0 and is_nan(xing_front_t):
			xing_front_t = main.race_time
		for cs in tn._shapes:
			if not cs.disabled:
				xing_coll = true
	if bool(x["lights"]) and is_nan(xing_lights_p):
		xing_lights_p = line - p
		xing_lights_v = main.car.speed
	if bool(x["closed"]):
		xing_max_p = maxf(xing_max_p, p - line)
		if absf(main.car.speed) < 0.3 and p < line + 3.0:
			xing_wait += 1.0 / Engine.physics_ticks_per_second
		xing_slots = maxi(xing_slots, (x["slots"] as Dictionary).size())
		var ns := 0
		for o in main._oncoming:
			if o.v_hold >= 0.0 and o.v < 0.1:
				ns += 1
		xing_onc = maxi(xing_onc, ns)
	if String(x["phase"]) == "gone" and xing_wait > 0.0 and p < line + 3.0:
		xing_passed = true
	if xing_node:
		xing_arm = maxf(xing_arm, xing_node.arm_f)
		if bool(x["lights"]) and xing_node.lamp_a:
			xing_flash = xing_flash or xing_node.lamp_a.emission_energy_multiplier > 0.0
	if str(main.car.last_hit.get("what", "")).contains("TrainBody"):
		xing_hit = true
	# Zrzuty: zapory opuszczone (widok kierowcy), pociąg na przejeździe (z boku).
	if out_dir != "" and pending == "" and tn:
		var at: Transform3D = main.track.transform_at_distance(d0)
		if not xing_shot_gates and xing_arm > 0.99 and xing_wait > 1.0:
			xing_shot_gates = true
			_xing_shot("zapory", main.car.global_position + Vector3.UP * 1.3 + at.basis.z * 0.3,
					at.origin + Vector3.UP * 1.5)
		elif not xing_shot_train and tn.front_left < -12.0 and tn.front_left > -tn.length + 5.0:
			xing_shot_train = true
			_xing_shot("pociag", main.car.global_position + Vector3.UP * 5.0 + at.basis.z * 8.0 + at.basis.x * 6.0,
					at.origin + Vector3.UP * 1.5)


func _xing_shot(name_s: String, from: Vector3, to: Vector3) -> void:
	if cam == null:
		return
	cam.global_position = from
	cam.look_at(to, Vector3.UP)
	cam_hold = true
	pending = name_s
	pend_f = f + HOLD


func _road_y(d: float) -> float:
	var xf: Transform3D = main.track.transform_at_distance(d)
	var o: Vector3 = xf.origin + xf.basis.x * main.hwy_lane_off(0)
	var q := PhysicsRayQueryParameters3D.create(o + Vector3.UP * 2.0, o + Vector3.DOWN * 3.0)
	q.exclude = [main.car.get_rid()]
	var h: Dictionary = main.car.get_world_3d().direct_space_state.intersect_ray(q)
	return NAN if h.is_empty() else (h["position"] as Vector3).y


func _rail_right(d: float) -> bool:
	var rx: Transform3D = main.track.transform_at_distance(d)
	var rr := (rx.basis.x * Vector3(1, 0, 1)).normalized()
	var hw := float(main.track.sample_at(d)["width"]) * 0.5
	var q := PhysicsRayQueryParameters3D.create(rx.origin + rr * (hw - 0.5) + Vector3.UP * 0.7, rx.origin + rr * (hw + 1.5) + Vector3.UP * 0.7)
	q.exclude = [main.car.get_rid()]
	var h: Dictionary = main.car.get_world_3d().direct_space_state.intersect_ray(q)
	return not h.is_empty() and String((h["collider"] as Node).name).contains("HighwayBarriers")


## Poziom 3: kierowca nie zwalnia (limit 90, bez hamowania) - garb odrywa
## auto albo wjeżdża w pociąg. Fizyka, kierownica jak u bota (PathSteer).
func _xing_free(p: float, d0: float) -> bool:
	if drv == null:
		var gd := GDScript.new()
		gd.source_code = "extends Node\nvar car\nvar thr := 0.0\nvar steer := 0.0\n" \
				+ "func _physics_process(_d):\n\tcar.throttle = thr\n\tcar.brake = 0.0\n\tcar.steer = steer\n\tcar.handbrake = 0.0\n"
		gd.reload()
		drv = Node.new()
		drv.set_script(gd)
		drv.set("car", main.car)
		drv.process_physics_priority = 5
		main.car.process_physics_priority = 10
		main.add_child(drv)
		free_vin = main.car.speed * 3.6
		# Uderzenie w skład: szybkie auto zgłasza je jako "CCD" w last_hit,
		# więc z sygnału kontaktu (contact_monitor auta).
		main.car.body_entered.connect(func(b: Node):
			if b.name == "TrainBody":
				xing_hit = true)
	main._grace_t = 1.0
	for b in main._bots:
		main.car.add_collision_exception_with(b)
	_xing_step(p, d0)
	var info: Dictionary = main.track.lateral_offset(main.car.global_position)
	if info.is_empty() or not info.has("sample"):
		return _end()
	var sm: Dictionary = info["sample"]
	p = maxf(p, float(sm["dist"]))
	var off := float(info["offset"]) - float(main.hwy_lane_off(0))
	var tf: Vector3 = main.track.global_basis * (sm["fwd"] as Vector3)
	var head_err: float = (-main.car.global_basis.z).signed_angle_to(tf, main.car.global_basis.y)
	var a: Transform3D = main.track.transform_at_distance(p)
	var b: Transform3D = main.track.transform_at_distance(p + 10.0)
	var curve := (-a.basis.z).signed_angle_to(-b.basis.z, Vector3.UP) / 10.0
	drv.set("steer", PathSteer.steer(main.car, off, head_err, curve))
	drv.set("thr", 1.0 if main.car.speed * 3.6 < 90.0 else 0.0)
	if p > d0 - 20.0 and p < d0 + 40.0:
		var on := 0
		for w in main.car.wheels:
			if w.contact:
				on += 1
		if on == 0:
			xing_air += 1.0 / Engine.physics_ticks_per_second
	if out_dir != "" and pending == "" and not xing_shot_train and (xing_hit or p > d0 - 6.0):
		xing_shot_train = true
		var at: Transform3D = main.track.transform_at_distance(d0)
		_xing_shot("pociag", at.origin - at.basis.z * 25.0 + at.basis.x * 14.0 + Vector3.UP * 6.0, at.origin + Vector3.UP * 1.0)
	_xing_shots_io()
	xing_free_t += 1.0 / Engine.physics_ticks_per_second
	if (p > d0 + 150.0 or xing_free_t > 20.0) and pending == "":
		return _end()
	return false


## Zapis zrzutu (tryb swobodny wraca z _physics_process przed zwykłym kodem).
func _xing_shots_io() -> void:
	if out_dir != "" and pending != "" and f >= pend_f:
		root.get_viewport().get_texture().get_image().save_png("%s/pulapka_%s_%s.png" % [out_dir, kind, pending])
		print("zrzut ", pending)
		pending = ""
		cam_hold = false
