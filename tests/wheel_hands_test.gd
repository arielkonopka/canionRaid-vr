extends SceneTree
## Dłonie manekina na wieńcu przy kierownicy w powietrzu (zgłoszenie
## z gogli 2026-12-19: "dłonie nigdy nie łapią kierownicy", "ręce się
## gubią ... czasem zupełnie znikają"), przez prawdziwe xr_main
## (_track_controllers, _air_wheel_from, _hands_step, _hands_render),
## PlayerDummy i DummyHand - bez gogli: kontrolery ustawiane wprost
## względem origin, origin na fotelu jak w goglach (_cockpit_on_pc).
## Dla każdego modelu auta gracza z kierownicą (sedan, concept, modele
## z epoki z kokpitem sedana):
##   - kontrolery 15 cm przed płaszczyzną wieńca, 30 cm od środka, z gripem
##     -> DummyHand na osi rurki wieńca (< 1 cm), w płaszczyźnie (< 2 mm);
##   - cel IK ramienia = nadgarstek wyświetlanej dłoni, nadgarstek po IK
##     przy nim;
##   - ręce obrócone o 60° wokół punktu między nimi (nie wokół środka
##     wieńca) -> kierownica o 60°, dłonie w tym samym miejscu wieńca
##     (w układzie wieńca);
##   - prosto, 60° i 90° (chwyt niesymetryczny i 9-3): pięść wzdłuż
##     stycznej wieńca, oś dłoni w linii przedramienia manekina (< 20°,
##     _check_grip);
##   - zapis powtórki = wyświetlane pozy;
##   - przejście płynne (bez skoku > 20% drogi na krok);
##   - sam WheelHands: kąt dłoni bez skoków także przy barku blisko
##     płaszczyzny wieńca (_check_smooth);
##   - puszczenie -> dłoń wraca na kontroler (DummyHand w pozie spoczynkowej,
##     cel IK z kontrolera);
##   - ręka przy środku wieńca (< AirWheel.min_radius) nie łapie;
##   - jedna ręka na 6:00 i 12:00: dłoń przy rurce prawdziwej siatki
##     (concept: wieniec w kształcie litery D, promień zależny od kąta);
##   - auto jedzie 30 m/s: nadgarstek ramienia przy nadgarstku narysowanej
##     dłoni (< 1 cm, w przejściu chwyt/puszczenie < 3,5 cm; przed poprawką
##     0,2-0,45 m - kontrolery w świecie z pozy auta z poprzedniej klatki).
##   godot --headless --xr-mode off -s res://tests/wheel_hands_test.gd </dev/null

var main
var car: StuntCar
var pd: PlayerDummy
var fails := 0
var models: Array[String] = ["sedan", "concept"]
var mi_idx := 0
var stage := 0
var stage_t := 0
var f := 0
const DT := 1.0 / 120.0
## Z sygnału skeleton_updated (pozy po IK i po _hands_render tej klatki).
var arm_wrist: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]      # układ auta (fizyka)
var drawn_wrist: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]    # układ auta (interpolowany)
var drawn_pose: Array[Transform3D] = [Transform3D(), Transform3D()]
var arm_elbow: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]      # układ auta (fizyka)
var moving_err := 0.0
var moving_n := 0
var moving_err_still := 0.0           # poza przejściem chwyt/puszczenie
var c := Vector3.ZERO
var r := Vector3.ZERO
var u := Vector3.ZERO
var ax := Vector3.ZERO
var R := 0.0
var p0: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var cb := Basis()
var on_wheel0: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var prev_pose: Array[Transform3D] = [Transform3D(), Transform3D()]
var max_jump := 0.0
var grab_dist := 0.0


func _initialize() -> void:
	root.get_node("GameSettings").persist = false
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for k in CarStyles.STYLES:
		if k != "sedan" and ResourceLoader.exists(str(CarStyles.STYLES[k]["model"])):
			models.append(k)
	_check_smooth()


