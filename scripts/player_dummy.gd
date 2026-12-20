class_name PlayerDummy
extends Node3D

## Gracz jako manekin crash-test (użytkownik 2026-11-12: "fajnie by było,
## gdyby gracz był tym manekinem ... a nie tylko dłonie"): tułów i nogi
## w fotelu, głowa ukryta (tam jest kamera), ramiona do kontrolerów
## (TwoBoneIK3D: bark - łokieć - nadgarstek, łokieć w dół i na zewnątrz),
## dłonie z kontrolerów (dummy_hand_L/R - właściwy obrót i chwyt), własne
## dłonie tułowia schowane. Prawa noga: przenosi się między gazem
## a hamulcem i wciska pedał wg spustów.
## Model: tools/prepare_dummy.py -> models/dummy/player_dummy.glb (poza
## siedząca = spoczynkowa, zero w biodrach, przód +Z - obracamy o 180°).

const SCENE := "res://models/dummy/player_dummy.glb"
## Oczy względem bioder (jak StuntCar.DUMMY_EYE, w układzie auta, przód -Z).
const EYE := Vector3(0.0, 0.77, 0.04)
## Siatki dummy_hand_L/R.obj (tools/prepare_dummy_hands.py) NIE są w osiach
## kontrolera: eksport OBJ z Blendera drugi raz zamienił osie (x, y, z) ->
## (x, z, -y), więc w pliku palce wiszą w -Y, wnętrze dłoni (i czubek
## kciuka) jest w -Z, nadgarstek w +Y, strona kciuka w +X (prawa) / -X
## (lewa). Objaw bez obrotu: dłonie "chwytają kierownicę od spodu"
## (użytkownik 2026-12-01). Obrót do aim pose kontrolera trzymanego na
## wieńcu: kłykcie do przodu (-Z), kciuk do góry (+Y), wnętrze dłoni do
## środka koła (prawa -X, lewa +X), nadgarstek do kierowcy (+Z).
## Przechył dłoni wokół osi przedramienia (Z kontrolera): 0 = wnętrze dłoni
## dokładnie do środka koła (przekrój siatki: płaszczyzna dłoni jest
## pionowa, zrzuty hands_shot "studio_*"), dodatni = wnętrze obraca się
## w dół (obie ręce lustrzanie). Do ewentualnej korekty po ocenie w goglach.
const HAND_ROLL_DEG := 0.0
## Przesunięcie siatki w osiach kontrolera (prawa; lewa lustrzanie w X):
## środek "haka" dłoni (wnętrze dłoni ~3 cm na zewnątrz, palce zgięte ~90°
## ~3 cm przed nim - przekrój siatki) w zerze kontrolera, czyli wieniec
## w dłoni, gdy kontroler jest na wieńcu. Bez tego wieniec szedł przez
## grzbiet dłoni, a palce sterczały do środka koła. Do oceny w goglach -
## aim pose Questa ma zero z przodu kontrolera, prawdziwa pięść jest
## trochę dalej z tyłu i niżej.
const HAND_OFFSET := Vector3(0.032, 0.0, 0.032)
## Nadgarstek w siatce (osie pliku OBJ): góra siatki dłoni. Po ponownym
## eksporcie (tools/prepare_dummy_hands.py) zmienia się razem z obrotem.
const MESH_WRIST := Vector3(0.0, 0.045, 0.0)


## Transform siatki dłoni pod kontrolerem; side "L" albo "R". Jedna funkcja
## dla gry (xr_main._attach_dummy_hands), nadgarstka IK i zrzutów.
static func dummy_hand_transform(side: String) -> Transform3D:
	var r := side == "R"
	var b := Basis(Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0)) if r \
			else Basis(Vector3(0, -1, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0))
	var roll := deg_to_rad(HAND_ROLL_DEG) * (1.0 if r else -1.0)
	var off := HAND_OFFSET if r else Vector3(-HAND_OFFSET.x, HAND_OFFSET.y, HAND_OFFSET.z)
	return Transform3D(Basis(Vector3(0, 0, 1), roll) * b, off)


## Nadgarstek dłoni w układzie kontrolera (cel IK ramienia).
static func wrist_local(side: String) -> Vector3:
	return dummy_hand_transform(side) * MESH_WRIST


## Ramię dłuższe, gdy kontroler jest dalej, niż sięga (użytkownik
## 2026-11-13: "dłonie odrywają się od rąk" - dłoń jedzie z kontrolerem,
## a bark manekina siedzi przy fotelu, nie przy prawdziwym barku gracza).
## Powyżej tego mnożnika ręka zostaje krótsza (gracz poza fotelem).
const ARM_STRETCH_MAX := 1.6

