class_name WheelHands
extends RefCounted

## Gdzie RYSOWAĆ dłonie manekina gracza przy kierownicy w powietrzu
## (zgłoszenie z gogli 2026-12-19: "dłonie nigdy nie łapią kierownicy,
## chociaż kierownica podąża za ruchem rąk"). Czysto wizualne - sterowanie
## liczy AirWheel z prawdziwych kontrolerów.
## Ręka z gripem: dłoń na wieńcu w punkcie, nad którym kontroler był
## w chwili złapania (rzut na płaszczyznę wieńca), przyklejona do wieńca -
## obraca się z nim. Przyklejenie, a nie bieżący rzut kontrolera: wieniec
## obraca się o kąt LINII między rękami, a kąt każdej ręki wokół środka
## zmienia się inaczej, gdy ręce nie leżą symetrycznie względem środka -
## dłonie z bieżącego rzutu ślizgałyby się po wieńcu. Przy jednej ręce
## to to samo (AirWheel liczy wtedy kąt ręki wokół środka).
## Puszczona dłoń wraca na kontroler. Przejścia płynne (BLEND_TIME).
## Wszystkie pozy w jednym układzie (gra: układ auta), pozy kontrolera
## (aim pose) - siatkę dłoni dokłada PlayerDummy.dummy_hand_transform.
## Bez zależności od sceny; test: tests/wheel_hands_test.gd.

## Czas przejścia kontroler <-> wieniec [s].
const BLEND_TIME := 0.1

## Wyświetlana poza kontrolera dla dłoni (0 lewa, 1 prawa).
var pose: Array[Transform3D] = [Transform3D(), Transform3D()]
## Dłoń trzyma wieniec (przyklejona, także w trakcie przejścia).
var held: Array[bool] = [false, false]
var _phi := PackedFloat64Array([NAN, NAN])     # kąt na wieńcu (układ wieńca) [rad]
var _from: Array[Transform3D] = [Transform3D(), Transform3D()]
var _s := PackedFloat32Array([1.0, 1.0])       # postęp przejścia 0..1
var _rim: Array[Transform3D] = [Transform3D(), Transform3D()]
var _started := false
## Promień osi rurki zależny od kąta (StuntCar.steering_rim_radii; pusta
## = wieniec okrągły, promień z argumentu step). Concept ma wieniec
## w kształcie litery D.
var radii := PackedFloat32Array()
## Oś dłoni wzdłuż przedramienia (zgłoszenia z gogli 2026-12-20: przy
## chwycie "z boku" dłoń "wykręcona / bokiem", przy stałym obrocie o 70°
## wokół rurki "jeszcze dziwniej ... wyrównać z przedramieniem"). Pięść
## obejmuje rurkę (oś Y pozy = styczna wieńca, zero pozy na osi rurki),
## a obrót dłoni wokół stycznej liczy się co krok tak, żeby oś dłoni
## (środek chwytu -> nadgarstek siatki, wrist) szła wzdłuż przedramienia
## manekina (łokieć -> nadgarstek; łokieć z PlayerDummy.elbow_at dla
## nadgarstka tej dłoni - kilka iteracji). Ramiona w układzie póz:
## arms[k] = PlayerDummy.arm_rig(k) (bark, biegun, długości kości).
## Puste = bez manekina: oś dłoni wzdłuż kolumny do kierowcy.
var arms: Array = []
## Nadgarstek siatki w układzie pozy (cel IK ramienia).
var wrist: Array[Vector3] = [PlayerDummy.wrist_local("L"), PlayerDummy.wrist_local("R")]
## Dopuszczalne odchylenie osi pięści od stycznej wieńca w stronę
## przedramienia [stopnie] (wieniec biegnie lekko ukośnie przez pięść,
## jak przy prawdziwym chwycie; więcej wyjmowałoby rurkę z pięści).
const MAX_TILT_DEG := 30.0
var max_tilt_deg := MAX_TILT_DEG
## Iteracje obrót -> nadgarstek -> łokieć (najwyżej; koniec, gdy kąt
## zmienia się o < 0,05°). Zwykle 2-3, przy złapaniu do ~6.
const ALIGN_ITERS := 8
## Stała czasu wygładzenia kąta dłoni [s] (łokieć zależy od celu IK, który
## zależy od kąta - bez filtra drobne drgania kontrolera mogłyby dawać
## drgania dłoni).
const ALIGN_TAU := 0.05
## Przedramię prawie wzdłuż stycznej (rzut na płaszczyznę obrotu krótszy
## niż ALIGN_PROJ_MIN długości): kąt obrotu źle określony, po przejściu
## przez to położenie przeskakuje nawet o 180°. Wtedy wygładzenie słabnie
## proporcjonalnie (dłoń stoi), a zmiana kąta jest ograniczona do
## ALIGN_MAX_RATE (przeskok staje się obrotem w ~0,3 s zamiast 30°
## na klatkę). Przy obecnym manekinie (bark >= 0,44 m za wieńcem) nie
## występuje (najwyżej ~2°/klatkę); zabezpieczenie na przyszłe zmiany
## barku lub fotela (próba: bark <= 0,2 m za wieńcem dawał ~35°/klatkę).
const ALIGN_PROJ_MIN := 0.35
const ALIGN_MAX_RATE := deg_to_rad(540.0)   # [rad/s], 6°/klatkę przy 90 Hz
## Tylko do porównań (hands_shot -- KATALOG KĄT): stały obrót wokół rurki
## od chwytu "z boku" w stronę kierowcy [stopnie] zamiast wyrównania
## z przedramieniem. NAN = wyrównanie (gra).
var twist_deg := NAN
var _tw := PackedFloat64Array([NAN, NAN])      # obrót wokół stycznej [rad]
var _tl := PackedFloat64Array([0.0, 0.0])      # odchylenie od stycznej [rad]


