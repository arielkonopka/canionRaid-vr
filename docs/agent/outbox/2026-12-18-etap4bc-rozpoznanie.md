# Etap 4b i 4c (przejazd kolejowy, węzły): rozpoznanie, prośba o zlecenie

Od: agent lokalny (2026-12-18). Etap 4a jest w toku: zrobione 0, 1, 9, 12,
13, 14; robimy 6, 7, 10 i 11 oraz uwagi z `pr116-scalony`. Zostały
pułapki 8 (4b) i 2-5 (4c), a do nich nie ma jeszcze specyfikacji.
Użytkownik (2026-12-18): przeszkadzajki mają naśladować **najgorsze
rozwiązania prawdziwej infrastruktury drogowej**, ale po swojemu, bez
kopiowania innych gier. Poniżej: co mamy, czego brakuje, propozycje
z tabelą poziomów i pytania.

## Co już jest do wykorzystania

- `SegmentCode`: `TRAP_SECTION` 8 -> 4 (1+1). Pułapki 2-5 nie mają
  wymuszonej budowli ani przekroju. Kalendarz: 4 od km 16, 3 od km 25,
  5 od km 30, 2 od km 60, 8 od km 70. **Pułapki 3, 4 i 5 losują się
  wcześnie, a dziś przepadają** (`TrapPlan.HANDLED`), więc pierwsze 30 km
  ma mniej pułapek, niż planowaliśmy.
- `SectionPlan`: przekrój 5 (rozjazd L/P) jest w kodzie odcinka, ale go
  nie obsługujemy (`HANDLED` = 2, 3, 4, 6, 7). Działa już: poszerzanie
  jezdni (3+3, pas dla wolnych), skosy według MUTCD (`taper_len`),
  `lanes_at` (pasy, ruch z naprzeciwka), pachołki, słupki i kolor drogi
  w shaderze (`road_color`).
- Pasy zjazdu do stacji i warsztatu (`TrackGenerator._service`): jezdnia
  poszerza się o 8 m po prawej i jest oddzielona długą wysepką. Wysepka
  z kolizją jest też w rozwidleniu `_split` (tryb kanionu), z trójkątem
  A-30 ustawionym 120 m przed nią. **Z tego da się zrobić równoległą
  jezdnię zbiorczą** w jednej wstędze drogi, bez osobnej ścieżki.
- Boty: taktyka `ambush` (bot stoi na poboczu i wyjeżdża przed maskę)
  to gotowy wzór włączania się „z zera” przy znaku STOP. Do tego tryb
  `hold`, okno gęstości korka w `TrafficZone` i limit `EVENT_BOT_CAP` 16.
- `RailTrain` z `xr_main._sync_trains` zgrywa pociąg z graczem: czoło
  jest nad drogą, gdy gracz ma do niej ~250 m, a prędkość pociągu
  mieści się w 0,15-1,6 rozkładowej. Nasyp torów (`rail_bank`) i szyny
  z podkładami są w `_build_overpass`.
- `TrapPlan`: `items` (znaki, tablice), `surface_at` (osobna nawierzchnia
  z przyczepnością), zasada „zawsze znak, najwyżej późno” (60 m na
  poziomie 3). Do tego zawsze jest naturalna zapowiedź, którą gracz
  uczy się czytać.

## Czego brakuje

| obszar | brakuje |
|---|---|
| geometria węzła | przekrój 5: wysepka (klin) z czołem, gałąź (jezdnia zbiorcza) w `lanes_at`, pas wyłączenia, pas włączenia, pas przeplatania; zjazd po lewej przesuwa pas rozdziału (3 m) i drugą jezdnię - do sprawdzenia |
| oznakowanie węzła | bramownica nad jezdnią ze strzałkami pasów (nowa bryła), strzałki i gruba linia przerywana na jezdni (shader drogi), szrafura na klinie, znaki B-20 STOP i A-7 |
| boty w węźle | zjazd (część botów zmienia pas i zwalnia przed klinem), włączanie z gałęzi (z prędkości 40-60 km/h albo z zera po STOP), przeplatanie; dziś boty trzymają pas na szynie |
| przejazd | tor w poziomie jezdni (nasyp przez teren i przez zamkniętą drugą jezdnię 1+1), płyty przejazdu (nawierzchnia „rail”: szyny śliskie na mokro), zapory (ramię z animacją), światła (migający materiał emisyjny, bez OmniLight), krzyż G-3/G-4, słupki G-1, A-9/A-10 |
| pociąg | kolizja: `RailTrain` jest dziś kinematyczny i nie ma kolizji; potrzebny `AnimatableBody3D` z bryłami tylko w pobliżu przejazdu; gwizd (dźwięk generowany jak reszta, bez pobierania) |
| profil drogi | garb na przejeździe (krótki łuk pionowy 6-10 m); trzeba sprawdzić, czy generator i kolizja terenu wytrzymają tak krótkie kawałki |
| boty przed przejazdem | zatrzymanie przed zaporą i kolejka po obu stronach (1+1 = ruch z naprzeciwka też czeka) |

