extends SceneTree
## Test pułapek (TrapPlan): te same pułapki co tools/trap_plan_sim.py,
## pułapka tylko przy swojej budowli / przekroju, nic w odpoczynku, łuk
## i plama na prostej, drzewa poza jezdnią, porywy w granicach, znak
## kłamie rzadko, drabina zapowiedzi. Bez sceny, sekundy.
##   godot --headless --xr-mode off -s res://tests/trap_plan_test.gd -- [ziarno] </dev/null
## Wynik: "TRAP_PLAN: OK" albo "TRAP_PLAN: BŁĘDY n" (kod wyjścia 1).
## Liczby z Pythona: python3 tools/trap_plan_sim.py 777 300

var errors := 0


func _fail(what: String) -> void:
	errors += 1
	if errors <= 30:
		print("  BŁĄD: ", what)


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var seed_v := int(args[0]) if args.size() > 0 else 777
	_python_twin()
	var code := SegmentCode.new(seed_v)
	_invariants(TrapPlan.new(code, StructurePlan.new(code), SectionPlan.new(code)), 300000.0, "bez planu")
	var plan := HighwayPlan.new(seed_v)
	var code2 := SegmentCode.new(seed_v)
	var st := StructurePlan.new(code2, plan)
	var sec := SectionPlan.new(code2, plan)
	sec.structures = st
	_invariants(TrapPlan.new(code2, st, sec), 300000.0, "z planem")
	print("TRAP_PLAN: OK" if errors == 0 else "TRAP_PLAN: BŁĘDY %d" % errors)
	quit(0 if errors == 0 else 1)


func _python_twin() -> void:
	var code := SegmentCode.new(777)
	var tp := TrapPlan.new(code, StructurePlan.new(code), SectionPlan.new(code))
	# Gęstość 2026-12-19 (kalendarz od km 1, pułapka poza odpoczynkiem
	# zawsze i z możliwych, łuk/plama w pierwszej wolnej ćwiartce, 6 z podjazdem
	# z k): wcześniej pierwsza pułapka była w k 11 (13,95 km), następna w k 48.
	var expect := [[1, 0, 0, 1950.0], [2, 12, 1, 3150.0], [4, 0, 1, 5250.0],
			[5, 10, 0, 6200.0], [7, 12, 0, 8550.0], [8, 7, 0, 9800.0]]
	var trs := tp.traps(0.0, 150000.0)
	for i in expect.size():
		var e: Array = expect[i]
		if i >= trs.size():
			_fail("brak pułapki %s" % [e])
			continue
		var tr: Dictionary = trs[i]
		if int(tr["k"]) != int(e[0]) or int(tr["trap"]) != int(e[1]) or int(tr["level"]) != int(e[2]) \
				or absf(float(tr["d"]) - float(e[3])) > 0.01:
			_fail("pułapka %d: %s, Python %s" % [i, tr, e])
	if trs.size() > 2 and (absf(float(trs[2]["r_end"]) - 245.0) > 0.01 or int(trs[2]["dir"]) != -1):
		_fail("łuk k 4: %s" % trs[2])
	# 1827 od gęstości 2026-12-19 (było 318; większość to drzewa pułapki 9).
	if tp.items(0.0, 150000.0).size() != 1827:
		_fail("elementów do 150 km: %d, Python 1827" % tp.items(0.0, 150000.0).size())
	# Znak wąskiego mostu k 5 przed skosem (163,1 m), nie przed pomostem;
	# zapytanie o sam odcinek ze znakiem też go zwraca (traps: skos w "near").
	var ns := tp.items(5700.0, 5800.0)
	if ns.size() != 1 or String(ns[0]["kind"]) != "A-12c" or absf(float(ns[0]["d"]) - 5736.8552) > 0.01:
		_fail("znak A-12c k 5: %s, Python 5736.8552" % [ns])
	if absf(tp.gust(54400.0, 3.0) - (-6.44506)) > 0.001:
		_fail("poryw k 45: %f, Python -6.44506" % tp.gust(54400.0, 3.0))
	# Skreślony przez generator (kurs na trasie) - bez znaku i tablic U-3.
	var n_before := tp.items(0.0, 150000.0).size()
	tp.drop(4)
	if not tp.trap(4).is_empty() or tp.items(0.0, 150000.0).size() != n_before - 7:
		_fail("skreślony łuk k 4 dalej ma elementy: %d -> %d" % [n_before, tp.items(0.0, 150000.0).size()])
	var s := tp.surface_at(3155.0)
	if String(s.get("kind", "")) != "oil" or absf(float(s.get("grip", 0.0)) - 0.75) > 0.001:
		_fail("plama k 2: %s" % s)