## Sam WheelHands (bez sceny): bark w różnych miejscach, także blisko
## płaszczyzny wieńca, gdzie przedramię przechodzi przez kierunek
## stycznej i kąt obrotu dłoni przeskakuje o ~180° (przed ograniczeniem
## ALIGN_MAX_RATE ~35°/klatkę). Prawa ręka trzyma, kierownica 0..600°
## przy 45°/s, 90 Hz: orientacja dłoni najwyżej 10°/klatkę, bez NaN.
func _check_smooth() -> void:
	var cc := Vector3(0, 0, -0.5)
	var axz := Vector3(0, 0, 1)
	var dt := 1.0 / 90.0
	var worst := 0.0
	var bad := 0
	for back in [0.0, 0.05, 0.1, 0.2, 0.3, 0.44]:
		for sx in [-0.3, -0.1, 0.1, 0.2, 0.4]:
			for sy in [-0.2, 0.0, 0.25, 0.4]:
				var h := WheelHands.new()
				var sh: Vector3 = cc + axz * back + Vector3(sx, sy, 0)
				h.arms = [{}, {"shoulder": sh, "pole": sh + Vector3(0.6, -0.25, 0.2),
						"upper": 0.3, "fore": 0.27, "stretch_max": PlayerDummy.ARM_STRETCH_MAX}]
				var ctrl: Array[Transform3D] = [Transform3D(Basis(), cc + Vector3(-0.3, 0, 0.1)),
						Transform3D(Basis(), cc + Vector3(0.3, 0, 0.1))]
				var prev := Basis()
				var deg := 0.0
				var i := 0
				while deg < 600.0:
					h.step(ctrl, false, true, cc, Vector3.RIGHT, Vector3.UP, deg, 0.18, 0.05, dt)
					var bb := h.pose[1].basis.orthonormalized()
					if is_nan(bb.x.x) or is_nan(h.pose[1].origin.x):
						bad += 1
					if i > 20 and h.held[1]:
						var ga := rad_to_deg((Quaternion(prev).inverse() * Quaternion(bb)).get_angle())
						worst = maxf(worst, minf(ga, 360.0 - ga))
					prev = bb
					i += 1
					if i > 20:
						deg += 45.0 * dt
	_check(bad == 0 and worst < 10.0, "WheelHands bez sceny: dłoń na obracanym wieńcu najwyżej %.1f°/klatkę (bark 0-0,44 m za wieńcem), NaN: %d" % [worst, bad])


func _check(ok: bool, what: String) -> void:
	print(("  OK  " if ok else "  BŁĄD ") + what)
	if not ok:
		fails += 1


func _on_skel() -> void:
	# Tylko aktualizacja w klatce obrazu: w kroku fizyki pozy auta
	# "interpolowanej" nie ma (zwraca fizyczną), a DummyHand stoi z klatki.
	if car == null or pd == null or Engine.is_in_physics_frame():
		return
	var inv_phys := car.global_transform.affine_inverse()
	var inv_draw := car.get_global_transform_interpolated().affine_inverse()
	for k in range(2):
		var b := pd.skel.find_bone("hand.L" if k == 0 else "hand.R")
		arm_wrist[k] = inv_phys * (pd.skel.global_transform * pd.skel.get_bone_global_pose(b).origin)
		var fb := pd.skel.find_bone("forearm.L" if k == 0 else "forearm.R")
		arm_elbow[k] = inv_phys * (pd.skel.global_transform * pd.skel.get_bone_global_pose(fb).origin)
		var dh: Node3D = main._dummy_hands[k]
		drawn_pose[k] = inv_draw * dh.global_transform * main._dummy_hand_xf[k].affine_inverse()
		drawn_wrist[k] = inv_draw * (dh.global_transform * PlayerDummy.MESH_WRIST)
	if stage == 6 and stage_t > 20:
		for k in range(2):
			var e := arm_wrist[k].distance_to(drawn_wrist[k])
			moving_err = maxf(moving_err, e)
			if main._hands._s[k] >= 1.0:
				moving_err_still = maxf(moving_err_still, e)
		moving_n += 1


