extends SceneTree
## Wsteczny przy kierownicy w powietrzu (inbox 2026-11-30): prawy drążek
## jako wybierak jazda/wsteczny w automacie, przez prawdziwe
## xr_main._gear_stick / _reverse_input (bez gogli - wartość drążka
## podajemy wprost).
##   automat: toczy się 1,5 m/s, drążek w dół -> zatrzask, miga R; hamulec
##     do zera -> R; gaz -> jedzie do tyłu i zostaje na R (dawniej po 0,15 s
##     wracał na 1); hamulec, drążek w górę na postoju -> 1, gaz -> przód;
##     drążek w dół w ruchu -> zwykła redukcja, bez zatrzasku;
##   zatrzask gaśnie, gdy auto mimo niego jedzie do przodu > 4 m/s;
##   wyjście z trybu kierownicy w powietrzu kasuje zatrzask;
##   manual: drążek 1 -> N -> R, gaz na R jest gazem (bez zmian).
##   godot --headless --xr-mode off -s res://tests/air_reverse_test.gd </dev/null

var main
var car: StuntCar
var t := 0.0
var f := 0
var fails := 0
var log_t := 0.0
var stage := 0
var stage_t := 0.0
var rolling := false     # auto rozpędzone do ~1,3 m/s (place() zeruje prędkość)


func _initialize() -> void:
	root.get_node("GameSettings").persist = false
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _check(ok: bool, what: String) -> void:
	print(("  OK  " if ok else "  BŁĄD ") + what)
	if not ok:
		fails += 1


func _start(roll: bool, automatic: bool) -> void:
	car.automatic = automatic
	car.place(Transform3D(Basis(), Vector3(-300, 0.75, 300)))
	rolling = not roll
	main._air_reverse = false
	main._shift_ready = true


func _next() -> void:
	stage += 1
	stage_t = 0.0