var skel: Skeleton3D
var _ik: TwoBoneIK3D
var _targets: Array[Node3D] = []
var _poles: Array[Node3D] = []
var _ctrl: Array[Node3D] = []
var _upper: Array[int] = []           # upper_arm.L, upper_arm.R
var _hand: Array[int] = []            # hand.L, hand.R
var _replay := false                  # dłonie tułowia widoczne (powtórka)
var _arm_len: Array[float] = []       # bark - nadgarstek przy wyproście [m]
var _rig: Array[Dictionary] = []      # arm_rig: stałe z setup, bark/biegun co krok
## wrist_local("L"/"R") policzone raz - stałe, a update() idzie co klatkę.
var _wrist: Array[Vector3] = [wrist_local("L"), wrist_local("R")]
var _thigh_r := -1
var _foot_r := -1
var _thigh_rest: Quaternion
var _foot_rest: Quaternion
var _thigh_l := -1
var _shin_l := -1
var _foot_l := -1
var _thigh_l_rest: Quaternion
var _shin_l_rest: Quaternion
var _foot_l_rest: Quaternion
var _clutch := 0.0
## Lewa noga na sprzęgle (manual): kolano się prostuje (łydka), udo
## opada, żeby kostka nie poszła w górę po łuku, stopa wciska pedał.
## Kąty z pomiaru kości (tests/dummy_clutch_test.gd): kostka ~4 cm do
## przodu na tej samej wysokości, palce ~2 cm w dół. Sam wyprost kolana
## unosił kostkę o 19 cm, samo udo opuszczało ją i cofało.
const CLUTCH_THIGH_DEG := 20.0
## Poza nóg w niskim fotelu (względem pozy z modelu), obie nogi.
const LEG_THIGH_DEG := -25.0
const LEG_SHIN_DEG := 15.0
const LEG_FOOT_DEG := -25.0
## Najniższy dozwolony punkt stóp w układzie auta (podłoga nad spodem
## nadwozia -0,405 m).
const FLOOR_Y := -0.36
const CLUTCH_SHIN_DEG := -40.0
const CLUTCH_FOOT_DEG := 40.0
var _press := 0.0
var _brake_side := 0.0
## Powtórka wypadku: kontrolery z zapisu (w układzie auta), a nie z rąk
## gracza - ten stoi wtedy obok jako obserwator.
var replay_hands: Array[Transform3D] = []
## Jazda: wyświetlane pozy dłoni (pozy kontrolera, w układzie auta) - te
## same, pod którymi xr_main rysuje DummyHand (dłoń na wieńcu przy
## kierownicy w powietrzu, WheelHands). Cel IK z nich, nie z kontrolera,
## i w układzie auta: kontrolery w świecie są z pozy auta z ostatniej
## klatki obrazu (origin w _process, interpolowany), a manekin z kroku
## fizyki - przy 108 km/h ręka mijała dłoń o ~0,2-0,4 m (zgłoszenie
## z gogli 2026-12-19 "ręce się gubią ... czasem zupełnie znikają").
## [] = z węzłów kontrolerów w świecie (testy, tryby bez auta).
var hand_poses: Array[Transform3D] = []


static func available() -> bool:
	return ResourceLoader.exists(SCENE)