## Dłoń k na wieńcu (zgłoszenie z gogli 2026-12-20: "wyrównać
## z przedramieniem ... inaczej to nienaturalnie wykręcone dłonie"):
## (a) pięść obejmuje rurkę - oś Y pozy (oś "tunelu" pięści: siatka zgięta
## wokół Y kontrolera, PlayerDummy.HAND_OFFSET) wzdłuż stycznej wieńca,
## najwyżej o WheelHands.MAX_TILT_DEG odchylona; (b) oś dłoni (środek
## chwytu -> nadgarstek) w linii przedramienia manekina z kości po IK
## (łokieć -> nadgarstek), < 20° (strict: chwyt 9-3; inaczej z nadmiarem
## ponad odchylenie pięści, gdy przedramię biegnie wzdłuż rurki).
func _check_grip(k: int, m: String, where: String, strict := false) -> void:
	var s := "L" if k == 0 else "R"
	var dp: Transform3D = drawn_pose[k]
	var q := (dp.origin - c) - ax * (dp.origin - c).dot(ax)
	var tan := ax.cross(q.normalized())
	var ty := absf(dp.basis.y.normalized().dot(tan))
	var tilt := rad_to_deg(acos(clampf(ty, -1.0, 1.0)))
	_check(tilt < WheelHands.MAX_TILT_DEG + 1.0,
			"%s %s: pięść %s wzdłuż stycznej wieńca (odchylenie %.1f°)" % [m, where, s, tilt])
	var hand := dp.origin - drawn_wrist[k]
	var fore := arm_wrist[k] - arm_elbow[k]
	var ang := rad_to_deg(hand.angle_to(fore))
	# Przedramię wzdłuż rurki bardziej, niż pozwala odchylenie pięści
	# (MAX_TILT_DEG), nie da się przedłużyć dłonią bez wyjmowania wieńca
	# z pięści - wtedy dopuszczalna reszta = nadmiar (poza chwytem 9-3).
	var along := rad_to_deg(asin(clampf(absf(tan.dot(fore.normalized())), 0.0, 1.0)))
	# Górny limit 35°: przy przedramieniu całkiem wzdłuż rurki próg nie
	# może rosnąć bez końca (dziś najgorzej sedan 60°: 28,2° przy progu 30°).
	var lim := 20.0 if strict else minf(maxf(20.0, along - WheelHands.MAX_TILT_DEG + 2.0), 35.0)
	_check(ang < lim, "%s %s: dłoń %s w linii przedramienia (kąt %.1f°, przedramię %.0f° od płaszczyzny chwytu, próg %.0f°)" % [m, where, s, ang, along, lim])
	# Model łokcia WheelHands = łokieć z IK manekina.
	var arm: Dictionary = main._hands.arms[k]
	var pe := PlayerDummy.elbow_at(arm["shoulder"], arm_wrist[k], arm["pole"], arm["upper"], arm["fore"], arm["stretch_max"])
	_check(pe.distance_to(arm_elbow[k]) < 0.005, "%s %s: łokieć %s z PlayerDummy.elbow_at = łokieć IK (%.4f m)" % [m, where, s, pe.distance_to(arm_elbow[k])])

## Kontroler k w pozie (układ auta) -> węzeł kontrolera względem origin
## (origin = auto * seat, jak w jeździe w goglach).
func _put(k: int, xf: Transform3D) -> void:
	var hc: Node3D = main.left_hand if k == 0 else main.right_hand
	hc.transform = car.seat.transform.affine_inverse() * xf


func _set_model(m: String) -> void:
	if m == "concept":
		car.set_body_model("concept")
	elif m == "sedan":
		car.set_body_model("sedan")
		car.apply_style("sedan")
	else:
		car.set_body_model("sedan")
		car.apply_style(m)