func _invariants(tp: TrapPlan, d1: float, label: String) -> void:
	var trs := tp.traps(0.0, d1)
	var kinds := {}
	var lies: Array[int] = []
	for tr in trs:
		var k := int(tr["k"])
		var t := int(tr["trap"])
		kinds[t] = true
		if String(tp.code.segment(k)["phase"]) == SegmentCode.REST:
			_fail("%s: pułapka w odpoczynku %s" % [label, tr])
		if not (t in TrapPlan.HANDLED):
			_fail("%s: pułapka spoza 4a %s" % [label, tr])
		if (t == 0 or t == 14) and tp._busy(float(tr["d"]) - TrapPlan.STRAIGHT_BEFORE, float(tr["d"]) + 500.0):
			_fail("%s: łuk bez prostej %s" % [label, tr])
		if (t == 0 or t == 14) and TrapPlan.curve_shape(tr).is_empty():
			_fail("%s: łuk się nie mieści (znak bez łuku) %s" % [label, tr])
		# Łuk pułapki to zakręt autostrady - nie w mieście (duże miasto 5 km
		# mieściło całe okno łuku bez zmiany ograniczenia).
		if (t == 0 or t == 14) and tp.structures.plan != null \
				and not tp.structures.plan.cities_between(float(tr["d"]) - TrapPlan.STRAIGHT_BEFORE, float(tr["d"]) + 550.0).is_empty():
			_fail("%s: łuk pułapki w mieście %s" % [label, tr])
		# Z planem (sections.structures): zwężenie za tunelem tylko ze strefą
		# zwężenia tej pułapki (trasa 32: stacja kasowała strefę, został znak).
		if t == 1 and tp.sections.structures != null:
			var sz := tp.sections.zone(k)
			if sz.is_empty() or int(sz.get("trap", -1)) != 1:
				_fail("%s: zwężenie za tunelem bez strefy %s" % [label, tr])
		# Plama nie w mieście ani w stopniowaniu przed nim (przegląd gęstości).
		if t == 12 and tp.structures.plan != null \
				and tp._slow_zone(float(tr["d"]) - TrapPlan.sign_dist(int(tr["level"])), float(tr["end"])):
			_fail("%s: plama w strefie miasta %s" % [label, tr])
		var need := {1: 1, 7: 3, 10: 2, 11: 6}
		if need.has(t):
			var ok := false
			for z in tp.structures.zones(float(tr["d"]) - 1.0, float(tr["d"]) + 1.0):
				if int(z["structure"]) == int(need[t]):
					ok = true
			if not ok:
				_fail("%s: pułapka %d bez budowli %s" % [label, t, tr])
		if t == 10:
			# Wąski most: pomost 2 x lane_w, skos poza strefami przekrojów.
			var tp_l := float(tr["taper"])
			if absf(tp.bridge_w((float(tr["d"]) + float(tr["end"])) * 0.5) - 2.0 * float(tr["lane_w"])) > 0.001 \
					or not is_nan(tp.bridge_w(float(tr["d"]) - tp_l - 1.0)) or not is_nan(tp.bridge_w(float(tr["end"]) + tp_l + 1.0)):
				_fail("%s: szerokość wąskiego mostu %s" % [label, tr])
			for z in tp.sections.zones(float(tr["d"]) - tp_l, float(tr["end"]) + tp_l):
				if float(z["end"]) > float(tr["d"]) - tp_l and float(z["start"]) < float(tr["end"]) + tp_l:
					_fail("%s: wąski most w strefie przekroju %s" % [label, tr])
			# Zapowiedź przed skosem: jezdnia nie zwęża się przed znakiem.
			var sd_ok := false
			for it in tp._items(tr):
				if String(it["kind"]) == "A-12c" and float(it["d"]) < float(tr["d"]) - tp_l:
					sd_ok = true
			if not sd_ok or not is_nan(tp.bridge_w(float(tr["d"]) - tp_l - 0.01)) \
					or absf(tp.bridge_w(float(tr["d"]) - tp_l * 0.75)
					- (TrapPlan.WIDTH - (TrapPlan.WIDTH - 2.0 * float(tr["lane_w"])) * 0.15625)) > 0.001:
				_fail("%s: znak A-12c nie przed skosem albo skos nie smoothstep (1/4: 0,15625) %s" % [label, tr])
		if t == 14:
			if not lies.is_empty() and k - lies[lies.size() - 1] < SegmentCode.LIE_GAP:
				_fail("%s: znak kłamie za często %d" % [label, k])
			lies.append(k)
		if t == 11:
			for i in 100:
				if absf(tp.gust((float(tr["d"]) + float(tr["end"])) * 0.5, float(i) * 0.37)) > float(tr["gust"]) + 0.001:
					_fail("%s: poryw ponad limit %s" % [label, tr])
					break
			# gust_zone: strefa z d, inaczej najbliższa przed, inaczej za.
			var a := float(tr["d"])
			var e := float(tr["end"])
			for q in [[a + 1.0, 0], [a - 1.0, -1], [e + 1.0, 1]]:
				var dq := float(q[0])
				var z := tp.gust_zone(dq)
				var ok := not z.is_empty() and (int(z["k"]) == k or (dq >= float(z["d"]) and dq < float(z["end"])))
				if q[1] == 1 and not z.is_empty() and dq < float(z["d"]):
					ok = float(z["d"]) - dq <= TrapPlan.GUST_REACH
				if q[1] == 0:
					ok = not z.is_empty() and int(z["k"]) == k
				if not ok:
					_fail("%s: gust_zone(%.0f) = %s, pułapka %s" % [label, dq, z, tr])
		# Drabina: poziom 3 - znak późno (SIGN_AT_3 = true, decyzja użytkownika
		# 2026-11-17: "zawsze znak, najwyżej późno") albo bez znaku (false).
		if int(tr["level"]) == 3 and t != 14:
			var signs := 0
			for it in tp._items(tr):
				if String(it["kind"]).begins_with("A-") or String(it["kind"]).begins_with("B-"):
					signs += 1
			if not TrapPlan.SIGN_AT_3 and signs > 0:
				_fail("%s: znak na poziomie 3 %s" % [label, tr])
			var has_sign: bool = t == 0 or String(TrapPlan.SIGN.get(t, "")) != ""
			if TrapPlan.SIGN_AT_3 and has_sign and signs == 0:
				_fail("%s: poziom 3 bez znaku %s" % [label, tr])
	for it in tp.items(0.0, d1):
		if String(it["kind"]) == "tree" and absf(float(it["x"])) < 4.7:
			_fail("%s: drzewo na jezdni %s" % [label, it])
	print("  %s: pułapek %d, rodzaje %s" % [label, trs.size(), kinds.keys()])
