extends SceneTree
## Zrzuty kierownicy w powietrzu z dłońmi manekina (wymaga okna, bez gogli).
## Kontrolery (aim pose) stoją tam, gdzie trzyma je gracz w powietrzu -
## POZA wieńcem: 8 cm bliżej kierowcy i 5 cm na zewnątrz wieńca (szare
## kostki). Dłonie rysuje WheelHands - ta sama logika co w grze
## (xr_main._hands_step): ręka z gripem na wieńcu w punkcie z rzutu
## kontrolera, przyklejona do wieńca; ramiona manekina (PlayerDummy,
## hand_poses) do wyświetlanych dłoni. Siatki dłoni pod pozą
## z PlayerDummy.dummy_hand_transform.
## Kierownica prosto i obrócona (ręce obrócone razem z nią; concept 90°:
## prawa dłoń na 6:00, lewa na 12:00 - wieniec w kształcie litery D).
## Kryterium (zgłoszenie użytkownika 2026-12-01 "chwyt od spodu"): kciuki
## u góry wieńca, kłykcie do przodu, wnętrza dłoni do środka koła, palce
## obejmują wieniec od zewnątrz i z przodu, nadgarstki od kierowcy.
## Zgłoszenia 2026-12-20 "dłoń wykręcona / bokiem", "wyrównać
## z przedramieniem": oś dłoni w linii przedramienia manekina (WheelHands
## z PlayerDummy.arm_rig); w studiu (bez manekina) oś dłoni wzdłuż
## kolumny. Drugi argument = stały obrót wokół rurki zamiast wyrównania
## ("-" = wyrównanie), trzeci = WheelHands.max_tilt_deg (porównania).
## Zgłoszenie 2026-12-19 "dłonie nigdy nie łapią kierownicy": wieniec
## w dłoniach mimo kontrolerów obok, ramiona dochodzą do dłoni.
##   godot --xr-mode off --resolution 960x600 -s res://tests/hands_shot.gd -- KATALOG [KĄT|-] [ODCHYLENIE] </dev/null

var main
var car: StuntCar
var cam: Camera3D
var f := 0
var out := "/tmp"
var hands: Array[Node3D] = []        # siatki dłoni (w wyświetlanej pozie)
var marks: Array[Node3D] = []        # prawdziwe kontrolery (kostki)
var pd: PlayerDummy
var wh := WheelHands.new()
var model := ""
## Promień osi wieńca w studiu (jak sedan).
const RIM_R := StuntCar.SEDAN_RIM_R
## Kontroler względem wieńca: bliżej kierowcy i na zewnątrz [m].
const CTRL_BACK := 0.08
const CTRL_OUT := 0.05
## Klatki na ujęcie: tekstura viewportu pokazuje obraz z opóźnieniem (przy
## 12 klatkach zrzut łapał poprzednie ujęcie, okno w tle na Waylandzie).
const HOLD := 40
## [nazwa, kąt kierownicy, ujęcie(, model auta - domyślnie sedan)]
## Ujęcia "s_" - studio (bez auta, samo koło). _studio_setup chowa main
## i go nie przywraca, więc ujęcia studio muszą być na końcu listy (ujęcie
## z autem po studyjnym dałoby pustą scenę).
const SHOTS := [["fotel_prosto", 0.0, "eye"], ["fotel_60", 60.0, "eye"], ["bok_60", 60.0, "side"],
		["bok_prosto", 0.0, "side"], ["gora_prosto", 0.0, "top"],
		["kombi_fotel_30", 30.0, "eye", "kombi"], ["kombi_bok", 0.0, "side", "kombi"],
		["concept_fotel", 0.0, "eye", "concept"], ["concept_fotel_60", 60.0, "eye", "concept"],
		["concept_gora", 0.0, "top", "concept"], ["concept_fotel_90", 90.0, "eye", "concept"],
		["concept_pasazer_90", 90.0, "pass", "concept"],
		["pasazer_prosto", 0.0, "pass"], ["pasazer_60", 60.0, "pass"], ["pasazer_90", 90.0, "pass"],
		["pasazer_m60", -60.0, "pass"], ["blisko_prawa", 0.0, "r_close"], ["blisko_prawa_gora", 0.0, "r_close_top"],
		["blisko_lewa", 0.0, "l_close"],
		["studio_kierowca", 0.0, "s_driver"], ["studio_kierowca_60", 60.0, "s_driver"],
		["studio_gora", 0.0, "s_top"], ["studio_przod", 0.0, "s_front"], ["studio_prawa", 0.0, "s_right"],
		["studio_prawa_gora", 0.0, "s_right_top"], ["studio_prawa_kierowca", 0.0, "s_right_driver"],
		["studio_prawa_srodek", 0.0, "s_right_in"], ["studio_lewa", 0.0, "s_left"],
		["studio_dol", 0.0, "s_below"]]