## Krok "gry" (main ma wyłączoną fizykę): to, co robi _physics_process
## w goglach przy kierownicy w powietrzu, z gripami z testu.
func _game_step(gl: bool, gr: bool) -> void:
	main._air_tick = false
	main._track_controllers()
	main._grip_in[0] = gl
	main._grip_in[1] = gr
	main._air_wheel_from(180.0, DT)
	main._hands_step(DT)
	pd.update(0.0, 0.0, DT)
	car._visual_step(0.0)


func _wheel_node() -> Node3D:
	return car._concept_steer if car.body_model == "concept" else car._steering_wheel


func _rim_dist(p: Vector3) -> Vector2:
	var v := p - c
	var h := v.dot(ax)
	var q := v - ax * h
	var d := q.length()
	# Promień osi rurki dla kąta punktu w układzie wieńca bez obrotu
	# (concept: wieniec w kształcie litery D).
	var rad := R
	if not main._hands.radii.is_empty():
		var w := 0.0 if is_nan(car.steering_wheel_deg) else deg_to_rad(car.steering_wheel_deg)
		rad = main._hands.radius_at(atan2(q.dot(u), q.dot(r)) + w)
	return Vector2(Vector2(d - rad, h).length(), h)


## Punkty co ~3 mm na krawędziach trójkątów siatek widocznej kierownicy
## (układ auta) - niezależne od tablicy promieni sprawdzenie, że dłoń jest
## przy rurce.
var rim_pts := PackedVector3Array()
func _collect_rim_pts() -> void:
	rim_pts.clear()
	var inv := car.global_transform.affine_inverse()
	var mis: Array = []
	if car.body_model == "concept":
		mis = [car._concept_rim]
	else:
		mis = car._steering_wheel.find_children("*", "MeshInstance3D", true, false)
	for n in mis:
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var xf: Transform3D = inv * mi.global_transform
		for si in range(mi.mesh.get_surface_count()):
			var arr := mi.mesh.surface_get_arrays(si)
			var vs := arr[Mesh.ARRAY_VERTEX] as PackedVector3Array
			var ids = arr[Mesh.ARRAY_INDEX]
			var cnt: int = (ids as PackedInt32Array).size() if ids != null else vs.size()
			for t in range(0, cnt - 2, 3):
				for e in range(3):
					var a: Vector3 = xf * vs[ids[t + e] if ids != null else t + e]
					var b: Vector3 = xf * vs[ids[t + (e + 1) % 3] if ids != null else t + (e + 1) % 3]
					var m := maxi(1, ceili(a.distance_to(b) / 0.003))
					for j in range(m):
						rim_pts.append(a.lerp(b, float(j) / m))


func _nearest_rim(p: Vector3) -> float:
	var best := INF
	for q in rim_pts:
		best = minf(best, p.distance_squared_to(q))
	return sqrt(best)


