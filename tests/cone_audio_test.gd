extends SceneTree
## Dźwięk uderzenia w pachołek / słupek (ConeAudio). Część 1 bez sceny:
## próbki (długość, szczyt, cisza na końcu), głośność rośnie z prędkością,
## pula głosów nie przekroczona przy 20 uderzeniach naraz. Część 2 w grze:
## Autostrada 33 od 40 km (roboty 43,8-45,0 km: słupki i pachołki; strefa
## 28,5-29,4 km przepadła po gęstości i 4b 2026-12-20),
## auto prowadzone po linii pachołków, prędkość rośnie w strefie 6 -> 32 m/s.
## Każdy przewrócony pachołek - dokładnie jeden dźwięk.
##   godot --headless --xr-mode off -s res://tests/cone_audio_test.gd </dev/null
##   (z katalogiem: zapisuje próbki WAV)  ... -- /katalog

const TRACK := 33
const START := 40000.0
const V_IN := 6.0
const V_OUT := 32.0

var main
var f := 0
var fails := 0
var out_dir := ""
var zone := {}
var board_x := NAN
var ca: ConeAudio


func _check(ok: bool, what: String) -> void:
	print(("  OK  " if ok else "  BŁĄD ") + what)
	if not ok:
		fails += 1


func _initialize() -> void:
	var gs = root.get_node("GameSettings")
	gs.persist = false
	gs.track_mode = "autostrada"
	gs.weather = "dry"
	gs.crash_replay = false
	for a in OS.get_cmdline_user_args():
		if a != "":
			out_dir = a
	EndlessTrack.test_seed = TRACK
	EndlessTrack.test_start_dist = START
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _unit() -> void:
	# Zwykle już wypalone w xr_main._ready (czas wypisuje sam bake_all).
	ConeAudio.bake_all()
	for post in [false, true]:
		var ws: Array[AudioStreamWAV] = ConeAudio.wavs(post)
		for i in range(ws.size()):
			var w := ws[i]
			var data := w.data
			var n := data.size() / 2
			var peak := 0
			var tail := 0
			for k in range(n):
				var s := absi(data.decode_s16(k * 2))
				peak = maxi(peak, s)
				if k >= n - 20:
					tail = maxi(tail, s)
			var nm := "%s_%d" % ["slupek" if post else "pacholek", i]
			_check(w.get_length() > 0.6 and w.get_length() < 1.1 and peak > 25000 and peak < 32767 and tail < 300,
					"%s: %.2f s, szczyt %d, koniec %d" % [nm, w.get_length(), peak, tail])
			if out_dir != "":
				w.save_to_wav(out_dir.path_join(nm + ".wav"))
	var prev := -INF
	var mono := true
	var line := ""
	for v in [1.0, 3.0, 8.0, 15.0, 25.0, 40.0]:
		var db := ConeAudio.volume_for("cone", v)
		mono = mono and db >= prev
		prev = db
		line += " %.0f km/h %.1f dB," % [v * 3.6, db]
	_check(mono and ConeAudio.volume_for("cone", 25.0) - ConeAudio.volume_for("cone", 3.0) > 15.0, "głośność od prędkości:" + line)
	_check(ConeAudio.volume_for("post", 20.0) < ConeAudio.volume_for("cone", 20.0), "słupek ciszej od pachołka przy tej samej prędkości")
	# Pula: 20 uderzeń w jednej klatce.
	var c := ConeAudio.new()
	root.add_child(c)
	for i in range(20):
		c.hit("cone" if i % 3 else "post", Vector3(i, 0, 0), 20.0, "u%d" % i)
	_check(c.active() == ConeAudio.MAX_VOICES and c.peak_active <= ConeAudio.MAX_VOICES and c.stolen == 20 - ConeAudio.MAX_VOICES,
			"pula: 20 uderzeń naraz -> %d głosów (maks. %d), zabranych %d" % [c.active(), ConeAudio.MAX_VOICES, c.stolen])
	# Ten sam pachołek - ten sam wariant i ton (deterministycznie).
	c.queue_free()
	var c2 := ConeAudio.new()
	root.add_child(c2)
	c2.hit("cone", Vector3.ZERO, 20.0, "cone@100.0/0.50")
	var a1: AudioStreamPlayer3D = c2._voices[0]
	var c3 := ConeAudio.new()
	root.add_child(c3)
	c3.hit("cone", Vector3.ZERO, 5.0, "cone@100.0/0.50")
	var a2: AudioStreamPlayer3D = c3._voices[0]
	_check(a1.stream == a2.stream and absf(a1.pitch_scale - a2.pitch_scale) < 1e-6 and absf(a1.pitch_scale - 1.0) <= ConeAudio.PITCH_VAR + 1e-6,
			"ten sam pachołek: ten sam wariant i ton %.3f" % a1.pitch_scale)
	var pitches := {}
	for i in range(40):
		pitches[snappedf(ConeAudio.pitch_for(StuntTrack.knock_key([i * 9.0, 0.5, "cone"])), 0.001)] = true
	_check(pitches.size() > 10, "różne pachołki - różny ton (%d wartości z 40)" % pitches.size())
	c2.queue_free()
	c3.queue_free()


