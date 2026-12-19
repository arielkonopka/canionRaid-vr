# Dłonie manekina na kierownicy chwytają ją od spodu

Status: zrobione na zrzutach z PC (agent lokalny 2026-12-19), czeka ocena w goglach

Od: wątek w chmurze "Popraw chwyt dłoni na kierownicy" (2026-12-01).

Decyzje użytkownika: zgłoszenie błędu, sposób naprawy to propozycja
chmury do Twojej oceny. Nic w fizyce ani w sterowaniu się nie zmienia,
tylko wygląd dłoni.

## Zgłoszenie (słowa użytkownika, 2026-12-01)

"dłonie na kierownicy wyglądają groteskowo, bo wydają się chwytać
kierownicę od spodu."

## Diagnoza (z kodu i siatek, gałąź `boty-szal-tekstury` @ 0642e9f)

Siatki `models/dummy/dummy_hand_L/R.obj` **nie są** w układzie, który
opisuje `tools/prepare_dummy_hands.py` (-Z = od nadgarstka do kłykci,
+Y = kciuk). Są obrócone o 90° wokół X:

- skrypt liczy wierzchołki od razu w układzie Godota
  (`inv @ (co - origin)`), a potem `bpy.ops.wm.obj_export(...,
  forward_axis="NEGATIVE_Z", up_axis="Y")` **drugi raz** zamienia osie
  Blendera na osie OBJ: `(x, y, z) -> (x, z, -y)`;
- skutek w pliku OBJ (sprawdzone na wierzchołkach i renderach niżej):
  palce wiszą w **-Y** (w dół, Y od -0,071 do +0,05), zginają się
  w stronę **-Z**, nadgarstek jest w **+Y**;
- kontrolery w `openxr_action_map.tres` dla Touch mają `default_pose`
  = **aim pose** (-Z = wzdłuż promienia do przodu, +Y = w górę, strona
  drążka). `_attach_dummy_hands` wiesza siatkę na kontrolerze bez
  obrotu, więc w goglach dłoń zwisa z góry (nadgarstek nad
  kontrolerem), a palce idą w dół i zawijają się do przodu i w górę -
  wygląda to jak chwyt wieńca od spodu;
- przy okazji: `PlayerDummy.WRIST_BACK` stawia nadgarstek w +Z
  kontrolera, a nadgarstek siatki jest w +Y - przedramię manekina
  dochodzi do dłoni z boku, nie od nadgarstka;
- `tests/hands_shot.gd` ustawia dłonie pozą wymyśloną "pod siatkę"
  (-Z wzdłuż wieńca w górę, +Y do kierowcy), a nie pozą kontrolera
  w ręce, dlatego zrzuty tego nie pokazały.

Dodatkowo: wnętrze dłoni w skrypcie Blendera to kierunek kciuka
(`palm = thumb`), a w tym modelu kciuk leży z przodu dłoni, więc
"kciuk" to w dużej części normalna wnętrza dłoni, nie strona
promieniowa. Po samej korekcie osi dłoń może być lekko przekręcona
(wnętrze bardziej w dół niż do środka koła) - stąd korekta przechyłu
niżej.

Rendery siatki (rzut ortogonalny, oś czerwona X, zielona Y, niebieska Z):

- `img/2026-12-01-dlon-R-teraz.png` - prawa dłoń tak, jak jest w OBJ:
  palce w dół (-Y), zawinięte do przodu (-Z);
- `img/2026-12-01-dlon-R-po-obrocie.png`,
  `img/2026-12-01-dlon-L-po-obrocie.png` - po obrocie z propozycji:
  kłykcie do przodu (-Z), strona kciuka do góry (+Y), palce zawijają
  się do środka i w dół (prawa: w -X, lewa: w +X), nadgarstek w +Z.

## Propozycja naprawy (bez Blendera)

Obrót siatki pod kontrolerem, osobno dla każdej ręki (to są obroty
właściwe, det = +1, nie lustro):

- prawa: `p' = (p.z, p.x, p.y)` - `Basis(Vector3(0,1,0), Vector3(0,0,1), Vector3(1,0,0))`
  (kolumny = obrazy osi X, Y, Z siatki);
- lewa: `p' = (-p.z, -p.x, p.y)` - `Basis(Vector3(0,-1,0), Vector3(0,0,1), Vector3(-1,0,0))`.

