extends SceneTree
## Czarna kostka (2026-12-20): żaden oświetlany materiał w grze nie może
## kompilować w rendererze Mobile ścieżki fp16 `H = normalize(V + L)`
## (Burley, Schlick-GGX, clearcoat) - patrz scripts/material_safe.gd.
## Buduje sceny: ekran tytułowy, wąwóz, autostradę z tunelem (trasa 1)
## i z przejazdem kolejowym (trasa 1027), boty, pociągi, wszystkie modele
## aut gracza, i co kilkadziesiąt klatek przechodzi po wszystkich
## GeometryInstance3D. Każdy materiał ma być: BaseMaterial3D unshaded albo
## specular toon/disabled bez clearcoat; ShaderMaterial unshaded, z własnym
## light() albo specular_toon/disabled (diffuse Burley wyłączony ustawieniem
## projektu force_lambert_over_burley).
##   godot --headless --xr-mode off -s res://tests/material_safe_test.gd </dev/null

const BODIES := ["sedan", "concept", "kombi", "hatchback", "klin", "kabriolet", "muscle", "terenowka", "furgon"]
## [nazwa, tryb, ziarno, rodzaj budowli (1 tunel) / pułapki (8 przejazd),
##  start trasy (EndlessTrack.test_start_dist; tunel trasy 1 w 61,4 km,
##  przejazd trasy 1027 w 10,35 km - jak structure/trap_drive_test)]
const SCENES := [
	["tytuł", "title", 0, 0, 0.0],
	["wąwóz", "canyon", 0, 0, 0.0],
	["tunel", "autostrada", 1, 1, 60000.0],
	["przejazd", "autostrada", 1027, 8, 5000.0],
]

var force_lambert := false
var bad := {}            # id materiału -> opis
var mats := {}           # id materiału -> true (wszystkie widziane)
var nodes_seen := 0
var scans := 0
var si := -1
var f := 0
var node: Node
var main
var d_end := 0.0
var body_i := 0
var fails := 0


func _initialize() -> void:
	var gs = root.get_node("GameSettings")
	gs.persist = false
	gs.weather = "dry"
	gs.crash_replay = false
	force_lambert = bool(ProjectSettings.get_setting("rendering/shading/overrides/force_lambert_over_burley", false))
	var fl_m = ProjectSettings.get_setting("rendering/shading/overrides/force_lambert_over_burley.mobile", null)
	print("force_lambert_over_burley=%s .mobile=%s" % [force_lambert, fl_m])
	if fl_m != null and not bool(fl_m):
		force_lambert = false
	_check(force_lambert, "project.godot: force_lambert_over_burley (i .mobile) włączone")
	_check(root.has_node("MatGuard"), "autoload MatGuard (MaterialSafe) działa")
	_next()


func _check(ok: bool, what: String) -> void:
	print(("  OK  " if ok else "  BŁĄD ") + what)
	if not ok:
		fails += 1


func _next() -> void:
	if node:
		_scan(root)
		node.queue_free()
		node = null
		main = null
	si += 1
	f = 0
	body_i = 0
	if si >= SCENES.size():
		return
	var sc: Array = SCENES[si]
	print("--- scena: %s" % sc[0])
	var gs = root.get_node("GameSettings")
	if sc[1] == "title":
		node = load("res://scenes/title.tscn").instantiate()
		root.add_child(node)
		return
	gs.track_mode = sc[1]
	gs.body_model = "sedan"
	EndlessTrack.test_seed = int(sc[2])
	EndlessTrack.test_start_dist = float(sc[4])
	main = load("res://scenes/main.tscn").instantiate()
	node = main
	root.add_child(main)


func _scan(n: Node) -> void:
	if n is GeometryInstance3D and (n as GeometryInstance3D).is_visible_in_tree():
		nodes_seen += 1
		for m in MaterialSafe.node_materials(n):
			mats[m.get_instance_id()] = true
			var why := MaterialSafe.issue(m, force_lambert)
			if why != "" and not bad.has(m.get_instance_id()):
				bad[m.get_instance_id()] = "%s [%s %s] w %s" % [why, m.get_class(), _mname(m), _short(n)]
		if (n is Label3D or n is SpriteBase3D) and n.get("shaded") == true:
			bad[n.get_instance_id()] = "Label3D/Sprite3D shaded w %s" % _short(n)
	for c in n.get_children():
		_scan(c)