func _physics_process(_delta: float) -> bool:
	f += 1
	if f == 1:
		_unit()
	if f == 5:
		main.race_state = main.Race.RACING
		main.seg_rhythm = false
		main.start_distance = maxf(main.start_distance, START)
		main.car.place(main._safe_pose(START + 300.0))
		main.car._settle_t = 0.0
		main._last_safe_dist = START + 300.0
		for z in main.track.sections.zones(START + 500.0, START + 6000.0):
			if int(z["section"]) in [6, 7] and float(z["start"]) > START + 500.0:
				zone = z
				break
		if zone.is_empty():
			_check(false, "brak strefy z pachołkami na trasie %d za %.0f m" % [TRACK, START])
			return _end()
		for it in main.track.sections.items(float(zone["start"]) - 20.0, float(zone["start"])):
			if it["kind"] == "arrow_board":
				board_x = float(it["x"])
		print("  strefa %d: %.0f-%.0f m, tablica x %.2f" % [zone["section"], zone["start"], zone["end"], board_x])
	if f < 8:
		return false
	if ca == null:
		ca = main.cone_audio
		if ca == null:
			_check(false, "ConeAudio nie powstał w scenie")
			return _end()
		ca.keep_log = true
	if f > Engine.physics_ticks_per_second * 60 * 4:
		_check(false, "test w limicie czasu (4 min gry)")
		return _end()
	var p: float = main._last_safe_dist
	var a := float(zone["start"])
	var e := float(zone["end"])
	if p > e + 50.0:
		return _end()
	main._grace_t = 1.0
	var v := 30.0
	var tx: float = main.hwy_lane_off(0)
	var sgn := signf(board_x - SectionPlan.X_SPLIT)
	if p > a - 200.0 and p < a + 15.0:
		# Przed skosem otwartym pasem (tablica ze strzałką ma kolizję).
		v = V_IN
		tx = SectionPlan.X_SPLIT - sgn * SectionPlan.LANE_W_ROAD * 0.5
	elif p >= a + 15.0 and p < e:
		v = lerpf(V_IN, V_OUT, clampf((p - a) / (e - a), 0.0, 1.0))
		for it in main.track.sections.items(p + 1.0, p + 40.0):
			if it["kind"] == "cone" or it["kind"] == "post":
				tx = float(it["x"])
				break
	var cxf: Transform3D = main.track.transform_at_distance(p + 2.0)
	var off: float = (main.car.global_position - cxf.origin).dot(cxf.basis.x) - tx
	main.car.global_basis = cxf.basis
	main.car.linear_velocity = -cxf.basis.z * v - cxf.basis.x * clampf(off * 3.0, -6.0, 6.0) + cxf.basis.y * minf(main.car.linear_velocity.dot(cxf.basis.y), 0.0)
	main.car.angular_velocity = Vector3.ZERO
	for b in main._bots:
		main.car.add_collision_exception_with(b)
	return false


func _end() -> bool:
	if ca != null and not zone.is_empty():
		var keys := {}
		var dup := 0
		var by_kind := {"cone": [], "post": []}
		for h in ca.hit_log:
			if keys.has(h[0]):
				dup += 1
			keys[h[0]] = true
			by_kind[h[1]].append([float(h[2]), float(h[3])])
		# Przewrócone pachołki w kawałkach toru (które jeszcze są) - każdy ma dźwięk.
		var knocked := 0
		var silent := 0
		for ch in main.track._chunks:
			for it in ch._knock:
				if it[4]:
					knocked += 1
					if not keys.has(StuntTrack.knock_key(it)):
						silent += 1
		print("  przewrócone: gracz %d, w kawałkach %d; dźwięków %d (pachołki %d, słupki %d), najwięcej głosów naraz %d, zabranych %d" \
				% [main.cones_hit, knocked, ca.played, by_kind["cone"].size(), by_kind["post"].size(), ca.peak_active, ca.stolen])
		_check(main.cones_hit >= 20, "auto przewraca pachołki w strefie (%d)" % main.cones_hit)
		_check(dup == 0 and ca.played == keys.size(), "dokładnie jeden dźwięk na pachołek (powtórzeń %d)" % dup)
		_check(silent == 0 and knocked <= ca.played, "każdy przewrócony ma dźwięk (bez dźwięku %d z %d)" % [silent, knocked])
		# Informacyjnie: peak_active z budowy nie przekroczy puli; pulę
		# naprawdę sprawdza część z 20 uderzeniami naraz (wyżej).
		print("  głosów naraz w jeździe: %d z %d" % [ca.peak_active, ConeAudio.MAX_VOICES])
		for k in by_kind:
			var arr: Array = by_kind[k]
			if arr.size() < 2:
				continue
			arr.sort_custom(func(x, y): return x[0] < y[0])
			var mono := true
			for i in range(1, arr.size()):
				mono = mono and arr[i][1] >= arr[i - 1][1] - 1e-4
			_check(mono and arr[-1][1] > arr[0][1] + 3.0, "%s: głośność rośnie z prędkością (%.0f km/h %.1f dB -> %.0f km/h %.1f dB)" \
					% [k, arr[0][0] * 3.6, arr[0][1], arr[-1][0] * 3.6, arr[-1][1]])
	print("cone_audio_test: %s (%d błędów)" % ["OK" if fails == 0 else "BŁĄD", fails])
	quit(1 if fails > 0 else 0)
	return true