func _physics_process(_d: float) -> bool:
	main.set_physics_process(false)
	f += 1
	if f < 4:
		return false
	if car == null:
		car = main.get_node("Car")
		main._cockpit_on_pc = true
		main._attach_dummy_hands()
		pd = PlayerDummy.new()
		pd.setup(car, main.left_hand, main.right_hand)
		pd.hand_poses.resize(2)
		main._player_dummy = pd
		pd.skel.skeleton_updated.connect(_on_skel)
		car.gravity_scale = 0.0
		_set_model(models[0])
		stage = 0
		stage_t = 0
	stage_t += 1
	var m := models[mi_idx]
	match stage:
		0:
			# Auto stoi w powietrzu, kontrolery przy kolanach, bez gripu.
			car.place(Transform3D(Basis(), Vector3(-300.0, 6.0, 300.0)))
			car.freeze = true
			var down := Transform3D(Basis(), Vector3(0.0, -0.3, -0.2))
			_put(0, down)
			_put(1, down.translated(Vector3(0.0, 0.0, 0.0)))
			_game_step(false, false)
			if stage_t > 10:
				print("== ", m)
				var fr: Array = car.steering_frame()
				_check(not fr.is_empty(), "%s: auto ma kierownicę" % m)
				var inv := car.global_transform.affine_inverse()
				c = inv * (fr[0] as Vector3)
				r = inv.basis * (fr[1] as Vector3)
				u = inv.basis * (fr[2] as Vector3)
				ax = r.cross(u).normalized()
				R = car.steering_rim_radius()
				print("  promień osi rurki wieńca %.3f m" % R)
				_check(R > 0.12 and R < 0.22, "%s: promień wieńca z geometrii (%.3f)" % [m, R])
				# Kontrolery: 15 cm przed płaszczyzną (do kierowcy), 30 cm od
				# środka, niesymetrycznie (lewa 200°, prawa -10°), dowolny obrót.
				cb = Basis(Vector3(0.3, 1.0, 0.2).normalized(), 0.7)
				p0[0] = c + ax * 0.15 + (r * cos(deg_to_rad(200.0)) + u * sin(deg_to_rad(200.0))) * 0.30
				p0[1] = c + ax * 0.15 + (r * cos(deg_to_rad(-10.0)) + u * sin(deg_to_rad(-10.0))) * 0.30
				for k in range(2):
					_put(k, Transform3D(cb, p0[k]))
				_game_step(false, false)          # dłonie na kontrolerach w p0
				prev_pose[0] = main._hands.pose[0]
				prev_pose[1] = main._hands.pose[1]
				grab_dist = 0.0
				max_jump = 0.0
				stage = 1
				stage_t = 0
		1:
			# Grip obiema rękami - przejście na wieniec.
			_game_step(true, true)
			for k in range(2):
				max_jump = maxf(max_jump, main._hands.pose[k].origin.distance_to(prev_pose[k].origin))
				prev_pose[k] = main._hands.pose[k]
			if stage_t == 1:
				grab_dist = main._ctrl_car[1].origin.distance_to(c + (r * cos(deg_to_rad(-10.0)) + u * sin(deg_to_rad(-10.0))) * R)
			if stage_t > 30:
				_check(max_jump < 0.2 * grab_dist + 0.002, "%s: złapanie płynne (największy krok %.3f m z %.3f m)" % [m, max_jump, grab_dist])
				for k in range(2):
					var s := "L" if k == 0 else "R"
					var dp: Transform3D = drawn_pose[k]
					var rd := _rim_dist(dp.origin)
					_check(rd.x < 0.01 and absf(rd.y) < 0.002,
							"%s: DummyHand %s na wieńcu (od osi rurki %.4f m, od płaszczyzny %.4f m)" % [m, s, rd.x, rd.y])
					var tgt: Vector3 = car.global_transform.affine_inverse() * pd._targets[k].global_position
					var want: Vector3 = main._hands.pose[k] * PlayerDummy.wrist_local(s)
					_check(tgt.distance_to(want) < 0.001, "%s: cel IK %s = nadgarstek wyświetlanej dłoni (%.4f m)" % [m, s, tgt.distance_to(want)])
					_check(arm_wrist[k].distance_to(drawn_wrist[k]) < 0.03,
							"%s: ramię %s dochodzi do dłoni na wieńcu (%.3f m)" % [m, s, arm_wrist[k].distance_to(drawn_wrist[k])])
					_check_grip(k, m, "prosto")
					on_wheel0[k] = _wheel_node().global_transform.affine_inverse() * (car.global_transform * main._hands.pose[k].origin)
				# Zapis powtórki = wyświetlane pozy.
				main.race_state = main.Race.RACING
				main._record_replay()
				main.race_state = main.Race.READY
				var rf: PackedFloat32Array = main._rec_frame
				if rf.size() > ReplayRecorder.I_CTRL_R + 6:
					var rec: Transform3D = main._get_xf(rf, ReplayRecorder.I_CTRL_R)
					_check(rec.origin.distance_to(main._hands.pose[1].origin) < 0.001, "%s: powtórka zapisuje dłoń na wieńcu" % m)
				stage = 2
				stage_t = 0
		2:
			# Obrót rąk o 60° zgodnie z zegarem wokół punktu między nimi.
			var th := deg_to_rad(60.0) * minf(stage_t / 40.0, 1.0)
			var mid := (p0[0] + p0[1]) * 0.5
			var rot := Basis(ax, -th)
			for k in range(2):
				_put(k, Transform3D(rot * cb, mid + rot * (p0[k] - mid)))
			_game_step(true, true)
			if stage_t > 45:
				_check(absf(car.steering_wheel_deg - 60.0) < 1.0, "%s: kierownica obrócona o 60° (%.1f°)" % [m, car.steering_wheel_deg])
				var worst := 0.0
				for k in range(2):
					var now: Vector3 = _wheel_node().global_transform.affine_inverse() * (car.global_transform * main._hands.pose[k].origin)
					worst = maxf(worst, now.distance_to(on_wheel0[k]))
				_check(worst < 0.005, "%s: dłonie w tym samym miejscu wieńca po obrocie (%.4f m)" % [m, worst])
				var rd := _rim_dist(drawn_pose[1].origin)
				_check(rd.x < 0.01, "%s: po obrocie prawa dłoń na wieńcu (%.4f m)" % [m, rd.x])
				for k in range(2):
					_check_grip(k, m, "60°")
				stage = 8
				stage_t = 0
		8:
			# Dalej do 90°.
			var th := deg_to_rad(60.0 + 30.0 * minf(stage_t / 20.0, 1.0))
			var mid := (p0[0] + p0[1]) * 0.5
			var rot := Basis(ax, -th)
			for k in range(2):
				_put(k, Transform3D(rot * cb, mid + rot * (p0[k] - mid)))
			_game_step(true, true)
			if stage_t > 30:
				_check(absf(car.steering_wheel_deg - 90.0) < 1.0, "%s: kierownica obrócona o 90° (%.1f°)" % [m, car.steering_wheel_deg])
				for k in range(2):
					_check_grip(k, m, "90°")
				stage = 3
				stage_t = 0
		3:
			# Puszczenie - dłonie wracają na kontrolery.
			_game_step(false, false)
			if stage_t > 30:
				for k in range(2):
					var s := "L" if k == 0 else "R"
					var dh: Node3D = main._dummy_hands[k]
					_check(dh.transform.is_equal_approx(main._dummy_hand_xf[k]), "%s: puszczona dłoń %s na kontrolerze" % [m, s])
					_check(pd.hand_poses[k].origin.distance_to(main._ctrl_car[k].origin) < 0.001, "%s: cel IK %s znów z kontrolera" % [m, s])
				stage = 4
				stage_t = 0
		4:
			# Prawa ręka przy środku wieńca (3 cm) - nie łapie.
			_put(1, Transform3D(cb, c + ax * 0.15 + r * 0.03))
			_game_step(false, true)
			if stage_t > 20:
				_check(not main._hands.held[1] and main._dummy_hands[1].transform.is_equal_approx(main._dummy_hand_xf[1]),
						"%s: ręka przy środku wieńca zostaje na kontrolerze" % m)
				stage = 9
				stage_t = 0
		9:
			# Chwyt "za kwadrans trzecia" jak w hands_shot (kontrolery 8 cm
			# bliżej kierowcy i 5 cm na zewnątrz wieńca na 9:00 i 3:00),
			# kierownica prosto, potem ręce obrócone wokół środka o 60° i 90°.
			# Wieniec po puszczeniu wraca do zera (AirWheel.center_rate).
			var th := 0.0
			if stage_t > 40:
				th = deg_to_rad(minf((stage_t - 40) / 30.0, 1.0) * 60.0)
			if stage_t > 100:
				th = deg_to_rad(60.0 + minf((stage_t - 100) / 15.0, 1.0) * 30.0)
			for k in range(2):
				var a := (PI if k == 0 else 0.0) - th
				var er := r * cos(a) + u * sin(a)
				_put(k, Transform3D(Basis(ax, -th) * Basis(r, u, ax), c + er * (R + 0.05) + ax * 0.08))
			_game_step(stage_t > 2, stage_t > 2)
			if stage_t == 38 or stage_t == 98 or stage_t == 130:
				var where := "9-3 prosto" if stage_t == 38 else ("9-3 60°" if stage_t == 98 else "9-3 90°")
				var want := 0.0 if stage_t == 38 else (60.0 if stage_t == 98 else 90.0)
				var wd := 0.0 if is_nan(car.steering_wheel_deg) else car.steering_wheel_deg
				_check(absf(wd - want) < 1.0, "%s %s: kierownica obrócona o %.0f° (%.1f°)" % [m, where, want, wd])
				for k in range(2):
					_check_grip(k, m, where, true)
			if stage_t > 130:
				stage = 10
				stage_t = 0
		10:
			_game_step(false, false)
			if stage_t > 60:
				stage = 7
				stage_t = 0
		7:
			# Jedna ręka łapie na 6:00, potem na 12:00 (wieniec conceptu ma
			# kształt litery D: na dole oś rurki ok. 0,10 m, po bokach 0,145).
			# Dłoń przy rurce prawdziwej siatki (najbliższy punkt powierzchni
			# < 2 cm - grubość rurki), nie tylko przy tablicy promieni.
			var top := stage_t > 40
			var t := stage_t - (40 if top else 0)
			var dir := u if top else -u
			_put(1, Transform3D(cb, c + ax * 0.15 + dir * 0.30))
			_game_step(false, t > 1 and t < 35)
			if t == 30:
				var where := "12:00" if top else "6:00"
				var hp: Vector3 = drawn_pose[1].origin
				_collect_rim_pts()
				var near := _nearest_rim(hp)
				var rd := _rim_dist(hp)
				_check(main._hands.held[1] and rd.x < 0.01 and near < 0.02,
						"%s: dłoń na %s przy rurce (od osi %.4f m, od siatki %.4f m)" % [m, where, rd.x, near])
			if stage_t > 80:
				rim_pts.clear()
				stage = 5
				stage_t = 0
		5:
			# Jazda 30 m/s z rękami na wieńcu.
			car.freeze = false
			for k in range(2):
				_put(k, Transform3D(cb, p0[k]))
			_game_step(false, false)
			if stage_t > 3:
				moving_err = 0.0
				moving_err_still = 0.0
				moving_n = 0
				stage = 6
				stage_t = 0
		6:
			car.linear_velocity = -car.global_basis.z * 30.0
			car.angular_velocity = Vector3.ZERO
			var grip := stage_t < 70
			_game_step(grip, grip)
			if stage_t > 140:
				# Poza przejściem: ramię dokładnie przy dłoni. W przejściu
				# (cel IK jedzie ~2 cm na krok fizyki) IK bywa krok za celem.
				_check(moving_n > 10 and moving_err_still < 0.01,
						"%s: 30 m/s - ramię przy narysowanej dłoni (najgorzej %.3f m, %d klatek)" % [m, moving_err_still, moving_n])
				# 3,5 cm: pomiar przy dłoni w linii przedramienia 1,8-2,9 cm
				# (rozrzut zależy od taktowania klatek obrazu względem fizyki;
				# 3 cm dawałoby przypadkowe błędy).
				_check(moving_err < 0.035, "%s: 30 m/s - w przejściu chwyt/puszczenie najwyżej %.3f m" % [m, moving_err])
				car.freeze = true
				car.linear_velocity = Vector3.ZERO
				mi_idx += 1
				if mi_idx >= models.size():
					print("wheel_hands_test: %s (%d błędów)" % ["OK" if fails == 0 else "BŁĄD", fails])
					quit(1 if fails else 0)
					return true
				_set_model(models[mi_idx])
				main._hands.reset()
				main._air.reset()
				stage = 0
				stage_t = 0
	return false
