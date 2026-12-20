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
##   - zapis powtórki = wyświetlane pozy;
##   - przejście płynne (bez skoku > 20% drogi na krok);
##   - puszczenie -> dłoń wraca na kontroler (DummyHand w pozie spoczynkowej,
##     cel IK z kontrolera);
##   - ręka przy środku wieńca (< AirWheel.min_radius) nie łapie;
##   - jedna ręka na 6:00 i 12:00: dłoń przy rurce prawdziwej siatki
##     (concept: wieniec w kształcie litery D, promień zależny od kąta);
##   - auto jedzie 30 m/s: nadgarstek ramienia przy nadgarstku narysowanej
##     dłoni (< 1 cm, w przejściu chwyt/puszczenie < 4 cm; przed poprawką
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
					# Orientacja: chwyt "z boku" (Z kontrolera wzdłuż osi kolumny
					# do kierowcy, X prawej na zewnątrz wieńca, lewej do środka)
					# obrócony o WheelHands.GRIP_TWIST_DEG wokół rurki w stronę
					# kierowcy (grzbiet dłoni do kierowcy).
					var e := ((dp.origin - c) - ax * (dp.origin - c).dot(ax)).normalized()
					var x0 := e * (1.0 if k == 1 else -1.0)
					var tw := deg_to_rad(WheelHands.GRIP_TWIST_DEG)
					var wz := ax * cos(tw) - x0 * sin(tw)
					var wx := x0 * cos(tw) + ax * sin(tw)
					_check(dp.basis.z.normalized().dot(wz) > 0.99 and dp.basis.x.normalized().dot(wx) > 0.99,
							"%s: dłoń %s ułożona na wieńcu (Z·oczekiwana %.2f, X·oczekiwana %.2f)" % [m, s, dp.basis.z.normalized().dot(wz), dp.basis.x.normalized().dot(wx)])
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
				# 4 cm: przy chwycie obróconym o GRIP_TWIST_DEG nadgarstek w przejściu
				# 0,1 s jedzie dalej niż przy dawnym (było 3 cm, wychodzi ~3,3).
				_check(moving_err < 0.04, "%s: 30 m/s - w przejściu chwyt/puszczenie najwyżej %.3f m" % [m, moving_err])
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