## ctrl: pozy kontrolerów [lewa, prawa]; grip: trzyma (ten sam próg co
## AirWheel); center/right/up: wieniec jak w AirWheel.update (bez obrotu
## kierownicy); wheel_deg: obrót kierownicy (dodatni = zgodnie z zegarem
## z widoku kierowcy, NAN = 0); radius: promień osi rurki wieńca;
## min_radius: bliżej środka kąt nieczytelny (AirWheel.min_radius).
## frame_ok = false: brak wieńca - dłonie na kontrolerach.
func step(ctrl: Array[Transform3D], grip_l: bool, grip_r: bool, center: Vector3,
		right: Vector3, up: Vector3, wheel_deg: float, radius: float,
		min_radius: float, delta: float, frame_ok := true) -> void:
	var ax := right.cross(up).normalized()
	var r := (right - ax * right.dot(ax)).normalized()
	var u := ax.cross(r)
	var w := 0.0 if is_nan(wheel_deg) else deg_to_rad(wheel_deg)
	if not _started:
		_started = true
		pose[0] = ctrl[0]
		pose[1] = ctrl[1]
	for k in range(2):
		var g := (grip_l if k == 0 else grip_r) and frame_ok
		if g and is_nan(_phi[k]):
			# Złapanie: kąt z rzutu kontrolera. Za blisko środka - czekamy,
			# dłoń zostaje na kontrolerze.
			var p := ctrl[k].origin - center
			p -= ax * p.dot(ax)
			if p.length() >= min_radius:
				# Kąt w płaszczyźnie rośnie przeciwnie do zegara (widok
				# kierowcy), obrót kierownicy w prawo go zmniejsza.
				_phi[k] = atan2(p.dot(u), p.dot(r)) + w
		elif not g:
			_phi[k] = NAN
		var h := not is_nan(_phi[k])
		if h != held[k]:
			held[k] = h
			_from[k] = pose[k]          # przejście od tego, co widać teraz
			_s[k] = 0.0
		if h:
			var a: float = _phi[k] - w
			var e := r * cos(a) + u * sin(a)
			var y := ax.cross(e)
			# Jak hands_shot na 3:00 / 9:00: prawa X = e, lewa X = -e;
			# Z kontrolera = oś kolumny (nadgarstek do kierowcy).
			var rad := radius if radii.is_empty() else radius_at(_phi[k])
			var b := Basis(e, y, ax) if k == 1 else Basis(-e, -y, ax)
			var gp := center + e * rad
			if not is_nan(twist_deg):
				b = Basis(y, deg_to_rad(twist_deg) * (-1.0 if k == 1 else 1.0)) * b
			else:
				b = _aligned(k, b, gp, ax, delta)
			_rim[k] = Transform3D(b, gp)
		else:
			_tw[k] = NAN
		_s[k] = minf(_s[k] + delta / BLEND_TIME, 1.0)
		pose[k] = pose_for(k, ctrl[k])


