extends SceneTree
## Zła jezdnia (WrongSide; decyzja użytkownika 2026-11-17, inbox
## zla-jezdnia-decyzja). Autostrada 33, auto gracza postawione na jezdni
## z naprzeciwka. Sprawdza:
##  1. przed: bariera w pasie rozdziału stoi (promień w poprzek ją trafia);
##  2. auto na kołach na złej jezdni > 1 s: przerwa otwarta (nie wcześniej),
##     HUD "ZŁA JEZDNIA" ze strzałką w stronę naszej jezdni (w prawo),
##     po miganiu i opadaniu brak kolizji w luce, poza luką bariera stoi;
##     brak utraty życia (jezdnia z naprzeciwka to nie "upadek");
##  3. jazda pod prąd: _max_dist i score_dist() nie rosną;
##  4. powrót prostym skrętem (drążek najwyżej 0,5) na naszą jezdnię;
##     score_dist() bez metrów z jazdy pod prąd;
##  5. auto stojące w luce (na osi bariery): bariera nie wraca mimo
##     upływu 20 s; auto zjeżdża na swoją jezdnię - bariera wraca widocznie
##     (rośnie) i znów ma kolizję;
##  6. druga przerwa, auto odjeżdża po złej jezdni daleko za nią (tam
##     otwiera się następna): pusta przerwa wraca po ~20 s.
## Scena bez _physics_process sceny jazdy (tylko _watch_track,
## _keep_track_ahead i WrongSide.step) - bez botów i aut z naprzeciwka.
##   godot --headless --xr-mode off -s res://tests/wrong_side_test.gd </dev/null

var main
var car: StuntCar
var tr
var f := 0
var fails := 0
var phase := "setup"
var t := 0.0
var D := -1.0
var hw := 7.4
var med := TrackGenerator.HIGHWAY_MEDIAN
var target_off := 0.0
var target_v := 0.0
var steer_lim := 1.0
var max0 := 0.0
var score0 := 0.0
var t_wrong := 0.0
var gap := {}
var d_ret := 0.0


func _initialize() -> void:
	var gs = root.get_node("GameSettings")
	gs.persist = false
	gs.track_mode = "autostrada"
	gs.weather = "dry"
	gs.crash_replay = false
	EndlessTrack.test_seed = 33
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _check(ok: bool, what: String) -> void:
	print(("  OK  " if ok else "  BŁĄD ") + what)
	if not ok:
		fails += 1


## Czy bariera pasa rozdziału na dystansie x ma kolizję (promień w poprzek
## pasa rozdziału 0,5 m nad jezdnią).
func barrier_at(x: float) -> bool:
	var xf: Transform3D = tr.transform_at_distance(x)
	var w: float = float(tr.sample_at(x)["width"]) * 0.5
	var r := xf.basis.x
	var a := xf.origin - r * (w - 0.3) + xf.basis.y * 0.5
	var b := xf.origin - r * (w + med + 0.3) + xf.basis.y * 0.5
	var q := PhysicsRayQueryParameters3D.create(a, b)
	q.exclude = [car.get_rid()]
	var h: Dictionary = car.get_world_3d().direct_space_state.intersect_ray(q)
	return not h.is_empty() and String((h["collider"] as Node).name).contains("HighwayBarriers")


func place_at(x: float, off: float) -> void:
	var xf: Transform3D = tr.transform_at_distance(x)
	car.place(Transform3D(xf.basis, xf.origin + xf.basis.x * off + xf.basis.y * 0.9))
	car._settle_t = 0.0
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO


func drive(delta: float) -> Dictionary:
	var info: Dictionary = tr.lateral_offset(car.global_position)
	var s: Dictionary = info["sample"]
	var fwd: Vector3 = -car.global_basis.z
	var tf: Vector3 = s["fwd"]
	var head_err := fwd.signed_angle_to(tf, car.global_basis.y)
	var st := clampf(-(float(info["offset"]) - target_off) * 0.25 - head_err * 2.5, -steer_lim, steer_lim)
	car.steer = st if car.wheels_on_ground > 0 else 0.0
	var v := car.linear_velocity.dot(fwd)
	car.throttle = 0.6 if v < target_v - 0.5 else 0.0
	car.brake = 1.0 if target_v <= 0.0 else clampf((v - target_v - 1.0) * 0.3, 0.0, 1.0)
	car.handbrake = 1.0 if target_v <= 0.0 else 0.0
	return info