## car: auto gracza (siedzi na car.seat), left/right: kontrolery (albo
## dowolne węzły z pozycją dłoni).
func setup(car: StuntCar, left: Node3D, right: Node3D) -> void:
	name = "PlayerDummy"
	car.add_child(self)
	var model: Node3D = load(SCENE).instantiate()
	model.rotation = Vector3(0.0, PI, 0.0)          # przód modelu +Z -> auto -Z
	add_child(model)
	position = car.seat.position - EYE
	skel = model.find_children("*", "Skeleton3D", true, false)[0]
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Głowa (kamera) i własne dłonie (są dłonie kontrolerów) schowane.
	for b in ["head", "hand.L", "hand.R"]:
		var i := skel.find_bone(b)
		if i >= 0:
			skel.set_bone_pose_scale(i, Vector3.ONE * 0.001)
	_ctrl = [left, right]
	_ik = TwoBoneIK3D.new()
	skel.add_child(_ik)
	_ik.setting_count = 2
	for k in range(2):
		var s := "L" if k == 0 else "R"
		var t := Node3D.new()
		t.name = "IKTarget" + s
		add_child(t)
		_targets.append(t)
		var p := Node3D.new()
		p.name = "IKPole" + s
		add_child(p)
		_poles.append(p)
		_ik.set_root_bone_name(k, "upper_arm." + s)
		_ik.set_middle_bone_name(k, "forearm." + s)
		_ik.set_end_bone_name(k, "hand." + s)
		_ik.set_target_node(k, _ik.get_path_to(t))
		_ik.set_pole_node(k, _ik.get_path_to(p))
	# Nogi w niskim fotelu: biodra są ~9 cm nad spodem nadwozia, a poza
	# z modelu (zwykły fotel) wbijała stopy ~20 cm pod podłogę - widać
	# z zewnątrz (powtórka wypadku, dachowanie). Kolana wyżej, łydki
	# bardziej poziomo (kąty z pomiaru kości: tests/dummy_clutch_test.gd).
	for s in ["L", "R"]:
		for pair in [["thigh." + s, LEG_THIGH_DEG], ["shin." + s, LEG_SHIN_DEG], ["foot." + s, LEG_FOOT_DEG]]:
			var bi := skel.find_bone(pair[0])
			if bi >= 0:
				skel.set_bone_pose_rotation(bi, skel.get_bone_pose_rotation(bi) * Quaternion(Vector3.RIGHT, deg_to_rad(pair[1])))
	for s in ["L", "R"]:
		var ua := skel.find_bone("upper_arm." + s)
		_upper.append(ua)
		_hand.append(skel.find_bone("hand." + s))
		var fa := skel.find_bone("forearm." + s)
		var hd := skel.find_bone("hand." + s)
		_arm_len.append(skel.get_bone_rest(fa).origin.length() + skel.get_bone_rest(hd).origin.length() if fa >= 0 and hd >= 0 else 0.6)
		_rig.append({} if ua < 0 or fa < 0 or hd < 0 else {
				"shoulder": Vector3.ZERO, "pole": Vector3.ZERO,
				"upper": skel.get_bone_rest(fa).origin.length(),
				"fore": skel.get_bone_rest(hd).origin.length(),
				"stretch_max": ARM_STRETCH_MAX, "_ua": ua, "_par": skel.get_bone_parent(ua)})
	_thigh_r = skel.find_bone("thigh.R")
	_foot_r = skel.find_bone("foot.R")
	_thigh_l = skel.find_bone("thigh.L")
	_shin_l = skel.find_bone("shin.L")
	_foot_l = skel.find_bone("foot.L")
	if _thigh_l >= 0:
		_thigh_l_rest = skel.get_bone_pose_rotation(_thigh_l)
	if _shin_l >= 0:
		_shin_l_rest = skel.get_bone_pose_rotation(_shin_l)
	if _foot_l >= 0:
		_foot_l_rest = skel.get_bone_pose_rotation(_foot_l)
	if _thigh_r >= 0:
		_thigh_rest = skel.get_bone_pose_rotation(_thigh_r)
	if _foot_r >= 0:
		_foot_rest = skel.get_bone_pose_rotation(_foot_r)


## Powtórka wypadku: widać głowę i dłonie tułowia (kamera jest poza autem,
## dłonie kontrolerów są wtedy przy obserwatorze). Pozy kontrolerów w układzie
## auta: replay_hands (dwie) albo [] = z rąk gracza.
func set_replay(on: bool) -> void:
	if skel == null:
		return
	_replay = on
	for b in ["head", "hand.L", "hand.R"]:
		var i := skel.find_bone(b)
		if i >= 0:
			skel.set_bone_pose_scale(i, Vector3.ONE * (1.0 if on else 0.001))
	if not on:
		replay_hands.clear()


## Biegun IK ramienia k w układzie manekina (łokieć w dół i na zewnątrz,
## pod barkiem).
static func pole_local(k: int) -> Vector3:
	return Vector3((-1.0 if k == 0 else 1.0) * 0.6, 0.0, 0.2)


## Dane ramienia k w układzie rodzica (gra: auto) dla WheelHands (oś dłoni
## wzdłuż przedramienia): bark, biegun, długości kości ramienia
## i przedramienia przy skali 1. {} bez szkieletu.
func arm_rig(k: int) -> Dictionary:
	if skel == null or k >= _rig.size() or _rig[k].is_empty():
		return {}
	# Ten sam słownik co krok (Quest: bez alokacji i find_bone na krok).
	var rig := _rig[k]
	var ua: int = rig["_ua"]
	var par := get_parent() as Node3D
	var inv := par.global_transform.affine_inverse() if par else Transform3D()
	rig["shoulder"] = inv * (skel.global_transform * skel.get_bone_global_pose(rig["_par"]) * skel.get_bone_rest(ua).origin)
	rig["pole"] = transform * pole_local(k)
	return rig


## Łokieć dwóch kości jak w update (TwoBoneIK3D z biegunem, wydłużenie
## ramienia do ARM_STRETCH_MAX): bark s, nadgarstek w, biegun p, długości
## kości a (ramię), b (przedramię). Za daleko - łańcuch prosty, łokieć na
## linii bark - nadgarstek.
static func elbow_at(s: Vector3, w: Vector3, p: Vector3, a: float, b: float,
		stretch_max := ARM_STRETCH_MAX) -> Vector3:
	var sw := w - s
	var d := sw.length()
	if d < 1e-5:
		return s
	var dir := sw / d
	var st := clampf(d / maxf(a + b, 0.1), 1.0, stretch_max)
	var a2 := a * st
	var b2 := b * st
	if d >= a2 + b2 - 1e-6:
		return s + dir * a2
	var ca := clampf((a2 * a2 + d * d - b2 * b2) / (2.0 * a2 * d), -1.0, 1.0)
	var n := (p - s) - dir * (p - s).dot(dir)
	if n.length_squared() < 1e-10:
		n = dir.cross(Vector3.RIGHT)
	return s + dir * (a2 * ca) + n.normalized() * (a2 * sqrt(1.0 - ca * ca))