const STUDIO_C := Vector3(0.0, 300.0, 0.0)


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	if a.size() > 1 and a[1] != "-":
		wh.twist_deg = float(a[1])
	if a.size() > 2:
		wh.max_tilt_deg = float(a[2])
	root.get_node("GameSettings").persist = false
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	car = main.get_node("Car")
	cam = Camera3D.new()
	cam.fov = 70.0
	cam.near = 0.01
	# Bez bryły modelu z epoki (jak kamera gry z kokpitu,
	# StuntCar.STYLE_BODY_LAYER) - inaczej kamera stoi w jej wnętrzu.
	cam.set_cull_mask_value(10, false)
	root.add_child(cam)
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color(0.55, 0.55, 0.6)
	for s in ["L", "R"]:
		var mi := MeshInstance3D.new()
		mi.mesh = load("res://models/dummy/dummy_hand_%s.obj" % s)
		root.add_child(mi)
		hands.append(mi)
		var mk := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.025, 0.025, 0.06)
		bm.material = mm
		mk.mesh = bm
		root.add_child(mk)
		marks.append(mk)


func _process(_d: float) -> bool:
	f += 1
	main.set_physics_process(false)
	if f < 60:
		return false
	var i := (f - 60) / HOLD
	if i >= SHOTS.size():
		return true
	var sh: Array = SHOTS[i]
	var studio := str(sh[2]).begins_with("s_")
	if studio and main.visible:
		_studio_setup()
	var m := "sedan" if sh.size() < 4 else str(sh[3])
	if not studio and m != model:
		model = m
		if m == "concept":
			car.set_body_model("concept")
		else:
			car.set_body_model("sedan")
			car.apply_style(m)
		car.set_cockpit_transparency(0.0)
	if pd == null and not studio:
		pd = PlayerDummy.new()
		pd.setup(car, hands[0], hands[1])
		pd.hand_poses.resize(2)
	var c: Vector3
	var r: Vector3
	var u: Vector3
	var rad := RIM_R
	if studio:
		c = STUDIO_C
		wh.radii = PackedFloat32Array()
		r = Vector3.RIGHT
		u = Vector3.UP
	else:
		var fr: Array = car.steering_frame()
		c = fr[0]
		r = fr[1]
		u = fr[2]
		rad = car.steering_rim_radius()
		wh.radii = car.steering_rim_radii()      # concept: wieniec w kształcie D
		car.steering_wheel_deg = float(sh[1])
		car._visual_step(0.0)
	var ax := r.cross(u)                         # do kierowcy
	var th := deg_to_rad(float(sh[1]))
	var rr := r * cos(th) - u * sin(th)         # obrót zgodny z zegarem z widoku kierowcy
	var uu := u * cos(th) + r * sin(th)
	if studio:
		_rim.global_transform = Transform3D(Basis(rr, ax, -uu), c)   # oś torusa (Y) = oś kolumny
	# Kontrolery w powietrzu przy 9:00 i 3:00 (obróconych z kierownicą),
	# poza wieńcem. Złapanie przy kierownicy prosto, potem obrót rąk razem
	# z kierownicą - jak w grze (WheelHands przykleja dłonie do wieńca).
	var cx: Array[Transform3D] = [Transform3D(), Transform3D()]
	for pass_i in range(2):
		var a0 := 0.0 if pass_i == 0 else th
		var er := r * cos(a0) - u * sin(a0)
		var eu := u * cos(a0) + r * sin(a0)
		for k in range(2):
			var side := -1.0 if k == 0 else 1.0
			cx[k] = Transform3D(Basis(er, eu, ax), c + er * side * (rad + CTRL_OUT) + ax * CTRL_BACK)
		# Ramiona manekina (oś dłoni wzdłuż przedramienia) - w świecie, jak pozy.
		wh.arms.clear()
		if pd and not studio:
			for k in range(2):
				var ar := pd.arm_rig(k)
				ar["shoulder"] = car.global_transform * (ar["shoulder"] as Vector3)
				ar["pole"] = car.global_transform * (ar["pole"] as Vector3)
				wh.arms.append(ar)
		if pass_i == 0:
			wh.reset()
			wh.step(cx, true, true, c, r, u, 0.0, rad, 0.05, 1.0)
		wh.step(cx, true, true, c, r, u, rad_to_deg(a0), rad, 0.05, 1.0)
	for k in range(2):
		var s := "L" if k == 0 else "R"
		hands[k].global_transform = wh.pose[k] * PlayerDummy.dummy_hand_transform(s)
		marks[k].global_transform = cx[k]
		marks[k].visible = true
		if pd and not studio:
			pd.hand_poses[k] = car.global_transform.affine_inverse() * wh.pose[k]
	if pd:
		pd.visible = not studio
		if not studio:
			pd.update(0.0, 0.0, 1.0)
	cam.current = true
	if studio:
		cam.fov = 40.0
		var pr := c + r * RIM_R                  # prawa dłoń (prosto)
		match sh[2]:
			"s_driver":
				_look(c + ax * 0.75 + u * 0.15, c, u)
			"s_top":
				_look(c + u * 0.7 + ax * 0.05, c, -ax)
			"s_front":
				_look(c - ax * 0.75 + u * 0.1, c, u)
			"s_right":
				_look(pr + r * 0.45 + u * 0.05, pr, u)
			"s_right_top":
				_look(pr + r * 0.25 + u * 0.3 + ax * 0.1, pr, u)
			"s_right_driver":
				_look(pr + ax * 0.4 + r * 0.05 + u * 0.08, pr, u)
			"s_right_in":
				_look(c + r * 0.02 + ax * 0.12 + u * 0.06, pr, u)
			"s_left":
				_look(c - r * (RIM_R + 0.45) + u * 0.05, c - r * RIM_R, u)
			"s_below":
				_look(c - u * 0.7 + ax * 0.05, c, -ax)
	else:
		var b: Basis = car.global_basis
		var eye: Vector3 = car.seat.global_position
		match sh[2]:
			"eye":
				_look(eye, c + u * 0.05, b.y)
			"side":
				_look(c + b.x * -0.9 + b.y * 0.25 + b.z * 0.1, c, b.y)
			"top":
				_look(c + b.y * 0.4 + b.z * 0.3, c, -b.z)
			"r_close", "r_close_top", "l_close":
				# Z bliska na pięść na wieńcu (3:00 / 9:00): rurka w pięści?
				var sd := -1.0 if sh[2] == "l_close" else 1.0
				var hp := c + r * rad * sd
				var up_off := 0.14 if sh[2] == "r_close_top" else 0.02
				_look(hp + b.x * 0.16 * sd + b.y * up_off - b.z * 0.08, hp, b.y)
			"pass":
				# Z fotela pasażera na prawą rękę (dłoń i przedramię z boku).
				_look(eye + b.x * 0.75 - b.y * 0.12 - b.z * 0.05, c + b.x * 0.12 + b.z * 0.12 - b.y * 0.08, b.y)
	if (f - 60) % HOLD == HOLD - 2:
		root.get_viewport().get_texture().get_image().save_png("%s/dlonie_%s.png" % [out, sh[0]])
	return false


func _look(from: Vector3, at: Vector3, up: Vector3) -> void:
	cam.global_position = from
	cam.look_at(at, up)


## Studio: samo koło (wieniec), dłonie i światło na jasnym tle, z dala od
## sceny jazdy - żeby kokpit nie zasłaniał chwytu.
var _rim: MeshInstance3D
func _studio_setup() -> void:
	main.visible = false
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.6, 0.68)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.5, 0.5)
	cam.environment = env
	var sun := DirectionalLight3D.new()
	root.add_child(sun)
	sun.look_at_from_position(Vector3.ZERO, Vector3(-0.4, -1.0, -0.6), Vector3.UP)
	_rim = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = RIM_R - 0.012
	tm.outer_radius = RIM_R + 0.012
	tm.rings = 48
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.15, 0.15, 0.18)
	tm.material = m
	_rim.mesh = tm
	root.add_child(_rim)
	# Znacznik "12:00" na wieńcu (czerwony) - widać obrót.
	var mk := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.02, 0.03, 0.03)
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color(0.9, 0.1, 0.1)
	bm.material = mm
	mk.mesh = bm
	mk.position = Vector3(0.0, 0.0, -RIM_R)
	_rim.add_child(mk)