func _physics_process(delta: float) -> bool:
	f += 1
	if f < 5:
		return false
	if phase == "setup":
		main.race_state = main.Race.RACING
		main.seg_rhythm = false
		main.set_physics_process(false)
		tr = main.track
		car = main.car
		# Odcinek z ciągłą barierą w pasie rozdziału 150 m przed i 300 m za
		# (co 10 klatek następne miejsce - kawałki budują się w klatkach).
		if f % 10 != 0:
			return false
		var x := 1500.0 + 250.0 * float(f / 10 - 1)
		if x > 9000.0:
			print("wrong_side_test: BŁĄD - brak odcinka z barierą")
			return true
		tr.update_progress(x)
		for k in range(-150, 320, 15):
			if tr.sample_at(x + k).is_empty() or not barrier_at(x + k):
				return false
		D = x
		hw = float(tr.sample_at(D)["width"]) * 0.5
		main._wrong.job_log = true
		place_at(D, main.hwy_lane_at(0, D))
		main._last_safe_dist = D
		main._max_dist = D
		print("odcinek z barierą: %.0f m, szerokość jezdni %.1f m" % [D, hw * 2.0])
		_check(true, "przed: bariera w pasie rozdziału na %.0f-%.0f m" % [D - 150.0, D + 300.0])
		phase = "settle"
		t = 0.0
		return false
	main._grace_t = 1.0
	main._keep_track_ahead(delta)
	if main.race_state == main.Race.RACING:
		main._watch_track(delta)
	main._wrong.step(delta)
	t += delta
	var ws: WrongSide = main._wrong
	match phase:
		"settle":
			target_v = 0.0
			drive(delta)
			if t > 1.5:
				# Środek jezdni z naprzeciwka, przodem w naszą stronę (pod prąd).
				place_at(D, -(2.0 * hw + med))
				target_off = -(2.0 * hw + med)
				target_v = 12.0
				max0 = main._max_dist
				score0 = main.score_dist()
				phase = "wrong"
				t = 0.0
		"wrong":
			drive(delta)
			if gap.is_empty() and not ws.gaps.is_empty():
				gap = ws.gaps[0]
				t_wrong = t
				print("przerwa %.0f-%.0f m po %.2f s" % [gap["d0"], gap["d1"], t])
				_check(t >= WrongSide.DETECT and t < WrongSide.DETECT + 1.5, "przerwa otwarta po %.2f s (wykrycie %.1f s)" % [t, WrongSide.DETECT])
				var c_d := float(tr.lateral_offset(car.global_position)["sample"]["dist"])
				_check(float(gap["d0"]) <= c_d - 90.0 and float(gap["d1"]) >= c_d + 190.0,
						"luka wokół auta: %.0f..%.0f m od auta" % [float(gap["d0"]) - c_d, float(gap["d1"]) - c_d])
				_check(barrier_at(c_d + 20.0), "w trakcie migania bariera jeszcze ma kolizję")
				var lbl: Label3D = ws._label
				_check(lbl != null and lbl.visible and lbl.text.contains("ZŁA JEZDNIA") and lbl.text.contains(">>>"),
						"HUD: '%s'" % (lbl.text if lbl else "brak"))
			if not gap.is_empty() and t > t_wrong + WrongSide.BLINK + WrongSide.SINK + 0.3 and phase == "wrong":
				var c_d := float(tr.lateral_offset(car.global_position)["sample"]["dist"])
				var holes := 0
				var n := 0
				for x in range(int(gap["d0"]) + 10, int(gap["d1"]) - 10, 20):
					n += 1
					if not barrier_at(float(x)):
						holes += 1
				_check(holes == n, "luka bez kolizji: %d/%d promieni przechodzi" % [holes, n])
				_check(not barrier_at(c_d + 5.0), "przy aucie brak bariery")
				_check(barrier_at(float(gap["d1"]) + 30.0) and barrier_at(float(gap["d0"]) - 30.0), "poza luką bariera stoi")
				phase = "wrong_drive"
				t = 0.0
		"wrong_drive":
			drive(delta)
			if main._max_dist > max0 + 0.5 or main.score_dist() > score0 + 0.5:
				_check(false, "dystans rośnie pod prąd: max %.1f (było %.1f), wynik %.1f" % [main._max_dist, max0, main.score_dist()])
				return _end()
			if t > 4.0:
				var info: Dictionary = tr.lateral_offset(car.global_position)
				d_ret = float(info["sample"]["dist"])
				_check(main.race_state == main.Race.RACING, "pod prąd %.0f m bez utraty życia, dystans stoi (%.1f km)" % [d_ret - D, main.score_dist() / 1000.0])
				# Powrót: prosty skręt w prawo na prawy pas naszej jezdni.
				target_off = main.hwy_lane_at(0, d_ret)
				target_v = 10.0
				steer_lim = 0.5
				phase = "return"
				t = 0.0
		"return":
			var info := drive(delta)
			if float(info["offset"]) > -hw + 1.5 and t > 0.5:
				print("na naszej jezdni po %.1f s (%.0f m)" % [t, float(info["sample"]["dist"])])
				phase = "returned"
				t = 0.0
			elif t > 12.0:
				_check(false, "auto nie wróciło na naszą jezdnię w 12 s (offset %.1f)" % float(info["offset"]))
				return _end()
		"returned":
			drive(delta)
			if t > 1.0:
				_check(main.race_state == main.Race.RACING and absf(float(tr.lateral_offset(car.global_position)["offset"]) - target_off) < 2.5,
						"powrót prostym skrętem (drążek <= 0,5) na nasz pas")
				var gain: float = main.score_dist() - score0
				var real: float = main._max_dist - max0
				_check(gain < real - (d_ret - D) + 5.0 and main._wrong_dist > 20.0,
						"wynik bez jazdy pod prąd: +%.0f m (najdalej +%.0f m, odjęte %.0f m)" % [gain, real, main._wrong_dist])
				# Auto stoi w luce na osi bariery.
				var dd: float = clampf(d_ret, float(gap["d0"]) + 30.0, float(gap["d1"]) - 30.0)
				# Na osi bariery, odrobinę bliżej naszej jezdni (nie "zła jezdnia").
				place_at(dd, -(hw + med * 0.5) + 0.3)
				target_v = 0.0
				phase = "hold"
				t = 0.0
		"hold":
			drive(delta)
			if t > WrongSide.OPEN_TIME + 3.0:
				_check(not ws.gaps.is_empty() and ws.gaps[0]["state"] == "open" and "hold %.0f %.0f" % [gap["d0"], gap["d1"]] in ws.log_lines,
						"auto w luce: bariera nie wraca po %.0f s" % t)
				place_at(float(gap["d1"]) - 30.0, main.hwy_lane_at(0, float(gap["d1"]) - 30.0))
				target_off = main.hwy_lane_at(0, float(gap["d1"]) - 30.0)
				phase = "close"
				t = 0.0
		"close":
			drive(delta)
			if not ws.gaps.is_empty() and ws.gaps[0]["state"] == "rise" and not gap.has("rise_seen"):
				gap["rise_seen"] = true
				print("bariera wraca po %.1f s od zjazdu z luki" % t)
			if ws.gaps.is_empty() and not gap.has("gone_f"):
				gap["gone_f"] = f
			if ws.gaps.is_empty() and f > int(gap["gone_f"]) + 3:
				# Nowe ciało kolizji widać w zapytaniach dopiero po kroku fizyki.
				var holes := 0
				for x in range(int(gap["d0"]) + 10, int(gap["d1"]) - 10, 20):
					if not barrier_at(float(x)):
						holes += 1
				_check(holes == 0 and gap.has("rise_seen"), "bariera wróciła (rosnąc) po %.1f s, kolizja w luce (%d dziur)" % [t, holes])
				_check(not ws._label.visible, "HUD bez napisu na naszej jezdni")
				# 6: druga przerwa, auto potem na pasie rozdziału poza luką.
				D = float(gap["d1"]) + 400.0
				tr.update_progress(D)
				place_at(D, -(2.0 * hw + med))
				target_off = -(2.0 * hw + med)
				gap = {}
				phase = "second"
				t = 0.0
			elif t > 6.0:
				_check(false, "bariera nie wróciła w 6 s po zjeździe z luki (stan %s)" % ws.gaps[0]["state"])
				return _end()
		"second":
			drive(delta)
			if gap.is_empty() and not ws.gaps.is_empty():
				gap = ws.gaps[0]
				# Gracz odjeżdża po złej jezdni daleko za lukę: tam otwiera się
				# nowa, a stara (pusta) wraca po czasie.
				place_at(float(gap["d1"]) + 300.0, -(2.0 * hw + med))
				t = 0.0
			elif not gap.is_empty():
				if not (gap in ws.gaps) and not gap.has("gone_f"):
					gap["gone_f"] = f
					gap["gone_t"] = t
				if gap.has("gone_f") and f > int(gap["gone_f"]) + 3:
					t = float(gap["gone_t"])
					var back_ok := barrier_at(float(gap["d0"]) + 100.0)
					_check(t > WrongSide.OPEN_TIME and t < WrongSide.OPEN_TIME + 6.0 and back_ok and ws.gaps.size() == 1,
							"pusta luka wraca po czasie: %.1f s, kolizja %s (otwarte luki: %d - przy aucie)" % [t, back_ok, ws.gaps.size()])
					return _end()
				if t > WrongSide.OPEN_TIME + 8.0:
					_check(false, "bariera nie wróciła po %.0f s" % t)
					return _end()
			elif t > 4.0:
				_check(false, "druga przerwa się nie otworzyła")
				return _end()
	return false


func _end() -> bool:
	print("wrong_side_test: %s (%d błędów)" % ["OK" if fails == 0 else "BŁĄD", fails])
	return true