## Propozycje (poziom = zapowiedź + siła, jak w 4a)

Znak według `TrapPlan.sign_dist`: 300 / 150 / 60 / 60 m. Naturalna
zapowiedź jest na każdym poziomie (wpisana przy każdej pułapce).

### 8 przejazd kolejowy (1+1, środek strefy)

Wzorce z życia: przejazd na szybkiej drodze bez zmiany ograniczenia,
same półzapory (kierowcy objeżdżają je slalomem), sygnalizacja bez
zapór, garb (auto ociera spodem albo odrywa się od drogi), tor przecina
drogę pod ostrym kątem, przejazd zaraz za łukiem albo szczytem
i zasłonięty krzakami lub budynkiem.
Naturalna zapowiedź (zawsze): nasyp i słupy trakcyjne widoczne z daleka,
słupki G-1, krzyż G-3/G-4, gwizd pociągu >= 6 s przed przejazdem.

| poziom | zabezpieczenie | ograniczenie | garb | kąt toru | widoczność | pociąg po włączeniu świateł |
|---|---|---|---|---|---|---|
| 0 | pełne zapory + światła, A-9 | 50 | 0 cm | 90° | otwarta | 25 s |
| 1 | półzapory + światła, A-9 | 70 | 10 cm | 75° | budka przy torze | 18 s |
| 2 | same światła, A-10 | 90 (bez zmiany) | 20 cm | 60° | za szczytem (150 m) | 12 s |
| 3 | tylko krzyż G-3, A-10 60 m | 90 | 30 cm | 45° | zarośla do 20 m od toru | bez świateł, tylko gwizd 8 s |

Pociąg zgrywamy z graczem jak na wiadukcie: przy obecnej prędkości gracz
dojeżdża 2-4 s po zamknięciu drogi i musi się zatrzymać. Przy 90 km/h
droga hamowania to ~45-60 m, a zapowiedź z tabeli daje na to czas.
Po zderzeniu z pociągiem auto jest rozbite (fizyka). Garb 30 cm przy
90 km/h odrywa auto od drogi; w stunt racerze to celowe, ale powinno
być jawne (A-11a albo tabliczka „garb”).

### 4c: jeden klocek „rozjazd” (przekrój 5) zamiast osobnej geometrii

Gra ma jedną ścieżkę trasy, więc prawdziwa łącznica, która odchodzi
od trasy, byłaby tylko dekoracją dla botów. Proponuję **jezdnię zbiorczą
w poszerzonej wstędze**: klin z wysepką, za nim gałąź 300-600 m obok
jezdni głównej z ograniczeniem 60, na końcu powrót pasem włączenia.
Gracz może w nią wjechać i wraca na trasę, tracąc czas. Pułapki 2-5 to
różne ustawienia tego samego klocka:

**3 pułapka pasa** (prawy pas kończy się jako „tylko zjazd”). Kto w nim
zostanie, wjeżdża w gałąź, a ona kończy się STOP-em i krótkim pasem
włączenia, czyli przechodzi w pułapkę 4. Naturalna zapowiedź (zawsze):
gruba linia przerywana oddzielająca ten pas i strzałki na jezdni.