## Długość ramienia (bark - nadgarstek, wyprost) [m]; k: 0 lewe, 1 prawe.
func arm_length(k: int) -> float:
	return _arm_len[k] if k < _arm_len.size() else 0.0


## clutch: wciśnięcie sprzęgła 0..1 (StuntCar.clutch_pedal, manual).
func update(throttle: float, brake: float, delta: float, clutch := 0.0) -> void:
	if skel == null:
		return
	var car := get_parent() as StuntCar
	if car:
		position = car.seat.position - EYE      # model auta mógł zmienić fotel
	for k in range(2):
		var cxf: Transform3D
		if replay_hands.size() == 2 and car:
			cxf = car.global_transform * replay_hands[k]
		elif hand_poses.size() == 2 and car:
			cxf = car.global_transform * hand_poses[k]
		elif _ctrl[k] != null:
			cxf = _ctrl[k].global_transform
		else:
			continue
		# Cel IK: nadgarstek siatki dłoni kontrolera (za kłykciami, od kierowcy).
		var wrist := cxf * _wrist[k]
		_targets[k].global_position = wrist
		# Za daleko - ramię wydłużone wzdłuż kości (Y), łańcuch wtedy prosty.
		var ua := _upper[k]
		if ua >= 0:
			var shoulder := skel.global_transform * skel.get_bone_global_pose(skel.get_bone_parent(ua)) * skel.get_bone_rest(ua).origin
			var stretch := clampf(shoulder.distance_to(wrist) / maxf(_arm_len[k], 0.1), 1.0, ARM_STRETCH_MAX)
			skel.set_bone_pose_scale(ua, Vector3(1.0, stretch, 1.0))
			# Skala ramienia dziedziczy się w dół łańcucha - dłoń z odwrotną,
			# żeby nie rosła razem z ręką (widać w powtórce; przegląd PR #87).
			if _hand[k] >= 0:
				var hs := 1.0 if _replay else 0.001
				skel.set_bone_pose_scale(_hand[k], Vector3(hs, hs / stretch, hs))
		# Łokieć w dół i na zewnątrz (strona ręki) - biegun pod barkiem.
		_poles[k].global_position = global_transform * pole_local(k)
	# Prawa stopa: na hamulec (do środka), gdy hamulec mocniejszy niż gaz;
	# pedał wciśnięty wg spustu. Wygładzone - noga nie skacze.
	var to_brake := 1.0 if brake > throttle + 0.05 else 0.0
	_brake_side = move_toward(_brake_side, to_brake, 6.0 * delta)
	_press = move_toward(_press, maxf(throttle, brake), 8.0 * delta)
	if _thigh_r >= 0:
		skel.set_bone_pose_rotation(_thigh_r, _thigh_rest * Quaternion(Vector3.UP, deg_to_rad(9.0) * _brake_side))
	if _foot_r >= 0:
		# Dodatni kąt = palce w dół (pomiar kości w dummy_clutch_test; -22°
		# unosiło palce o 3,5 cm przy wciśniętym gazie).
		skel.set_bone_pose_rotation(_foot_r, _foot_rest * Quaternion(Vector3.RIGHT, deg_to_rad(22.0) * _press))
	# Lewa stopa: sprzęgło szybko w dół (zmiana biegu trwa ~0,2 s), wolniej
	# w górę - jak noga kierowcy.
	var rate := 14.0 if clutch > _clutch else 6.0
	_clutch = move_toward(_clutch, clampf(clutch, 0.0, 1.0), rate * delta)
	if _thigh_l >= 0:
		skel.set_bone_pose_rotation(_thigh_l, _thigh_l_rest * Quaternion(Vector3.RIGHT, deg_to_rad(CLUTCH_THIGH_DEG) * _clutch))
	if _shin_l >= 0:
		skel.set_bone_pose_rotation(_shin_l, _shin_l_rest * Quaternion(Vector3.RIGHT, deg_to_rad(CLUTCH_SHIN_DEG) * _clutch))
	if _foot_l >= 0:
		skel.set_bone_pose_rotation(_foot_l, _foot_l_rest * Quaternion(Vector3.RIGHT, deg_to_rad(CLUTCH_FOOT_DEG) * _clutch))