func _mname(m: Material) -> String:
	if m.resource_path != "":
		return m.resource_path
	if m is ShaderMaterial and (m as ShaderMaterial).shader:
		return (m as ShaderMaterial).shader.resource_path
	return "\"%s\"" % m.resource_name


func _short(n: Node) -> String:
	var p := str(n.get_path())
	return p if p.length() < 90 else "..." + p.right(87)


func _process(_d: float) -> bool:
	if si >= SCENES.size():
		return _end()
	if f > 0 and f % 30 == 0 and node:
		_scan(root)
		scans += 1
	if SCENES[si][1] == "title":
		f += 1
		if f > 20:
			_next()
	return false


func _physics_process(_d: float) -> bool:
	if si >= SCENES.size() or SCENES[si][1] == "title" or main == null:
		return false
	f += 1
	var sc: Array = SCENES[si]
	if f == 5:
		main.race_state = main.Race.RACING
		main.seg_rhythm = false
		var d0: float = maxf(300.0, float(sc[4]) + 300.0)
		d_end = d0
		if int(sc[3]) > 0:
			var at := -1.0
			if sc[3] == 8:
				for t in main.track.traps.traps(float(sc[4]) + 2000.0, float(sc[4]) + 60000.0):
					if int(t["trap"]) == 8:
						at = float(t["d"])
						break
			else:
				for zz in main.track.structures.zones(float(sc[4]), 90000.0):
					if int(zz["structure"]) == int(sc[3]):
						at = float(zz["start"])
						break
			if at < 0.0:
				_check(false, "brak budowli/pułapki na trasie sceny %s" % sc[0])
				_next()
				return false
			print("  cel na %.0f m" % at)
			d0 = at - 500.0
			d_end = at + 700.0
		main.start_distance = maxf(main.start_distance, d0 - 300.0)
		main.car.place(main._safe_pose(d0))
		main.car._settle_t = 0.0
		main._last_safe_dist = d0
		# Pociągi (osobowy i towarowy) obok gracza i bot przed nim.
		for fr in [false, true]:
			var tn := RailTrain.new()
			tn.speed = 0.0
			tn.v_nom = 0.0
			tn.build(6 if fr else 3, fr, 1.0)
			main.add_child(tn)
			tn.global_position = main.car.global_position + Vector3(25.0 if fr else -25.0, 0, -30)
		if sc[1] == "autostrada":
			main._spawn_bot(d0 + 60.0, 0, 84.0)
	if f < 8:
		return false
	var p: float = main._last_safe_dist
	main._grace_t = 1.0
	if d_end > p:
		var cxf: Transform3D = main.track.transform_at_distance(p + 2.0)
		var lane: float = main.hwy_lane_off(0) if sc[1] == "autostrada" else 0.0
		var off: float = (main.car.global_position - cxf.origin).dot(cxf.basis.x) - lane
		main.car.global_basis = cxf.basis
		main.car.linear_velocity = -cxf.basis.z * 40.0 - cxf.basis.x * off * 2.0 + cxf.basis.y * minf(main.car.linear_velocity.dot(cxf.basis.y), 0.0)
		main.car.angular_velocity = Vector3.ZERO
		for b in main._bots:
			main.car.add_collision_exception_with(b)
	# Wszystkie modele aut gracza po kolei (co 40 klatek).
	if f % 40 == 0 and body_i < BODIES.size():
		var gs = root.get_node("GameSettings")
		gs.body_model = BODIES[body_i]
		gs.apply_to_car(main.car)
		body_i += 1
	var limit := Engine.physics_ticks_per_second * 120
	# Po ostatnim modelu jeszcze 40 klatek (autoload poprawia odroczenie).
	if (p >= d_end and f > (BODIES.size() + 2) * 40) or f > limit:
		if f > limit:
			_check(false, "scena %s w limicie czasu (dojechano do %.0f z %.0f m)" % [sc[0], p, d_end])
		_next()
	return false


func _end() -> bool:
	print("przeskanowano: %d przebiegów, %d węzłów geometrii, %d różnych materiałów" % [scans, nodes_seen, mats.size()])
	var lines: Array = bad.values()
	lines.sort()
	for l in lines:
		print("  NARUSZENIE: " + l)
	_check(bad.is_empty(), "materiały oświetlane bez fp16 normalize(V+L): %d naruszeń na %d materiałów" % [bad.size(), mats.size()])
	print("material_safe_test: " + ("OK" if fails == 0 else "BŁĄD (%d)" % fails))
	quit(1 if fails > 0 else 0)
	return true