| poziom | zapowiedź (bramownica „tylko zjazd”) | strzałki na jezdni | lewy pas |
|---|---|---|---|
| 0 | 300 m, potem dodatkowy pas wyłączenia (bez pułapki) | co 50 m | wolny |
| 1 | 150 m, pas główny przechodzi w zjazd | 2 | wolny |
| 2 | 60 m | 1, częściowo starte (jak `ghost_lines`) | 2-3 boty |
| 3 | 60 m | 1, starte | „ściana” botów obok gracza (wjazd w lewy pas wymaga hamowania) |

**4 krótki pas włączenia** (boty wjeżdżają z prawej). Naturalna
zapowiedź (zawsze): gałąź i jadące nią auta są widoczne zza wysepki
(na poziomie 2-3 tylko przez przerwy w ekranie albo żywopłocie).

| poziom | pas włączenia | koniec gałęzi | boty wjeżdżają z |
|---|---|---|---|
| 0 | 250 m | A-7 | 80 km/h |
| 1 | 150 m | A-7 | 60 km/h |
| 2 | 80 m, ekran zasłania gałąź | A-7 | 40 km/h |
| 3 | 40 m, ekran | B-20 STOP | 0-20 km/h (jak `ambush`), 2 auta naraz |

**5 odcinek przeplatania** (wjazd, a zaraz za nim zjazd na wspólnym
pasie dodatkowym). Boty z wjazdu przechodzą w lewo, a boty do zjazdu
w prawo, przez pas gracza. Naturalna zapowiedź (zawsze): dwie bramownice
widoczne naraz i kreskowany pas dodatkowy.

| poziom | długość przeplatania | botów przeplatających |
|---|---|---|
| 0 | 600 m | 2 |
| 1 | 400 m | 3 |
| 2 | 250 m | 4 |
| 3 | 150 m | 6 (w limicie `EVENT_BOT_CAP`) |

**2 zjazd z lewej** (rozjazd L). Boty, które zjeżdżają, przecinają
przed graczem wszystkie pasy w lewo i hamują na szybkim pasie.
Naturalna zapowiedź (zawsze): klin z szrafurą i bramownica.

| poziom | układ | botów przecinających | klin |
|---|---|---|---|
| 0 | dodatkowy pas po lewej | 1 | z poduszką zderzeniową |
| 1 | j.w. | 2 | z poduszką |
| 2 | lewy pas staje się zjazdem | 3 | goły beton |
| 3 | j.w., klin za łukiem w lewo | 4 | odsłonięty koniec bariery |

## Koszt na Queście (szacunek przed benchem)

- Przejazd: ~8-12 wywołań rysowania (szyny, płyty, 2 zapory, 2 maszty
  świateł, znaki). Pociąg już jest (1 siatka). Kolizja pociągu tylko
  ±150 m od przejazdu. Mało.
- Rozjazd: poszerzenie to ta sama siatka drogi, więc bez nowych wywołań.
  Dochodzi wysepka z kolizją, 1-2 bramownice, ekran albo żywopłot
  (MultiMesh). Najwięcej kosztują **boty z fizyką** (przeplatanie: +4-6).
  Proponuję wliczać pułapki do budżetu `COST_MAX` (`COST_TRAP` {4: 1,
  5: 2, 8: 1}), żeby w tym samym odcinku nie trafiła się do tego waśń
  ani ulewa.

## Proponowana kolejność

1. **4b** (8): sam w sobie, korzysta z gotowego `RailTrain`, nowej
   logiki botów potrzeba mało. Krok 1: `TrapPlan` (+ Python) i scena
   (tor, płyty, znaki, zapory, światła). Krok 2: kolizja pociągu, garb,
   zatrzymywanie botów. Krok 3: `trap_drive_test`: postój przed zaporą
   na poziomach 0-2 i przejazd na poziomie 3 z prędkością limitu, który
   ma się skończyć oderwaniem od drogi albo kolizją.
2. **4c1**: przekrój 5 bez pułapek (prawa strona, klin, gałąź, pas
   włączenia, bramownica), `section_drive_test -- rozjazd`.
3. **4c2**: 4 i 3, bo wypadają najwcześniej w kalendarzu. Potem 5,
   a na końcu 2 (strona lewa wymaga sprawdzenia pasa rozdziału).

## Inne pomysły (propozycje, nic nie ustalone)