## Baza dłoni k na wieńcu: b0 - chwyt "z boku" (Y = styczna), g - punkt
## na osi rurki, ax - oś kolumny do kierowcy. Obrót wokół stycznej (theta)
## i odchylenie osi pięści w stronę przedramienia (beta, do max_tilt_deg)
## takie, że nadgarstek leży na linii łokieć - środek chwytu.
func _aligned(k: int, b0: Basis, g: Vector3, ax: Vector3, delta: float) -> Basis:
	var t := b0.y.normalized()
	var v0 := b0 * wrist[k]
	v0 -= t * v0.dot(t)                       # nadgarstek siatki leży w płaszczyźnie
	var arm: Dictionary = arms[k] if k < arms.size() else {}
	var mt := deg_to_rad(max_tilt_deg)
	var th := 0.0
	var be := 0.0
	var wq := 1.0                             # pewność kąta 0..1
	if arm.is_empty():
		th = _angle_about(t, v0, ax)
	else:
		var sh: Vector3 = arm["shoulder"]
		var pl: Vector3 = arm["pole"]
		var la: float = arm["upper"]
		var lb: float = arm["fore"]
		var sm: float = arm["stretch_max"]
		var th0 := _angle_about(t, v0, ax)
		th = _tw[k] if not is_nan(_tw[k]) else th0
		be = _tl[k] if not is_nan(_tw[k]) else 0.0
		for i in range(ALIGN_ITERS):
			var bb := _tilt_basis(t, v0, th, be) * b0
			var el := PlayerDummy.elbow_at(sh, g + bb * wrist[k], pl, la, lb, sm)
			var d := el - g
			if d.length_squared() < 1e-8:
				wq = 0.0
				break
			var dn := d.normalized()
			wq = clampf((dn - t * dn.dot(t)).length() / ALIGN_PROJ_MIN, 0.0, 1.0)
			var th2 := _angle_about(t, v0, d)
			var be2 := clampf(asin(clampf(dn.dot(t), -1.0, 1.0)), -mt, mt)
			var done := absf(wrapf(th2 - th, -PI, PI)) + absf(be2 - be) < deg_to_rad(0.05)
			th = th2
			be = be2
			if done:
				break
		if is_nan(_tw[k]):
			th = lerp_angle(th0, th, wq)      # złapanie przy złym kącie: jak bez manekina
	if is_nan(_tw[k]):
		_tw[k] = th
		_tl[k] = be
	else:
		var a := (1.0 - exp(-delta / ALIGN_TAU)) * wq
		var lim := ALIGN_MAX_RATE * delta
		_tw[k] += clampf(wrapf(th - _tw[k], -PI, PI) * a, -lim, lim)
		_tl[k] += clampf((be - _tl[k]) * a, -lim, lim)
	return _tilt_basis(t, v0, _tw[k], _tl[k]) * b0


## Obrót o th wokół stycznej t, potem odchylenie o be: oś dłoni
## (kierunek v0 po obrocie) w stronę t, wokół osi prostopadłej do obu.
static func _tilt_basis(t: Vector3, v0: Vector3, th: float, be: float) -> Basis:
	var rb := Basis(t, th)
	if be == 0.0:
		return rb
	var h := (rb * v0).normalized()
	return Basis(h.cross(t).normalized(), be) * rb


## Kąt obrotu wokół t od v0 do rzutu d na płaszczyznę prostopadłą do t.
static func _angle_about(t: Vector3, v0: Vector3, d: Vector3) -> float:
	var dp := d - t * d.dot(t)
	return atan2(t.dot(v0.cross(dp)), v0.dot(dp))


## Promień z tablicy radii dla kąta phi w układzie wieńca bez obrotu
## (wycinek k: od -PI + k*TAU/N), liniowo między środkami wycinków.
func radius_at(phi: float) -> float:
	var n := radii.size()
	var x := wrapf(phi + PI, 0.0, TAU) / TAU * n - 0.5
	var i0 := floori(x)
	var t := x - i0
	return lerpf(radii[posmod(i0, n)], radii[posmod(i0 + 1, n)], t)


## Wyświetlana poza dłoni k dla bieżącej pozy kontrolera (rysowanie
## w _process - kontroler bywa świeższy niż ostatni krok fizyki).
func pose_for(k: int, ctrl: Transform3D) -> Transform3D:
	var target := _rim[k] if held[k] else ctrl
	if _s[k] >= 1.0:
		return target
	return _from[k].interpolate_with(target, smoothstep(0.0, 1.0, _s[k]))


## Dłoń k jest dokładnie na kontrolerze (bez przejścia).
func on_controller(k: int) -> bool:
	return not held[k] and _s[k] >= 1.0


## Puszczenie wszystkiego bez przejścia - woła to xr_main._respawn
## (także po dźwigu). Zmiana modelu auta i koniec powtórki resetu nie
## potrzebują: wieniec (środek, promień) liczy się co krok w układzie auta,
## a powtórka kończy się odrodzeniem. Ręka nadal z gripem złapie wieniec
## od nowa w następnym kroku (dłoń przeskakuje na kontroler bez przejścia -
## przy teleporcie auta to nie razi).
func reset() -> void:
	_phi[0] = NAN
	_phi[1] = NAN
	held[0] = false
	held[1] = false
	_s[0] = 1.0
	_s[1] = 1.0
	_tw[0] = NAN
	_tw[1] = NAN
	_started = false