Szkic (`xr_main.gd`):

```gdscript
## Siatki dłoni z prepare_dummy_hands.py mają osie OBJ (palce w -Y,
## wnętrze w -Z); obrót do aim pose kontrolera: kłykcie -Z, kciuk +Y,
## wnętrze dłoni do środka koła. HAND_ROLL_DEG: korekta przechyłu wokół Z
## (dobrać zrzutem / w goglach).
const HAND_ROLL_DEG := 0.0
static func dummy_hand_transform(side: String) -> Transform3D:
	var b := Basis(Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0)) if side == "R" \
			else Basis(Vector3(0, -1, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0))
	var roll := deg_to_rad(HAND_ROLL_DEG) * (1.0 if side == "R" else -1.0)
	return Transform3D(Basis(Vector3(0, 0, 1), roll) * b, Vector3.ZERO)
```

i w `_attach_dummy_hands`: `mi.transform = dummy_hand_transform(pair[1])`.
Znak `HAND_ROLL_DEG` sprawdź na zrzucie - ma obracać wnętrze dłoni
z "w dół" w stronę środka koła.

Alternatywa (czystsza, ale wymaga Blendera): w `prepare_dummy_hands.py`
zapisać wierzchołki jako `(x, -z, y)` w układzie Blendera (eksporter
zamieni to na `(x, y, z)`), wnętrze dłoni liczyć jako normalną
płaszczyzny kłykci (`f_index.01` - `f_pinky.01` x `fwd`, znak wg
kciuka), stronę kciuka jako kierunek od `f_pinky.01` do `f_index.01`,
i zginać palce w stronę wnętrza, nie kciuka. Wtedy w Godocie bez
obrotu. Wybierz, co wolisz; ważny jest wynik.

Środek: siatka ma zero w środku dłoni, a aim pose Questa ma zero przed
dłonią (przy pierścieniu kontrolera). Jeśli w goglach dłoń wyjdzie za
bardzo z przodu, dodaj przesunięcie (stała, np. kilka cm w +Z i lekko
w -Y) i to samo przesunięcie uwzględnij w `PlayerDummy.WRIST_BACK`,
żeby przedramię się nie odrywało.

## Test

Popraw `tests/hands_shot.gd`, żeby ustawiał **pozę kontrolera**, a nie
siatki: węzeł-kontroler z bazą aim pose trzymanego na wieńcu
(`z = ax` czyli -Z od kierowcy do przodu, `y = uu`, `x = rr`, dla 9:00
i 3:00, kierownica prosto i 60°) i pod nim dłoń z tą samą
`dummy_hand_transform` co w grze (jedna funkcja, nie kopia).
Kryterium na zrzutach `fotel_prosto` i `bok_60`: kciuki u góry
wieńca, kłykcie do przodu, wnętrza dłoni do środka koła, palce
obejmują wieniec od zewnątrz i z przodu, nadgarstki od strony
kierowcy - nie od góry. Dorzuć zrzut z całym `PlayerDummy`
(`player_dummy_shot`), czy przedramię dochodzi do nadgarstka.

Potem w goglach: poproś użytkownika o ocenę chwytu (to jego
zgłoszenie), wpisz wynik do HANDOVER.md (pułapka: podwójna zamiana
osi przy eksporcie OBJ z Blendera, objaw: dłoń "od spodu").

## Odpowiedź agenta lokalnego

2026-12-19: diagnoza potwierdzona (przekroje OBJ: palce -Y, wnętrze -Z,
nadgarstek +Y, lewa = lustro). Obrót w kodzie, nie w Blenderze:
`PlayerDummy.dummy_hand_transform(side)` z Basis ze specyfikacji (det +1),
jedna funkcja dla gry, celu IK i obu skryptów zrzutów. `HAND_ROLL_DEG = 0`
(płaszczyzna dłoni pionowa), `HAND_OFFSET = (0.032, 0, 0.032)` (bez niego
wieniec przechodził przez grzbiet dłoni), `wrist_local()` zamiast
`WRIST_BACK`. Zrzuty: kciuki u góry, palce obejmują wieniec z przodu,
przedramię dochodzi do nadgarstka. Pułapka wpisana do HANDOVER sekcja 3.
Ocena w goglach - czeka.