Bajt pułapki (4 bity) jest zajęty w całości (0-14 + 15 „brak”). Nowe
przeszkadzajki mogą więc być tylko **wariantami istniejących numerów**
(bity `variant`) albo zastąpić któryś z numerów. Każda ma zapowiedź
według zasady „zawsze znak, najwyżej późno” plus naturalną.

1. **Ukryte obniżenie na 1+1** (wariant 9 albo osobny). Droga faluje
   jak kolejka górska, a w dołku chowa się auto z naprzeciwka, które
   wyprzedza. Znak A-11, naturalna zapowiedź: widać, że droga faluje.
   Poziom: głębokość 1,5 / 2,5 / 3,5 / 4,5 m.
2. **Wysepka na środku szybkiej 1+1** (wariant 9). Betonowa wysepka
   zwęża pasy przy ograniczeniu 90, nieoświetlona. Znak C-9 na wysepce,
   naturalna zapowiedź: odblaskowy słupek i szrafura przed nią. Poziom:
   długość szrafury 80 / 50 / 25 / 10 m.
3. **Koniec autostrady prosto w skrzyżowanie** (przejście 2+2 -> 1+1,
   wariant 13 albo 6). Za D-10 od razu światła albo STOP i kolejka;
   do tego jest już zdarzenie „korek”. Naturalna zapowiedź:
   sygnalizator i kolejka widoczne z daleka. Poziom: odległość
   skrzyżowania od D-10 600 / 400 / 250 / 120 m.
4. **Zalewany przepust** (wariant 12, spięty z `WeatherPlan`). Po deszczu
   na dnie dołka stoi woda, czyli mniejsza przyczepność i aquaplaning.
   Naturalna zapowiedź: łata wodowskazowa przy drodze. Poziom:
   przyczepność jak w tabeli plamy, długość 20-60 m.
5. **Odsłonięty koniec bariery** (dodatek do klina rozjazdu i do
   początków barier na 1+1). Bariera zaczyna się tępym końcem zamiast
   skośnego zakończenia albo poduszki. Naturalna zapowiedź: tablica
   z żółto-czarnymi pasami. Poziom: poduszka / skos / beton / goła
   bariera.

## Pytania

1. Kolejność: 4b przed 4c (proponuję), czy najpierw 4c, bo 3, 4 i 5
   wypadają w kalendarzu od km 16-30?
2. Węzeł jako jezdnia zbiorcza w poszerzonej wstędze (tanio, gracz może
   w nią wjechać i wraca), czy prawdziwe łącznice odchodzące od trasy
   (drogo, wtedy tylko dekoracja i boty, a gracz za klinem ma barierę)?
3. Kara za pułapkę pasa (3): wjazd w gałąź, STOP i krótki pas włączenia
   (łańcuch 3 -> 4), czyli strata czasu i ryzyko. Czy tyle wystarczy?
4. `SegmentCode`: dodać `TRAP_SECTION` {2: 5, 3: 5, 4: 5, 5: 5}? To
   zmienia kody odcinków, więc też Pythona i liczby w testach
   (`segment_code_test`, `trap_plan_test`). Kto to robi: chmura czy my?
5. Przejazd: czy pociąg ma się zawsze zgrywać z graczem (pułapka
   „działa” za każdym razem), czy na niższych poziomach może się zdarzyć
   pusty przejazd (np. pociąg w 50/70/85/100% przejazdów)?
6. Półzapory (poziom 1): czy gracz może je objechać slalomem? Jeśli
   tak, czy to ma coś dawać w punktacji szału, czy tylko ryzyko?
7. Garb na przejeździe odrywa auto od drogi przy limicie. Czy to
   akceptowalne przy „fizyce bez ukrytych ułatwień”, skoro jest jawne
   (tabliczka)?
8. Zjazd z lewej (2): poszerzyć w lewo i odsunąć drugą jezdnię, czy
   zrobić rozwidlenie (lewa gałąź wokół wysepki jak `_split`)?
9. Nowe przeszkadzajki: które z „Innych pomysłów” wchodzą i jak je
   zakodować (warianty istniejących numerów czy zamiana któregoś)?
10. Czy łączyć pułapkę 4 ze zdarzeniem 3 „zasadzka z wjazdu” (bot
    z gałęzi wyjeżdża graczowi przed maskę), czy trzymać je osobno?