func _physics_process(delta: float) -> bool:
	main.set_physics_process(false)
	f += 1
	if f < 3:
		return false
	if car == null:
		car = main.get_node("Car")
		main.get_node("Ground").set_meta("grip", 1.0)
		_start(true, true)
	t += delta
	stage_t += delta
	var sy := 0.0
	var thr := 0.0
	var brk := 0.0
	var air := true
	if not rolling:
		# Rozpędzanie gazem do toczenia się, potem etap od zera.
		car.throttle = 0.4
		car.brake = 0.0
		if car.speed > 1.3:
			rolling = true
			stage_t = 0.0
		return false
	match stage:
		0:   # automat, toczy się powoli do przodu: drążek w dół
			sy = -1.0 if stage_t < 0.1 else 0.0
			if stage_t > 0.2:
				_check(main._air_reverse, "drążek w dół przy %.1f m/s ustawia zatrzask" % car.speed)
				_check(car.gear == 1, "R czeka na zatrzymanie (bieg %d)" % car.gear)
				_check(car.gear_text(true) == "R" and car.gear_text(false) == "A1",
						"okienko biegu miga R/A1 (%s/%s)" % [car.gear_text(true), car.gear_text(false)])
				_next()
		1:   # hamulec do zera - R wchodzi sam
			brk = 1.0
			if stage_t > 3.0:
				_check(car.gear == -1, "po zatrzymaniu wszedł R (bieg %d)" % car.gear)
				_check(car.gear_text(true) == "R", "na R bez migania (%s)" % car.gear_text(true))
				_next()
		2:   # gaz na R - jedzie do tyłu i zostaje na R
			thr = 0.6
			if stage_t > 4.0:
				_check(car.gear == -1, "gaz na R nie wraca na 1 (bieg %d)" % car.gear)
				_check(car.speed < -2.0, "jedzie do tyłu (%.1f km/h)" % (car.speed * 3.6))
				_next()
		3:   # hamulec do zera
			brk = 1.0
			if stage_t > 3.0:
				_check(car.gear == -1 and absf(car.speed) < 0.5, "stoi na R (bieg %d, %.1f km/h)" % [car.gear, car.speed * 3.6])
				_next()
		4:   # drążek w górę na postoju -> 1
			brk = 1.0
			sy = 1.0 if stage_t < 0.1 else 0.0
			if stage_t > 1.5:
				_check(not main._air_reverse, "drążek w górę kasuje zatrzask")
				_check(car.gear == 1, "na postoju wróciło na 1 (bieg %d)" % car.gear)
				_next()
		5:   # gaz - do przodu
			thr = 0.6
			if stage_t > 4.0:
				_check(car.speed > 3.0 and car.gear >= 1, "jedzie do przodu (%.1f km/h, bieg %d)" % [car.speed * 3.6, car.gear])
				_next()
		6:   # drążek w dół w ruchu: zwykła redukcja, bez zatrzasku
			thr = 0.3
			sy = -1.0 if stage_t < 0.1 else 0.0
			if stage_t > 0.3:
				_check(not main._air_reverse, "w ruchu drążek w dół nie ustawia wstecznego (%.1f km/h)" % (car.speed * 3.6))
				_check(car.gear >= 0, "w ruchu bez R (bieg %d)" % car.gear)
				_start(true, true)
				_next()
		7:   # zatrzask przy toczeniu, potem gaz do przodu > 4 m/s - zatrzask gaśnie
			sy = -1.0 if stage_t < 0.1 else 0.0
			thr = 1.0 if stage_t > 0.2 else 0.0
			if stage_t > 0.15 and stage_t - delta <= 0.15:
				_check(main._air_reverse, "zatrzask ustawiony przy toczeniu (%.1f m/s)" % car.speed)
			if stage_t > 4.0:
				_check(not main._air_reverse and car.gear >= 1,
						"jazda do przodu > 4 m/s kasuje zatrzask (%.1f km/h, bieg %d)" % [car.speed * 3.6, car.gear])
				_start(false, true)
				_next()
		8:   # zatrzask, potem wyjście z trybu kierownicy w powietrzu
			sy = -1.0 if stage_t < 0.1 else 0.0
			brk = 1.0
			if stage_t > 0.2:
				_check(main._air_reverse, "zatrzask na postoju")
				# Ta sama ścieżka co _read_drive_input bez kierownicy w
				# powietrzu (wsteczny z gripu, tu puszczony).
				main._reverse_input(false, false)
				_check(not main._air_reverse and car.dedicated_reverse and not car.reverse_request,
						"wyjście z kierownicy w powietrzu kasuje zatrzask (grip: wsteczny, puszczony)")
				_start(false, false)
				_next()
		9:   # manual: drążek w dół dwa razy (1 -> N -> R), gaz na R
			if stage_t < 0.1 or (stage_t > 0.8 and stage_t < 0.9):
				sy = -1.0
			brk = 1.0 if stage_t < 1.6 else 0.0
			thr = 0.6 if stage_t > 1.6 else 0.0
			if stage_t > 5.0:
				_check(not car.dedicated_reverse and not main._air_reverse, "manual: bez zatrzasku")
				_check(car.gear == -1 and car.speed < -2.0,
						"manual: drążek wrzuca R, gaz jedzie do tyłu (bieg %d, %.1f km/h)" % [car.gear, car.speed * 3.6])
				return _end()
	main._gear_stick(sy, air)
	main._reverse_input(air, false)
	car.throttle = thr
	car.brake = brk
	car.steer = 0.0
	car.handbrake = 0.0
	if t - log_t >= 1.0:
		log_t = t
		print("t=%4.1f etap %d  bieg %2d  prędkość %+5.1f km/h  zatrzask %s" % [t, stage, car.gear, car.speed * 3.6, main._air_reverse])
	return t > 60.0 and _end()


func _end() -> bool:
	print("air_reverse_test: %s (%d błędów)" % ["OK" if fails == 0 else "BŁĄD", fails])
	quit(1 if fails else 0)
	return true
