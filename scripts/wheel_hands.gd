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
## Obrót dłoni wokół rurki wieńca od chwytu "z boku" (wnętrze dłoni do
## środka koła, kłykcie do przodu) w stronę kierowcy [stopnie].
## Zgłoszenie z gogli 2026-12-20 "nadal trochę dziwnie trzyma kierownicę"
## -> "wykręcona / bokiem": przy 0 z fotela widać dłoń z boku. Przy 70
## kierowca widzi grzbiet dłoni, palce obejmują wieniec od zewnątrz
## i z przodu (porównanie 0/45/70/90: tests/hands_shot.gd -- KATALOG KĄT).
const GRIP_TWIST_DEG := 70.0
var twist_deg := GRIP_TWIST_DEG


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
			if twist_deg != 0.0:
				b = Basis(y, deg_to_rad(twist_deg) * (-1.0 if k == 1 else 1.0)) * b
			_rim[k] = Transform3D(b, center + e * rad)
		_s[k] = minf(_s[k] + delta / BLEND_TIME, 1.0)
		pose[k] = pose_for(k, ctrl[k])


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
	_started = false
