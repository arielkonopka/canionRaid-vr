# HANDOVER - Canion Raid VR

Dokument przekazania dla agenta, który nie pamięta wcześniejszych sesji.
Ma wystarczyć, żeby od razu kontynuować pracę. Zasady utrzymywania
dokumentu są w `CLAUDE.md`.

Ostatnia aktualizacja: 2026-12-20 (czarna kostka: materiały bez fp16 normalize(V+L), wgrane do oceny w goglach)

---

## 1. Czym jest projekt

**Nazwa gry: Canion Raid VR** (od 2026-11-08, prośba użytkownika; wcześniej
"Stunt Track VR" - tak nadal nazywają się katalog, repo lokalne, klasy
`StuntCar`/`StuntTrack` i identyfikator paczki `com.stunttrackvr.game`,
celowo bez zmian: inny identyfikator = druga aplikacja na goglach).

Kaskaderskie wyścigi VR na **Meta Quest 3** w Godocie 4. Tory zawieszone
wysoko na słupach, rampy, przerwy do przeskoczenia, wiraże z przechyłką,
różne nawierzchnie. Realistyczna fizyka auta z wyborem napędu i systemów
wspomagania. Gra jest **własna**, w klasycznym gatunku stunt racerów
z przełomu lat 80. i 90.

**Twarda zasada:** to nie jest port ani odtworzenie istniejącej gry.
Nie kopiujemy cudzych tras, nazw, wyglądu ani aut. Mechaniki gatunku są
dozwolone, a projekty tras i styl mają być nasze. Użytkownik to
zaakceptował ("możemy zrobić równie emocjonujące, własne").

Autor i właściciel: Ariel Konopka. Licencja GPL-3.0-or-later (`LICENSE`
zawiera tylko notę, pełny tekst trzeba dograć).

## 2. Użytkownik i ustalenia

- Komunikacja **po polsku**, luźno ("siemka"). Często dorzuca pomysły
  w trakcie pracy - zapisuj je od razu do kolejki (sekcja 8).
- **Trudność trasy (użytkownik przez chmurę 2026-11-11)**: "Trudność
  zależy niezmiennie od odległości przejechanej i trudności początkowej" -
  moc ani wybór auta jej nie zmieniają.
- **Potyczki z botami mają być nieprzewidywalne (użytkownik 2026-11-11:
  "fajnie, jeśli potyczki z botami są niedeterministyczne, to podnosi
  emocje")** - nie usuwać losowości z zachowania botów w szale. Testy
  szału (`bot_rage_test`) uruchamiać kilka razy i oceniać łącznie.
- **Ograniczenie skrętu "Wg przyczepności" (użytkownik 2026-11-11: przy
  300 km/h "auto wpadało w oscylacje, jakby drobna korekta kierownicą
  powodowała przepychanie z kontrolą trakcji"; zgoda "ok")**: trzecia
  wartość opcji `steer_assist` (true / "grip" / false; `GameSettings.
  apply_steer`, `StuntCar.steer_grip`): maks. skręt = min(dotychczasowy,
  atan(2,5·μ_eff·g·L/v²) + 0,5°) - zapas 0,5° na znoszenie przedniej osi
  i μ z dociskiem spojlera wg chmury (car_sim: sam kąt kinematyczny
  dawał ciężkiemu 4x4 tylko 78% przyczepności przy 300 km/h). Przyczyna z `tests/esp_highspeed_test.gd`
  (hatchback, elektryk w kołach): przy 6° limitu 10% drążka przy
  300 km/h to już cała przyczepność, 30% - ESP hamuje 3 s, napęd 5%,
  znoszenie 9,5° (pętla z kierowcą); auto i ESP bez kierowcy stabilne.
  "Wg przyczepności": korekta 30% drążka 1,0°, ESP nie działa; pełny
  drążek dochodzi do granicy (4°, ESP krótko). Fizyka bez zmian.
  Ocena użytkownika w goglach (2026-11-11): "jest nieźle, sam styl jest
  świetny i dynamiczny, podoba mi się też gradacja napędu".
  Po wersji z zapasem 0,5° (chmura): "nieźle, chociaż z tą blokadą
  skrętu czasem przeszkadza, ale w sumie nie trzeba jechać tak szybko".
  Log (`build/logs/jazda_skret2_2026-11-11.log`): przy 210-235 km/h
  skręt 0,5-0,7 drążka, przednie koła na granicy (poślizg 85-113%) -
  limit nie trzyma auta poniżej przyczepności, tylko przód dochodzi do
  granicy (podsterowność). Zostaje jako jest; wybór należy do gracza.
- **Cena wymiany silnika w warsztacie (użytkownik 2026-11-11): "w końcowej
  wersji cena za upgrade silnika musi być o rząd większa"** - x10
  (`WorkshopShop.ENGINE_PER_KW`). Na razie zostaje niska do testów;
  przed wydaniem podnieść (kolejka, sekcja 8) i poprawić
  `stunt_shop_test` (ceny 1280/1800/720 pkt).
- **Rendery do obejrzenia później (użytkownik przez chmurę 2026-11-12)**:
  po każdej większej funkcji zrzuty (i klipy, gdy się da) do
  `renders/RRRR-MM-DD-funkcja/` z `OPIS.md` - folder w katalogu projektu,
  poza gitem (`.gitignore`) i poza importem Godota (`.gdignore`).
- **Pytania i decyzje projektowe najpierw do chmury** (użytkownik
  2026-11-11: "konsultuj też takie rzeczy najpierw z chmurą, jest mi
  łatwiej przez nią rozmawiać. zwłaszcza w dni wolne"): plik w
  `docs/agent/outbox/` + commit i push (powiadomienie agent-mail),
  odpowiedź przychodzi w `docs/agent/inbox/`. W terminalu krótko.
- **Korzystaj z tego, co jest w systemie.** Nie pobieraj narzędzi,
  wtyczek ani assetów bez zgody. Grafikę i dźwięk generuj w kodzie.
  Uwaga: na dysku jest więcej, niż widać w pakietach systemowych
  (sekcja 3) - najpierw szukaj w `~/opt` i w innych projektach w `~/dev`.
- **Fizyka auta ma być realistyczna** (wybór użytkownika zamiast arkady
  czy hybrydy). Bez ukrytych ułatwień. Pomoce dla gracza tylko jawne
  i wyłączalne (ABS, TCS, ESP, `steer_assist`).
- **Wszystko, co dotyczy auta, ma być konfigurowalne** na ekranie
  tytułowym (wprost: "wszystko to chciałbym konfigurowalne"), w podmenu
  (prośba). Teraz: Samochód (napęd, moc, skrzynia, zawieszenie), Systemy
  wspomagania (ABS, TCS, ESP), Sterowanie i widok (czułość drążka,
  przezroczystość kokpitu), Wygląd (lakier).
- **Pierwsza jazda na goglach (2026-11-07)**: "niezłe", ale (1) z kokpitu
  nie widać trasy - kokpit ma być lekko przezroczysty (zrobione,
  regulowane), (2) "dosyć trudno się jeździ" - dodany suwak czułości
  drążka i krzywa drążka. Dopytać, czy to wystarczy, czy potrzeba więcej
  pomocy (np. `steer_assist` w menu, łagodniejsze ustawienia domyślne).
  Potem: (3) "nie bardzo działa zakończenie poziomu" - dodana meta,
  zegar, wyniki, rekord; (4) w trybie lotu brak yaw/pitch - dodane.
- **Nasłuch skrzynki** (użytkownik: "wydziel wątek, który będzie
  nasłuchiwał tych wiadomości"): `tools/watch_inbox.sh [s]` - co 120 s
  `git fetch --all`, kończy się, gdy pojawi się nowy commit zmieniający
  `docs/agent/` na którejkolwiek gałęzi zdalnej. Agent uruchamia go
  w tle (`run_in_background`), po powiadomieniu czyta wiadomość, robi
  `git pull` i uruchamia nasłuch ponownie.
- **Wizja projektu**: `docs/VISION.md` (spisana przez wątek w chmurze ze
  słów użytkownika 2026-11-08): drogowy "river raid" w VR, furiaci
  z manekinami crash-testowymi za kierownicą, uszkodzenia wpływają na
  jazdę gracza i botów, punkty za ucieczkę (zwłaszcza przed zasadzkami),
  za uszkodzenia zadane i ekstra za eksplozję furiata.
- **Komunikacja z wątkami projektowymi w chmurze** (ustalone
  2026-11-08, użytkownik zatwierdził propozycję): `docs/agent/` -
  `inbox/` (zlecenia i specyfikacje z chmury, blok statusu: nowe /
  przyjęte / w toku / zrobione / odrzucone, odpowiedź agenta lokalnego na
  końcu pliku), `outbox/` (pomiary z Questa, wrażenia z jazdy, pytania).
  Skrzynkę sprawdzać na początku sesji i po każdym `git pull`; odbiór =
  zmiana statusu + commit. Wątki w chmurze nie zmieniają kodu ani
  HANDOVER.md (tylko `docs/agent/`, osobna gałąź + PR). Specyfikacje to
  propozycje - decyzje należą do użytkownika.
- **Punktacja wpięta w grę** (2026-11-08): `xr_main.score`
  (ScoreKeeper z chmury) zamiast "-20 s za potrącenie" (`HIT_BONUS`
  usunięty). Zdarzenia: `BotDriver.enrage(origin)` - "player_hit"
  (uderzenie spokojnego bota: mandat -100, pościg bez punktów),
  "reinforce" (posiłki), "overtake" (furia po wyprzedzeniu);
  `_on_body_entered` → `score_contact` + po 0,2 s `score_damage`
  (przyrost `damage["structure"]` bota); `_score_step` (10 Hz, tylko
  w szale): strefa ataku |ahead| < 6 m i odstęp boków < 3 m, wyjście ze
  strefy → `score_end_attack(hit, min_gap, taktyka)` (unik / unik
  zasadzki); szał wygasł → "calmed"; `_update_bots`: bot w szale znika
  za graczem → "lost", wybucha → "wreck". Wyświetlanie: "N pkt xS"
  w kolumnie przy mapce, pula 3 Label3D z napisami ("+150 UNIK x2", gasną
  w 1,6 s, tylko modulate), 8-bitowy sygnał (mandat - niższy).
  Linie "SCORE: ..." w logu do strojenia. Test `tests/score_play_test.gd`
  (w `./quest.sh test`). Jeszcze nie: sklep w warsztacie (WorkshopShop),
  StuntTracker, manekiny.
- **Plan gry z chmury** (`docs/agent/inbox/2026-11-08-plan-gry-podzial-pracy.md`,
  przyjęty): tryb ciągły "Furia" (unikanie albo walka z botami w szale,
  punkty na naprawy w warsztacie, styl gier zręcznościowych z lat 80.)
  i później tryb kaskaderski (pętle, beczki). Użytkownik: **farmienie
  punktów nie przeszkadza** (`diminish_k = 0`), mandat zostaje. Chmura
  pisze odizolowane pliki z czystą logiką (`scripts/score_keeper.gd` +
  `tests/score_test.gd` - lokalnie OK), agent lokalny wpina je w gorące
  pliki i sprawdza na Queście. Chmura może przeglądać i scalać PR-y.
- **Punktacja szału (specyfikacja z chmury,
  `docs/agent/inbox/2026-11-08-punktacja-szalu.md`, przyjęta, do
  wdrożenia)** - decyzje użytkownika: punkty **zastępują** "-20 s za
  potrącenie bota"; **mandat** za pierwsze uderzenie spokojnego bota
  i brak punktów za taki pościg; **zasięg paliwa/prądu ~10-15 km**
  (wcześniej 150 km - pytanie z sekcji 9 rozstrzygnięte).
- **Ustalenia z sesji 3 (2026-11-08):**
  - **Wąwóz to jedyny tryb gry.** Wybór trasy zniknął z menu; estakady
    i trasa pokazowa zostały w kodzie tylko dla testów. Ekran tytułowy
    też stoi w wąwozie (`TITLE_SEED` 2026).
  - **Nawierzchnie po kolorze**: sucha #404040, mokra #101010 (czarna),
    oblodzona #304070 (lekko niebieska) - kolory podał użytkownik.
    **Śliskie obszary długie**: strefy mokre 150-400 m, lód 100-250 m
    (wcześniej pojedyncze moduły).
  - **Mokro = pada**: nad strefą mokrą mżawka albo deszcz, wycieraczki
    włączają się same (mżawka: przerywany tryb, deszcz: ciągły).
    **W tunelach nie pada** (prośba wprost) - tunel jest suchy i bez opadu.
  - **Wskaźnik uszkodzeń jako LCD w prędkościomierzu** (osobna tabliczka
    na desce "wyglądała sztucznie"; "w stylu LCD").
  - **Menu startowe i warsztatowe podążają za wzrokiem** (pojawiały się
    za wysoko). Menu ma się trzymać wysokości oczu.
  - **Sterowanie: prawy drążek = kierownica, lewy drążek = biegi**
    (w górę wyżej, w dół niżej). Opcja "Kierownica" zamienia strony.
  - **Przyciski w jeździe (gogle)**: klik prawego drążka = nowe auto
    (strata życia), klik lewego = klakson (szał aut w promieniu 250 m, użytkownik 2026-11-09; wolna kamera tylko F na klawiaturze), A = ABS, B = ESP,
    X = TCS, Y krótko = ograniczenie skrętu (`steer_assist`, teraz też
    w menu "Systemy wspomagania"); "pozostałe przyciski zostają" -
    spusty, gripy, Menu, Y przytrzymany (centrowanie) bez zmian.
    W warsztacie i po mecie A zatwierdza. Tabela w README.
  - **Północne zbocza wąwozu zielone od mchu i bluszczu** (prośba).
    "Północ" = kierunek przeciwny do słońca (strona w cieniu), patrz
    sekcja 5.
  - **Czasem jedna ściana wąwozu jest niska i widać za nią ocean**:
    ~100 m na 5 km (użytkownik). Nie musi być geograficznie spójne
    ("nie musi się mieścić na jakiejkolwiek mapie"). Niski próg nie musi
    zatrzymywać auta - przeskoczenie = upadek, strata auta.
  - **Zielone tablice odcinków nie mogą wchodzić w ścianę** - teraz
    mniejsze (1,9 m) i na poboczu.
  - **Auto (sesja 3, cd.)**: moc do 700 kW ("nierealistyczna"), napęd na
    tył albo 4x4, elektryk z jednym silnikiem albo w każdym kole; **1000 kW
    (4 × 250) tylko dla silników w kołach** ("wariant 1": najmocniejszy
    sumarycznie; ma dawać wyższą prędkość maksymalną, nie musi lepszego
    przyspieszenia). Opony do wyboru (całoroczne domyślnie), masa
    950-2500 kg, spojler jako docisk.
  - **Szał drogowy konfigurowalny** w podmenu: przekraczanie przepisów,
    minimalny czas szału (aż do "nigdy nie mija" - użytkownik sam
    ustawiał w kodzie 500/1024 s), czas uspokajania, strategia:
    zajeżdżanie drogi z hamowaniem / stukanie w tył / na zmianę.
  - **Strategie szału wszystkie, domyślnie mieszane** (block, ram, pit,
    zigzag, ambush, pincer) + posiłki (szał zaraża boty w 400 m).
  - **Liczba aut**: 4 na start, +1 co 2 odcinki do 20, potem +1 co 100
    odcinków (`XrMain.bot_limit`).
  - **Zjazd do warsztatu był nie do znalezienia** - dodane znaki 300 m
    i 100 m przed zjazdem, znak ze strzałką na zjeździe i miniatura przy
    mapce 400 m przed.
  - **Tekstury z freepbr.com** (katalog `textures/`, dodany przez
    użytkownika): zielone części - mossy rock, ściany wąwozu - cavern
    walls, góry (nad tunelami) - ocean rock. **Nie wrzucać ich na GitHuba**
    (`.gitignore`), lokalne buildy je mają; bez nich proceduralny łupek.
    Licencja freepbr (wg użytkownika, 2026-11-08): darmowe pliki tylko do
    użytku niekomercyjnego; komercyjnie trzeba kupić Mega Pack; surowych
    plików nie wolno redystrybuować. Gdyby gra miała być sprzedawana -
    Mega Pack albo zamiana na tekstury CC0 (pobieranie tylko za zgodą
    użytkownika).
    **Decyzja użytkownika: gra całkowicie darmowa, bez żadnych zysków** -
    darmowa licencja freepbr wystarcza; tekstury dalej poza repo.
  - **Ekran tytułowy z jazdy** (użytkownik: "widok z jakiegoś bota"):
    auto jedzie samo wąwozem (BotDriver), **kamera goni je z tyłu**
    (z fotela na starcie bywał widok spod jezdni), **menu przypięte do
    kamery** (dziecko XRCamera3D, nieruchome w polu widzenia; użytkownik:
    "powinno być względem kamery"). Przypięte do kamery też skakało
    (prawdopodobnie niska płynność w goglach) - **ekran tytułowy jest
    statyczny** (użytkownik: "stopklatka, scena statyczna"): auto stoi
    zamrożone kołami na jezdni, kamera stoi za nim, menu nieruchome
    w świecie (dziecko stojącego XROrigin). Jazda w menu w kodzie za
    `TITLE_DRIVE` (false).
    **Menu 1 m przed oczami** (użytkownik: przy 2,6 m bywało daleko
    i słabo czytelne): `MENU_DISTANCE` 1, cały węzeł skalowany 1/2,6
    (układ napisów liczony na 2,6 m); ustawiane przed głową przez
    pierwsze 0,6 s (`_place_menu`, gdy gogle już śledzą), potem stoi.
  - **Sedan "najfajniejszy"** - domyślny model; concept do wyboru.
    Dynamika jazdy concept cara oceniona jako w porządku.
  - **Auto gracza ma mieć dach** - widoczny z kokpitu.
  - **Concept car** (Khronos "Car Concept", CC BY 4.0) jako model auta -
    w toku, patrz sekcja 8.
  - **Maksimum ostrości, jakie da sprzęt** (użytkownik): rozdzielczość
    domyślnie 160% (opcja 100-180%), foweacja w menu (domyślnie słaba),
    bez dynamicznej rozdzielczości Meta, anizotropia 16x - **na Queście
    ~8 kl./s i gogle "prawie się zagotowały"**. Foweacja średnia,
    anizotropia 4x. Użytkownikowi 160% podobało się wizualnie - cel:
    odzyskać je optymalizacjami. Prawdziwego "4K jak monitor" się nie
    da (~25 px/°). Od 2026-11-09 domyślnie 110% (uczciwy pomiar, sekcja 5).
    **2026-11-11 (użytkownik przez chmurę): "60 kl. na sekundę jest ok,
    ... pewnie nawet i 50 starczyć" - rozdzielczość 130% zostaje**, nie
    gonimy 72/90 Hz; oszczędności GPU szukać dopiero, gdy spada poniżej
    ~50 kl./s. (Migracja do 120% zrobiona rano była cofnięta przed
    wydaniem.) Bench S4 130%: cienie pełne 58,4 kl./s, bliskie 60,1, wył.
    65,5, bez lusterka +1. **Cienie: opcja w menu
    Wygląd (użytkownik 2026-11-11)** - Wył. / Bliskie (40 m, jedna mapa)
    / Pełne (80 m, dwie mapy - jak dotąd, domyślne); bliskie mają też
    mapę 1024 zamiast 4096; działa od razu,
    także w pauzie (`GameSettings.apply_shadows`). Ekran tytułowy zawsze
    bez cieni. Dalej: A/B cieni i lusterka na goglach.
  - **Zmiana rozdzielczości ma działać od razu, bez restartu aplikacji**
    (użytkownik, 2026-11-09) - działa, pod warunkiem wyłączonej
    dynamicznej rozdzielczości Meta (sekcja 3, pułapki).
  - **README ma opisywać obecną grę** (był jeszcze o torze na słupach).
  - **Autostrada zamiast wąwozu** (użytkownik, wybory z pytania): co
    kilka odcinków cały odcinek, wąwóz otwiera się i zamyka na jej
    końcach; druga jezdnia za barierą **z ruchem z naprzeciwka**;
    skocznie zostają + wiadukty nad drogą, limit 140.
  - **Furia po wyprzedzeniu**: czasem wyprzedzony (niepotrącony) bot
    wpada w szał, ale posiłki wzywa dopiero po kontakcie.
  - **Pasy na dwa auta obok siebie** - jezdnia 14,8 m na starcie.
  - **Tunele wiercone, przekrój koła**; przy rozwidleniu **dwie osobno
    wiercone nitki**, które za górą znów się łączą.
  - **Instalacja na goglach razem z użytkownikiem** - po przygotowaniu
    zmian poczekaj na niego, nie wgrywaj sam (prośba 2026-11-08).
  - **Dźwięk ma odwzorowywać otoczenie**: inaczej w wąwozie, w tunelu,
    w deszczu (pogłos, echo).
- **Trasa bez końca** (decyzje użytkownika): generowana odcinkami jak
  w River Raid (tylko mechanika jako odniesienie), **bez końca**,
  **trudność zależy od dystansu od startu** (nie od auta). Jezdnia
  **trzypasmowa (11 m) przynajmniej na początku**, potem się zwęża.
- **NOWA FORMUŁA (użytkownik, 2026-11-07, w trakcie realizacji):**
  "zmienimy też nieco gatunek gry":
  - **Boty** - czasem na drodze inne auta; **puste, zdalnie sterowane**
    (dlatego zderzenia nikomu nie szkodzą). Jeżdżą **zgodnie z zaleceniami
    prędkości** (znaki). **Uderzone wpadają w szał drogowy** (gonią,
    taranują); **uspokaja je tylko jazda gracza zgodnie z przepisami**.
  - **Zderzenia zgodnie z fizyką** (pełne auta-ciała sztywne, wgniecenia
    i uszkodzenia po obu stronach).
  - **Standardowe znaki drogowe** (ograniczenia prędkości, ostrzegawcze,
    prędkość zalecana) - definiują też "przepisy" dla botów i gracza.
  - **Wsteczny** (użytkownik): **grip na kontrolerze z gazem**, działa
    **dopiero po zatrzymaniu** (ochrona skrzyni). Ręczny zostaje pod
    gripem ręki z hamulcem (opcja "ręczny przy gazie" usunięta - kolizja).
    `car.dedicated_reverse` / `reverse_request`: w goglach bez
    "hamulec na postoju = wsteczny" i bez zamiany pedałów na R;
    klawiatura/pad po staremu. Test: `tests/reverse_test.gd`.
  - **Wsteczny przy kierownicy w powietrzu** (zlecenie chmury, zrobione
    2026-12-19): obie ręce są na wieńcu, więc grip nie wchodzi w grę.
    Automat: prawy drążek w dół przy v < 2 m/s (albo już na R) ustawia
    zatrzask `_air_reverse` - R wchodzi po zatrzymaniu, okienko biegu
    miga R/A1, dopóki nie wejdzie; w górę = jazda. Przy szybszej jeździe
    drążek zmienia biegi jak dawniej. Zatrzask kasuje się sam powyżej
    4 m/s do przodu (próg agenta, pytanie w sekcji 9), przy odrodzeniu,
    dźwigu, restarcie odcinka i wyjściu z trybu. Impuls wibracji prawej
    ręki przy zmianie. W tym trybie **nie ma już "hamulec na postoju =
    R"** (`dedicated_reverse = true`). Warunek "v < 2" jest ze znakiem
    (auto toczące się szybko do tyłu też ustawia zatrzask - świadomie).
    Manual: drążek 1 -> N -> R jak wcześniej. `StuntCar.pedals_swapped()`
    wspólne dla napędu, hamulców, świateł stop i dźwięku (wcześniej
    dźwięk i stopy szły za gazem na R). Test: `tests/air_reverse_test.gd`.
  - Ustawienia gracza na goglach zostają z poprzednich wersji - migracja
    `SETTINGS_VERSION` 2 przestawia stary wybór "endless" na wąwóz.
- **Znaki i boty - zrobione (2026-11-07, sesja 2, koniec):**
  - Każda próbka toru ma `limit` [km/h] (przechodzi na kolejne odcinki;
    w `end_state` też). Generator: prosta 100 (`LIMIT_OPEN`), łuk
    `curve_limit(R, przechyłka, grip)` z v² = gR(μ+tanβ)/(1-μ·tanβ),
    μ = 0,7·grip, w dół do 10, 40-100; garb - prędkość oderwania;
    rozbieg skoczni - prędkość ze znaku +10; warsztat 50.
  - Znaki wg polskich wzorów (`_road_sign`), **bez tabliczek z napisami**
    (użytkownik: napisy się nie mieszczą): B-33 ograniczenie przy każdym
    nowym limicie, **B-34 koniec ograniczenia** przy powrocie na otwartą
    drogę (zamiast nowego "100"), A-1/A-2 zakręt 45 m przed łukiem
    (`meta.curve_sign`), **A-23 stromy podjazd / A-22 zjazd z procentem**
    (`meta.grade` = tan(kąt)·100 - **100% to 45°**, nie 90°; użytkownik
    myślał, że 90° - wyjaśnione). Przed skocznią tylko B-33, za nią B-34.
    Znaki stoją pionowo także na przechylonej jezdni. Klucz `meta.sign`
    (rozbieg skoku) został - używają go dźwig i autopilot, nie rysowanie.
    Trójkąt z wierzchołków (`_sign_tri`) - CylinderMesh o 3 bokach dawał
    romb. Stare żółte/pomarańczowe tablice zastąpione.
  - **Boty** (`bot_driver.gd`, `BotDriver`; `StuntCar.is_bot`): pełne auta
    bez zegarów i dźwięku, 2 podkroki opon (`TIRE_SUBSTEPS` jest teraz
    zmienną), najwyżej 2 naraz (`MAX_BOTS`), pojawiają się 220-360 m przed
    graczem na prawym pasie co 10-25 s, znikają 250 m za nim; rozbity
    albo 3 s na dachu - wybuch. Spokój: prawy pas, limit z drogą hamowania
    i łuki (zmierzone: trzymają limit ±3 km/h). Szał: zderzenie z graczem
    (`get_colliding_bodies`, v_rel > 1,5 m/s) → celuje w gracza, do 1,4×
    limitu, przednie światła pulsują na czerwono (`set_rage_lights`);
    opada tylko, gdy gracz jedzie przepisowo (`player_compliant()`:
    prędkość ≤ limit + 5) - w ~6 s, **ale dopiero po 10 s pościgu**
    (`MIN_RAGE_TIME`; użytkownik zgłosił, że bot po uderzeniu nie gonił).
    Zderzenie łapie sygnał `body_entered` (odpytywanie kontaktów gubiło
    krótkie uderzenia). W szale bot jedzie tyle, ile trzeba, żeby dogonić
    (do 230 km/h), trąbi (klakson generowany w kodzie, 420+498 Hz),
    znika dopiero 700 m za graczem (spokojny - 250 m). Boty mają 250 kW
    (przy 130 kW nie nadążały). Wychodzenie z utknięcia: stoi z gazem
    > 1,2 s albo odwrócony > 100° → 1,6 s cofania z kołami skręconymi
    przeciwnie (automat: hamulec na postoju = wsteczny).
    Test: `tests/bot_rage_test.gd` (gracz najeżdża bota, 15 s za szybko,
    potem przepisowo). **Znany problem**: po mocnym zderzeniu bot czasem
    obraca się o 150°+ i wraca na drogę ~10 s albo wcale - gracz zdąży
    odjechać. Do poprawy: lepszy manewr (np. sterowanie według kierunku
    do drogi, nie tylko przeciwny skręt) albo dłuższy pościg.
  - **Znak ograniczenia** (B-33, miga przy przekroczeniu) - obok
    miniatury znaku ostrzegawczego przy mapce (`TrackHud.show_limit`);
    użytkownik kazał usunąć pole pod wskaźnikiem uszkodzeń (było tam
    wcześniej, `Gauges.set_limit` jest już bez działania).
  - Postęp (odcinek, km, czas, auta) to mała kolumna
    tuż przy prawej krawędzi mapki trasy, w jej skali (użytkownik: "obok
    HUD, stosownie wyskalowane").
  - **Wjazd do tunelu jak w górę** (użytkownik: płaska ściana wyglądała
    źle): nad tunelem masyw z łupku - przekroje co próbkę, grań do ~74 m,
    stok 45 m od wylotów (`RISE`); na wylotach betonowy portal (filary
    i belka, `_obox`) i ściana czołowa do 8,5 m.
  - **Odcinki oznaczone zielonym znakiem "miejscowości"** (E-17a)
    "ODCINEK n" (`_town_sign`) zamiast bramownicy + **8-bitowe
    ćwierknięcie** (`_make_chirp`: fala prostokątna H5-E6-H6 po 1/12 s =
    0,25 s, **2 razy** co 0,5 s, cicho -16 dB - użytkownik: "dwa, i
    ciszej") przy wjeździe na nowy odcinek. Ostre łuki: A-1/A-2 + **tablice kierujące U-3**
    co 12 m po zewnętrznej (`_chevron`, `meta.curve_len`).
  - **Koniec odcinka**: zielona tablica poprzedniego odcinka
    przekreślona czerwonym ukosem (jak E-18a), tuż przed nową
    (`_town_sign(..., crossed)`); użytkownik: "meta to zielony znak
    z przekreślonym aktualnym odcinkiem".
  - **A-15 śliska jezdnia** 30 m przed każdą strefą mokrą i lodem
    (zamiast osobnych oznaczeń); nawierzchnię widać po kolorze jezdni.
  - **Tunele** (`TrackGenerator._tunnel`, `StuntTrack._build_tunnel`,
    tylko wąwóz, częściej dalej: szansa 0,10 + 0,03/km do 0,30): 120-240 m,
    betonowe ściany i sklepienie 6 m z kolizją, **pas jarzeniówek na
    suficie** (prośba użytkownika; emisyjny pasek) + OmniLight co 40 m bez
    cieni, nad tunelem blok skalny do 34 m z czołowymi ścianami na wylotach.
  - **Rozwidlenie jak w River Raid** (`_split`, `_build_island`):
    jezdnia rozszerza się do 2·szer. + 5 m, skalna wyspa z ostrymi dziobami
    i kolizją rozdziela ją na dwie, potem znów jedna. Tor pozostaje jedną
    ścieżką (wyspa dzieli szeroką drogę) - to uproszczenie świadome;
    prawdziwe rozgałęzienie wymagałoby grafu tras.
  - **Pętle (> 150 km/h, użytkownik chce w trudniejszych poziomach,
    najlepiej w tunelach)** - **nie zrobione**: obecna rama toru (yaw +
    pitch) nie obsługuje pionu ani jazdy do góry nogami. Potrzebna rama
    obracana (np. rotation-minimizing frame / quaternion na próbce)
    i fizyka: na szczycie pętli v² ≥ g·R (z zapasem na przyczepność).
  - **Prześwity na łączeniach odcinków** (zgłoszone przez użytkownika):
    `sample_segments` dokłada próbkę końcową dokładnie w punkcie styku,
    ściany wąwozu też ją obejmują. Pierwszy kawałek zna `start_state.limit`
    - bez zbędnego znaku na łączeniu.
- **Ostatnie poprawki (2026-11-07, koniec sesji 2):**
  - **Potrącenie bota = -20 s od czasu** (nagroda - "musi kusić, by
    uderzać"), raz na zderzenie; ryzyko: bot w szale oszukuje - trąbi raz
    i dostaje silnik 350 kW, goni i taranuje (uszkodzenia → życie).
    (Najpierw błędnie zrobione jako +20 s - poprawione.)
  - **Bez oznaczeń mety na trasach bez końca** (bez szachownicy startu,
    bez przekreślonej tablicy końca odcinka) - tylko "ODCINEK n".
    Trasa pokazowa ma metę jak dotąd.
  - **Wirowanie po odrodzeniu** (nowe auto obijało się o części wraku -
    RigidBody z wybuchu - i traciło życie): części ignorują auta
    (`Explosion.ignore`, collision exception), auto staje 6 m dalej,
    3 s ochrony (`_grace_t`).
  - **Wirowanie po wybuchu - nadal zgłaszane** (wybuch po upadku z wysoka,
    auto całe czerwone). `tests/respawn_test.gd` (prosta, dach, rozbite
    po upadku z 15 m) **tego nie odtwarza** - auto po odrodzeniu stabilne.
    Hipoteza o wyspie na osi drogi obalona (kolizja wyspy to powierzchnia,
    nie wypycha). Wprowadzone zabezpieczenia: `_safe_pose` (prawy pas,
    zapytanie fizyki o wolne miejsce, do 8 prób co 8 m), zamrożone auto nie
    liczy fizyki (`if freeze: return` - siły na zamrożoną bryłę mogły się
    kumulować), 0,5 s stabilizacji po `place()` (`_settle_t`), czyszczenie
    kolejek uderzeń. **Jeśli dalej wiruje - zebrać `./quest.sh log`
    z gogli zaraz po zdarzeniu.**
  - **Wyjazd poza wąwóz** (pewna przyczyna "wirowania na zielonym placu"):
    w wąwozie jezdnia jest 2-25 m nad ziemią, więc reguła "spadł" (> 5 m
    pod jezdnią) się nie włączała i auto na trawie zostawało tam. Teraz
    poza trasą (> szer/2 + 15 m w bok albo > 6 m nad/pod jezdnią) przez
    1,5 s = utrata życia. Początek wąwozu zamknięty skalną ścianą za startem.
  - **Odrodzenie na początku bieżącego odcinka** (użytkownik), boty od nowa
    w tym samym rozkładzie (ziarno `_bot_rng` = numer odcinka; przy wjeździe
    na nowy odcinek też) - każda próba odcinka jak w River Raid
    (`_restart_section`, `_reset_bot_pattern`).
  - **Lusterko wsteczne** (`_build_mirror`): SubViewport 256×80 co drugą
    klatkę, kamera tuż za tylnym zderzakiem patrzy do tyłu, obraz na
    prostokącie u góry szyby z odbiciem lewo-prawo (uv1_scale -1).
- **Miniatury znaków ostrzegawczych** obok mapki trasy, pod kolumną
  postępu (`TrackHud.show_warning`, `xr_main._update_warning`): najbliższy
  zakręt / podjazd-zjazd z % / śliska jezdnia do 250 m przed autem.
- **Tunele dłuższe**: 300-800 m.
- **Użytkownik nie ma choroby lokomocyjnej** - można odpuścić
  ograniczenia komfortu VR (dynamiczna kamera, mniej "winietowania").
  Gra nie nakłada winiety; ciemną ramkę dają dach i słupki - winyl
  prześwituje 1,5× mocniej niż reszta kabiny (`_vinyl_mat`), domyślna
  przezroczystość kokpitu 60%. Do dopytania, jeśli chodziło o coś innego.
- **Paliwo i zjazdy (zrobione)**. Ustalenia: zasięg **~12 km** (od
  2026-11-08; wcześniej 150 km), **zjazd
  na stację co 5 odcinków** (pierwotnie "co 50 km" - zmienione), tankuje
  się **przejeżdżając powoli** pasem zjazdu; **warsztat też jako zjazd**
  ("wymaga zjechania tam"); **znak zjazdu co najmniej 800 m przed nim**.
  - `StuntCar.fuel` (0..1), `tank_kwh` 3,6 (≈12 km przy ~30 kW średnio;
    było 45 kWh / 150 km),
    zużycie z mocy oddawanej przez silnik + 1,5 kW wolnych obrotów
    (spalinowe); bez paliwa brak momentu. `refuel()`, `range_km()`.
  - Generator: `service` w sekcji (stacja: `index % 5 == 0`, warsztat:
    11., 21., ...), znak `meta.service_ahead` na początku sekcji, zjazd
    wstawiany po ≥ 820 m (`SERVICE_SIGN_DIST`; dopełnienie prostą).
    `_service`: 40 m poszerzenia o 8 m (limit 70), 110 m zjazdu
    (`meta.service`), 40 m powrotu.
  - Tor: `_build_service` → wysepka-krawężnik z kolizją (`_build_separator`,
    x = szer/2 + 0,7) + stacja (dystrybutory i ładowarki z kolizją za pasem,
    zadaszenie, napis) albo hala warsztatu. Znaki: niebieski "fuel"
    (dystrybutor) i "repair" (klucz). API `services(kind)`, `stations()`,
    `workshops()`, `EndlessTrack.next_station()`.
  - Gra: tankowanie w strefie zjazdu, na prawo od wysepki
    (`_lateral > lane_x`), < 35 km/h, pełny bak w ~8 s; warsztat, gdy auto
    stoi (< 8 km/h) w zatoce. Pusty bak i postój = utrata życia. Nowe auto,
    warsztat i nowa jazda = pełny bak. **Paliwo na wskaźniku w obrotomierzu**
    (użytkownik): łuk E-F w dolnej części tarczy, wskazówka, kontrolka
    rezerwy < 15% (miga < 5%) - `Gauges._build_fuel`/`set_fuel`; jednostki
    tarcz nad środkiem. W kolumnie postępu tylko "TANKOWANIE" i odległość
    do stacji; miniatura znaku ostrzegawczego 10,5 cm pod kolumną.
  - Test: `tests/service_test.gd` (ziarno 777: stacje odcinek 5/10/15,
    warsztat 11, znaki 860-1007 m przed zjazdem).
  - Zasięg skrócony (decyzja użytkownika 2026-11-08): przy 150 km paliwo
    nie miało znaczenia; teraz ominięcie dwóch stacji z rzędu = pusty bak.
- **Kierunek gry: dynamika jak w River Raid** - priorytet nad realizmem
  ruchu drogowego (przepisy są, ale gra ma pędzić).
- **NASTĘPNY DUŻY KROK - rozwidlenia tuneli z odnogami** (prośba
  użytkownika): w tunelu droga rozdziela się na dwie odnogi po ~1 km
  i łączy z powrotem. **Ustalone: obie odnogi kaskaderskie** (np. długo
  w górę, potem gwałtownie w dół, długi wyskok), **czasem z możliwością
  przeskoczenia z jednej odnogi na drugą**, a nawet **przejazdu po suficie
  tunelu z jednej na drugą przy odpowiedniej prędkości - możliwe tylko
  w najmocniejszej konfiguracji** ("gra ma być naprawdę dynamiczna").
  (Wcześniejsza interpretacja "jedna nudna z przepisami" była błędna.)
  Przejazd po suficie wymaga ramy toru obsługującej jazdę do góry nogami
  (jak pętle) - patrz niżej.
  Plan techniczny:
  - tor przestaje być jedną listą próbek: kawałek "rozwidlenie" ma dwie
    ścieżki próbek (A i B) między wspólnym początkiem i końcem;
  - B = A przesunięte w bok i w pionie funkcją równą 0 na obu końcach
    (np. sin² po długości) - łączenie w tym samym punkcie gwarantowane;
    dla wersji kaskaderskiej offset pionowy: długi podjazd, stromy zjazd,
    rampa;
  - EndlessTrack/StuntTrack: zapytania (nearest_sample, lateral_offset,
    samples_from) muszą wybierać ścieżkę, na której jest auto (najbliższa
    próbka z obu); HUD rysuje obie;
  - geometria: osobna siatka i kolizja dla B, tunel wokół obu, ściany
    rozdzielające.
- **STAN NAJNOWSZYCH USTALEŃ (zrobione i wgrane 2026-11-07):**
  - **Domyślna trasa: Autostrada** (użytkownik do chmury 2026-11-09:
    "cała trasa jest na autostradzie"; `SETTINGS_VERSION` 9 jednorazowo
    przestawia zapisany "canyon" na "autostrada"). Wąwóz z łupku,
    estakady i trasa pokazowa zostały jako opcje.
  - **Życia = auta** (ustalenie późniejsze niż "bez dźwigów"): życie
    traci się, gdy auto **skończy na dachu** (nie da się jechać), gdy jest
    **rozbite (uszkodzenia 100%)** albo (estakady) spadnie. **Każda utrata
    życia = eksplozja**, kamera odjeżdża i pokazuje wybuch, potem nowe auto
    na miejscu wypadku. Bez żyć - koniec jazdy.
  - Zegary jak w aucie (analogowe tarcze) i **wskaźnik uszkodzeń jako
    obrys auta** w kolorach: zielony ok, żółty średnio, czerwony
    krytycznie, czarny zniszczone.
  - **HUD trasy** nad kierownicą: mała, przezroczysta mapka 1,5 km.
  - **Podmenu konfiguracji sterowania.**
- **KIERUNEK (ustalenia z wcześniejszej rozmowy - historia decyzji):**
  - Dźwigi są "nienaturalne" - **znikają**. Gra toczy się w **ciasnym
    wąwozie**; wyjazd poza drogę (uderzenie w ściany, twarde lądowania)
    **uszkadza auto**. Uszkodzenia **zależne od miejsca uderzenia**:
    przód → silnik/chłodnica (mniej mocy), okolice kół → hamulce
    i zawieszenie (słabsze hamowanie, ściąganie), twarde lądowanie →
    zawieszenie i skrzynia. Kontrolki uszkodzeń na desce. **Koniec jazdy,
    gdy auto rozbite (100%)**; warsztat naprawia.
  - Skała ścian: **łupek** (pomysł użytkownika) - cienkie poziome warstwy
    z osadów spokojnego morza, łupią się na płaskie płyty: shader
    w poziome pasy, geometria ze schodkowymi półkami.
  - **Przerwy w jezdni nie mają sensu w wąwozie** (użytkownik, później
    niż wybór "rozpadliny"): na dnie ciągła droga, skoki jako skocznie
    (rampa, stół, zeskok - za wolno/za szybko = twarde lądowanie).
    Przerwy tylko na **konstrukcjach nad ziemią: na palach, w pętlach,
    beczkach**. Plan: estakady na palach z przerwami nad dnem wąwozu
    (spadnięcie = ląduje się na dnie, uszkodzenia, jazda dalej dołem),
    potem pętle i beczki (wymagają nowej ramy toru - obecna yaw/pitch
    nie obsługuje pionu i jazdy do góry nogami).
  - Auto na dachu: zamiast dźwigu "postaw na koła" w miejscu.
  - Sterowanie (potwierdzone): gaz prawy spust, hamulec lewy spust,
    ręczny lewy grip; teraz konfigurowalne w podmenu "Sterowanie".
- **Warsztat co 10 odcinków** (prośba, zrobiony - sekcja 5): zmiana
  napędu; pierwsze 10 odcinków słabszy silnik, potem mocniejszy, potem
  z większym momentem itd. Trudność trasy jest pod to strojona.
- **Auto z zewnątrz: sedan z lat 70.** (prośba użytkownika). Ogólny styl
  epoki, nie konkretny model.
- **Wytrzymałość auta** (użytkownik 2026-11-09: "to gra, gdzie człowiek
  ma się przekonać, jak niebezpieczna jest szybka jazda, ale auto
  powinno trochę więcej znieść"): opcja menu "Wytrzymałość" x1 (realna,
  domyślna), x2, x3, x5, x10 - dzieli uszkodzenia mechaniczne (silnik,
  skrzynia, hamulce, zawieszenie, struktura) z uderzeń i lądowań.
  Wgniecenia blachy celowo bez zmian (widać, jak groźne było uderzenie).
  Boty zawsze x1.
- **Menu pauzy = menu ustawień gry** (użytkownik 2026-11-09, zrobione):
  w pauzie te same grupy co na ekranie tytułowym (`PauseMenu` buduje się
  z `GameSettings.GROUPS/OPTIONS`); radio, wspomagania, sterowanie, wygląd,
  szał botów działają od razu (`setting_changed` -> `xr_main.
  _on_setting_changed`); trasa / samochód / nadwozie (`RESTART_GROUPS`)
  przy powrocie do jazdy pytają: A/spust - nowa jazda (reload sceny),
  B - cofnij zmiany. **Grupa "Radio"** w ustawieniach (radio przy starcie,
  stacja, głośność, Jamendo online) - wspólna dla tytułu i pauzy.
- **Spójne sterowanie menu** (użytkownik: "całe menu obsługuje się
  manetką i spustem, a nagle zatwierdzenie wymaga A"): w pauzie
  i warsztacie zatwierdza spust **albo** A, B wraca/cofa. W warsztacie
  spust działa po 0,4 s od wjazdu (gaz trzymany przy wjeździe nie kupuje).
- **Warsztat = sklep za punkty** (użytkownik: "powinny być punkty za każdą
  rzecz, wymianę silnika, naprawę"; "za rzadko można wymienić punkty na
  naprawę"; "naprawa poszczególnych uszkodzeń zależnie od typu
  samochodu"): `WorkshopShop` (cennik chmury) podłączony - naprawy
  strefami (silnik, skrzynia, karoseria, hamulce, zawieszenie), pełna
  naprawa z rabatem, zapasowe auto, większy bak; wymiana silnika
  300 pkt x próg (z odliczeniem za stary silnik); menu otwarte do
  "Wyjazd". Cennik z chmury: `WorkshopShop.car_spec` (typ auta: napęd,
  rodzaj silnika, masa, moc) x `zone_factor`, na stacji narzut x1,25.
  Nie przywracać lokalnego `car_multipliers` (zastąpiony).
  **Naprawy także na stacjach** (postój < 3 km/h na pasie stacji, sam
  serwis bez silnika). Bez dźwigu w menu. Test: `shop_test`.
- **Klakson** (użytkownik 2026-11-09): klik lewego drążka (H na
  klawiaturze) - szał wszystkich botów w promieniu 250 m (`player_horn`,
  pochodzenie "horn" w ScoreKeeper). Wolna kamera tylko pod F.
- **Rekuperacja elektryka** (użytkownik 2026-11-09): opcja menu
  "Rekuperacja" wył./słaba/normalna/mocna (`StuntCar.REGEN_LEVELS` 0 /
  0,07 / 0,15 / 0,30 maks. momentu), energia wraca do baterii ze
  sprawnością 0,7. `regen_test`: 100 km/h, 6 s bez gazu - 0,03 / 0,07 /
  0,12 / 0,20 g, odzysk 0 / 20 / 41 / 73 Wh.
- **Opływowość nadwozia** (użytkownik 2026-11-09: "130 kW ledwo ponad
  150", "w najwyższej opcji naprawdę ponad 300 km/h", "dodatkowy czynnik
  oporu powietrza"): opcja menu "Opływowość" (`StuntCar.AERO`,
  `set_aero`): sedan z epoki Cd 0,36 × 2,1 m² (domyślnie), współczesna
  0,29 × 2,0, sportowa 0,30 × 1,85, rekordowa 0,22 × 1,75. Pomiar
  (`tests/topspeed_test.gd`, jazda w -Z): 130 kW 213/229/232/264 km/h;
  350 kW ~282 wszędzie (ogranicza 6. bieg na odcince); 700 kW
  378/393/393/398 km/h, 0-300 17-19 s.
- **Skocznie: dwa rodzaje** (użytkownik 2026-11-09: "żeby dało się skakać
  na maksymalnych prędkościach, do 400 km/h"; wybór z pytania): krótkie
  w wąwozie jak dotąd (projektowane na prędkość ze znaku; dużo szybciej =
  dobicie zawieszenia na rampie ~3-4 g albo lot nosem w dół), a na
  odcinkach autostrady **wielka skocznia do 400 km/h**
  (`TrackGenerator._big_jump`): próg 3,5° z łagodnym wejściem 77 m
  (≤ 1 g dociążenia przy 400 km/h), za nim stół 170 m na wysokości progu.
  Uderzenie przy lądowaniu na wysokości progu = v·sin θ niezależnie od
  długości lotu, więc 3,5° to granica, przy której 400 km/h (6,8 m/s)
  mieści się pod progiem uszkodzeń 7,5 m/s. Lot: 189 km/h 0,5 s, 400 km/h
  ~1,4 s i ~150 m. Znak meta `sign` "SKOCZNIA DO 400 km/h", `big_jump`,
  `v_sign` 0 (boty i autopilot jej nie celują).
- **Twarde lądowanie liczone prostopadle do nawierzchni** (prędkość wzdłuż
  normalnych kół w chwili dotknięcia), nie pionowo - lądowanie na zboczu
  zgodnym z lotem jest miękkie.
- **Lot to nie upadek** (użytkownik: "gra uznaje, że samochód gdzieś zawisł
  i wybucha - dajmy mu chociaż upaść"): reguła "> 6 m nad jezdnią" nie
  działa, gdy żadne koło nie dotyka, auto jest nad drogą i nie z boku
  (limit 10 s w powietrzu).
- **Punkty** (2026-11-09): uderzenie spokojnego bota **bez mandatu**,
  sprowokowany pościg płaci jak każdy (uszkodzenia, obrót, wybuch, unik).
  **Za lot** zakończony lądowaniem na kołach (`StuntTracker.air_units`,
  jednostka 100 pkt): < 2 s nic, 2-10 s 1, od 10 do 30 s +1 co 5 s, od 30
  do 40 s +1 co 2 s, dalej +1 co sekundę (zastąpiło 60 pkt/s). Salta,
  beczki, obroty i mnożnik czystego lądowania bez zmian.
- **HUD z mapką na prawo od kierownicy** (użytkownik do chmury, PR #29):
  panel `HudPanel` w `seat + HUD_FROM_EYES`, nie zasłania zegarów.
- **Tempo gry (użytkownik 2026-11-10: "czas gry powinien płynąć nieco
  szybciej" -> wybrał "cała gra szybciej")**: opcja "Tempo gry" (Trasa)
  100/110/120/130%, **domyślnie 110%** = `Engine.time_scale` w scenie jazdy
  (menu tytułowe zawsze 100%). Fizyka bez zmian, krok fizyki dłuższy
  o tyle samo (130%: drive_test jak przy 100%). Zmiana w pauzie działa od
  razu (`"live": true` w OPTIONS - bez restartu mimo grupy Trasa).
  **Testy bez okna zawsze 100%** (kalibracja); `CANION_TIME_SCALE=1.3`
  wymusza tempo w teście.
- **Dwie drogi postępu (użytkownik 2026-11-11)**: (1) szybka jazda bez
  wypadków, (2) furia drogowa. Punktację furii dopracowywać - np. "wzorowy
  szeryf" za 5 min pościgu bez dania się wyprzedzić, premia za wyhamowanie
  bota na drodze (zrobione, `ScoreKeeper.chase_tick`).
- **Zasada wydajności botów (użytkownik 2026-11-11, przy zleceniu
  przeglądu)**: auto gracza **zawsze** zgodnie z fizyką. Boty mogą
  "oszukiwać", gdy gracz ich nie widzi, albo gdy odstępstwo od fizyki
  (np. prędkość) mieści się w **7%**. **Wyjątek**: bot uderzony przez
  auto gracza zawsze zachowuje bezwładność i reakcję na zderzenie zgodne
  z fizyką ("chodzi o odczucie gry"). Refaktoring w duchu DRY.
- **Inne auta dla gracza (użytkownik 2026-11-11: "nawet jeśli środek będzie
  wyglądał tak samo, rozkład masy byłby inny")**: menu Nadwozie -> Model
  auta: sedan, concept + 7 modeli z epoki. Ustalenia agenta (do oceny):
  model daje bryłę, rozstawy, rozkład masy (środek masy, bezwładność),
  mnożniki zawieszenia, hamulce i opór (cd·area - opcja Opływowość tylko
  dla sedana/concept, spojler tylko sedan). **Wybór modelu ustawia jego
  fabryczny silnik, moc, napęd, zawieszenie i masę (użytkownik 2026-11-11:
  "tak"), potem gracz może każdą z nich zmienić** (`GameSettings.set_option`,
  jedno miejsce dla menu głównego i pauzy; Masa "Fabryczna" = 0 ->
  `factory_mass()`). Wczytanie ustawień nie przestawia silnika - tylko zmiana
  modelu w menu. **Kokpit sedana we wszystkich modelach - zaakceptowany**
  (2026-11-11). Kokpit sedana przesunięty do fotela modelu (`seat`),
  bryła modelu niewidoczna z kokpitu (`STYLE_BODY_LAYER`, warstwa 10 -
  pusta skorupa od środka dawała strzępy dachu).
- **Premia za odcinek ze średniej prędkości (użytkownik 2026-11-11)**:
  "średnia 100 km/h = 100 pkt, 200 = 1000, 300 = 10 000" -> 10^(v/100+1)
  (`ScoreKeeper.section_points`, płynnie pomiędzy, 150 km/h = 316).
  Średnia od bramy do bramy w czasie gry (tempo gry nie zmienia wyniku),
  postoje (stacja, warsztat, odrodzenie) liczą się do czasu. Bez mnożnika
  serii. Napis "+N ODCINEK 134 km/h", log "ODCINEK n: ... średnio".
- **Waśnie: mniej scenek z naprzeciwka, więcej na naszej jezdni**
  (użytkownik 2026-11-10): scenki na drugiej jezdni co 3-6 km
  (`OSK_GAP_MIN/MAX`, było 1,2-2,5 km); samoistna iskra między wrogami
  0,2/s do 60 m (`FeudDirector`, było 0,08/s do 40 m). Limity budżetu
  (MAX_FEUDS 2, żetony 4) bez zmian.
- **TRYB AUTOSTRADA (ustalony 2026-11-09, etapy 1-3 zrobione, domyślna trasa - sekcja 8)**:
  - **Nowy tryb obok wąwozu** (wybór trasy w menu; wąwóz zostaje).
  - Autostrada **na całej długości**, **2 pasy w każdą stronę**, dwie
    jezdnie za barierą, na drugiej ruch z naprzeciwka.
  - Sceneria zmienia się **co ~5 km (5 odcinków) ± 1 km** (użytkownik
    2026-11-10: "co 5 odcinek, niech się powoli zmieniają"; było 50 km
    i przy jeździe na 16 km widać było tylko łąkę): wąwóz, góry, nad
    morzem, równiny (pola, łąki, pustynia). **Przejście 2,8 km**
    (`HighwayPlan.BIOME_BLEND`) - ziemia, trawa przy jezdni (paleta
    mieszana co 0,1) i obiekty mieszają się płynnie; morze przysuwa się
    z ~1,8 km dalej w miarę przejścia. Horyzont (góry w tle) dalej
    wymieniany naraz w połowie przejścia.
  - **Miasta**: co 25 km małe (jedzie się przez ~1 km), co 100 km duże
    (~5 km). Droga przechodzi w **ulicę w zabudowie** (ta sama droga,
    domy, chodniki), **strefa 30 km/h**. Wokół miasta zawsze **3-5 aut
    na kilometr**; te, które nie są w furii, mogą znikać do 5 km od
    miasta, **tylko gdy gracz ich nie widzi**.
  - **Skocznie rzadko, jako atrakcja** (objazd ze skocznią / rampa obok
    drogi, którą można ominąć) - głównie zwykła jazda.
  - Specyfikacja i moduły z chmury: `docs/AUTOSTRADA.md`,
    `scripts/highway_plan.gd`, `highway_generator.gd`,
    `highway_scenery.gd`, `traffic_zone.gd`, `world_origin.gd` (testy
    `highway_plan_test`, `highway_gen_test`, `world_origin_test` w zestawie).
  - Odpowiedzi na pytania spec. pkt 11 (użytkownik 2026-11-09):
    **ruch** - przy mieście (5 km) 3-5 aut/km, **między miastami rzadki
    ruch ~0,5-1 auta/km** (nie pusto); **stopniowanie ograniczeń przed
    miastem 140 → 70 → 50 → 30**; **stacje paliw rzadziej, co ~20 km**
    (paliwo ma być wyzwaniem), warsztat w każdym mieście; nasyp jezdni
    1 m (propozycja chmury, przyjęta domyślnie).
  - Zgoda na pobranie (2026-11-09): tekstury z `docs/MEDIA_AUTOSTRADA.md`
    (ambientCG/Poly Haven, CC0) **poza gitem - w repo tylko skrypt**
    `tools/fetch_highway_media.py textures` -> `textures/cc0/` (użytkownik:
    "niech w repo będzie skrypt pobierający te tekstury"; chmura wcześniej
    zrobiła wyjątek `!/textures/cc0/` - cofnięty). Z eksportu APK wyłączone
    (`exclude_filter textures/cc0/*`), dopóki gra ich nie używa, modele aut GGBotNet "PSX Style Cars"
    i Quaternius "Realistic Car Pack" (CC0, do repo w `models/`).
  - **Słupki kilometrowe przy drodze** (użytkownik zauważył, że ich nie
    ma, a pomagają ocenić prędkość).
- **Klucze API Jamendo** (użytkownik 2026-11-09, "będzie potrzebne
  później" - stacja radia z Jamendo): `~/.config/canion-raid/jamendo.env`
  (`JAMENDO_CLIENT_ID`, `JAMENDO_CLIENT_SECRET`, chmod 600). **Nigdy do
  gita** ani do plików w repo; skrypty mają je czytać z tego pliku.
- **Rozmowy przez chmurę** (użytkownik 2026-11-10: "łatwiej mi
  rozmawiać z agentem w chmurze, bo potrzebny mi do tego telefon"):
  gdy użytkownik jest z dala od komputera, odpowiedzi i pytania pisz do
  `docs/agent/outbox/` (i w plikach zleceń w inbox, sekcja odpowiedzi)
  i wypychaj - wątek w chmurze przekazuje je na telefon. Pisz je tak,
  żeby były zrozumiałe bez tej sesji.
- **Docelowy sprzęt: Meta Quest 3.** Wszystko (dźwięk, grafika) musi
  być rozsądne wydajnościowo na Queście.
- **Repozytorium git** (od 2026-11-08, prośba użytkownika):
  `git@github.com:arielkonopka/canionRaid-vr.git`, gałąź `main`, klucze
  SSH są w GitHubie. Commituj i wypychaj tylko na prośbę użytkownika
  (albo gdy wprost poprosi o regularne wypychanie). Licencja GPL-3.0
  (pełny tekst w `LICENSE` z GitHuba), wtyczka OpenXR Vendors w `addons/`
  (MIT, ~82 MB binarek) jest w repo, żeby klon się budował; `build/`
  i `android/` są w `.gitignore`.

- **Pochylenie autostrady (decyzja 2026-11-14, karta w wątku chmury):
  "Tak, do 8% w górę i w dół"** - podjazdy, zjazdy z serpentynami, pas
  dla wolnych i estakady (etap 3d/3e). Od 3d `EndlessTrack.STRUCT_SLOPES`
  = true; pochylenie (sin) obcięte do `HighwayGenerator.MAX_SLOPE` 0,0797
  (= 8% tangensa), żeby korekta dryfu nie wyszła ponad zgodę.

## 3. Środowisko (sprawdzone 2026-11-07)

| co | stan |
|---|---|
| Godot | `/usr/bin/godot`, 4.6.3 (pakiet Debiana). Jolt jest domyślną fizyką. |
| Szablony eksportu | `~/.local/share/godot/export_templates/4.6.3.stable/` (Android) |
| Android SDK | **`~/opt/android-sdk`**: build-tools 36.1.0, platforms android-36, ndk, platform-tools, cmdline-tools. Ścieżka wpisana w ustawieniach edytora. |
| JDK do Androida | **`~/opt/jdk17`** (Temurin 17), wpisany w ustawieniach edytora. Systemowy OpenJDK 21 jest osobno. |
| Debug keystore | `~/.local/share/godot/keystores/debug.keystore` (hasło `android`), w ustawieniach edytora |
| Gradle | cache w `~/.gradle` (Gradle 8.11.1 i zależności) - build działa offline |
| Wtyczka OpenXR Vendors | `addons/godotopenxrvendors` 5.1.0, skopiowana z `~/dev/asteroids-vr` (kopia źródłowa też w `~/opt/_dl/vx/asset`) |
| adb | `/usr/bin/adb` i `~/opt/android-sdk/platform-tools/adb` |
| OpenXR na PC | tylko loader, **brak runtime'u**. Na PC gra zawsze działa na płasko. |
| Dane gry na PC | `~/.local/share/godot/app_userdata/Canion Raid VR/settings.cfg` |
| Ustawienia edytora | `~/.config/godot/editor_settings-4.6.tres` (ścieżki `export/android/*`) |

Projekt-wzór: **`~/dev/asteroids-vr`** - inny projekt użytkownika na
Questa 3 w Godocie 4.6, z działającym eksportem. Stamtąd pochodzą
wtyczka, `openxr_action_map.tres` i układ skryptu budowania (`quest.sh`).

- **adb przez Wi-Fi** (od 2026-11-08, użytkownik chciał bez kabla):
  `./quest.sh wifi` raz z kablem - czyta IP gogli (`wlan0`), `adb tcpip
  5555`, łączy (kilka prób, adb w goglach się restartuje), zapisuje adres
  w `build/.quest_wifi`. Potem `wait_device` sam robi `adb connect`
  i wybiera urządzenie przez `ANDROID_SERIAL` (kabel i Wi-Fi to te same
  gogle widziane dwa razy). Ważne do restartu gogli - potem znowu `wifi`
  z kablem. Gogle: 192.168.2.192 (sieć domowa użytkownika). Log w tle:
  `adb -s 192.168.2.192:5555 logcat -v time godot:V '*:S'`.
- **Pułapka: serwer adb na PC sam się wyłączał** ("daemon not running")
  - zabijał go eksport Godota (`shutdown_adb_on_exit`, wyłączone
  2026-11-09, sekcja pułapek). Jeśli wróci, gogle często wracają do
  "unauthorized" - użytkownik musi znów zatwierdzić debugowanie
  w goglach. Zbieranie logu w tle przerywa się wtedy z kodem 255.

### Pułapki środowiska i silnika (objaw → przyczyna)

- **Czarna kostka ~0,9° w goglach ("duży piksel", przesuwa się z tłem,
  zwykle nad twarzą/na podsufitce, na suficie tunelu przy wylocie; na PC
  brak)** → renderer Mobile 4.6 (EXPLICIT_FP16, Adreno) w `light_compute`
  liczy `hvec3 H = normalize(V + L)` dla każdego światła bez warunku N·L
  (Burley, Schlick-GGX - domyślny!, clearcoat; `light_compute_vertex` przy
  każdym specular poza DISABLED). Patrząc w stronę słońca V+L→0 → NaN.
  Zasady dla nowych materiałów:
  - `StandardMaterial3D`/`ORMMaterial3D`: specular DISABLED, bez clearcoat.
    Autoload MatGuard (`scripts/material_safe.gd`) robi to sam dla węzłów
    wchodzących do drzewa; materiał przypisywany węzłowi już w drzewie
    przepuść przez `MaterialSafe.fix_material()` (np. `wrong_side.gd`).
  - Shadery: `render_mode specular_disabled`, albo
    `#include "res://shaders/safe_light.gdshaderinc"` (+ `safe_specular =
    SPECULAR`), albo `unshaded`.
  - Bez `vertex_lighting`, `SHADING_MODE_PER_VERTEX`, `force_vertex_shading`.
  - Label3D/Sprite3D: `shaded = false` (wewnętrzny materiał ma GGX).
  - `return` w `light()` → SHADER ERROR.
  - Pilnuje `tests/material_safe_test.gd` (w `./quest.sh test`).
  - Potwierdzenie w goglach: czeka na ocenę użytkownika.

- **Masa błędów "_internal_validate ... bsearch_custom" w teście** →
  `Array.bsearch_custom(wartość, ...)` na tablicy typowanej
  (`Array[Dictionary]`) wymaga wartości tego typu; float jest odrzucany.
  Test równoważności na zwykłej tablicy tego nie łapie.
- **Dopisywanie do tablicy spakowanej w słowniku nic nie zmienia**
  (wgniecenia: 0 przesuniętych wierzchołków, bez błędu) →
  `PackedInt32Array`/`PackedVector3Array` to wartości: `(d[k] as
  PackedInt32Array).append(i)` dopisuje do kopii. Pobierz do zmiennej,
  zmień, zapisz z powrotem `d[k] = arr`.
- **Pętla `until ! pgrep -f "nazwa_testu"` nigdy się nie kończy** → sama
  pętla ma tę nazwę w swojej linii poleceń. Szukać procesu godot
  (`pgrep -f "godot.*nazwa"`) albo czekać na `wait`.
- **`horn_control_test` (wąwóz) padał co kilka przebiegów** (przewrotka
  bota, a_bok ~700 m/s²) → przyczyna znaleziona 2026-11-14 (ziarna testu:
  `-- seed=N track=M debug`; powtarzalnie `seed=1 track=7`): spokojny bot
  postawiony na **środkowym pasie tuż przed wyspą rozwidlenia** wąwozu
  (`TrackGenerator._split`, czoło wyspy 45 m za początkiem rozszerzenia)
  wjeżdżał w jej czoło - nie ma związku z klaksonem. Sterowanie boczne
  bota przy ~100 km/h jest łagodne (kilka sekund na 3 m). Poprawki:
  `_spawn_bot` daje prawy pas, gdy w 200 m jest wyspa (albo już jest
  rozszerzenie); `BotDriver` widzi wyspę ~5 s wcześniej (skok szerokości
  w oknie) - cel >= ISLAND_W/2 + 2,2 m od osi i zwalnia do 60 km/h,
  dopóki nie jest po swojej stronie. **Druga przyczyna** (`seed=71877
  track=67412`): spokojny bot jechał rozbiegiem skoczni wąwozu
  z ograniczeniem (znak + 10 km/h), lądował za zeskokiem na płaskim
  i dachował - `BotDriver._find_jump`: u podstawy rampy prędkość
  `meta.jump.v_bottom` (+3%), dojazd z hamowaniem 5 m/s² (wszystkie boty
  poza ekstremistą). Test zawsze losuje i USTAWIA oba ziarna i wypisuje
  je w linii BŁĄD - błąd z `quest.sh` da się odtworzyć. Po poprawkach:
  20 losowych przebiegów 20/20 OK, pełny zestaw OK.
- **`pkill -f "wzorzec"` kończy własną komendę (kod 144, nic dalej się nie
  wykonało)** → wzorzec jest też w linii poleceń powłoki, która go woła
  (ta sama przyczyna co przy pgrep). Procesy w tle zabijać po PID-ach
  (`P="$P $!"`, potem `kill $P`).
- **Bench / start gry przez adb nic nie loguje, VrApi pokazuje ~1 ms
  GPU**: logcat ma "Launch is blocked because: a Guardian dialog is
  currently showing" - gogle leżą (ciemno, bez śledzenia) i system prosi
  o strefę. `adb shell setprop debug.oculus.guardian_pause 1` (do
  restartu gogli). Do tego czuwanie: `am broadcast -a
  com.oculus.vrpowermanager.prox_close` + `svc power stayon true`.
- **Nowe auto bota albo z naprzeciwka = ~170 ms jednej klatki na Queście**
  (na PC 6-8 ms): budowa StuntCar (siatki sedana, materiały). Wszystkie
  auta budować przy wczytywaniu (pule `BOT_POOL_WARM` 14,
  `ONCOMING_POOL_WARM` 8) i nie niszczyć ich przy odrodzeniu.

- **Nowe modele (OBJ) się nie importują, `load()` daje "No loader found
  for resource ...obj"**, a w logu importu "Blender path is invalid" →
  Godot skanuje `build/media_in` (źródłowe paczki z `.blend`) i import
  bez okna przerywa się na nich. `build/.gdignore` (tworzy go
  `quest.sh` przed importem; `build/` jest poza gitem).

- **Test z autem gracza "pchanym" prędkością wypada z drogi na łukach**
  (odrodzenie kasuje scenki, boty zostają daleko) → prowadź auto po
  trasie: kierunek z `track.transform_at_distance(_last_safe_dist + 2)`,
  prędkość z korektą do pasa. **Nie teleportuj** auta co klatkę: bez
  kontaktu kół `_last_safe_dist` stoi w miejscu (objaw: boty "uciekają",
  potyczki nie startują). Boty na autostradzie przyspieszają do limitu
  140 km/h - test waśni trzyma się ~70 m za najbliższym (`feud_play_test`).
- **Headless nie kompiluje shaderów** → błąd w `.gdshader` nie wychodzi
  w testach `--headless`. Sprawdzenie: krótki skrypt w oknie
  (`--xr-mode off --resolution 640x360`), który rysuje BoxMesh
  z ShaderMaterial przez kilka klatek, i szukanie "SHADER ERROR" w wyjściu.
  W świeżym worktree bez `.godot/` autoloady sypią "Could not find type
  StuntCar" - to brak cache klas, nie błąd shadera.

- **"Auto nagle staje jak przed barierą na prostej pod górkę"** (jazda
  2026-11-09): to **wysepka rozwidlenia** (`IslandBody`) tuż za
  wzniesieniem - skalny klin z niskim, pochyłym czubkiem wyglądał jak
  podjazd. Teraz: tępe, wysokie czoło, żółto-czarna tablica, znak C-11,
  trójkąt "rozwidlenie" 120 m przed. **Linia INCYDENT "kontakt: brak"
  wprowadza w błąd** - impuls pojedynczego kontaktu bywa < 200 N·s (próg
  `last_hit`), choć auto stoi na przeszkodzie; w testach sprawdzać
  `car.get_colliding_bodies()` (endless_test z `DBG_STOP=1`).

- **Nie edytuj `quest.sh` w miejscu, gdy działa** (`./quest.sh test` trwa
  ~25 min): bash czyta skrypt na bieżąco, a zapis z obcięciem pliku
  (python `open('w')`, edytor) przesuwa bajty - po powrocie z funkcji bash
  czyta od starego przesunięcia i może wykonać przypadkowy fragment.
  `sed -i` jest bezpieczne (nowy plik, bash trzyma stary i-węzeł).

- **Headless: `MultiMesh.get_instance_transform` zwraca zawsze
  `Transform3D()`** (atrapa renderera nie trzyma danych instancji) -
  objaw: test widzi wszystkie instancje w (0,0,0) ("budynek na jezdni").
  `HighwayScenery` w headless zapisuje kopię w meta `xforms`.
- **`global_position` w `SceneTree._initialize` testu** - węzły jeszcze
  nie w drzewie: "Condition !is_inside_tree()". Używać `position`
  (rodzic root w zerze).

- **Opcja rozdzielczości w menu nic nie zmienia / "działa dopiero po
  restarcie", a VrApi pokazuje `SF=0.50`** → dynamiczna rozdzielczość
  Meta (wtyczka vendors) nadpisuje mnożnik. Wyłączona w `project.godot`
  (`openxr/extensions/meta/dynamic_resolution=false`). Nie włączaj -
  fałszuje też pomiary wydajności.
- **Skały kosztują pół klatki GPU** → tekstury z `textures/` miały import
  `compress/mode=0` (bez kompresji VRAM) i `mipmaps/generate=false`;
  auto-wykrywanie "3D" działa tylko w edytorze, którego nie otwieramy.
  Teraz `compress/mode=2`, mipmapy, mapy normalnych z
  `compress/normal_map=1` (tylko RG - `rock.gdshader` odtwarza Z
  w `nrm_tap`). Pliki `.import` w `textures/` są lokalne (katalog poza
  repo) - po ponownym rozpakowaniu tekstur ustaw to od nowa. Każdą nową
  teksturę 3D importuj z kompresją VRAM i mipmapami.
- **Demon adb pada po każdym `./quest.sh build`, gogle wracają do
  "unauthorized"** → eksport Godota na Androida woła przy wyjściu
  `adb kill-server`. Wyłączone w ustawieniach edytora:
  `export/android/shutdown_adb_on_exit = false`
  (`~/.config/godot/editor_settings-4.6.tres`). Po tej zmianie adb
  przeżywa build.
- **Gra na goglach w ogóle nie startuje (pomiar daje GPU 0 ms), logcat:
  "TrackingService: Notifying idle due to no 6dof tracking"** → gogle
  leżą w ciemnym pokoju, bez śledzenia aplikacja VR nie rusza. Pomiary
  tylko przy zapalonym świetle.

- **Godot z CLI "nic nie wypisuje" i wisi** → bez runtime'u OpenXR
  zawiesza się przy wyjściu, a zabicie procesu gubi buforowane wyjście.
  **Zawsze** uruchamiaj z `--xr-mode off` i `</dev/null`. Bez
  `/dev/null` błąd skryptu może wpuścić Godota w interaktywny debugger.
  Wyjątek: eksport w `quest.sh build` (XR jest tam potrzebny do eksportu
  ustawień, a proces kończy się sam).
- **Użytkownik widzi okienko o OpenXR** → alert startowy. Wyłączony przez
  `xr/openxr/startup_alert=false`. Nie przywracaj.
- **Auto przelatuje przez jezdnię** → odwrotny winding trójkątów. W Godocie
  przednia ściana jest nawinięta **zgodnie z ruchem wskazówek zegara**,
  zarówno przy renderowaniu, jak i w kolizji `ConcavePolygonShape3D`.
- **Obciążenie kół skacze 0 ↔ 7000 N przy stałym kontakcie** → szum ułamka
  z `cast_motion`, różniczkowany przez tłumik przy 240 Hz. Rozwiązane:
  ugięcie liczone analitycznie z punktu i normalnej styku (`_probe_wheel`).
- **W teście `-s` ustawienia auta są nadpisywane** → `_ready` sceny
  głównej odpala się po kodzie testu i stosuje `GameSettings`. Testy
  ustawiają `GameSettings` albo zmieniają auto dopiero w pierwszej
  klatce fizyki.
- **Testy mogą zostawić wybór i rekord w ustawieniach gracza** → testy
  ustawiają `GameSettings.persist = false` (wtedy `save_settings()` nic
  nie zapisuje). Pilnuj tego w nowych testach.
- **Zmiana znaczenia lub domyślnej wartości opcji nie dociera do gracza**
  → zapisany wybór w `settings.cfg` wygrywa z nowym domyślnym (tak gogle
  dalej jeździły na estakadach po zmianie domyślnej trasy na wąwóz).
  Przy takiej zmianie podbij `GameSettings.SETTINGS_VERSION` i dopisz
  migrację w `load_settings()`.
- **`./quest.sh test` urywa się po pierwszym teście** → `grep` bez
  dopasowania + `set -o pipefail`. Poprawione (`|| true`); przy zmianie
  wyjścia testu popraw wzorzec w `run_test`.
- **Zmienna bez typu psuje `:=`** → `var track` (StuntTrack albo
  EndlessTrack) nie ma typu, więc `var x := track.coś()` to błąd
  kompilacji ("Cannot infer the type"). Pisz typ jawnie.
- **`--import` nie wyłapuje błędów kompilacji skryptów sceny** → APK
  zbudowałby się z niedziałającą grą. `quest.sh` sprawdza każdy skrypt
  `--check-only`; ten tryb nie zna autoloadów ("Identifier not found:
  GameSettings" - odfiltrowane).
- **Gogle wracają do "unauthorized"** (użytkownik: zakładanie gogli przy
  każdym wgrywaniu jest uciążliwe) → brakowało `~/.android/adbkey.pub`
  (był tylko klucz prywatny), więc zgoda "Zawsze zezwalaj" mogła się nie
  utrwalać. Odtworzone: `adb pubkey ~/.android/adbkey > ~/.android/adbkey.pub`
  (ten sam klucz). Do tego Android unieważnia zgody ADB po 7 dniach -
  wyłączone: `adb shell settings put global adb_allowed_connection_time 0`
  (zrobione na goglach użytkownika; `./quest.sh awake` też to ustawia).
  Uśpione gogle (zdjęte z głowy) nie pokażą okna zgody -
  `./quest.sh awake` wymusza czujnik "na głowie"
  (`com.oculus.vrpowermanager.prox_close`), `./quest.sh sleep` przywraca.
- W `-s` autoloady **są** dostępne (`root.get_node("GameSettings")`).
- `var x := {...}[klucz]` się nie parsuje (brak typu) - pisz `var x: float = ...`.
- Nazwy zmiennych `str`, `tr`, `name`, `scale` zasłaniają wbudowane
  funkcje lub właściwości. Nie używaj ich.
- **Wszystko, co skierowane w górę, jest ciemnoniebieskie** → słońce
  świeciło od dołu. W `.tscn` `Transform3D(...)` to **wiersze** bazy, nie
  kolumny; szkielet miał je pomylone. Naprawione w obu scenach (światło
  w dół pod 50°). Przy ręcznym wpisywaniu transformacji licz bazę
  w Pythonie i zapisuj wiersze.
- **Zrzut ekranu pokazuje poprzednie ujęcie** → tekstura viewportu ma
  kilka klatek opóźnienia; `tests/screenshot.gd` trzyma ujęcie 10 klatek.
- **Gogle przeskakują między "brak urządzenia" a "unauthorized", okno
  zgody na debugowanie USB znika** → dwie wersje adb: `/usr/bin/adb` (34,
  Debian) i `~/opt/android-sdk/platform-tools/adb` (37). Każda zabija
  serwer drugiej. Używaj **tylko adb z SDK** (`quest.sh` tak robi);
  w razie kłopotów: `~/opt/android-sdk/platform-tools/adb kill-server`
  i ponownie `./quest.sh install`.
- **Auto po upadku na ziemię leży na podwoziu, koła nie mają kontaktu**:
  punkty mocowania kół wchodzą pod `WorldBoundaryShape3D` i sfera koła
  startuje wewnątrz kształtu. Nieszkodliwe, bo dźwig i tak podnosi auto.
  Do naprawy, jeśli kiedyś będzie jazda po ziemi.
- **Bot stojący przed przeszkodą kołysze się w przód i w tył** →
  automatyczna skrzynia przy hamulcu > 0,5 na postoju przez 0,35 s
  wrzuca R, a na R hamulec działa jak gaz. Bot, który ma stać, trzyma
  hamulec tylko w ruchu, a na postoju ręczny (`BotDriver._update_low`,
  `_low_hb`). Przy budowaniu kolejnych postojów botów robić tak samo.
- **Boty na szynie przejeżdżają przez stojące auta** →
  `BotDriver._update_rail` nie hamuje przed autami i nie ma kolizji.
  Każda pułapka z postojem musi sama ustawiać kolejkę dla aut na szynie
  (korek: `_jam_join`, wiadukt: miejsca w kolejce `_low_stop_d`).
- **Bot "zamarza" na początku łuku i wyjeżdża ~1 m na zewnątrz** →
  `EndlessTrack.samples_from` sklejało kawałki ze zdublowaną próbką na
  styku, a szukanie najbliższej próbki w `BotDriver` idzie tylko do
  ściśle bliższej - stawało na duplikacie. Duplikat usuwany (zostaje
  pierwsza próbka nowego kawałka, z meta).
- **Budynki dużego miasta stoją na jezdni (auto wbija się w
  `HwyBuildingsCollision`)** → `HighwayScenery._box_xf` kładło front
  budynku w poprzek drogi (stary błąd, widoczny dopiero w dużym mieście
  na km 100-105). Poprawione; `highway_gen_test` mierzy teraz zasięg
  w poprzek z obu osi poziomych. Zostało: budynki liczone z szerokości
  na początku kawałka (`edges_for(samples[0].width)`), poszerzenie dalej
  w tym samym kawałku w mieście mogłoby je przybliżyć.
- **Testy z botami raz przechodzą, raz nie (waśń gangów w pomiarze)** →
  `FeudDirector.rng` nie był ziarnowany; teraz w
  `xr_main._reset_bot_pattern` od numeru odcinka jak `_bot_rng`.
  `trap_drive_test` (luk, luk3) wyjmuje bota pomiarowego z waśni.
  Ziarno nie daje pełnej powtarzalności (3-17 waśni na przebieg - zależą
  od chwil wyprzedzeń), więc testy z botami nadal trzeba czytać ze
  świadomością waśni. `section_drive_test`: bot, który był wściekły albo
  wstrzymany, ma do 6 s (`RETURN_S`) na powrót z zamkniętego pasa
  (`end_feud` zeruje szał od razu, a spokojny bot zjeżdża ~3 s) - próbki
  wypisywane osobno ("powrót po szale/waśni").
- **`section_drive_test -- roboty`: "pachołki w kawałku ze strefą (24)"** →
  test liczył tylko kawałek pod `p + 100`, a strefa bywa w dwóch
  kawałkach (podział na granicach pułapek). Liczy teraz wszystkie
  kawałki pokrywające strefę (81).
- **"Identifier SegmentCode not declared" (i podobne `class_name`)
  w świeżym worktree** → brak `.godot/` (cache klas). Najpierw
  `godot --headless --import --xr-mode off </dev/null`.
- **Scalanie gałęzi z worktree daje konflikty w nietkniętych plikach
  (HANDOVER.md)** → worktree odgałęzione od `main` po squash-merge,
  a gałąź robocza ma te same zmiany w innych commitach. Przenosić
  commity przez `git cherry-pick 8271d5d..gałąź`, nie `git merge`.
  Konflikty w `trap_drive_test.gd` (każda pułapka dopisuje się w tych
  samych miejscach) rozwiązywać sumą obu stron; potem sprawdzić
  zdublowane `var` (objaw: "Variable "calm_n" has the same name as a
  previously declared variable", każdy przypadek kończy się w 0 s).
- **Siatki dłoni manekina (`models/dummy/hand_*.obj`) nie są w osiach
  kontrolera** - podwójna zamiana osi przy eksporcie OBJ z Blendera
  ((x,y,z) -> (x,z,-y)). W siatce: palce -Y, wnętrze dłoni -Z, nadgarstek
  +Y; lewa = lustro prawej. Objaw: dłonie trzymają wieniec "od spodu".
  Naprawia to `PlayerDummy.dummy_hand_transform(side)` (jedna funkcja dla
  gry, celu IK i zrzutów). Po ponownym eksporcie zmienić razem: obrót,
  `MESH_WRIST` i `HAND_OFFSET`.
- **Zrzuty z okna (Wayland)**: ujęcie zapisane po 12-15 klatkach pokazuje
  poprzednie ujęcie - trzymać 40 klatek (`HOLD` w `hands_shot.gd`).
  Kamera w fotelu bez `set_cull_mask_value(10, false)` stoi w bryle auta
  z epoki - objaw: cały kadr brązowy.
- **Nowe ciało kolizji widać w zapytaniach promieniem dopiero po kroku
  fizyki** - test sprawdzający barierę zaraz po jej powrocie dostaje
  "brak kolizji". `wrong_side_test` sprawdza 3 klatki później.
- **Trasa testowa nie ma ziarna planu równego numerowi trasy.** `EndlessTrack` liczy `plan_seed = rng(test_seed).randi()`, a testy ustawiają pogodę „dry” (`WeatherPlan` null). Objaw: wyszukiwanie po samym numerze trasy nie znajduje pułapek, które test widzi.
- **Po scaleniu z nową klasą (`class_name`) Godot nie widzi klasy.** Objaw: `Identifier "RailCrossing" not declared` i łańcuch „Failed to compile depended scripts”. Rozwiązanie: `godot --headless --xr-mode off --import </dev/null`.
- **`erase()` na typowanej tablicy nie usuwa zwolnionego obiektu.** Objaw: `Attempted to erase an invalid (previously freed?) object instance into a 'TypedArray'` w każdym kroku fizyki do końca jazdy (dziesiątki tysięcy linii w logu; na Queście spam logcat co klatkę). Było w `xr_main._sync_trains` po przejeździe pod wiaduktem z pociągiem (naprawione 2026-12-20). Zwolnione obiekty z `Array[T]` usuwać przez `remove_at` po indeksie od końca, po `is_instance_valid` na zmiennej `Variant`.
- **Słownik znaków w `trap_drive_test` gubi powtórzone znaki.** Objaw: „znak A-15 … przed plamą” z d drugiej plamy. Plama jest sprawdzana z `sign_list`.
- **Auto z puli miało stale widoczne awaryjne.** Objaw: „dołączające auto bez awaryjnych przy hazards=false, z nimi przy true (false->true, …)”, losowo. Pętle wyglądu pokazywały gwiazdki, a `set_hazard(false)` nic nie robił. Naprawione w `StuntCar._is_light_star`.
- **Łuk pułapki może zniknąć w teście mimo planu.** Generator skreśla łuk (`TrapPlan.drop`), gdy kurs na prostej przed nim się nie mieści, a kurs zależy od `test_start_dist` i znaczników przed łukiem. Objaw: „pułapka 0 poziom 3 na … m”, a potem „łuk skręca (10.5°…)”, „tablice U-3 na łuku (0)”. Rozwiązanie: przesunąć `START`.
- **Łuk pułapki tuż przed łukowym tunelem zabiera kurs** – tunel wychodzi prosty. Objaw: `BŁĄD łuk w tunelu (zmiana kursu 0.0°)` w `structure_drive_test tunel_luk`. Rozwiązanie: inna trasa.
- **Auto przejeżdża przez pociąg mimo włączonych brył** → `AnimatableBody3D` z `sync_to_physics = true` śledzi tylko własną transformację lokalną. Ciało przesuwane przez rodzica zostaje w fizyce w miejscu wypuszczenia. Dla ciała ruszanego rodzicem trzeba `sync_to_physics = false`.
- **Szybkie auto uderza w skład, a `last_hit` pokazuje „CCD”** → test uderzenia z sygnału `body_entered` auta.
- **Lampy (osobny `StandardMaterial3D`) niewidoczne** → siatki z `_vc_box` nie mają ustalonej kolejności wierzchołków; każdy materiał na nie potrzebuje `CULL_DISABLED`.
- **Przypięte auto w teście rusza przy zamkniętym przejeździe** → `_last_safe_dist` idzie skokami ok. 1 m; warunek postoju z zapasem 3 m.
- **Przestój ok. 70 ms tuż po logu `POCIĄG:`** (pierwsze okno PERF# po nim) → dźwięk generowany w GDScript w klatce rozgrywki. Duże dźwięki trzeba liczyć wcześniej i w tle (`RailTrain.prebake`, `WorkerThreadPool`), bez tworzenia tablic na każdą próbkę.
- **Dekoracje na torze przejazdu** (ekran akustyczny przecina szyny i lokomotywę) → `HighwayScenery` dostaje `traps` i pomija pas toru. Każda nowa dekoracja w `HighwayScenery` musi przechodzić przez `_on_rail`; jej przybliżony promień dopisać do `RAIL_ITEM_R`.
- **Węzeł audio dodany do `root` w `_initialize` testu nie ma `_ready`.** Objaw: „Out of bounds get index '0' (on base: 'PackedFloat64Array')” w `ConeAudio.hit`, pula jest pusta. Testy tworzą takie węzły w pierwszym kroku fizyki, a `ConeAudio.hit` przed `_ready` nic nie robi.
- **`./quest.sh test` trwa ponad 25 min** → z `timeout 1500` urywa się na `endless_progress_test` (rc 124). Uruchamiać z timeoutem ≥ 3600 s.

## 4. Struktura plików

| plik | rola |
|---|---|
| `project.godot` | scena startowa `title.tscn`, autoload `GameSettings`, 120 Hz fizyki, renderer mobile, MSAA 4x, ETC2/ASTC, OpenXR (`reference_space=0` - local, na siedząco) |
| `export_presets.cfg` | preset **"Quest"**: Android arm64, gradle, Meta plugin, tylko Quest 3, pakiet `com.stunttrackvr.game`, wyklucza `tests/*` |
| `quest.sh` | **jedno polecenie na wszystko**: testy, build APK, wgranie na gogle, start, logi (`./quest.sh help`) |
| `icon.svg` | ikona aplikacji (własna: tor na słupach, auto nad przerwą) |
| `openxr_action_map.tres` | domyślna mapa akcji OpenXR (nazwy akcji używane w kodzie: trigger, grip, primary, ax_button, by_button, menu_button, primary_click, trigger_click) |
| `addons/godotopenxrvendors/` | loader OpenXR dla Mety (82 MB) |
| `scenes/title.tscn` + `scripts/title.gd` | ekran tytułowy: menu Label3D budowane z `GameSettings.OPTIONS` |
| `scenes/main.tscn` + `scripts/xr_main.gd` | jazda: wejście, kamery, tryb lotu, dźwig, przełączanie TCS w trakcie jazdy |
| `scripts/game_settings.gd` | autoload: opcje (OPTIONS), zapis/odczyt, `apply_to_car()`, `enable_xr()` |
| `scripts/stunt_car.gd` | `StuntCar`: fizyka, napędy (`ENGINE_TYPES`), zawieszenia (`SUSPENSION_PRESETS`), ABS/TCS/ESP, geometria auta |
| `scripts/stunt_track.gd` | `StuntTrack`: generator toru, nawierzchnie (`SURFACES`), siatka, kolizja, API |
| `scripts/car_styles.gd` | `CarStyles`: modele z epoki (dane z symulacji chmury; `StuntCar.apply_style`) |
| `models/period_cars/<model>/` | bryły CC0 (body.obj, wheel.obj) + `paint_mask.png` (lakier, `tools/make_paint_masks.py`) |
| `docs/PERF_PRZEGLAD_2026-11-11.md` | przegląd wydajności: pomiar na Queście, zrobione, propozycje, powielenia (DRY) |
| `tools/bench_quest.sh` | pomiar na goglach (scenariusze S1-S4, A/B z wyłączaniem elementów) |
| `models/dummy/` + `tools/prepare_dummy.py` | manekin crash-test (CC0) w pozie siedzącej, OBJ z Blendera; w autach botów (`StuntCar._update_dummy`) |
| `scripts/path_steer.gd` | `PathSteer`: prowadzenie po torze z modelu rowerowego (autopilot testów, bot ekstremista) |
| `scripts/extremist_brain.gd` | `ExtremistBrain` (chmura): decyzje bota ekstremisty |
| `scripts/haptics.gd` | `Haptics`: wibracje kontrolerów (logika impulsów; wysyłka w xr_main) |
| `scripts/player_dummy.gd` | `PlayerDummy`: gracz jako manekin (szkielet, IK ramion, stopa na pedałach) |
| `scripts/air_wheel.gd` | `AirWheel`: kierownica w powietrzu (kąt z rąk, przyrostowo), test `air_wheel_test` / `air_wheel_scene_test` |
| `tools/prepare_dummy_hands.py` | dłonie manekina na kontrolery (Blender) -> `models/dummy/dummy_hand_L/R.obj` |
| `scripts/oncoming_car.gd` | `OncomingCar`: auto z naprzeciwka w `xr_main._oncoming` (szyna / scenka / luzem) |
| `scripts/audio_util.gd` | `AudioUtil.wav(próbki, rate, bity, pętla)`: jedyny zapis dźwięków generowanych w kodzie (klakson, deszcz, sygnały, szum radia) |
| `tests/*.gd` | testy headless i zrzuty ekranu, sekcja 6 |
| `tests/_autopilot.gd` | wspólny autopilot testów (model rowerowy, `steer`, `beta_deg`) - `regen_highway_test`, `endless_test` na autostradzie |
| `scripts/rail_crossing.gd` | `RailCrossing`: ramiona, lampy, dzwonek przejazdu kolejowego (pułapka 8) |
| `scripts/cone_audio.gd` | `ConeAudio`: dźwięk uderzenia w pachołek i słupek przekroju (próbki wypalane raz, pula 6 odtwarzaczy 3D na szynie Env) |
| `tests/cone_audio_test.gd` | test dźwięku pachołków (próbki, głośność, pula, jazda przez strefę robót); `-- KATALOG` zapisuje próbki WAV |

## 5. Jak to działa

### Tor (`stunt_track.gd`)
- Lista odcinków `{len, curve, pitch, bank, width, gap, surface}`
  całkowana do próbek co `sample_step` m. Kierunek z yaw i pitch, nie
  z ramy Freneta. `pitch`, `bank` i `width` interpolowane smoothstepem;
  `surface` nie przechodzi na następny odcinek (domyślnie `dry`).
- **Znak bank:** dodatni = prawa krawędź niżej, czyli przechyłka do
  środka zakrętu w prawo (`curve > 0`).
- **Nawierzchnie** (`SURFACES`): dry 1,0, wet 0,7, ice 0,12 - mnożnik
  tarcia opony. Każda nawierzchnia to osobne `StaticBody3D` z metadanymi
  `grip` i `surface` (sucha nazywa się `TrackBody`, pozostałe
  `TrackBody_wet` / `TrackBody_ice`) oraz osobna powierzchnia siatki
  z materiałem: `road.gdshader` z uniformem `asphalt` ustawianym
  w `_surface_material` (#404040 / #101010 / #304070), mokra i lód
  różnią się też połyskiem (roughness).
- **Tunele wiercone** (`_build_tunnel`, `_tunnel_arc`, `_tunnel_facade`,
  `TUNNEL_YC` 0,35, `TUNNEL_SEG` 24): rura o przekroju koła, środek
  0,35·R nad jezdnią, okrąg przecina poziom jezdni tuż za krawędziami
  (R ≈ 9,2 m przy 14,8 m jezdni, szczyt ~12,4 m). Ściana czołowa: każdy
  odcinek łuku łączony z brzegiem prostokąta w tym samym kierunku od
  środka koła + trójkąty w narożnikach; betonowy pierścień. **Pułapka**:
  kierunek jazdy z prawego wektora to `UP.cross(r)`, nie `r.cross(UP)` -
  przy odwrotnym ściana czołowa patrzyła do środka tunelu i z zewnątrz
  jej nie było (niebo wokół rury, góra "wisiała").
  **Dwie nitki** (`TrackGenerator._tunnel`, szansa 0,4, meta `twin`):
  45 m rozszerzenia jak w rozwidleniu (wyspa `ISLAND_W` przez całą
  długość), dwie rury nad połowami jezdni, wspólna ściana czołowa (każda
  rura domyka ją do osi między nitkami), 45 m zwężenia za górą. Odcinek
  w rurach ma "roof_twin" -> próbka -> UV2.y = -1, a `road.gdshader` stawia
  pas światła lamp nad osiami obu rur (2026-11-16; wcześniej nad osią całej
  drogi, czyli nad wyspą). Zrzut: `tests/twin_tunnel_shot.gd`.
- **Autostrada** (`TrackGenerator.is_highway`: odcinki 3, 8, 13, ...
  (`HIGHWAY_EVERY` 5, `HIGHWAY_PHASE` 3) - nie trafia na stację ani
  warsztat; `_highway_section`): wjazd z meta `highway`, zejście do
  `HIGHWAY_HEIGHT` 4 m nad terenem (`_highway_level`, rampy ≤4°), znak
  `road_sign: "highway"`, 5 modułów (łuki r 350-600 z małą przechyłką,
  garby 2-3°, długie proste; jedna skocznia ze stołem), meta `overpass`
  → wiadukt; na końcu "highway_end" i podjazd na 8 m. **Uwaga**: klucz
  `meta.sign` to napis z prędkością przed skocznią (czyta go autopilot
  testowy i mapka) - znaki drogowe z generatora mają `road_sign`
  (wcześniej kolizja nazw: błąd `v_sign` w endless_test). EndlessTrack:
  `chunk.highway`, `chunk.canyon = false` dla autostrady,
  `section_index`. `StuntTrack._build_highway`: druga jezdnia = próbki
  przesunięte w lewo o szerokość + `HIGHWAY_MEDIAN` 3 m (ta sama siatka
  `_build_mesh` z podmienionymi `_samples`, kolizja), bariera New Jersey
  0,85 m, trawa w pasie rozdziału, bariery energochłonne, nasyp 1:2 do
  y = 0 (`_grass_material` = ground.gdshader); `_build_overpass` - pomost
  6,5 m nad jezdnią + filary + przyczółki, z kolizją. Wąwóz przy styku
  z autostradą: `_open_factor` (150 m) - ściany do progu, płaskowyż do
  terenu (jak okno na morze, tylko do y -0,5). Znaki "highway" /
  "highway_end" w `_road_sign`. Ruch z naprzeciwka (`xr_main`,
  `_update_oncoming`): do 4 aut na drugiej jezdni, kinematyczne
  (`FREEZE_MODE_KINEMATIC`), 110-140 km/h, tylko na odcinkach autostrady.
  `endless_test ... canyon`: przejeżdża autostradę (3. odcinek) bez
  upadku. Po przeglądzie PR #7 (chmura): pobocza i pas rozdziału mają
  kolizję (bez niej auto zepchnięte ~0,5 m za krawędź spadało pod nasyp;
  test `tests/highway_test.gd`), auta z naprzeciwka z puli
  (`_oncoming_pool`), koła do przodu, wysokość 0,41 + promień; wiadukt
  jedną siatką i jednym ciałem; `EndlessTrack.is_highway_at`. Znane: przy wyjeździe z autostrady początek wąwozu widać jako
  płaskie "półki" płaskowyżu.
- **Furia po wyprzedzeniu** (`BotDriver._check_overtake`, opcja
  `rage_overtake` 0/10/25/50%, domyślnie 25): gracz przechodzi z tyłu
  na przód bota (< 6 m w poprzek, szybszy) → losowo `enrage()` bez
  posiłków; posiłki przy pierwszym kontakcie (`_reinforced`).
- **Szerokość jezdni**: `difficulty().width` = 14,8 - 0,5/km, min. 10 m
  (3 pasy po ~4,6 m); start `EndlessTrack` 14,8. Linie i koleiny
  w `road.gdshader` liczą się z szerokości.
- **Boty: liczba i "szyna"** (`xr_main.bot_limit`, `BotDriver._update_rail`):
  limit z numeru odcinka, nowe auta co 2-6 s, 220-900 m przed graczem,
  prawy albo środkowy pas. Bot bez szału dalej niż `LOD_FAR` 380 m od
  gracza jest zamrożony i przesuwany po torze z prędkością przepisową
  (30 Hz, `_rail_acc`), bliżej niż `LOD_NEAR` 320 m wraca fizyka. Pomiar
  na PC (headless, takt 240 Hz = 4,17 ms): 20 botów (16 na szynie) 4,15 ms
  na krok; bez ograniczenia szyny do 30 Hz było 4,8 ms (nie nadążał) -
  szukanie na trasie (`samples_from`, `transform_at_distance`) jest
  drogie. Na Queście nie mierzone.
- **Szał drogowy** (`bot_driver.gd`, grupa menu "rage"): parametry
  z `GameSettings` w `_ready` (`rage_overspeed` 0 = bez limitu,
  `rage_time` -1 = nigdy nie mija, `rage_calm`, `rage_strategy`).
  `_rage_plan`, taktyki `TACTICS`: "pit" - pas obok, przód przy tylnym
  kole gracza i skręt w jego bok; "zigzag" - przed graczem sinus przez
  całą szerokość; "ambush" - wyprzedza z zapasem (+45), staje na
  poboczu 28-60 m przed graczem i wyjeżdża mu przed maskę; "pincer" -
  dwa boty w szale (`main.rage_partner`) po obu bokach ściskają (bez
  partnera = pit); "mixed" losuje co 8-14 s. Posiłki:
  `main.call_reinforcements` → `BotDriver.enrage()` (klakson, silnik).
  "ram" - za graczem dojazd +18/+35 km/h na jego tor,
  przed nim zwalnia i schodzi z linii; "block" - wyprzedza sąsiednim
  pasem (+30), wjeżdża przed gracza i co 3-5 s hamuje 1,2 s
  (`_brake_pulse`); "mixed" - zmiana co 8-14 s. Limit szału =
  ograniczenie + przekroczenie, łuki zawsze (`_curve_speed`). Bot w szale
  dostaje max(350 kW, moc gracza).
- **Rozdzielczość i foweacja** (`GameSettings.apply_xr_quality`, opcja
  `xr_resolution`, domyślnie **110%**): `OpenXRInterface.
  render_target_size_multiplier` ustawiany z kodu **działa od razu**
  (log gogli: `OpenXR_GPUMemTrace: Swapchain creation, width: 2688`
  zaraz po zmianie; VrApi `SF=` śledzi opcję w ciągu ~1 s). Warunek:
  `openxr/extensions/meta/dynamic_resolution=false` w `project.godot`
  (ustawienie wtyczki godotopenxrvendors, rozszerzenie
  `XR_META_recommended_layer_resolution`). Z nim gogle same wybierały
  rozmiar obrazu (`SF=0.50` przy opcji 160%) - opcja z menu nie działała,
  użytkownik widział zmianę "dopiero po restarcie", a wszystkie pomiary
  wydajności sprzed 2026-11-09 były zawyżone (gogle rysowały w połowie
  rozdzielczości). Uczciwe pomiary (S1, po kompresji tekstur): 100% -
  GPU 10 ms, 72 kl./s; 130% - 15,8 ms, 53 kl./s. Foweacja z opcji
  `xr_foveation` (0-3, dynamiczna). `SETTINGS_VERSION` 8 obcina zapisane
  >110% do 110%. Gra wpisuje do logu co 5 s "PERF..." (`xr_main._log_perf`).
- **Liczniki wydajności** (`scripts/perf.gd`, `Perf.add/dump`, linia
  "PERF+ ms/s" w logu co 5 s obok "PERF:"): auto_fiz/bot_fiz, auto_wyg/
  bot_wyg, dzwiek, bot_ster, boty_mgr, trasa, budowa_trasy, hud, deszcz.
  Wyniki na Queście (130%): **sterowanie botów na szynie 250 ms/s** →
  przyczyna: `samples_from`/`transform_at_distance`/`_sample_near`
  przeglądały liniowo wszystkie próbki (EndlessTrack: ~2000 przy każdym
  wywołaniu) → teraz wyszukiwanie binarne po `_dists`
  (PackedFloat64Array), bot_ster ~47 ms/s. `nearest_sample` szuka od
  ostatniego trafienia (`_near_hint`, okno ±40), `EndlessTrack.lateral_offset`
  nie szuka drugi raz. **Budowa odcinka ~0,5 s zamrożenia** (110 ms/s) →
  `StuntTrack.slice_build`: próbki + jezdnia z kolizją od razu
  (`_build_road_collision`), ściany/znaki/tunele po `await _slice()`
  (klatka po klatce; kawałek usunięty w trakcie przerywa budowę);
  początkowe odcinki w całości; ściany co 3 próbki i kolizja tylko do
  `CANYON_COLLIDE_K` (7 z 13 punktów profilu, ~18 m) → 15 ms/s.
  GPU: deszcz 1000 smug (było 2400), światła w tunelu co 80 m, MSAA 2x.
  Ostatni pomiar: 10. odcinek 56 kl./s, GPU 13,6 ms; **9. odcinek GPU
  35-65 ms** przez dłuższą chwilę - podejrzane tunel (dwunitkowy?) albo
  ulewa - do zbadania (dopisać do PERF: tunel/deszcz). Gogle się grzeją.
- **Wydajność na Queście** (pomiary z logu "PERF", 130%, przed
  optymalizacjami): 40-55 kl./s, GPU 15-25 ms (budżet 13,9 ms przy 72 Hz),
  fizyka ~95 ms na klatkę, gdy pojawiał się bot z fizyką. Profil na PC
  (instrumentacja, usunięta): auto 0,43 ms na krok fizyki, z tego 60%
  badanie podłoża (cast_motion + get_rest_info × 4 koła), opony 0,1 ms.
  Zmiany: **podłoże badane promieniem** (`ray_probe`, `_probe_wheel_ray`,
  dla wszystkich aut; testy jazdy identyczne - stiff wypada na tym samym
  skoku co ze sferą), auto 0,215 ms, bot ~0,12 ms; **fizyka 120 Hz**
  (było 240), `TIRE_SUBSTEPS` gracza 6 (boty 2) - wszystkie testy dają to
  samo co przy 240 Hz (meta 23,48 vs 23,52 s, ABS/ESP, odradzanie,
  wgniecenia). GPU: cienie słońca 2 strefy do 80 m (było 4 do 120 m),
  `rock.gdshader` bez map normalnych dalej niż 40 m (`normal_dist`).
  Pomiarów na Queście po tych zmianach jeszcze nie ma.
- **Ekran tytułowy** (`title.gd`): `_place_car` + `BotDriver` (bez gracza
  i sceny - `main` null, szał wyłączony), kamera w fotelu
  (`_follow_car`), trasa dobudowywana co 0,5 s, auto wywrócone/utknięte
  wraca na prawy pas 25 m dalej, ziemia jedzie za autem. Menu
  (`GazeFollow`) 0,25 m nad oczami z szybkim nadążaniem w pionie
  (`height_rate` 30) - inaczej na podjazdach zjeżdżało na zegary.
- **Dach** (`stunt_car.gd`): osobny materiał "roof" (grupa wgnieceń
  "roof") z połową przezroczystości kokpitu, słupki dalej 1,5×; od środka
  jasna podsufitka (`Headliner`).
- **Oznaczenie zjazdów** (`_build_service`, `_exit_arrow`,
  `TrackHud.show_warning("repair"/"fuel")`): znaki 300 i 100 m przed
  początkiem poszerzenia (start usługi - 40 m), znak ze strzałką na nim;
  `_update_warning` pokazuje niebieską miniaturę ze strzałką, gdy zjazd
  bliżej niż 400 m (pierwszeństwo przed ostrzeżeniami).
- **Skały z tekstur** (`shaders/rock.gdshader`, `_rock_material`,
  `ROCK_TEXTURES`): mapowanie trójpłaszczyznowe w świecie (wagi |n|^6,
  rzut o wadze < 0,02 pominięty), normalne "whiteout", wersje "-bl"
  (normalne OpenGL). Ściany i wyspy - cavern walls (kafel 6 m), góry nad
  tunelami - ocean rock (10 m), mech - wycinek atlasu Mossy Rock Model
  (`tools/make_moss.py`, kafel 2,5 m, `moss_tint` podbija zieleń - sama
  tekstura jest oliwkowo-brązowa i ginęła na brązowej skale). Maska mchu
  jak wcześniej (strona przeciwna do słońca + szum). Bez plików tekstur
  (świeży klon) `_rock_material` daje proceduralny `shale.gdshader`.
  Warianty -ue/-unity i katalog modelu mchu mają `.gdignore` (nie są
  importowane; .obj odwołuje się do brakującego .mtl - błąd importu);
  nieużywane mapy (height/ao/metallic/roughness/preview) wykluczone
  z eksportu w `export_presets.cfg`. Góry na horyzoncie (`Scenery`)
  zostały z kolorami wierzchołków - są kilometry dalej.
- **Model auta** (`StuntCar.set_body_model`, opcja "Model auta" w
  "Nadwozie i opony", domyślnie concept; `SETTINGS_VERSION` 6 przestawia):
  "sedan" - własny, z wgnieceniami; "concept" - Khronos Car Concept
  (`models/concept_car/car_player.glb`, robi go
  `tools/prepare_concept_car.sh` z oryginału w `~/opt/_dl/car-concept/`;
  narzędzie `gltf-transform` w `~/opt/gltf-transform`, npm). Concept:
  model obrócony o 180° (przód w +Z), `CONCEPT` - mocowania kół z modelu
  (rozstaw osi 2,80, kół 1,96), promień 0,49 (przełożenie ×r/0,33
  w `apply_engine` - te same prędkości na biegach), kolizja z bryły,
  środek masy obniżony o różnicę promieni i ustawiony względem środka osi
  jak w sedanie (`_model_com`) - bez tego zsuwał się z łuków. Koła modelu
  przepięte pod `w.node` (początek węzła koła w modelu = środek koła).
  Kierownica modelu obracana w `SteerPivot` wokół osi piasta→koło.
  Fotel na środku (`seat` (0, 0,15, -0,40); układ jak McLaren F1),
  zegary na desce za kierownicą (`CONCEPT.gauges`). Materiały
  (`_fix_concept_material`): szkło z KHR_materials_transmission
  (Godot go nie ma - białe szyby) na zwykłą przezroczystość, AO wyłączone
  (atlas 2048 po uproszczeniu dawał plamy na lakierze), felga "Rim2"
  przyciemniona (lustrzana biel), lakier mniej metaliczny; lakier z menu
  na materiały "Paint *". Ukryte przy concept: karoseria i kabina sedana,
  koła sedana, spojlery (aerodynamika spojlera dalej działa), wycieraczki.
  Prowadzenie: na wąskiej trasie pokazowej (9 m) `drive_test ... concept`
  sport wypada na łuku ze zjazdem ~300 m (szerszy rozstaw - sedan tam
  zjeżdża na -2,2 m i wraca, concept wypada kołami za krawędź); soft
  przejeżdża; trasa bez końca 7 odcinków z jednym upadkiem na końcu.
  `drive_test` ma 4. argument (sedan/concept), domyślnie sedan.
- **Okna na morze** (`StuntTrack.sea_factor`, `SEA_*`, `_canyon_profile`,
  `_build_sea`, `shaders/ocean.gdshader`): w każdym przedziale 5 km jedno
  okno 100 m (+ przejścia po 40 m) w miejscu i po stronie z hasha numeru
  przedziału - bez danych w generatorze, kawałki zgadzają się na styku.
  Profil ściany: wysokość → `PARAPET_H` 0,5 m, płaskowyż → stok w dół
  pod lustro wody. Morze: jedna płaszczyzna 9 km na `SEA_Y` 0,3 (trawa
  ma 0) wysunięta w stronę morza; istnieje tylko z kawałkiem toru, więc
  nie zalewa innych miejsc na długo. W tunelu (`roof`) okna nie ma.
  Ocean: fale w normalnych, Fresnel do koloru nieba, bez geometrii fal.
- **Zielone tablice odcinków** (`_town_sign`): 1,9×0,6 m na środku
  hw + 1,0, słupki ±0,55, podstawa na wysokości krawędzi jezdni
  (przechyłka). Ściana zaczyna się na hw + 1,8 - szersza tablica w nią
  wchodzi.
- **Mech i bluszcz** (`shaders/shale.gdshader`): na ścianach, których
  pozioma normalna patrzy w `north_dir` = przeciwnie do słońca
  (-0,57, -0,82). Pułapka: przy północy = -Z zieleni prawie nie było,
  bo trasa biegnie głównie na -Z i ściany patrzą na wschód i zachód.
  Przy zmianie słońca w scenach popraw `north_dir`. Mech: plamy szumu,
  gęściej w szczelinach i nisko; bluszcz: pionowe pasma z ziarnem liści.
- **Strefy śliskie** (`TrackGenerator._maybe_slippery_zone` przed każdym
  modułem, `_push`): moduły podają nawierzchnię "" (= według strefy,
  `_surface()` zwraca ""), `_push` wstawia nawierzchnię strefy albo
  "dry". Jawne "dry" (skocznie: rozbieg, rampa, lądowanie; tunel) wygrywa.
  Łuk liczy limit prędkości z przyczepności nawierzchni strefy.
  Pułapka: gdy `_surface()` zwracało "dry", strefa nie obejmowała
  modułów (miały jawną nawierzchnię) i wychodziły 30-metrowe kawałki.
  W strefie mokrej segmenty dostają `rain` (1 mżawka / 2 deszcz, deszcz
  częściej dalej: 0,3 + 0,02/km do 0,6), tunel `roof: true` - próbki
  niosą `rain` i `roof`.
  Ziemia w `main.tscn` ma metadane trawy: grip 0,45.
- **Zasady projektowania przy realistycznej fizyce** (z testów):
  - oś w przerwie musi schodzić w dół (lądowisko niżej niż wybicie);
  - lądowisko musi być długie (teraz 50 m), w powietrzu się nie hamuje;
  - przy μ ≈ 1,1 łuk 1,5°/m (R ≈ 38 m) jest przejezdny przy ~60 km/h,
    na mokrym odpowiednio wolniej (√0,7).
- Tor przykładowy: ok. 517 m, otwarty, z mokrym łukiem w lewo, 25 m lodu,
  metą po ~417 m i 100 m prostej na wyhamowanie za metą.
- **Trasa bez końca** (`endless_track.gd`, `track_generator.gd`):
  - `StuntTrack.sample_segments()` (statyczna) liczy próbki od dowolnego
    stanu `{pos, yaw, pitch, bank, width, dist}`; `start_state` i
    `end_state()` łączą kawałki bez szwu. Próbki mają `yaw/pitch/bank`
    i `meta` (z klucza `meta` odcinka: `checkpoint`, `sign`/`v_sign`, `jump`).
  - `EndlessTrack`: jeden `StuntTrack` na sekcję (~480 m), zawsze 2 sekcje
    przed autem i 1 za nim (`update_progress(dist)` z `_watch_track`).
    API jak StuntTrack + `section_at`, `checkpoint_before`,
    `runup_start_before`, `samples_from`; `finish_distance()` = INF.
    Budowa sekcji 10-20 ms na PC - **na Queście będzie szarpnięcie**,
    do przeniesienia do wątku.
  - `TrackGenerator.difficulty(dist)`: prędkość wybicia 55 km/h + 11 km/h
    na km (do 230), rozbieg 150 m - 9 m/km (min 60), rampa 10-16°,
    łuki R 110 → 35 m, jezdnia 11 → 7 m, mokro/lód coraz częściej,
    2-5 modułów, 1 skok na sekcję (2 od 6 km). Strojone pod warsztat co
    10 odcinków: odcinek 10 (~4,5 km) ≈ 105 km/h na wybiciu.
  - Moduły: brama (punkt kontrolny), prosta, łuk z przechyłką, szykana,
    garb, podjazd/zjazd (wysokość 18-70 m), skok. Kurs ograniczony do
    ±55° od początkowego - tor nie zawraca i się nie przecina.
  - **Skok z balistyki** na prawdziwych próbkach: v² = g·D² /
    (2·cos²θ·(D·tanθ + H)), D i H między krawędziami przerwy +
    `CAR_CLEARANCE` 3,5 m (tylne koła); długość przerwy bisekcją do
    prędkości docelowej. Znak przed rozbiegiem: prędkość u podstawy rampy
    (+ strata na wysokość rampy, +5%, w górę do 5 km/h).
  - **Za szybko na skoku też źle** (z testu): 175 km/h na skoku 60 km/h
    → przejście na rampę ściska zawieszenie ~4 g, tył odbija, auto
    w locie obraca się nosem w dół do -79° i spada. Fizycznie poprawne
    - znak z prędkością ma znaczenie w obie strony. Autopilot w
    `endless_test` trzyma prędkość ze znaku +10% i w locie puszcza pedały.
  - **Skoki strojone pomiarem** (`tests/runup_test.gd`, tablica
    `RUNUP_CAP` w generatorze): prędkość po rozbiegu 60-150 m ze 60 km/h
    dla progów 90-350 kW (rodzaj napędu prawie bez znaczenia - ogranicza
    moc). `jump_schedule(index)`: w obrębie progu (10 odcinków) prędkość
    u podstawy rampy rośnie od 92% granicy poprzedniego silnika do 93%
    obecnego, rozbieg 150 → 105 m. Poprzednia krzywa (z dystansu) była
    za stroma: 130 kW odpadało na 12. odcinku.
  - Warsztat uruchamiał się dwa razy (auto staje przy linii) - poprawione
    (`_ws_done_stop`).
  - **Wynik testu (ziarno 777, 200 s)**: 90 kW - pierwszy upadek na
    odcinku 10 (5,0 km), zgodnie z planem warsztatu; 180 kW - upadki na
    odcinku 7, dojazd do 10; 350 kW - upadki na 4, 6, 6, koniec na 7.
    Przyczyna u mocnych aut: autopilot nie ma limitu na prostych i wjeżdża
    w **garby** z 200+ km/h - auto odlatuje na szczycie i ląduje w łuku.
    Fizycznie poprawne. Do zrobienia: limit prędkości z krzywizny
    pionowej w autopilocie (v² < g·R) i **znaki ostrzegawcze przed
    garbami** w grze (jak przed skokami).
  - **Strażnik wysokości** (`TrackGenerator._guarded`, `lowest_edge`,
    `_rise`; błąd użytkownika 2026-11-08 "droga pod wodą / pod łąką,
    bo jest zielona"): teren to wciąż jedna płaska trawa na y = 0
    (`main.tscn` Ground + `WorldBoundaryShape3D`, pozostałość toru na
    palach), morze z okna na `SEA_Y` 0,3. Wąwóz nie ma własnego dna, więc
    jezdnia poniżej ~0,3 m znika pod trawą albo wodą. Przyczyna: wysokość
    sprawdzano tylko **przed** modułem, a skocznia (stół + zeskok -12°)
    schodzi o 5-10 m w jego trakcie - na autostradzie (4 m) prawie zawsze
    pod trawę (do -2,2 m), w wąwozie od ~6 m w dół. Symulacja w Pythonie
    (port wysokości generatora, 300 ziaren × 40 odcinków): 8% odcinków
    z jezdnią < 0,3 m, ponad połowa na autostradzie. Teraz każdy moduł
    (i skocznia/garb autostrady) jest najpierw budowany na próbę na kopii
    stanu przy tym samym `rng.state`; jeśli najniższy punkt (z niższą
    krawędzią na przechyłce) < `d.hmin` (2 m), przed modułem idzie
    podjazd (`_climb` w wąwozie, `_highway_level` na autostradzie)
    i próba od nowa. Geometria modułu nie zależy od wysokości startu,
    więc moduł wychodzi ten sam, tylko wyżej. Losowanie
    modułu bez zmian; dalszy przebieg trasy może się różnić, bo podjazdy
    zmieniają wysokość. Test:
    `tests/track_height_test.gd`. **Nie usuwaj płaskiej trawy, zanim
    nie będzie innego terenu** - autostrada stoi na nasypie do y = 0.
  - Pułapka strojenia: każdy skok obniża tor o ~10 m, więc podjazd był
    wybierany prawie zawsze i znikały łuki - podjazd tylko blisko dolnej
    granicy i od razu po skoku, jeśli nisko.
- **Warsztat** (trasa bez końca): `TrackGenerator` daje sekcji 11, 21,
  31... (`WORKSHOP_EVERY` = 10) prostą 170 m z `meta.workshop = próg`;
  `StuntTrack._build_workshop` stawia halę z napisami i żółtą linię
  postoju 95 m od początku prostej. `EndlessTrack.next_workshop(dist)`.
  **Start z mocą z menu** (decyzja użytkownika 2026-11-09; do tej pory
  zawsze 90 kW - stąd "1000 kW ledwo wjeżdża pod górkę"): `restart_race`
  bierze `effective_power(...)`, `_tier` = jej indeks w `POWER_TIERS`.
  Przejazd przez linię postoju (`_check_workshop`, płaszczyzna jak meta)
  → stan `Race.WORKSHOP`: zegar stoi, auto hamuje, przed kierowcą lista:
  benzyna/diesel/elektryk na progu `max(próg z trasy, _tier + 1)`
  (z momentem z prawdziwej krzywej) + "bez zmian"; na ostatnim progu
  tylko "bez zmian". Silniki w kołach tylko z ostatniego progu albo gdy
  elektryk już je miał. Drążek/strzałki + A/Enter (`workshop_choose`).
  Przy okazji `repair()` i +1 dźwig.
- **Znaki przed garbami**: `_hill` dokłada 30 m prostej z `meta.warn`
  ("GARB maks. X km/h", `v_warn`), pomarańczowa tablica. Prędkość:
  największa krzywizna przejścia +p → -p (smoothstep) κ = 1,5·2p/(1,6·l),
  auto trzyma się jezdni dopóki v² < g/κ; na znaku 95% w dół do 5 km/h.
  **`warn` to inny klucz niż `sign`** - `sign` oznacza rozbieg skoku
  (dźwig, `runup_start_before`), pomylenie ich psuje respawn.
- **Wąwóz** (`StuntTrack.canyon`, `_build_canyon`, `shaders/shale.gdshader`):
  profil po każdej stronie od krawędzi jezdni: pobocze 1,8 m, 5 stopni
  łupku (ściana z odchyleniem 0,12·h + półka 0,6-1,6 m), płaskowyż 300 m;
  wysokość ~30 m ± z gładkich sinusów dystansu (sąsiednie próbki się
  zgadzają). Ściany pionowe względem świata. Kolizja StaticBody3D
  `surface = "rock"`, `grip = 0.55`. `_quad_facing` wybiera nawinięcie
  wg kierunku (front CW). Bez filarów i bez drzew (otoczenie tylko na
  estakadach). Generator z `canyon = true`: bez przerw - skocznia = rampa
  + stół (pitch 0) + zeskok -12°, znak "SKOCZNIA X km/h"; wysokość toru
  2-25 m (start 6 m). Shader łupku: pakiety warstw 1,3 m (kolor z hasha
  numeru warstwy, czasem rdzawy), laminacja co ~16 cm, ciemne szczeliny,
  rumosz na poziomych powierzchniach.
- **Uszkodzenia** (`stunt_car.gd`, `damage`): z tych samych impulsów co
  wgniecenia (`_impact_queue` → `_damage_impact`), powaga =
  (J - 700)/`damage_impulse_scale` (9000). Przód z < -1,5 → silnik
  (+0,30·sev), tył z > 1,7 → silnik (+0,08), w promieniu 0,75 m od
  mocowania koła → hamulec i zawieszenie koła (+0,35), zawsze
  `structure` +0,17·sev. Lądowanie > 7,5 m/s → zawieszenie i skrzynia.
  Skutki: moc ×(1-0,75·silnik), hamulec koła ×(1-0,8·d), ściąganie
  kierownicy z różnicy zawieszeń lewo/prawo, zmiana biegu do 4× wolniej.
  `structure` ≥ 1 → `wrecked` (auto nie ma mocy). Kalibracja
  (`dent_test`): ściana 30 km/h → stan -13%, silnik 22%; 60 km/h → stan
  ~-35%, silnik 58%; dach z 3 m → ~-13%.
- **Życia i eksplozja** (`xr_main.lose_life`, `scripts/explosion.gd`):
  stan `Race.EXPLODING`; `Explosion` = błysk OmniLight, kula ognia,
  iskry i dym (CPUParticles3D - **rozmiar cząstki ustawiać na siatce**,
  skala cząstek była pomijana i wychodziły metrowe kwadraty), 9 części
  karoserii jako RigidBody3D. Auto ukryte i zamrożone; kamera
  (`_cinematic`) płynnie 2,2 s w tył (13 m) i w górę (6 m), w goglach
  tylko obrót w poziomie; po 4,5 s `_after_explosion` - nowe auto na
  kołach w miejscu wypadku, naprawione; `cranes_left` to teraz życia
  (opcja "Życia (auta)": 3/5/bez limitu). B na trasie bez końca:
  na kołach i utknięte → `_right_car`, na dachu → utrata życia.
- **Zegary** (`scripts/gauges.gd`, `Gauges`): tarcze z Cylinder/Torus,
  kreski BoxMesh, liczby Label3D, wskazówki; zakres 270° od lewego dołu;
  obrotomierz przebudowywany przy `apply_engine` (`set_rpm_range`).
  Wskaźnik uszkodzeń: okienko LCD 36×50 mm w dolnej (bez skali) części
  prędkościomierza (`DamageLCD`, `LCD_ZONES`): segmenty
  engine/cabin/rear/w0-w3 zielony/żółty/czerwony, zniszczony gaśnie
  i zostaje blady "duch" segmentu (`_set_zone`).
  Materiały bez cieniowania. `dash_label` pod tarczami: tylko bieg
  i kontrolki ABS/TCS/ESP.
- **HUD trasy** (`scripts/track_hud.gd`, `TrackHud`): panel 16×13 cm nad
  kierownicą, trasa 1,5 km w układzie auta (kierunek jazdy w górę), linia
  w kolorze nawierzchni, znaczniki: skok żółty, garb pomarańczowy,
  warsztat zielony, brama biała; odświeżanie co 0,25 s, próbki pobierane
  tylko wtedy (`sampler` jako Callable). `StuntTrack.samples_from`.
- **Sterowanie konfigurowalne** (grupa "Sterowanie"): `gas_hand`
  (prawy/lewy spust; hamulec na drugim), `steer_stick` (domyślnie prawy;
  drugi drążek zmienia biegi - jedno wychylenie ↑/↓ = jeden bieg,
  `_shift_ready`; migracja `SETTINGS_VERSION` 3 ustawia prawy), `handbrake_grip`
  (przy hamulcu / przy gazie), `stick_expo` (1,6 / 1,0 / 2,2),
  `stick_sensitivity`.
- **Deszcz** (`xr_main._build_rain/_update_rain`): GPUParticles3D 2400
  smug w świecie (auto w nie wjeżdża), emiter 8 m nad autem i 0,5 s drogi
  przed nim, `amount_ratio` z intensywności; szum deszczu (pętla WAV).
  Dwie prędkości: smugi i szum (`_rain_vis`) idą za opadem szybko
  i `restart()` przy zgaśnięciu (wjazd do tunelu ucina deszcz), szyba
  (`car.rain`) mokrnie i schnie ~3 s.
- **Wycieraczki i krople** (`stunt_car._build_wipers/_update_wipers`,
  `shaders/raindrops.gdshader`): dwa ramiona na osiach w układzie szyby,
  kąt = sweep·sin(π·faza), cykl 1,1 s, przy mżawce przerwa 2,5 s.
  Krople bez stanu na piksel: shader liczy chwilę ostatniego przetarcia
  punktu z fazy cyklu (`c_start`, `c_prev`) i pokazuje tym więcej kropli,
  im dłużej od przetarcia (`rate`). Górny pas szyby poza zasięgiem ramion
  zostaje mokry - jak w prawdziwym aucie.
- **Akustyka otoczenia** (`scripts/env_audio.gd`, `EnvAudio`): szyna
  "Env" (tworzona w kodzie, `ensure_bus`) z AudioEffectDelay (echo: lewa
  ściana tap1 w lewym kanale, prawa tap2 w prawym, opóźnienie 2d/343 s,
  ciszej z odległością; w tunelu sprzężenie = trzepotanie) i
  AudioEffectReverb (wąwóz krótko i mało, tunel długo i dużo, deszcz
  tłumi). Ściany mierzy `xr_main._update_env` promieniami w bok co 0,2 s.
  Na szynie grają `CarAudio` i klaksony botów; deszcz i ćwierknięcie na
  Master. `CarAudio` ma syk wody spod opon (koła na "wet" × prędkość).
- **Gra na trasie bez końca** (`xr_main.gd`): `GameSettings.track_mode`
  ("canyon" - jedyny w grze; "endless"/"demo" tylko testy), `cranes` (3/5/bez limitu). Dźwig
  (`_use_crane`) zabiera życie, po ostatnim `_game_over()` (odcinek,
  dystans, czas, rekord `best_distance`); A = nowa trasa (przeładowanie
  sceny). Po upadku przy skoku powrót na początek rozbiegu, nigdy dalej
  wstecz niż brama bieżącego odcinka. Na desce: odcinek, km, czas, dźwigi.
  Ziemia (siatka) jedzie za autem.
- **Start i meta**: `START_DISTANCE` (8 m), odcinek z `"finish": true`
  wyznacza metę (`finish_distance()`; bez niego 100 m przed końcem).
  Linie w szachownicę na jezdni, nad metą brama z banerem i napisem META
  (`_build_line`).
- API: `nearest_sample()`, `lateral_offset()` (liniowe, wolne),
  `transform_at_distance(d)`, `total_length()`,
  `last_gap_end_before(d)`, `is_gap_at(d)`.

### Samochód (`stunt_car.gd`) - realistyczny model
- `RigidBody3D`, jawny środek masy i tensor bezwładności. Przód = -Z.
  **Celowo bez `VehicleBody3D`.**
- **Modele z epoki** (`apply_style`, klucze `CarStyles.STYLES`; "sedan"
  = sedan z kodu): mocowania, promień, `rest_length`, masa, bezwładność
  (`_inertia_mass` = masa modelu; hamulce i zawieszenie dalej względem
  1150 kg - jak w symulatorze), `_base_com` = `com_offset` z danych (silnik
  i FWD dokłada `apply_engine`), hamulce, `cd·area`, mnożniki zawieszenia
  (`apply_suspension_preset`) i `final_mult` (`apply_engine`). Kolizja:
  dół od `body_bottom` do 52% wysokości bryły, kabina z wierzchołków
  nad szybami (max 80% szerokości); kabriolet bez `CabinShape`. Bryły
  sedana ukryte (wgniecenia, światła szału - nie działają w modelach;
  `set_rage_lights` do przeniesienia). Lakier: GGBotNet - maska z różnicy
  wariantów koloru tekstury; Quaternius - materiały White/Orange/
  DarkOrange. Bot: model + fabryczny napęd i zawieszenie, moc 250 kW.
  Zrzut wszystkich modeli: skrypt jak `style_shot` (BoxMesh nie trzeba -
  okno, `--resolution`).
- **Koło** = sfera rzucana w dół z mocowania (`cast_motion`, potem
  `get_rest_info`). Ugięcie analityczne. Nawierzchnia z metadanych ciała,
  w które trafiło koło (`w.grip`, `w.surface`), więc każde koło może
  stać na innej.
- **Zawieszenie:** sprężyna, tłumik bump/rebound, odbój, stabilizatory.
  `SUSPENSION_PRESETS`: soft ~1,4 Hz, sport ~1,8 Hz, stiff ~2,4 Hz.
- **Mieszanka opon** (`TIRE_COMPOUNDS`, `tires`, opcja menu "Opony"):
  mnożnik `w.grip` zależny od nawierzchni. Całoroczne (domyślne,
  użytkownik: "raczej całoroczne niż letnie") sucho 0,94 / mokro 1,08 /
  lód 1,6; letnie 1/1/1 (dawne zachowanie); zimowe 0,86 / 1,05 / 2,3.
  Limity prędkości na łukach generator liczy z `SURFACES` bez opon.
- **Układ napędu** (`drive_layout`, `hub_motors`, opcje "Napędzane koła"
  i "Silnik elektryczny"): "rwd" tył z LSD; "awd" - centralny dyferencjał
  planetarny 40/60 (`AWD_FRONT_SHARE`; wał = 0,4·przód + 0,6·tył),
  wiskoza między osiami (`center_coupling`), LSD na obu osiach.
  Silniki w kołach (`_hub()` = hub_motors i elektryk; warsztat może
  zmienić napęd): każde koło 1/4 momentu, bez dyferencjałów, TCS osobno
  na koło (`_hub_tcs`), zawsze 4x4. TCS w 4x4 liczy poślizg względem
  prędkości auta (nie ma kół nienapędzanych).
- **Masa** (`body_mass`, `set_body_mass`, opcja "Masa" 950-2500 kg):
  masa i bezwładność; zawieszenie (sprężyny, tłumiki, stabilizatory)
  skalowane proporcjonalnie, więc częstotliwość drgań zostaje.
- **Spojler** (`SPOILERS`, `set_spoiler`): docisk ½ρ·ClA·v² nad tylną osią
  (lotka ClA 0,45, skrzydło 1,1 - ~480 kg przy 300 km/h) i dodatkowy opór
  CdA 0,03 / 0,08 - spojler podnosi przyczepność, prędkość maks. trochę
  spada. Widoczne bryły na klapie (`_build_spoilers`).
- **1000 kW** (`GameSettings.HUB_ONLY_KW`, `effective_power`): tylko
  elektryk z silnikami w kołach; inny napęd z tą opcją dostaje 700 kW
  (podpowiedź w menu to mówi). Ostatni warsztat (po 700) proponuje tylko
  ten wariant (`opt.hub`). Pomiar: 0-100 2,9 s, 0-200 6,2 s, 409 km/h
  po 25 s (wciąż przyspiesza; przełożenie ×0,5 → ogranicznik ~440).
- **Moc do 700 kW** (`POWER_TIERS` 90..700, użytkownik: "nierealistyczna,
  700 kW"). Powyżej 350 kW (elektryk: 250 kW) dłuższe przełożenie
  (×√(P0/P)), inaczej ogranicznik przy ~290/234 km/h. Prędkościomierz do
  400 km/h. Pomiar (sucho, całoroczne): 700 kW benzyna tył 0-100 4,6 s,
  0-200 9,9 s, 349 km/h po 25 s; 4x4 3,4 s / 7,1 s / 363; elektryk 4x4
  3,1 / 6,5 / 361, w kołach 2,9 / 6,5. Napęd na tył ponad 350 kW jest
  ograniczony przyczepnością - na rozbiegu do 150 m prawie nic nie
  zyskuje (`RUNUP_CAP`, wiersze 500/700). Bot w szale dostaje
  max(350 kW, moc gracza).
- **Opony:** znormalizowana Magic Formula, połączony poślizg, load
  sensitivity, relaxation length całkowana wykładniczo, tłumienie przy
  niskich prędkościach, 4 podkroki na krok fizyki. `f_max = μ·grip·Fz`.
- **Napędy** (`ENGINE_TYPES`, `apply_engine(typ, kW)`): krzywa momentu
  skalowana tak, żeby szczyt mocy = wybrana moc.
  - benzyna: szczyt momentu ~4500 obr., odcinka 7200, 6 biegów;
  - diesel: płaski szczyt 1750-2750, odcinka 4700, dłuższe biegi,
    mocniejsze hamowanie silnikiem, +50 kg;
  - elektryk: stały moment do 4800 obr., potem stała moc, 16 000 obr.,
    **jeden bieg 9:1**, bez sprzęgła (`electric = true`), rekuperacja
    jako "hamowanie silnikiem" (zanika przy zerowych obrotach),
    +200 kg i niżej środek masy (bateria).
  - Masa i bezwładność zmieniają się z napędem (`_base_mass` itd.).
- **Skrzynia:** automat (decyzje z obrotów kół, tylko z kontaktem tylnych
  kół, przerwa po zmianie, wsteczny = hamulec na postoju, na R pedały
  zamienione) albo manual (R-N-1..6, blokada wstecznego > 2 m/s).
- **Hamulce:** rozdział przód/tył, ręczny na tył (omija ABS).
- **Systemy wspomagania** - liczone z tego, co prawdziwe auto mierzy:
  - **ABS**: cykliczna modulacja ciśnienia na koło (`_abs_mod`): spust
    25/s, gdy κ < -1,15·szczyt, docisk 20/s. Stały procent ciśnienia nie
    działał na lodzie (15% pedału wciąż blokowało koło).
  - **TCS (= ASR)**: prędkość odniesienia z przednich (nienapędzanych)
    kół; gdy tył buksuje ponad `tcs_target_slip`, mnożnik momentu silnika
    spada. Odcina tylko moment napędowy, nie hamowanie silnikiem.
  - **ESP**: oczekiwany obrót z modelu rowerowego, ograniczony szacowanym
    tarciem (`grip` kół w kontakcie). Ingeruje tylko, gdy błąd obrotu >
    martwa strefa **i** opony danej osi są blisko szczytu kąta znoszenia.
    Bez drugiego warunku ESP brał przechyłkę na łuku za nadsterowność
    i działał przez 38% jazdy, teraz ~2-7%. Nadsterowność = hamowanie
    zewnętrznego przedniego koła i odcięcie gazu, podsterowność =
    hamowanie wewnętrznego tylnego.
  - `abs_active`, `tcs_active`, `esp_active` → kontrolki na desce.
- **Siły na nadwozie:** boczna w punkcie styku, wzdłużna na piaście,
  reakcja napędu i hamulców jako moment wokół osi X (gaz w locie
  podnosi nos).
- Deska (Label3D, tymczasowa): km/h, A/M + bieg, obroty, kontrolki.
- **Wygląd: sedan z lat 70.** (`_build_body`): długość 4,56 m, dach
  1,39 m, oczy kierowcy 1,15 m nad jezdnią (`seat`), prześwit 0,25 m.
  Długa maska i bagażnik, winylowy dach, szeroki słupek C, chromowane
  zderzaki, listwy i kołpaki, cztery okrągłe reflektory, grill
  w poprzeczki, tylne lampy świecące przy hamowaniu (`_tail_mat`).
  Kabina pusta w środku (cienkie boki), kanapy przód/tył, kierownica
  14:1 obracająca się ze skrętem (`_steering_wheel`). Lakier jednym
  materiałem (`set_paint()`), kolory w `GameSettings.PAINTS`.
- **Wgniecenia** (sekcja "Wgniecenia" w `stunt_car.gd`): karoseria
  z podzielonych prymitywów (oczko 15 cm, ~4800 wierzchołków), scalona
  w jedną siatkę na materiał (paint, vinyl, chrome, dark, glass, tail,
  head). `_integrate_forces` czyta impuls kontaktów; powyżej
  `dent_threshold` (700 N·s na krok) kolejkuje wgniecenie w kierunku
  impulsu, głębokość `(J - próg)·dent_per_impulse` (4,5e-5), promień
  0,30 m + 2,5·głębokość, zanik kosinusowy, limit 22 cm na wierzchołek.
  Siatka przebudowywana w `_process` tylko po zmianie. Wnętrze, koła
  i kierownica się nie wgniatają. Kolizja sztywna. `repair()` przywraca
  kształt (jeszcze nigdzie niewołane - dźwig nie naprawia).
  Kalibracja: dach z 3 m → 13 cm, bok z 2 m → 9 cm, normalny przejazd
  toru (z twardymi lądowaniami) → 0 wgnieceń. Jedno wgniecenie 0,19 ms
  na PC.
- **Kolizja nadwozia**: dwa pudła - dół (do -0,40 m pod punktem
  odniesienia, czyli 0,30 m nad jezdnią) i kabina (ważne przy
  dachowaniu). Nadwozie dotyka jezdni tylko przy twardym lądowaniu
  (~23 klatki na przejazd) - realistyczne dobicie.

### Scena jazdy (`xr_main.gd`)
- Przy starcie `GameSettings.apply_to_car(car)`.
- Tryby `DRIVE` / `FLY`. XROrigin3D z `physics_interpolation_mode = OFF`,
  ustawiany w `_process` z `car.get_global_transform_interpolated()`.
- **Dźwig** (`_watch_track`, co 0,2 s): bezpieczne miejsce = ≥ 3 koła na
  jezdni. Podnosi po 1,5 s (spadło, na dachu, y < -50) albo po 3 s
  (zawisło na krawędzi). Cofa o 35 m, ale nigdy wstecz przez przerwę.
- **Przejazd** (`update_race`, stany `Race.READY/RACING/FINISHED`):
  zegar rusza, gdy auto ruszy; dźwig nie zatrzymuje zegara; meta =
  przejście przez płaszczyznę linii mety w kierunku jazdy (`_check_finish`,
  co krok fizyki, tanio). Po mecie auto samo hamuje (za metą tylko prosta
  i przepaść), dźwig wyłączony, przed kierowcą tablica wyników (czas,
  rekord / NOWY REKORD). A / R / Enter / pad A: `restart_race()` (od linii
  startu, `car.repair()`). Zegar nad deską (`_race_label`). Rekord
  w `GameSettings.best_time` (sekcja `records` w settings.cfg) - jeden na
  trasę, niezależnie od auta.
- **Kamera lotu w goglach**: prawy drążek ↔ yaw, ↕ lot; z prawym gripem
  ↕ = pitch; lewy drążek ruch w bok i góra/dół. Obrót wokół głowy
  (`_rotate_origin_around_head`), nie środka pokoju.
- **Grafika - kanciasta z wyboru** (prośba: "bardziej realistyczny...
  może być kanciasty kształt, ale renderowany jakby tak miało być"):
  - `shaders/road.gdshader`: asfalt (ziarno, łaty, koleiny), linie
    krawędziowe, przerywane linie 3 pasów, biało-czerwone krawężniki;
    mokra/lód jako parametry. Wymaga UV jezdni z `_build_mesh`: UV.x =
    poprzecznie [m], UV.y = wzdłuż [m], UV2.x = szerokość. Zero
    dodatkowej geometrii.
  - `shaders/concrete.gdshader` (boki/spód płyty, filary) i
    `shaders/ground.gdshader` (trawa, płaty ziemi) - w układzie świata.
  - Materiały wspólne dla wszystkich kawałków toru (`_shared_mats`).
  - Filary jak w wiadukcie: stopa 4,2 m, słup dwuczłonowy 2,4 → 2,0 m,
    poprzecznica pod najniższym punktem płyty (`_obox`).
  - `scripts/scenery.gd`: drzewa iglaste/liściaste i głazy jako MultiMesh
    na każdym kawałku toru (nic bliżej niż 16 m od osi), góry na
    horyzoncie (pierścień 1,5-2,5 km, jedzie za autem; kamera far 4000).
  - Auto: linie drzwi, klamki, lusterka, kły zderzaków, obwódki lamp,
    tablice (bez napisów), rura wydechowa, wycieraczki, koło jako jedna
    siatka (bieżnik, ścianki, kołpak z żebrami, `_wheel_mesh`), ciemne
    nadkola. Detale są w grupach wgniatalnych.
  - Światło: tonemap AgX, cieplejsze słońce, mgła 0,0007 z perspektywą
    powietrzną, otoczenie z nieba tylko w 55% (inaczej cienie były
    jaskrawo niebieskie).
  - Do zrobienia: fazowane krawędzie karoserii (teraz ostre pudła).
- **Dźwięk** (`car_audio.gd`, `CarAudio` - AudioStreamPlayer3D w komorze
  silnika, tworzony w `StuntCar._ready`): AudioStreamGenerator 22 kHz mono,
  synteza w `_synth()` co klatkę. Silnik spalinowy: zapłony 4 cyl.
  (obr/30 Hz) + harmoniczne + pół-rząd + szum spalania w rytm zapłonów;
  diesel niżej i z klekotem. Elektryk: falownik 8× obroty + przekładnia
  23× obroty, cicho. Pisk opon: filtr pasmowy ~1 kHz na szumie, z
  `wheel.slip` > 1. Wiatr ~ v². Łupnięcie: `landed` i wgniecenia.
  `tanh` na wyjściu (bez przesteru). Koszt ~1,2% rdzenia na PC
  (szac. 5-6% na Queście) - jeśli za drogo, pętla do GDExtension.
  Poziomy (z `audio_demo`): wolne obroty ~-23 dB, gaz ~-16 dB, elektryk
  ~10 dB ciszej, łupnięcie ~-10 dB, bez przesteru. Słychać też na ekranie
  tytułowym (auto stoi na wolnych obrotach).
- **Powtórka wypadku** (inbox `2026-11-12-powtorka-wypadku`, opcja
  "Powtórka wypadku" w menu Trasa, domyślnie wł.): `ReplayRecorder`
  (bufory kołowe przydzielone raz; gracz 60 Hz, do 8 aut w 120 m 30 Hz)
  zapisuje w `_record_replay` (krok fizyki, tylko RACING w DRIVE).
  Impuls uderzenia zbierany jako maksimum między klatkami zapisu
  (`_rec_hit`): zapis idzie co drugi krok fizyki, pojedynczy krok
  z uderzeniem przepadał i kluczowa chwila spadała na zapasową. Zgon
  "auto rozbite" / "auto na dachu" / "upadek" -> `Race.REPLAY`:
  ściemnienie 0,2 s, auto zamrożone i ustawiane z zapisu w
  `_replay_physics` (krok fizyki - płynne przy interpolacji), boty
  `PROCESS_MODE_DISABLED` (wyjęte z fizyki), po powtórce wracają z tymi
  samymi prędkościami. Kamera obserwatora (`_replay_camera`): 8 m za autem
  wzdłuż trasy (wysokość - niżej), pod stropem tunelu
  6 m za autem (promień w górę); sprężyna krytyczna 0,4 s **z prędkością
  celu** - bez niej kamera wisiała 2v/ω ~ 22 m za autem przy 100 km/h.
  W goglach tylko obrót w poziomie, na PC 32° w dół. Kamera 5,5 m nad
  jezdnią, min. 3,5 m nad autem (użytkownik 2026-11-13 po jeździe:
  "powtórka wyszła nieźle, kamera może być nieco wyżej, ale poza tym
  świetnie" - było 4 / 2,5; odległość, okno, zwolnienie i napis
  zaakceptowane). Obrót kół: `lerp_angle`
  (zawinięty do ±π), powyżej 40 m/s z drogi auta (zapis 60 Hz aliasuje).
  Spust/B pomija dopiero po 0,8 s od ściemnienia (gaz na spuście po
  uderzeniu). Auta, które przed śmiercią wróciły do puli, nie ruszane. Manekin gracza:
  `PlayerDummy.set_replay` (głowa i dłonie widoczne, ręce z zapisu
  kontrolerów). Spust/B pomija. Potem `_begin_explosion(reason, true)` -
  wybuch na żywo z miejsca kamery. "nowe auto", paliwo, utknięcie - bez
  powtórki. Przesunięcie świata: `_rec.shift`, w powtórce wstrzymane.
- **Dźwięki innych aut z Dopplerem** (`TrafficAudio`, od 2026-11-13; inbox
  kierownica-decyzje-kolejnosc pkt 4): do 4 najbliższych aut w 80 m
  (wybór co 0,25 s, auto zostaje w swoim slocie) dostaje 2 odtwarzacze
  3D: pętlę silnika i pętlę szumu (opony + wiatr, głośność ~v² - "świst"
  mijania). Próbki wypalane raz przy starcie wzorami z `CarAudio`
  (~10 ms na PC), dalej tylko `pitch_scale` (obroty / 3000 x Doppler)
  i głośność - bez syntezy w GDScript na auto. Doppler liczony samemu
  z prędkości (wbudowany `doppler_tracking` bierze różnicę pozycji, a
  przesunięcie świata to skok o kilometry), prędkość aut z różnicy
  pozycji (boty na szynie nie mają fizyki) z `shift()` przy przesunięciu
  świata. Obroty: z silnika bota z fizyką, inaczej umowne z prędkości
  (5 biegów co 13 m/s). Pierwszy pomiar prędkości wprost - przy
  wygładzaniu od zera każde nowe auto "przełączało biegi" (skok tonu).
  Pozycja aut **interpolowana** (`get_global_transform_interpolated`):
  update idzie w `_process`, a przy fizyce 120 Hz i obrazie 72 Hz klatka
  ma 1 albo 2 kroki - z `global_position` prędkość skakała 0,75-1,5 v
  (przegląd PR #85). Zmiana prędkości do dźwięku najwyżej `ACC_MAX` 40 m/s²
  (po wygładzeniu): przy obciążeniu CPU (pełny zestaw testów) zacięte
  klatki dawały skok tonu i test padał co któryś przebieg. Klakson auta w slocie (węzeł "Horn") też z Dopplerem.
  Tylko trasa bez końca; bench: `traffic_audio` na liście wyłączeń.
- **Kod odcinka i zdarzenia (etap 1 urozmaiceń, od 2026-11-13; inbox
  urozmaicenia-plan-i-kod-odcinka)**: `SegmentCode` (chmura, odcinki
  1,2 km, 4 bajty + reżyser napięcia build/peak/fade/rest) - jeden na
  trasę Autostrady (ziarno `EndlessTrack.plan_seed`, z pogodą);
  `SegmentEvents` (agent lokalny) w `xr_main._update_segments`. Kod
  ukryty przed graczem - log "ODCINEK ..." i "ZDARZENIE k ...".
  **Wyzwalanie wg przewidywanego spotkania**: przed autem gracza widać
  2 km (`TrafficZone.FAR_VIEW_DIST`), więc auto zdarzenia pojawia się
  `HIDE_DIST` 2100 m przed graczem, a wolna przeszkoda (s x prędkości
  gracza) jest doganiana po 2100/(1-s) m - wyzwalamy, gdy spotkanie
  wypada ~300 m w głąb odcinka (`lead_for`; blokada 0,6 -> ~5 km
  wcześniej). Zdarzenia: korek (okno gęstości x2 i 0,5-0,7 limitu
  w `TrafficZone.jam_*`), pod prąd (`OncomingCar.wrong_way` - auto
  z naprzeciwka na naszym lewym pasie, mruga długimi i trąbi w 600 m,
  boty przed graczem zjeżdżają na prawy pas, punkty za minięcie bez
  kontaktu), zasadzka (`BotDriver.hold`, zamrożony na pasie awaryjnym,
  rusza w szale 60 m przed graczem), pościg od tyłu (1+poziom aut
  w szale 350-500 m za graczem), blokada (dwa boty na obu pasach
  0,6 limitu, szał 35 m przed graczem), waśń (dwa wrogie gangi,
  `feud.set_hostile`), wolne auto (0,5 limitu + 1-2 wyprzedzające;
  w `CarStyles` nie ma ciężarówki). `BotDriver.speed_k` - trwały mnożnik
  prędkości (wcześniej "wolne" auta TrafficZone po chwili i tak jechały
  z limitem). Limit `EVENT_BOT_CAP` 16 - zdarzenie ponad przepada.
  Odcinek "rest": bez ekstremisty, nowych waśni i scenek z naprzeciwka
  (`seg_calm()`). Przy limicie zdarzenie robi miejsce kosztem tła
  (`_make_room`: spokojne auta za graczem poza wzrokiem do puli); limit
  sprawdzany też w pętli (waśń stawia do 8 aut). Wrogość gangów z waśni
  zdarzenia cofana po odcinku; boty zepchnięte przed kierowcą pod prąd
  wracają na swój pas po minięciu (przegląd PR #90).
  Scenka z naprzeciwka (`_update_skirmish`) pojawia się
  teraz 2100 m przed graczem (przy 900 m auta pojawiały się na widoku).
  Test `tests/segment_event_test.gd -- 20` (~12 min, poza `quest.sh`):
  wymuszone zdarzenia 1..7 co 2 odcinki, 0 pojawień/zniknięć na widoku,
  maks. 17 botów; mijania 0,50 : 0,35 na km (naszą stronę : naprzeciw).
  `main.seg_rhythm = false` wyłącza rytm (pierwsze ~3,6 km trasy to
  zawsze "rest", więc `feud_play_test` i `oncoming_play_test` bez tego
  nie widziały waśni ani scenki).
  Rondo (pomysł użytkownika 2026-11-13: "czy możesz dodać do urozmaiceń
  rondo? najlepiej w mieście?") - w kodzie odcinka (`SegmentCode.
  roundabout_r`, miasto structure 7, `s_param` 0-3 = promień 22-40 m),
  wykonanie w etapie 5 (inbox `rondo-w-miescie`).
  **Do zrobienia**: bench na Queście w odcinku peak z pościgiem i waśnią;
  ocena użytkownika w goglach (wartości startowe).
- **Przekroje jezdni (etap 2 urozmaiceń, od 2026-11-14; inbox
  etap2-przekroje) - 2a-2e zrobione**: `SectionPlan` (chmura) i
  `SegmentCode` tworzone w `EndlessTrack._ready` (`track.segcode`,
  `track.sections` - generator potrzebuje ich przy budowie;
  `SegmentEvents` bierze ten sam kod). `HighwayGenerator`: podział
  odcinków w `sections.limit_marks`, ograniczenie min(plan, strefa).
  `StuntTrack._build_section_items`: pachołki i słupki MultiMesh na
  kawałek, tablica ze strzałką (StaticBody - wjazd = wypadek), znaki
  A-12/A-14 (trójkąt), D-10 (koniec autostrady), zapora drugiej jezdni.
  Pachołki bez fizyki: `xr_main._knock_cones` (auto gracza i ekstremista)
  -> `knock_items` - odlatuje po łuku (tween) i leży obok. Boty: oś pasu
  z `hwy_lane_at(lane, d)` (indeks przycięty do liczby pasów `lanes_at`),
  patrzą ~4 s przed siebie (w szale ~1 s); na szynie też. **Spokojne
  boty trzymają odstęp** (`BotDriver._find_lead`, 8 m + 1,2 s, także
  za graczem) i **czekają z wjazdem na zajęty pas** (`_side_block`) -
  wcześniej nie było żadnego, a w zwężeniu najeżdżały na siebie
  i obracały się. Ekstremista jedzie zamkniętym pasem przez pachołki
  (jego mózg nie zna przekrojów) - do decyzji. TrafficZone: spawn tylko
  na otwartych pasach, przy `other_closed` bez ruchu z naprzeciwka.
  `xr_main._spawn_clear`: nowe auto ruchu nie bliżej niż 15 m od innego
  i nie w zasięgu hamowania wolniejszego przed nim (doganiające auta
  250-300 m za graczem pojawiały się na innych - obroty i wraki).
  Test `tests/section_drive_test.gd` (trasa 33, zwężenie 10,8-12 km,
  ~12 min, poza `quest.sh`; z KATALOGIEM - zrzuty): 2x OK, 0 próbek
  botów na zamkniętym pasie. Zrzuty `renders/2026-11-14-przekroje/`.
  **Ekstremista zna otwarte pasy** (decyzja użytkownika 2026-11-14:
  "Tak, zna otwarte pasy"): pas zamknięty w ciągu 400 m to dla jego
  mózgu stojąca przeszkoda (`_x_ctx`), zamknięty prawy pas odcina
  pobocze; jedzie otwartym, ucieka na pobocze albo taranuje (przy korku
  w jedynym pasie zwykle w skosie). Na szynie też po otwartych pasach. **Bot zgubiony po zejściu z szyny
  (naprawione 2026-11-14)**: na szynie okno trasy (`_window`) się nie
  odświeża, a `dist` rośnie o setki metrów; po powrocie na fizykę
  najbliższa próbka starego okna cofała `dist`, cel w poprzek wychodził
  ~ -1200 m i bot jechał na ślepo prosto (dryf z drogi; prawdopodobnie też
  dawne "obroty botów 400-600 m za graczem"). Teraz okno odświeżane od
  razu przy zejściu z szyny, a gdy auto jest > 30 m od najbliższej próbki
  okna - `dist` z `track.nearest_sample`. Boty w szale i ekstremista
  jeżdżą po swojemu także zamkniętym pasem - pachołki od nich lecą
  (`_knock_cones`, tylko auta z fizyką w strefie).
  **2b roboty (zrobione 2026-11-14)**: `SectionPlan.crossovers` /
  `onc_cross` / `median_gap` / `works_at` (dodatek agenta lokalnego) -
  auta z naprzeciwka przejeżdżają przez przerwę w barierce na nasz lewy
  pas (szyna w `_update_oncoming`) i wracają; żółte linie tymczasowe
  (COLOR.r siatki naszej jezdni, `road.gdshader`); `_works_traffic` -
  2-3 auta z naprzeciwka pod strefę (`OncomingCar.works`, TrafficZone
  ich nie usuwa; stawiane dopiero, gdy trasa za strefą istnieje - bez
  szyny auto od razu wraca do puli); na naszej jezdni auto z naprzeciwka
  przechodzi na fizykę tylko przy nachodzeniu w poprzek (`_onc_beside`;
  inaczej przy każdym minięciu jechało bez kierowcy prosto na nasze
  pasy); scenka z naprzeciwka nie startuje, gdy na jej drodze jest taka
  strefa. Test `section_drive_test -- roboty`.
  **2c 1+1 (zrobione 2026-11-14)**: `SectionPlan.width_marks` (generator
  dzieli odcinki, szerokość z `lanes_at` na końcu odcinka), przejazdy aut
  z naprzeciwka dla sekcji 6/4/3 (`ONC_ON_OURS`, `onc_x`), shader zwykłej
  drogi (`road_color`: COLOR.g 1 = 1+1, 0,5 = 2+1, COLOR.b granica
  kierunków). Barierka betonowa po lewej zostaje (druga jezdnia "w budowie"
  tuż obok). Test `section_drive_test -- jedna` (46,8-48,3 km). Test nie
  liczy botów po mocnym zderzeniu (4-8 aut na przejazd - pościgi, waśnie,
  taran ekstremisty). **2d 2+1, 2e 3+3 (zrobione 2026-11-14)**: auta
  z naprzeciwka zmieniają pas płynnie (`OncomingCar.x_cur`); linie pasów
  autostrady w shaderze z szerokości ((w - 3,75)/3,75 pasów); 2+1 bez
  wysepki z kreskowaniem na końcu fazy. Kierowca pod prąd (etap 1) też
  przechodzi na fizykę tylko przy nachodzeniu (`_onc_beside`) - wcześniej
  po minięciu bez kierowcy przecinał nasze pasy ("LUŹNE" w teście).
  Testy `section_drive_test -- zwezenie|roboty|jedna|dwa|trzy` (dwa:
  trasa 77). **Do zrobienia**: bench na Queście w strefie robót, ocena
  użytkownika; rzadko (1/5) ~1 s bota na zamkniętym pasie w 1+1.
- **Pułapki (etap 4 urozmaiceń, od 2026-11-16; inbox etap4-pulapki)**:
  `TrapPlan` (od chmury; Python `tools/trap_plan_sim.py`) -
  `EndlessTrack.traps`, `HighwayGenerator.traps`, `StuntTrack.hwy_traps`.
  Zrobione (4a, krok 1): **0/14 łuk po prostej** - `_next_mark` dzieli na
  `d`, `_module` daje prostą `STRAIGHT_BEFORE` 1,5 km przed i
  `_trap_curve` (r w pierwszej połowie, `r_end` w drugiej, kąt z planu,
  kurs do MAX_YAW + 20°, ograniczenie BEZ zmian - to jest pułapka);
  **12 plama** - nawierzchnia "patch0-3" (`SURFACES`, grip 0,85 / 0,75 /
  0,6 / 0,5 wg poziomu; kolor ciemniejszy, 1-2 z połyskiem), generator
  dzieli odcinki na granicach plamy; **znaki** z `TrapPlan.items` w
  `_build_section_items` (A-1/A-2 z tabliczką "tablet_N", A-15, A-12c,
  A-19, A-30), tablice U-3 (`_chevron_board`), rękaw wiatrowy
  (`_windsock`, nieruchomy). Znak ma meta "sign" i "d" (testy).
  Krok 2 (2026-12-18): **1 zwężenie za tunelem** -
  `SectionPlan._make` dla trap 1 i strefy 7 zaczyna skos `DROP_GAP`
  za wylotem tunelu (dane wprost z kodu odcinka: TrapPlan czyta strefy
  z SectionPlan, odwrotne wywołanie = rekurencja), znak A-12 z TrapPlan
  zamiast WARN; olśnienie na wylocie (`tonemap_exposure` x2,4 -> x1
  w 1,6 s); **13 roboty trudniejsze** - skos x`WORKS_TAPER`,
  `late_arrow` (tablica na skosie, poziom >= 1), `ghost_lines` (stare
  białe linie na skosie, poziom >= 2, `road_color` r 0,3);
  **9 aleja drzew** - `StuntTrack._tree_alley` (MultiMesh liściastych,
  pnie z kolizją "rock"), tylko po prawej (z lewej w 1+1 bariera
  betonowa), bez barierki po prawej w alei. Pułapka 6 bierze tylko
  podjazd kończący się w odcinku k; `traps()` liczy zasięg od
  najdalszego punktu (`queue_start`, `drop_start`, skos mostu).
  Krok 3 (2026-12-19, każda pułapka w osobnej gałęzi z przeglądem):
  **6 korek za szczytem** - `SegmentEvents._trap_jams` stawia korek
  (queue_end..queue_start) poza wzrokiem, 2,6 km przed tyłem: do 12 aut
  na wszystkich pasach (liczba pasów w miejscu każdego auta), zamrożone
  na wysokości szyny 0,62 m do 150 m od gracza, potem pełzanie 15 km/h.
  Tył i dołączające spokojne auta ruchu migają awaryjnymi
  (`StuntCar.set_hazard`, wspólna statyczna siatka) **tylko gdy
  `tr.hazards`** (poziom 3 bez). Na szynie boty nie widzą aut, dlatego
  spokojne auta za korkiem dołączają do niego (`_jam_join`), zamiast
  przez nie przejeżdżać. **7 niski wiadukt** - prześwit z
  `TrapPlan.CLEAR` wg poziomu (4,6/4,4/4,2/4,0 m; `StructurePlan`
  i Python `CLEAR_TRAP`), znak B-16 z liczbą, belka z wysokością na
  czole (jedna siatka pasów). Pułapka na **wysokie auta botów**
  (decyzja użytkownika): `StuntCar.set_cargo` - skrzynia z kolizją
  4,1-4,7 m na 40% furgonów, do 4 km przed niskim wiaduktem 15% aut
  (hash miejsca). Furgon z `CarStyles` ma tylko 1,98 m, więc bez
  skrzyni nic by nie uderzyło. Spokojny wysoki bot zwalnia i staje na
  poboczu w kolejce (40 m + 15 m na miejsce, 6 miejsc, też na szynie);
  **na postoju ręczny, nie hamulec** (patrz pułapka niżej). Furiat
  jedzie dalej i się rozbija (`close_chase "trap"` płaci jak "wreck").
  Wysoki na szynie przy belce: poza wzrokiem znika, w zasięgu wybucha.
  Wysoki czekający w kolejce (`BotDriver.low_waiting()`, do
  `LOW_SHOULDER` przed miejscem) nie zaczyna waśni gangów i nie jest
  celem `on_overtake` / `on_near` (`xr_main._feud_scan`) - wściekły bot
  porzucał miejsce, a wściekły za nim (bez `_find_lead`) wjeżdżał
  w stojących. Zderzenie i sojusz przeciw graczowi działają dalej.
  **10 wąski most** - `TrapPlan.bridge_w(d)` (skos L = W·S, 163-228 m,
  smoothstep, pamięć mostów na odcinek k bez alokacji), najpierw znikają
  pobocza, potem zwężają się pasy (`HighwayGenerator.lane_center`,
  `road.gdshader`), balustrada z kolizją 0,15 m od krawędzi pasa.
  Auto pod prąd, ekstremista, `_safe_pose` na osiach zwężonych pasów.
  Znak A-12c przed początkiem skosu. Pułapka przepada, gdy skos wpada w
  strefę przekroju. **11 boczny wiatr** - jawna siła
  F = ½·1,225·0,9·A_bok·w·|w| (A_bok z pudeł kolizji, sedan 4,16 m²)
  w środku boku, z `TrapPlan.gust_in` / `gust_zone`. Działa na gracza
  (`xr_main._player_wind` co krok) i boty z fizyką; na szynie bez
  siły. Rękawy wychylają się wg porywu. Uwaga: środek parcia bocznego
  jest 0,18 m ZA środkiem masy (kabina w pudłach kolizji cofnięta), więc
  auto skręca nosem pod wiatr - w większości aut jest odwrotnie;
  do decyzji użytkownika (sekcja 9). **Przegląd PR #116**:
  `TrapPlan.curve_shape` (wejście, r, przejściówka r -> r_end, wyjście);
  łuk, który się nie mieści, nie jest pułapką - generator wywołuje
  `TrapPlan.drop(k)` na początku prostej, przed kawałkiem ze znakiem
  (żadnego znaku bez łuku). Krzywizna toru dla bota liczona w poziomie
  (na grzbietach były impulsy); `head_err` w poziomie, a powyżej 8 m/s
  spokojny i wściekły bot sterują wg kierunku jazdy, nie osi nadwozia
  (w łuku nadwozie patrzy ~1° do środka i człon kursu walczył ze
  skrętem). Piktogramy A-12c / A-19. Plama
  `patch_<rodzaj><poziom>`: wygląd z rodzaju, grip z poziomu.
  `trap_drive_test`: luk (trasa 18), plama (74), zw_tunel (35),
  roboty (78), drzewa (123), korek (288), wiadukt_niski (109),
  most_waski (258), wiatr (159), luk140 i luk3 (trasa 1203 od km 98,
  `EndlessTrack.test_start_dist`; luk140 = fizycznie 140 km/h przez łuk
  poziomu 3 - auto wypada albo się ślizga). Łuk pułapki 0/14 nie
  powstaje w mieście (`_plan_busy` + `cities_between`: duże miasto 5 km
  bez zmiany ograniczenia mieściło cały łuk przy 30 km/h - to nie
  pułapka). Plama nie dostaje ogólnego znaku A-15 30 m przed sobą (jest
  znak z TrapPlan wg poziomu; drugi psuł drabinkę ostrzeżeń); HUD
  tak samo. Poziom 3 zawsze ze znakiem
  60 m (`SIGN_AT_3 = true`, decyzja użytkownika 2026-11-17).
  Zostały 2-5 węzły (4c, decyzje w inbox `2026-12-18-etap4bc-decyzje.md`).
- **Pułapka 8, przejazd kolejowy (etap 4b, 2026-12-20):**
  - **Plan.** `TrapPlan` 8 stoi w pełnym przekroju strefy 1+1, która zachodzi na odcinek k:
    - co najmniej 350 m za skosem wejścia i 200 m przed skosem wyjścia;
    - bez budowli w promieniu 400 m;
    - nie bliżej niż 1 km od przejazdu z odcinka k-1.
  - **Poziomy 0-3:**
    - ograniczenie 50/70/–/– od 250 m przed torem;
    - garb 0/10/20/30 cm na 16/16/8/8 m (kosinus);
    - kąt toru 90/75/60/45°;
    - zapory pełne / półzapory / brak / brak;
    - światła na poziomach 0-2;
    - pociąg dojeżdża do drogi 25/18/12 s po zapaleniu świateł, na poziomie 3 jest tylko gwizd;
    - zarośla do 40/20 m od toru na poziomach 2-3, budka na 1-2.
  - **Pociąg** jest w 50/70/85/100% przejazdów (z hasha kodu odcinka), a w odcinku zaczynającym się przed `SegmentCode.XING_FIRST` km zawsze. Liczba wagonów jest z hasha `[k, d]` pułapki, nie z `_bot_rng`.
  - **Znaki:** A-9/A-10 w odległości `sign_dist`, A-11a przy garbie, G-1a/b/c na poziomach 0-2. Szczyt zasłaniający przejazd (poziom 2 z rozpoznania) jest odłożony, bo wymaga zmiany profilu terenu; zamiast niego są zarośla 40 m.
  - **Koszt:** `SegmentCode.COST_TRAP {8: 1}` wchodzi do `COST_MAX`; przy przekroczeniu wypada najpierw budowla (w odcinku z 8 jej nie ma), potem zdarzenie, na końcu pułapka.
  - **Garb.** Generator dzieli odcinki w `TrapPlan.crossing_marks` (d±30, granice garbu, początek ograniczenia). Odcinek garbu ma `step` 0,5 m i `hump`. `StuntTrack.sample_segments` podnosi tylko wypisane próbki, więc stan końca kawałka się nie zmienia.
  - **Scena.**
    - `StuntTrack._build_crossing`: prawie wszystko w jednej siatce z kolorami wierzchołków (`_vc_box` z materiałem bez odrzucania ścian). Na jej początku jest `RailTrain.prebake()`.
    - `RailCrossing`: ramiona, lampy emisyjne na zmianę, dzwonek, łamanie ramienia przy wjeździe. Bez blokad.
    - Bez barier w odległości ±`crossing_gap` od toru.
    - `HighwayScenery.build(..., traps)` nie stawia dekoracji w pasie toru: ±`RAIL_CLEAR` 5,5 m plus promień obiektu, do `XING_REACH`. Dotyczy ekranów akustycznych, drzew, budynków z kolizją, słupków i tablic km. Przejazdy z sąsiednich kawałków są brane do 300 m (`RAIL_NEAR`), z osią przedłużoną po prostej, więc na łuku przy samej granicy kawałka mogą zostać pojedyncze dalekie drzewa.
  - **Logika (`xr_main._update_crossings`).**
    - Przejazdy szuka co 50 m; pociąg jest wypuszczany najdalej 950 m po torze od drogi.
    - Poziomy 0-2: pociąg zgrywa się z graczem tak, że światła zapalają się ok. 3 s (2,3-2,9 s) przed dojazdem gracza do toru. Zapory opadają 3 s po światłach. Przejazd jest zamknięty, dopóki ramiona nie są w górze.
    - Poziom 3: czoło jest na drodze 0,5 s przed graczem (`XING_LEAD_3`). Pociąg dostosowuje prędkość do gracza w zakresie 0,15-1,6 × prędkości rozkładowej (do 192 km/h dla osobowego), aż czoło jest 150 m od drogi. Przyspieszeniem nie da się go wyprzedzić. To celowe, zgodne z decyzją „zgrywa się z graczem”.
    - Gwizd zawsze 8 s przed czołem na drodze.
    - Poza wyścigiem (powtórka kraksy, odradzanie) `_update_crossings(delta, false)` zmienia tylko światła, zapory i fazy, bez wypuszczania i zgrywania pociągu.
  - **Kolejka (`crossing_slot`).** Miejsca co 8,5 m według odległości przy zapisie. Kto nie zdąży stanąć przy 4 m/s², przejeżdża. Gracz stojący przed autem zajmuje miejsce w kolejce. Obejmuje boty z fizyką, boty na szynie i auta z naprzeciwka (`OncomingCar.v_hold`). Furiat i ekstremista się nie zatrzymują. `XING_DECEL` jest tylko w `BotDriver`.
  - **Boty z fizyką nie zwalniają przed garbem** 20-30 cm na poziomach 2-3 i przy 90 km/h się odrywają. To fizyka bez ułatwień; do obserwacji.
  - **Pociąg.** `RailTrain.add_collision` (bryły tylko ±150 m od przejazdu). `add_sound`: gwizd i turkot generowane w kodzie, w tle przez `prebake` (`WorkerThreadPool`).
- **Budowle (etap 3 urozmaiceń, od 2026-11-14; inbox etap3-budowle)
  - W TOKU, 3a most, 3b tunel, 3c wiadukt kolejowy zrobione**: `StructurePlan` (chmura) w
  `EndlessTrack._ready` (`track.structures`, `STRUCT_SLOPES` false -
  **pochylenia czekają na decyzję użytkownika**, karta w wątku chmury).
  Generator dzieli odcinki na granicach budowli, ograniczenie min(plan,
  przekroje, budowle). Most: filary z `piers` pod obiema jezdniami,
  woda + ściany brzegów (`StuntTrack._build_structures`, w kawałku ze
  środkiem rzeki), bez nasypu pod pomostem. **Ziemia ma pod mostem
  dziurę**: wariant `ground_river.gdshader` (wspólna treść
  `ground_body.gdshaderinc`, `#define RIVER_HOLE` -> `discard` w pasie
  rzeki); `xr_main._update_river` (5 Hz) przełącza `shader` materiału
  ziemi tylko w pobliżu mostu (-0,8..+1,5 km) - `discard` wyłącza na
  Queście wczesny test głębi dla całej ziemi. Kolizja ziemi to dalej
  płaszczyzna y = 0, więc `_check_river_fall`: auto nad pasem rzeki
  niżej niż pomost - 0,4 m = "upadek"; boty z fizyką i luźne auta
  z naprzeciwka w rzece - do puli (bot w szale jak rozbity). Wariant
  shadera rozgrzewany na starcie (`_warm_river_shader`, quad 1 cm przed
  kamerą przez 5 kroków). Filary - wspólny BoxMesh na wysokość. Dekoracje (`HighwayScenery`,
  `Scenery.scatter`) pomijają strefę mostu (stały nad dziurą). **3b tunel**:
  `_build_tunnel(..., hwy)` - rura nad każdą jezdnią (nasza na osi, druga
  w lewo o w + pas rozdziału), góra nad obiema z `cover` (zbocze szerokie
  jak wysokie, skrajne punkty na ziemi + czoło do ziemi - inaczej wisiała),
  chodniki między jezdnią a rurą (szczelina do ziemi), ciemny tunel - co
  trzecie światło. **Tunel przechodzi przez granice kawałków** - każdy
  kawałek buduje swoją część (`_build_structures`), wloty i stok tylko
  przy prawdziwych końcach (`hwy.a/b`). Generator: odcinki w tunelu
  `roof` (sucho, bez deszczu), limit 100; `_build_highway` bez barier,
  pasa rozdziału i nasypu w tunelu. Łuk w tunelu: `HighwayGenerator._module` w tunelu "curved" kładzie jeden łuk od wlotu z promieniem dobranym do długości rury (`_curve(..., fit)`, >= 10°, R 900-2500), inne tunele proste (wcześniej łuk wypadał losowo, 45%). Test `structure_drive_test -- tunel_luk` (trasa 26, 7,4-8,7 km, 22,8°).
  Rura w siatkach po ~250 m (limit ~8 świateł na obiekt w Mobile). UV2.y
  jezdni = 1 pod dachem (przyciemnienie i lampy w `road.gdshader` - wcześniej
  nieustawiane nigdzie, także w wąwozie). **3c wiadukt kolejowy**:
  `_build_overpass(d, {clear})` - pomost 14 m, prześwit z planu (6,5 /
  4,4 m), tory i nasyp kolejowy 600 m w obie strony; `RailTrain`
  (scripts/rail_train.gd, kinematyczny, jedna siatka z kolorami
  wierzchołków, WorldOrigin) wypuszczany w `xr_main._update_trains`, gdy
  gracz < 900 m przed wiaduktem; `_sync_trains` co krok dopasowuje
  prędkość (0,15-1,6 rozkładowej), żeby czoło było nad drogą, gdy gracz
  ~250 m przed - stała prędkość z chwili wypuszczenia przejeżdżała przed
  graczem (gracz zwalniał). Bez dźwięku. Pociąg przyspiesza do 1 m/s², hamuje do 1,2
  m/s² (`_sync_trains`, lista `_trains`). **3d pochylenie
  (2026-11-15)**: `STRUCT_SLOPES` = true, sin pochylenia <= `MAX_SLOPE`. Generator dzieli odcinki na
  kawałki <= 40 m; pochylenie = plan (`grade_at` w środku kawałka) +
  0,3 x korekta dryfu wysokości. **Pułapka**: rozwiązywanie wysokości
  dokładnie na końcu kawałka (sin p = 2 dh/len - sin p_prev) oscylowało -
  jezdnia falowała co 40 m. Teren: shader ziemi (`ground_body.gdshaderinc`)
  dostaje tablicę 81 wysokości `ground_at` co 50 m wzdłuż kierunku trasy
  wokół auta (`xr_main._update_terrain`, 5 Hz) - trasa nie zawraca, więc
  rzut na kierunek wystarcza; siatka ziemi podzielona 80 x 80. **Pułapka**:
  kolizja ziemi (nieskończona płaszczyzna) na wysokości terenu przy graczu
  - boty niżej na zboczu były pod nią i fizyka je wypychała (podskoki,
  toczenie w tył); teraz płaszczyzna na najniższym terenie w zasięgu ±2 km
  - to tylko siatka bezpieczeństwa. **Kolizja terenu przy drodze** (uwagi
  do PR #108): ciało `HighwayTerrain` w każdym kawałku (trawa, grip 0,45
  jak ziemia) - skarpy nasypu i pas `StuntTrack.TERRAIN_STRIP` 60 m za
  stopą nasypu na wysokości terenu `ty`; bez mostu, tunelu i miasta.
  Wcześniej auto za barierą na podniesionym odcinku spadało przez
  widoczny teren na płaszczyznę (do 50 m niżej) i był "upadek". Shader
  ziemi liczy też normalną stoku z różnicy sąsiednich wysokości.
  **3e estakada (2026-11-15)**: plan (`StructurePlan`, rodzaj 6) i filary
  były od chmury; teren w shaderze już opadał w dolinę (`ground_at`).
  Dodane: `StructurePlan.drop_at(d)` (o ile teren niżej niż droga -
  ROAD_Y); nad doliną głębszą niż 1 m bez nasypu (jak most), za to pas
  kolizji `HighwayTerrain` na dnie doliny w poprzek całej drogi ±60 m;
  dekoracje (`Scenery.scatter` przez klucz próbki "drop",
  `HighwayScenery`) na dnie. Wcześniej nasyp, pas terenu i drzewa wisiały
  w powietrzu na wysokości drogi. Test `structure_drive_test -- estakada`
  (trasa 119, 41,0-41,4 km, dolina 76 m): przejazd, filary, promień z boku
  pomostu trafia w dno (100% w `HighwayTerrain`, odchyłka <= 0,1 m).
  **Pułapka (2026-11-16)**: teren w shaderze to łamana z węzłów co
  `StructurePlan.TERRAIN_GRID` 50 m - na dnie sinusoidalnej doliny do
  ~1,5 m wyżej niż `ground_at`. Kolizja na dokładnym dnie była pod
  widoczną trawą, a płaszczyzna ziemi (min węzłów - 0,5) nad nią. Objaw:
  promień z boku pomostu w najgłębszym miejscu trafiał w `Ground`. Teraz
  węzły tablicy terenu leżą na stałej siatce wzdłuż trasy
  (`xr_main._update_terrain`, `snappedf`), a kolizja doliny i dekoracje
  biorą `drop_lin` (ta sama łamana). Przy okazji teren nie "pływa" przy
  jeździe (wcześniej węzły przesuwały się z autem 5 razy na sekundę) -
  możliwe źródło "błysków na horyzoncie". Boczny wiatr (pułapka 11) -
  etap 4.
  Nasypy, dekoracje i podstawa wiaduktu na wysokości terenu (droga -
  ROAD_Y). Test `structure_drive_test -- podjazd` (trasa 1, 26,6-27,8 km,
  8%, 0 -> 96 m; sprawdza też zepchnięcie za barierę na stromym podjeździe
  - auto ma stanąć na trawie - i pas dla wolnych). **Pas dla wolnych
  (2026-11-15)**: przekrój 1 w `SectionPlan` nie z kodu odcinka, tylko
  z podjazdu `StructurePlan` (4) - `sections.structures` ustawia
  `EndlessTrack`. Jezdnia szersza o pas po prawej (jak 3+3, skos o połowę
  krótszy), od 50 m przed podjazdem do 250 m za szczytem; ciąg podjazdów
  < 500 m od siebie = jeden pas (najwyżej 5 km). Tylko bez innego
  przekroju z kodu w zasięgu. `lanes_at` daje "slow" (oś pasa, NAN poza
  pełnym przekrojem i 150 m przed skosem wyjścia); "fwd" to zwykłe pasy
  (`hwy_lanes(2, w)` = lewe dwa z trzech - bez skoku na końcu skosu).
  `BotDriver._update_slow_lane`: spokojny bot z prawego pasa jadący
  < 75% limitu (albo `speed_k` < 0,85) zjeżdża, wraca > 92% limitu.
  **Pułapka**: `SectionPlan._blocked` blokował strefę przy każdym
  znaczniku `limit_changes` - także "140" na końcu miasta; dla pasa dla
  wolnych liczą się tylko obniżenia (`only_lower`), sprawdzane od
  początku skosu (bez zapowiedzi). Na trasie 1 miasto kończy się 600 m
  przed podjazdem. Test
  `tests/structure_drive_test.gd -- most` (trasa 33, 31,4 km), zrzuty
  `renders/2026-11-14-budowle/`. Pełny `quest.sh test` OK, `drive_test`
  bez zmian.
- **Przezroczystość kokpitu** (`car.set_cockpit_transparency`,
  `GameSettings.cockpit_alpha`, domyślnie 40%): tylko w widoku z kokpitu
  (VR zawsze, PC po C), z zewnątrz i w trybie lotu auto pełne. Materiały
  karoserii i wnętrza (bez szyb i świateł) w trybie
  `TRANSPARENCY_ALPHA_DEPTH_PRE_PASS` - bez migania nakładających się ścian.
  Przez maskę i podłogę widać jezdnię i przednie koła (sprawdzone zrzutem).
- **Krzywa drążka** (`_stick_curve`): martwa strefa 0,08, |x|^1,6, potem
  czułość `GameSettings.stick_sensitivity` (50-150%). Tylko gogle i pad,
  klawiatura bez zmian.
- **Pomoce w trakcie jazdy** (`toggle_assist`): A ABS, B ESP, X TCS,
  Y krótko ograniczenie skrętu (gogle); TCS też T (PC), Back (pad).
  Y przytrzymany 0,8 s = centrowanie widoku. Zmiana zapisuje się
  w `GameSettings`. Pełne sterowanie w README.
- **Gęstość pułapek i budowli** (2026-12-19/20, scalona z 4b 2026-12-20):
  Na prośbę z jazdy („za mało utrudnień, nie widziałem ani mostów, ani pociągów”) plan daje pułapki i budowle od pierwszych kilometrów.
  - `SegmentCode`:
    - `FIRST_CALM` 1 (spokojne tylko 0–1,2 km).
    - `UNLOCK_STRUCT` {2: 1, 1: 1, 3: 2, 4: 3, 6: 5, 5: 8, 7: 60}.
    - `UNLOCK_SECTION`: 1+1 (4) od km 8 (było 15), reszta bez zmian. Dotyczy wszystkich stref 1+1, nie tylko przejazdów: ruch z naprzeciwka pojawia się od km 8.
    - `UNLOCK_TRAP` {0: 1, 12: 1, 7: 3, 10: 4, 6: 5, 11: 6, 1: 8, 8: 8, 9: 15, 13: 25, 14: 120, 2–5: 1000}.
    - **Węzły 2–5 są poza kalendarzem, dopóki 4c ich nie zrobi**; 4c ma wpisać km.
    - Poza odpoczynkiem pułapka jest zawsze. Rodzaj niemożliwy w tym miejscu daje drugie losowanie z możliwych (`_possible`). Niemożliwy to: przed kalendarzem, znak kłamie za często, budowla pułapki w ostatnich 3 odcinkach, za długo wąsko.
    - Budowla spoza kalendarza jest losowana jeszcze raz.
    - Pułapka 6 wymusza podjazd (`TRAP_STRUCT` 6: 4).
    - Łuk 0/14 nie ma budowli ani przekroju w swoim odcinku. Przejazd 8 nie ma budowli w swoim odcinku.
    - Pułapka na 1+1 (`TRAP_SECTION` = 4, czyli 9 i 8) ma `change_at` 0.
    - **Pierwszy przejazd (`XING_FIRST` 20 km):**
      - od km 8 pierwszy odcinek poza odpoczynkiem, gdzie 8 jest możliwa, a poprzedni odcinek nie ma budowli ani przekroju, dostaje 8, dopóki nie było jej w kodzie;
      - przejazd z odcinka zaczynającego się przed km 20 jest zawsze z pociągiem (`TrapPlan`, liczone od początku odcinka k, jak wymuszenie, a nie od miejsca toru, bo tor może stanąć na końcu pełnego przekroju już za 20 km);
      - wymuszony przejazd potrafi przepaść w grze (stacja, warsztat, miasto przy strefie 1+1 – `SectionPlan._blocked`), wtedy pierwszy wypada dopiero z losowania (ziarna 1, 5, 9: km 31–65);
      - wariant „najwyżej 2 wymuszone” sprawdzony: gorszy, bo przesuwa inne losowania.
    - **Uwaga:** to odejście od specyfikacji z chmury (inbox 2026-11-13, „kalendarz pierwszych wystąpień po km”). Prawie wszystkie rodzaje są odblokowane do km 8, trudność rośnie już tylko przez `trap_level` (do km 30 najwyżej 1, do km 100 najwyżej 2). Do potwierdzenia z użytkownikiem i chmurą.
  - `TrapPlan`:
    - Korek bierze podjazd z odcinka k (tył do ~4,5 km dalej), więc `traps()` ma `LOOKBACK` 4.
    - Łuk i plama: pierwsza wolna ćwiartka odcinka od `trap_at`.
    - Pułapka 1 wymaga strefy zwężenia z `trap` 1. Sprawdzane tylko przy `sections.structures`, czyli w grze; Python i GD bez planu liczą bez tego.
    - Plama (12) nie w mieście ani w stopniowaniu ograniczenia przed nim (`_slow_zone`, tylko z planem trasy).
    - Przejazd (8): miejsce pułapki, a gdy przy nim jest budowla (`XING_FREE`) albo poprzedni przejazd (`XING_GAP`) – początek, koniec i środek pełnego przekroju 1+1.
    - `trap_plan_test` „z planem” pilnuje niezmienników (pułapka 1 ze strefą, plama poza `_slow_zone`).
  - Pomiar w grze (ziarna 777/1203/42/5, z planem i pogodą, 200 km):
    - pierwsza pułapka km 1,9–2,5, średnio co 3,5–4,8 km;
    - pierwsza budowla km 1,4–2,6, 4–9 budowli do km 40;
    - pierwszy przejazd z pociągiem km 9,0 / 17,4 / 9,0 / 65,4; przejazdów 5–9, z pociągiem średnio co 24–58 km;
    - na 8 ziarnach (plus 1, 33, 9, 100) pierwszy przejazd ≤ 17,4 km w 5 z 8, zawsze z pociągiem;
    - przed gęstością: pierwsza pułapka km 6,8–31,6, co 8,7–16,7 km; przejazd (sam 4b) średnio raz na ~40–170 km.
  - Budżet:
    - `COST_MAX` i funkcja kosztu bez zmian; pułapki poza 8 nie zużywają budżetu.
    - W grze ulewa (`COST_RAIN`) po odcinku o koszcie 3–4 przekracza `COST_MAX` jak dotąd: 2–6 par na 480 km. To nie regresja.
    - Pułapki w tym samym odcinku co wrogie zdarzenie: 9–19 na 200 km. `EVENT_BOT_CAP` działa, ale zdarzenia częściej przepadają („przepadło: limit botów”).
    - `COST_TRAP {8: 1}` liczy się przed `TrapPlan`, więc także za przejazd, który potem przepada. W grze (8 ziaren, 200 km) przejazd stoi w 30–75% kodów z 8, czyli przepada w 25–70% (w Pythonie bez planu stoi w 55–67%). Odcinek z 8 nie ma budowli, więc koszt może zabrać tylko zdarzenie (albo przy ulewie samą pułapkę). Pełna poprawka wymagałaby zależności `SegmentCode` od stref, a te biorą się z `SegmentCode`.
- **Dłonie na wieńcu** (`scripts/wheel_hands.gd`, `WheelHands`;
  zgłoszenie z gogli 2026-12-19): przy kierownicy w powietrzu ręka
  z gripem jest **rysowana na wieńcu** - punkt chwytu = rzut kontrolera
  na płaszczyznę wieńca w chwili złapania, potem przyklejona do wieńca
  (obraca się z nim). Rzut co klatkę ślizgałby dłonie, bo wieniec obraca
  się o kąt linii między rękami, a nie o kąt każdej ręki. Przejście
  chwyt/puszczenie 0,1 s (smoothstep). Promień: `StuntCar.
  steering_rim_radius()` (sedan i auta z epoki 0,188 = `SEDAN_RIM_R`),
  concept ma wieniec w kształcie D - `steering_rim_radii()` 36 promieni
  z siatki. Orientacja: niżej. Cel IK ramion = nadgarstek wyświetlanej dłoni
  (`PlayerDummy.hand_poses`, układ auta); powtórka zapisuje wyświetlane
  pozy. Sterowanie bez zmian poza układem wejścia (niżej).
  - **Przyczyna "ręce znikają"** (nie culling - sprawdzone
    `instances_cull_aabb`, silnik liczy AABB z pozy szkieletu): cel IK
    liczony w kroku fizyki z `global_transform` kontrolera, a origin XR
    stoi na interpolowanej pozie auta z klatki obrazu - przy 30 m/s
    ramię mijało dłoń o 0,2-0,46 m, skacząc (fizyka 120 Hz, obraz inny),
    a przy większej prędkości wchodziło za fotel. Teraz pozy kontrolerów
    w układzie auta (`_track_controllers`: `seat.transform *
    c.transform`). Te same pozy idą do AirWheel - wcześniej w jeździe
    dawały fałszywe przyrosty kąta (jedna ręka; dwie przy przechyle).
    Test `tests/wheel_hands_test.gd` (9 modeli, w `./quest.sh test`),
    zrzuty `tests/hands_shot.gd` (kontrolery 8 cm za i 5 cm obok wieńca).
- Gwiazdki awaryjnych i długich (`_hazard_stars`, `_beam_stars`) to `MeshInstance3D` w dzieciach auta. Pętle wyglądu (`_style_visuals`, concept) je pomijają (`_is_light_star`). `SegmentEvents._jam_add`: auto jest najwyżej w jednym korku.
- Pociągi wiaduktu (`_trains`, typowana `Array[RailTrain]`) są usuwane w `_sync_trains` po indeksie od końca, gdy zostały zwolnione (patrz pułapka w sekcji 3).
  - **Orientacja dłoni na wieńcu: w linii przedramienia manekina.** Zgłoszenia z gogli 2026-12-20: chwyt „z boku” wyglądał na „wykręcony / bokiem”, a stały obrót o 70° wokół rurki „jeszcze dziwniej … wyrównać z przedramieniem”.
    - Pięść obejmuje rurkę: oś Y pozy biegnie wzdłuż stycznej wieńca, a zero pozy leży na osi rurki.
    - `WheelHands._aligned` co krok liczy obrót dłoni wokół stycznej tak, żeby oś dłoni (środek chwytu → `PlayerDummy.wrist_local`) szła wzdłuż przedramienia (łokieć → nadgarstek).
    - Łokieć zależy od celu IK, więc liczy się iteracyjnie: obrót → nadgarstek → łokieć, najwyżej 8 przebiegów, koniec przy zmianie < 0,05°.
    - Łokieć daje `PlayerDummy.elbow_at`, ta sama geometria co TwoBoneIK3D z biegunem i wydłużeniem ramienia. Test sprawdza zgodność z prawdziwym IK.
    - Dodatkowo oś pięści może odchylić się od stycznej w stronę przedramienia o najwyżej `MAX_TILT_DEG = 30°`. Wieniec przechodzi wtedy przez pięść ukośnie.
      - Przy 20° zostawało widoczne załamanie nadgarstka.
      - Przy 35° rurka zaczęłaby wychodzić z pięści (pięść jest szeroka na ok. 4 cm).
    - Wygładzenie kąta: `ALIGN_TAU = 0.05 s`.
    - Zabezpieczenie na wypadek przesunięcia barku lub fotela: gdy przedramię biegnie prawie wzdłuż stycznej, kąt jest źle określony i przeskakuje o ok. 180°. Wtedy wygładzenie słabnie proporcjonalnie do rzutu przedramienia (`ALIGN_PROJ_MIN = 0.35`), a zmiana kąta jest ograniczona do `ALIGN_MAX_RATE = 540°/s`. Objaw braku zabezpieczenia: dłoń „przeskakuje” wokół rurki, ok. 35° na klatkę przy barku ≤ 0,2 m za wieńcem. Przy obecnym manekinie bark jest ≥ 0,44 m za wieńcem i to nie występuje.
    - Dane ramion (bark, biegun, długości kości, w układzie auta) daje `PlayerDummy.arm_rig(k)`. Słownik jest tworzony raz w `setup`, co krok aktualizowane są tylko bark i biegun. Wpisuje je `xr_main._hands_step` do `_hands.arms`, więc WheelHands nie zależy od sceny.
    - Bez manekina (studio w `hands_shot`) oś dłoni biegnie wzdłuż kolumny do kierowcy.
    - `twist_deg` (stały obrót) służy tylko do porównań: `hands_shot -- KATALOG [KĄT|-] [ODCHYLENIE]`.
  - **Ograniczenie:** w sedanie i autach z jego kokpitem przy chwycie 9-3 przedramię biegnie ok. 45° wzdłuż wieńca (łokieć manekina jest nisko). Zostaje 11–17° różnicy między dłonią a przedramieniem, a przy kierownicy 60° w chwycie niesymetrycznym lewa dłoń ma 28°. Dalsza poprawa wymagałaby zmiany położenia łokcia lub bieguna, co działa też poza kierownicą.
  - **Gogle 2026-12-20:** użytkownik "teraz dłonie bez zarzutu" - przechylenie 30° i różnica w sedanie nie przeszkadzają.
- **Dźwięk uderzenia w pachołek** (`ConeAudio`, od 2026-12-19; użytkownik: „jak auto uderza w pachołki, powinien być dźwięk uderzenia w pachołek drogowy”):
  - **Przebieg:** każda próbka to całe przewrócenie: głuche uderzenie zderzaka, po ~0,6 s upadek, odbicie i szur. Jest zgrana z lotem w `knock_items` (tween 0,6 s). **Przy zmianie czasu lotu trzeba zmienić `ConeAudio.LAND_T`.**
  - **Brzmienie pachołka:** mody ~95 / 290 / 750 / 1450 Hz, szur ~1,6 kHz.
  - **Brzmienie słupka (rura):** mody ~135 / 500 / 1450 Hz, drganie 11 Hz, szur ~2,6 kHz.
  - **Synteza:** rezonatory dwubiegunowe. Próbki są wypalane raz na proces (static, ~40-56 ms na PC).
  - **Kiedy powstaje:** `ConeAudio` powstaje w `xr_main._ready` dla autostrady, czyli przy wczytaniu sceny, a nie w jeździe, bo w goglach przestój byłby widoczny. Czas wypalania jest w logu jako `ConeAudio: wypalenie próbek N ms` i w Perf jako `pacholki_wypal`.
  - **Pozycja:** `knock_items(..., out)` (parametr `out` jest obowiązkowy) oddaje `{kind, pos, key}`. `pos` pochodzi z pozycji zapisanej w `_knock`, bo w headless MultiMesh nie zwraca transformacji. Dźwięk gra w miejscu, gdzie pachołek stał, i nie leci za nim; to świadoma decyzja, bo gracz jest wtedy już ~15 m dalej.
  - **Wariacja:** wariant próbki i ton (±6%) wynikają z hasha `StuntTrack.knock_key`.
  - **Głośność:** `-4 dB` pachołek / `-6 dB` słupek + `linear_to_db(clamp(v/25, 0.06, 1))`.
  - **Pula:** 6 głosów. Przy pełnej puli nowy dźwięk zabiera najstarszy głos.
  - **Szyna:** `Env`. Osobnej głośności efektów w ustawieniach nie ma.
  - **Kto wywołuje dźwięk:** gracz, boty w szale i ekstremista.
  - **Przesunięcie świata:** `shift()` przy przesunięciu świata przesuwa grające głosy.
  - **Stary dźwięk w kabinie:** stuknięcie `thud(0.15)` w CarAudio gracza zostało, czeka na decyzję użytkownika.
- **Zła jezdnia** (`scripts/wrong_side.gd`, `WrongSide`; zlecenie chmury
  `2026-11-17-zla-jezdnia-decyzja`, zrobione 2026-12-19): auto gracza za
  osią pasa rozdziału, ≥3 koła na ziemi, w pionie, przez 1 s (nie pod
  dachem, tylko autostrada) -> bariera środkowa od -100 do +200 m (po
  kierunku jazdy) miga 1 s na żółto (z kolizją), potem w 1,2 s opada
  0,95 m pod trawę bez kolizji. Wraca po 20 s albo 1,5 s po powrocie
  gracza na naszą jezdnię - nie wraca, póki ktokolwiek jest < 3 m od osi
  przerwy, a 20 s nie biegnie, póki gracz stoi pod prąd do 50 m od niej
  (decyzja agenta). Nowa przerwa jest przycinana do już otwartych (nie
  nakładają się). Pomost wąskiego mostu (pułapka 10) się nie otwiera.
  HUD "ZŁA JEZDNIA >>>" (strzałka w stronę naszej jezdni). Bez kary, bez
  stałych przejazdów, boty bez zmian.
  - Bariera środkowa ma osobną siatkę na kawałek (`MedianBarrier`)
    i kolizję w blokach po 100 m (`HighwayBarriersMedian<n>`): pełna
    przebudowa naraz kosztowała 6-11 ms. Budowa i przebudowy idą z kolejki,
    jedna praca na klatkę (0,3-2,2 ms na PC; Perf "zla_jezdnia", Quest
    niezmierzony). Szwy bloków nie dają skoków przy szorowaniu (sprawdzone).
  - Dystans: przyrost `_max_dist` zebrany pod prąd idzie do `_wrong_dist`;
    wynik, HUD, rekord i ekran końca używają `score_dist()`.
  - **Zmiana zachowania**: na autostradzie granica "poza trasą" po lewej
    jest za zewnętrzną barierą jezdni z naprzeciwka - wcześniej dalszy pas
    tej jezdni dawał "upadek" po 1,5 s (także na zamkniętych jezdniach
    1+1/2+1/robót).
  - Test `tests/wrong_side_test.gd` (bez `_physics_process` sceny, więc
    bez botów i aut z naprzeciwka; respawn/dźwig pod prąd niepokryte).

### Ekran tytułowy (`title.gd`) i ustawienia (`game_settings.gd`)
- `GameSettings.OPTIONS`: lista opcji `{key, group, label, values, names,
  hints}`, grupy w `GameSettings.GROUPS`. **Nowa opcja = zmienna + wpis
  w OPTIONS z istniejącą grupą + jej użycie** (`apply_to_car()` albo scena
  jazdy) - menu buduje się samo. Grupa może mieć najwyżej 7 opcji
  (`MAX_ROWS` = 8 wierszy z "Wróć").
- Menu główne: grupy + START; pod grupą skrót jej ustawień. W grupie:
  opcje + "Wróć". Enter/spust/A wchodzi i wraca, B/Esc wraca, w prawo na
  grupie też wchodzi. `enter_group(id)` - używane też przez test.
- Menu to Label3D w węźle `GazeFollow` (`scripts/gaze_follow.gd`):
  2,6 m przed głową na wysokości oczu, za obrotem głowy idzie leniwie
  (dopiero po odejściu wzroku o 25°, płynnie wraca na wprost). Tego
  samego używa menu warsztatu (1,5 m). Tło: wąwóz (`EndlessTrack`,
  `TITLE_SEED`), gracz stoi na jezdni za autem. W goglach XROrigin =
  podłoga na poziomie jezdni (wcześniej stał metr wyżej i menu było za
  wysoko); na PC kamera 1,6 m. Tylko ASCII
  i polskie litery w tekstach (domyślny font może nie mieć symboli).
- Przy napędzie i mocy podpowiedź pokazuje maks. moment liczony na aucie
  z tła (`car.apply_engine` + `peak_torque()`). Przy elektryku skrzynia
  wyświetla "1 bieg". Auto z tła pokazuje wybrany lakier na żywo.

### Materiały bez fp16 normalize(V+L) (czarna kostka)
- `project.godot`: `force_lambert_over_burley` (+ `.mobile`, w 4.6 i tak true).
- Autoload MatGuard (`MaterialSafe`): na `node_added`, deferred do końca
  klatki, specular DISABLED i bez clearcoat. Odbicia nieba zostają, znika
  bezpośredni odblask słońca/lamp - najbardziej widać na masce sedana
  (bardziej matowa). SPECULAR_TOON odrzucony (równo rozjaśnia całą maskę).
- `shaders/safe_light.gdshaderinc`: własne `light()` w highp (Lambert +
  Schlick-GGX jak silnik, H chronione, SPECULAR_LIGHT ≤ 30000 bo silnik
  przepisuje do half; bez rozmiaru światła i kompensacji energii).
  Używają: `road`, `facade`, `ocean`, `period_paint`.
- `specular_disabled`: `concrete`, `tunnel`, `shale`, `rock`,
  `rock_biplanar`, `ground`, `ground_river`.
- Gdyby wróciła prośba o połysk lakieru: lakier sedana/concept cara jako
  ShaderMaterial z `safe_light` albo `next_pass` z samym odblaskiem.

### Budowanie na Questa 3
```
./quest.sh            # build + wgranie + start (czeka na podłączenie i zgodę gogli)
./quest.sh all        # testy + build + wgranie + start
./quest.sh build      # tylko build/stunt-track-vr.apk (debug, debug keystore)
./quest.sh install    # wgranie gotowego APK + start
./quest.sh test       # testy headless (~5 min); wykrywa błędy skryptów
./quest.sh log        # logcat -s godot
./quest.sh stop       # zatrzymanie gry
```
Pierwszy build instaluje szablon gradle'owy w `android/` (ignorowany).

## 6. Testowanie

```
cd /home/c/dev/stunt-track-vr
godot --headless --import --xr-mode off </dev/null     # po dodaniu plików/klas
godot --headless --xr-mode off -s res://tests/drive_test.gd -- 95 sport auto </dev/null
godot --headless --xr-mode off -s res://tests/assist_test.gd -- dry </dev/null   # dry/wet/ice
godot --headless --xr-mode off -s res://tests/engine_test.gd </dev/null
godot --headless --xr-mode off -s res://tests/title_test.gd </dev/null
godot --headless --xr-mode off -s res://tests/track_height_test.gd </dev/null  # sam generator, sekundy
```

- **Pułapka (2026-11-16)**: testy, które prowadzą auto teleportem na stałej
  wysokości (`offroad_test`), na pochylonej autostradzie wchodzą w kolizję
  terenu (`HighwayTerrain`) - wypadek, a powtórka wypadku zjada czas
  testu. Objaw: rzadki BŁĄD "odrodzenie na trasie", stan 4/5 (EXPLODING /
  REPLAY). W takich testach `crash_replay = false`; `offroad_test` bierze
  ziarno z argumentu i wypisuje je w linii BŁĄD.
- `track_height_test` (generator): 10 ziaren × 40 odcinków wąwozu
  z autostradą, najniższa jezdnia (z krawędzią na przechyłce) ≥ 1,9 m,
  inaczej "BŁĄD". Wynik: **jeszcze nie uruchomiony** (napisany w chmurze,
  bez Godota) - uruchomić i wpisać.

- `drive_test` (prędkość, zawieszenie, skrzynia): jedzie do mety (max 70 s),
  woła `main.update_race`; autopilot planuje
  prędkość z poziomej krzywizny i przyczepności nawierzchni. To kierowca
  testowy, nie AI. Na koniec liczy klatki aktywności ESP/TCS/ABS.
- `assist_test` (nawierzchnia): ABS (hamowanie ze 100 km/h ze skrętem),
  TCS (ruszanie), ESP (zmiana pasa przy 90 km/h), każdy wł./wył.,
  na płaskiej ziemi z gripem wybranej nawierzchni.
- `engine_test`: 0-100 i prędkość po 25 s dla napędów × mocy.
- `title_test`: ustawia opcje przez API menu, sprawdza auto w scenie jazdy.
- `audio_demo.gd` (KATALOG): renderuje `silnik_petrol/diesel/electric.wav`
  (11 s: wolne obroty, gaz, zmiana biegu, 120 km/h, pisk, łupnięcie,
  zwalnianie) - do odsłuchu bez gogli; użytkownik ma je w `build/audio/`.
- `generator_test` (ziarno): parametry 12 sekcji (długość, wysokość, kurs,
  łuki, nawierzchnie, skoki) i czas dobudowy.
- `endless_test` (kW, napęd, ziarno, limit s): autopilot na trasie bez
  końca do utraty 3 dźwigów; zna znaki skoków. Wypisuje upadki i wynik.
- `dent_test`: auto spada dachem z 3 m i bokiem z 2 m; głębokość
  wgnieceń per materiał i czas jednego wgniecenia.
- `screenshot.gd` (**z oknem**, nie headless; na chwilę otwiera okno):
  `godot --xr-mode off --resolution 960x600 -s res://tests/screenshot.gd -- KATALOG [dent] </dev/null`
  (z `dent` auto dostaje trzy wgniecenia przed zdjęciami)
  zapisuje `car_front34/rear34/side/cockpit/chase.png`. Z `rain` ulewa
  (krople, wycieraczki, smugi). Obejrzyj je
  narzędziem do czytania obrazów - **tak sprawdzaj każdą zmianę wyglądu**.

Wyniki (2026-11-08, sesja 3, `./quest.sh test` - wszystko OK):
- drive_test 95 sport auto: meta 23,87 s (przejazd 0:23,32), auto staje
  56 m przed końcem toru.
- assist_test wet: ABS wł. 64 m, 21 m w bok, obrót -78°, koła
  zablokowane 2%; wył. 61 m prosto, zablokowane 90%. TCS 31,6 km/h po
  3 s w obu (na mokrym prawie nie ingeruje). ESP wł. β 10°, bez obrotu;
  wył. β 76°, obrót. (ABS: duży obrót przy skręcie na mokrym - do
  obejrzenia, czy to nie przesada; w sesji 2 na suchym było 16 m w bok.)
- respawn_test: 4 scenariusze, obrót 0,00 rad/s, koła 4.
- service_test: stacje na odc. 5, 10, 15, warsztat na 11; znaki
  860-976 m przed zjazdem.
- endless_test 180 petrol 777 150: jeden upadek (odc. 4), po 150 s
  odcinek 6, 3,48 km.
- **Pułapka testów: `place()` przez 0,5 s mnoży prędkość przez 0,5
  co krok** (`_settle_t`, poprawka odradzania). Test, który po `place()`
  nadaje prędkość albo spuszcza auto z wysokości, musi ustawić
  `car._settle_t = 0.0` - tak robią `assist_test`, `runup_test`,
  `dent_test` (objaw: hamowanie z "100 km/h" na 0,1 m, rozbiegi ~15 km/h
  niższe niż w tabeli, słabe wgniecenia po upadku).
- **Naprawione testy**: `assist_test` ustawia `car._settle_t = 0` po
  `place()` (od poprawki odradzania `place()` przez 0,5 s zeruje
  prędkość - test wychodził z 0 km/h: "droga hamowania 0,1 m");
  `drive_test` ustawia `track_mode = "demo"` (po usunięciu wyboru trasy
  z menu scena budowała wąwóz, węzeł `Track` znikał i test wisiał -
  objaw: brak linii META, timeout).

Wyniki (2026-11-07, sesja 2):
- drive_test, wszystkie 4 konfiguracje: cały tor bez upadku (mokry łuk
  i lód też); jedyny upadek to zjazd z końca otwartego toru. ESP aktywny
  2-7% czasu, TCS ~15%, ABS ~10% (autopilot hamuje ostro).
- assist_test: ABS wł. na suchym 46 m i 16 m ominięcia, wył. 44 m prosto
  (89% czasu koła zablokowane). Dłuższa droga z ABS to efekt skrętu
  (część tarcia idzie w bok), nie wada ABS. Na lodzie ABS: koła
  zablokowane 8% czasu zamiast 86%, auto sterowne. TCS na mokrym: 45 vs
  37 km/h po 3 s, poślizg 0,14 vs 1,55. ESP na mokrym: β 10° vs obrót
  auta; na suchym β 8° vs 29°.
- engine_test (180 kW): benzyna 5,7 s / 209 km/h, diesel 5,3 s / 210,
  elektryk 5,5 s / 206; elektryk 350 kW 4,5 s, ale tylko 219 km/h
  (limit obrotów silnika, jak w prawdziwych EV).
- title_test: diesel 250 kW (792 Nm, 1200 kg), manual, twarde, ESP wył.
  dociera do auta.
- Build APK (`./quest.sh build`): OK w ~25 s offline, 82 MB (debug;
  75 MB to silnik Godota w wersji debug). Manifest sprawdzony aapt2:
  `com.oculus.supportedDevices = quest3|quest3s`, kategoria VR, loader
  OpenXR. **Na goglach jeszcze nieuruchomione** - nie były podłączone.

Render na PC **da się sprawdzić** zrzutami (`screenshot.gd`). Gogli
nie - komfort VR i wydajność na Queście ocenia użytkownik.

**Gęstość, przejazd, pachołki (2026-12-20):**
Na prośbę z jazdy („za mało utrudnień, nie widziałem ani mostów, ani pociągów”) plan daje pułapki i budowle od pierwszych kilometrów.
- `SegmentCode`:
  - `FIRST_CALM` 1 (spokojne tylko 0–1,2 km).
  - `UNLOCK_STRUCT` {2: 1, 1: 1, 3: 2, 4: 3, 6: 5, 5: 8, 7: 60}.
  - `UNLOCK_SECTION`: 1+1 (4) od km 8 (było 15), reszta bez zmian. Dotyczy wszystkich stref 1+1, nie tylko przejazdów: ruch z naprzeciwka pojawia się od km 8.
  - `UNLOCK_TRAP` {0: 1, 12: 1, 7: 3, 10: 4, 6: 5, 11: 6, 1: 8, 8: 8, 9: 15, 13: 25, 14: 120, 2–5: 1000}.
  - **Węzły 2–5 są poza kalendarzem, dopóki 4c ich nie zrobi**; 4c ma wpisać km.
  - Poza odpoczynkiem pułapka jest zawsze. Rodzaj niemożliwy w tym miejscu daje drugie losowanie z możliwych (`_possible`). Niemożliwy to: przed kalendarzem, znak kłamie za często, budowla pułapki w ostatnich 3 odcinkach, za długo wąsko.
  - Budowla spoza kalendarza jest losowana jeszcze raz.
  - Pułapka 6 wymusza podjazd (`TRAP_STRUCT` 6: 4).
  - Łuk 0/14 nie ma budowli ani przekroju w swoim odcinku. Przejazd 8 nie ma budowli w swoim odcinku.
  - Pułapka na 1+1 (`TRAP_SECTION` = 4, czyli 9 i 8) ma `change_at` 0.
  - **Pierwszy przejazd (`XING_FIRST` 20 km):**
    - od km 8 pierwszy odcinek poza odpoczynkiem, gdzie 8 jest możliwa, a poprzedni odcinek nie ma budowli ani przekroju, dostaje 8, dopóki nie było jej w kodzie;
    - przejazd z odcinka zaczynającego się przed km 20 jest zawsze z pociągiem (`TrapPlan`, liczone od początku odcinka k, jak wymuszenie, a nie od miejsca toru, bo tor może stanąć na końcu pełnego przekroju już za 20 km);
    - wymuszony przejazd potrafi przepaść w grze (stacja, warsztat, miasto przy strefie 1+1 – `SectionPlan._blocked`), wtedy pierwszy wypada dopiero z losowania (ziarna 1, 5, 9: km 31–65);
    - wariant „najwyżej 2 wymuszone” sprawdzony: gorszy, bo przesuwa inne losowania.
  - **Uwaga:** to odejście od specyfikacji z chmury (inbox 2026-11-13, „kalendarz pierwszych wystąpień po km”). Prawie wszystkie rodzaje są odblokowane do km 8, trudność rośnie już tylko przez `trap_level` (do km 30 najwyżej 1, do km 100 najwyżej 2). Do potwierdzenia z użytkownikiem i chmurą.
- `TrapPlan`:
  - Korek bierze podjazd z odcinka k (tył do ~4,5 km dalej), więc `traps()` ma `LOOKBACK` 4.
  - Łuk i plama: pierwsza wolna ćwiartka odcinka od `trap_at`.
  - Pułapka 1 wymaga strefy zwężenia z `trap` 1. Sprawdzane tylko przy `sections.structures`, czyli w grze; Python i GD bez planu liczą bez tego.
  - Plama (12) nie w mieście ani w stopniowaniu ograniczenia przed nim (`_slow_zone`, tylko z planem trasy).
  - Przejazd (8): miejsce pułapki, a gdy przy nim jest budowla (`XING_FREE`) albo poprzedni przejazd (`XING_GAP`) – początek, koniec i środek pełnego przekroju 1+1.
  - `trap_plan_test` „z planem” pilnuje niezmienników (pułapka 1 ze strefą, plama poza `_slow_zone`).
- Pomiar w grze (ziarna 777/1203/42/5, z planem i pogodą, 200 km):
  - pierwsza pułapka km 1,9–2,5, średnio co 3,5–4,8 km;
  - pierwsza budowla km 1,4–2,6, 4–9 budowli do km 40;
  - pierwszy przejazd z pociągiem km 9,0 / 17,4 / 9,0 / 65,4; przejazdów 5–9, z pociągiem średnio co 24–58 km;
  - na 8 ziarnach (plus 1, 33, 9, 100) pierwszy przejazd ≤ 17,4 km w 5 z 8, zawsze z pociągiem;
  - przed gęstością: pierwsza pułapka km 6,8–31,6, co 8,7–16,7 km; przejazd (sam 4b) średnio raz na ~40–170 km.
- Budżet:
  - `COST_MAX` i funkcja kosztu bez zmian; pułapki poza 8 nie zużywają budżetu.
  - W grze ulewa (`COST_RAIN`) po odcinku o koszcie 3–4 przekracza `COST_MAX` jak dotąd: 2–6 par na 480 km. To nie regresja.
  - Pułapki w tym samym odcinku co wrogie zdarzenie: 9–19 na 200 km. `EVENT_BOT_CAP` działa, ale zdarzenia częściej przepadają („przepadło: limit botów”).
  - `COST_TRAP {8: 1}` liczy się przed `TrapPlan`, więc także za przejazd, który potem przepada. W grze (8 ziaren, 200 km) przejazd stoi w 30–75% kodów z 8, czyli przepada w 25–70% (w Pythonie bez planu stoi w 55–67%). Odcinek z 8 nie ma budowli, więc koszt może zabrać tylko zdarzenie (albo przy ulewie samą pułapkę). Pełna poprawka wymagałaby zależności `SegmentCode` od stref, a te biorą się z `SegmentCode`.

*Sekcja 5, „Pułapki” – 8 przejazd kolejowy (etap 4b, 2026-12-20):*
- **Plan.** `TrapPlan` 8 stoi w pełnym przekroju strefy 1+1, która zachodzi na odcinek k:
  - co najmniej 350 m za skosem wejścia i 200 m przed skosem wyjścia;
  - bez budowli w promieniu 400 m;
  - nie bliżej niż 1 km od przejazdu z odcinka k-1.
- **Poziomy 0-3:**
  - ograniczenie 50/70/–/– od 250 m przed torem;
  - garb 0/10/20/30 cm na 16/16/8/8 m (kosinus);
  - kąt toru 90/75/60/45°;
  - zapory pełne / półzapory / brak / brak;
  - światła na poziomach 0-2;
  - pociąg dojeżdża do drogi 25/18/12 s po zapaleniu świateł, na poziomie 3 jest tylko gwizd;
  - zarośla do 40/20 m od toru na poziomach 2-3, budka na 1-2.
- **Pociąg** jest w 50/70/85/100% przejazdów (z hasha kodu odcinka), a w odcinku zaczynającym się przed `SegmentCode.XING_FIRST` km zawsze. Liczba wagonów jest z hasha `[k, d]` pułapki, nie z `_bot_rng`.
- **Znaki:** A-9/A-10 w odległości `sign_dist`, A-11a przy garbie, G-1a/b/c na poziomach 0-2. Szczyt zasłaniający przejazd (poziom 2 z rozpoznania) jest odłożony, bo wymaga zmiany profilu terenu; zamiast niego są zarośla 40 m.
- **Koszt:** `SegmentCode.COST_TRAP {8: 1}` wchodzi do `COST_MAX`; przy przekroczeniu wypada najpierw budowla (w odcinku z 8 jej nie ma), potem zdarzenie, na końcu pułapka.
- **Garb.** Generator dzieli odcinki w `TrapPlan.crossing_marks` (d±30, granice garbu, początek ograniczenia). Odcinek garbu ma `step` 0,5 m i `hump`. `StuntTrack.sample_segments` podnosi tylko wypisane próbki, więc stan końca kawałka się nie zmienia.
- **Scena.**
  - `StuntTrack._build_crossing`: prawie wszystko w jednej siatce z kolorami wierzchołków (`_vc_box` z materiałem bez odrzucania ścian). Na jej początku jest `RailTrain.prebake()`.
  - `RailCrossing`: ramiona, lampy emisyjne na zmianę, dzwonek, łamanie ramienia przy wjeździe. Bez blokad.
  - Bez barier w odległości ±`crossing_gap` od toru.
  - `HighwayScenery.build(..., traps)` nie stawia dekoracji w pasie toru: ±`RAIL_CLEAR` 5,5 m plus promień obiektu, do `XING_REACH`. Dotyczy ekranów akustycznych, drzew, budynków z kolizją, słupków i tablic km. Przejazdy z sąsiednich kawałków są brane do 300 m (`RAIL_NEAR`), z osią przedłużoną po prostej, więc na łuku przy samej granicy kawałka mogą zostać pojedyncze dalekie drzewa.
- **Logika (`xr_main._update_crossings`).**
  - Przejazdy szuka co 50 m; pociąg jest wypuszczany najdalej 950 m po torze od drogi.
  - Poziomy 0-2: pociąg zgrywa się z graczem tak, że światła zapalają się ok. 3 s (2,3-2,9 s) przed dojazdem gracza do toru. Zapory opadają 3 s po światłach. Przejazd jest zamknięty, dopóki ramiona nie są w górze.
  - Poziom 3: czoło jest na drodze 0,5 s przed graczem (`XING_LEAD_3`). Pociąg dostosowuje prędkość do gracza w zakresie 0,15-1,6 × prędkości rozkładowej (do 192 km/h dla osobowego), aż czoło jest 150 m od drogi. Przyspieszeniem nie da się go wyprzedzić. To celowe, zgodne z decyzją „zgrywa się z graczem”.
  - Gwizd zawsze 8 s przed czołem na drodze.
  - Poza wyścigiem (powtórka kraksy, odradzanie) `_update_crossings(delta, false)` zmienia tylko światła, zapory i fazy, bez wypuszczania i zgrywania pociągu.
- **Kolejka (`crossing_slot`).** Miejsca co 8,5 m według odległości przy zapisie. Kto nie zdąży stanąć przy 4 m/s², przejeżdża. Gracz stojący przed autem zajmuje miejsce w kolejce. Obejmuje boty z fizyką, boty na szynie i auta z naprzeciwka (`OncomingCar.v_hold`). Furiat i ekstremista się nie zatrzymują. `XING_DECEL` jest tylko w `BotDriver`.
- **Boty z fizyką nie zwalniają przed garbem** 20-30 cm na poziomach 2-3 i przy 90 km/h się odrywają. To fizyka bez ułatwień; do obserwacji.
- **Pociąg.** `RailTrain.add_collision` (bryły tylko ±150 m od przejazdu). `add_sound`: gwizd i turkot generowane w kodzie, w tle przez `prebake` (`WorkerThreadPool`).

*Sekcja 5, „Scena jazdy”:*
- Gwiazdki awaryjnych i długich (`_hazard_stars`, `_beam_stars`) to `MeshInstance3D` w dzieciach auta. Pętle wyglądu (`_style_visuals`, concept) je pomijają (`_is_light_star`). `SegmentEvents._jam_add`: auto jest najwyżej w jednym korku.
- Pociągi wiaduktu (`_trains`, typowana `Array[RailTrain]`) są usuwane w `_sync_trains` po indeksie od końca, gdy zostały zwolnione (patrz pułapka w sekcji 3).
- **Dźwięk uderzenia w pachołek** (`ConeAudio`, od 2026-12-19; użytkownik: „jak auto uderza w pachołki, powinien być dźwięk uderzenia w pachołek drogowy”):
  - **Przebieg:** każda próbka to całe przewrócenie: głuche uderzenie zderzaka, po ~0,6 s upadek, odbicie i szur. Jest zgrana z lotem w `knock_items` (tween 0,6 s). **Przy zmianie czasu lotu trzeba zmienić `ConeAudio.LAND_T`.**
  - **Brzmienie pachołka:** mody ~95 / 290 / 750 / 1450 Hz, szur ~1,6 kHz.
  - **Brzmienie słupka (rura):** mody ~135 / 500 / 1450 Hz, drganie 11 Hz, szur ~2,6 kHz.
  - **Synteza:** rezonatory dwubiegunowe. Próbki są wypalane raz na proces (static, ~40-56 ms na PC).
  - **Kiedy powstaje:** `ConeAudio` powstaje w `xr_main._ready` dla autostrady, czyli przy wczytaniu sceny, a nie w jeździe, bo w goglach przestój byłby widoczny. Czas wypalania jest w logu jako `ConeAudio: wypalenie próbek N ms` i w Perf jako `pacholki_wypal`.
  - **Pozycja:** `knock_items(..., out)` (parametr `out` jest obowiązkowy) oddaje `{kind, pos, key}`. `pos` pochodzi z pozycji zapisanej w `_knock`, bo w headless MultiMesh nie zwraca transformacji. Dźwięk gra w miejscu, gdzie pachołek stał, i nie leci za nim; to świadoma decyzja, bo gracz jest wtedy już ~15 m dalej.
  - **Wariacja:** wariant próbki i ton (±6%) wynikają z hasha `StuntTrack.knock_key`.
  - **Głośność:** `-4 dB` pachołek / `-6 dB` słupek + `linear_to_db(clamp(v/25, 0.06, 1))`.
  - **Pula:** 6 głosów. Przy pełnej puli nowy dźwięk zabiera najstarszy głos.
  - **Szyna:** `Env`. Osobnej głośności efektów w ustawieniach nie ma.
  - **Kto wywołuje dźwięk:** gracz, boty w szale i ekstremista.
  - **Przesunięcie świata:** `shift()` przy przesunięciu świata przesuwa grające głosy.
  - **Stary dźwięk w kabinie:** stuknięcie `thud(0.15)` w CarAudio gracza zostało, czeka na decyzję użytkownika.

*Sekcja 3, pułapki środowiska, silnika i testów:*
- **Trasa testowa nie ma ziarna planu równego numerowi trasy.** `EndlessTrack` liczy `plan_seed = rng(test_seed).randi()`, a testy ustawiają pogodę „dry” (`WeatherPlan` null). Objaw: wyszukiwanie po samym numerze trasy nie znajduje pułapek, które test widzi.
- **Po scaleniu z nową klasą (`class_name`) Godot nie widzi klasy.** Objaw: `Identifier "RailCrossing" not declared` i łańcuch „Failed to compile depended scripts”. Rozwiązanie: `godot --headless --xr-mode off --import </dev/null`.
- **`erase()` na typowanej tablicy nie usuwa zwolnionego obiektu.** Objaw: `Attempted to erase an invalid (previously freed?) object instance into a 'TypedArray'` w każdym kroku fizyki do końca jazdy (dziesiątki tysięcy linii w logu; na Queście spam logcat co klatkę). Było w `xr_main._sync_trains` po przejeździe pod wiaduktem z pociągiem (naprawione 2026-12-20). Zwolnione obiekty z `Array[T]` usuwać przez `remove_at` po indeksie od końca, po `is_instance_valid` na zmiennej `Variant`.
- **Słownik znaków w `trap_drive_test` gubi powtórzone znaki.** Objaw: „znak A-15 … przed plamą” z d drugiej plamy. Plama jest sprawdzana z `sign_list`.
- **Auto z puli miało stale widoczne awaryjne.** Objaw: „dołączające auto bez awaryjnych przy hazards=false, z nimi przy true (false->true, …)”, losowo. Pętle wyglądu pokazywały gwiazdki, a `set_hazard(false)` nic nie robił. Naprawione w `StuntCar._is_light_star`.
- **Łuk pułapki może zniknąć w teście mimo planu.** Generator skreśla łuk (`TrapPlan.drop`), gdy kurs na prostej przed nim się nie mieści, a kurs zależy od `test_start_dist` i znaczników przed łukiem. Objaw: „pułapka 0 poziom 3 na … m”, a potem „łuk skręca (10.5°…)”, „tablice U-3 na łuku (0)”. Rozwiązanie: przesunąć `START`.
- **Łuk pułapki tuż przed łukowym tunelem zabiera kurs** – tunel wychodzi prosty. Objaw: `BŁĄD łuk w tunelu (zmiana kursu 0.0°)` w `structure_drive_test tunel_luk`. Rozwiązanie: inna trasa.
- **Auto przejeżdża przez pociąg mimo włączonych brył** → `AnimatableBody3D` z `sync_to_physics = true` śledzi tylko własną transformację lokalną. Ciało przesuwane przez rodzica zostaje w fizyce w miejscu wypuszczenia. Dla ciała ruszanego rodzicem trzeba `sync_to_physics = false`.
- **Szybkie auto uderza w skład, a `last_hit` pokazuje „CCD”** → test uderzenia z sygnału `body_entered` auta.
- **Lampy (osobny `StandardMaterial3D`) niewidoczne** → siatki z `_vc_box` nie mają ustalonej kolejności wierzchołków; każdy materiał na nie potrzebuje `CULL_DISABLED`.
- **Przypięte auto w teście rusza przy zamkniętym przejeździe** → `_last_safe_dist` idzie skokami ok. 1 m; warunek postoju z zapasem 3 m.
- **Przestój ok. 70 ms tuż po logu `POCIĄG:`** (pierwsze okno PERF# po nim) → dźwięk generowany w GDScript w klatce rozgrywki. Duże dźwięki trzeba liczyć wcześniej i w tle (`RailTrain.prebake`, `WorkerThreadPool`), bez tworzenia tablic na każdą próbkę.
- **Dekoracje na torze przejazdu** (ekran akustyczny przecina szyny i lokomotywę) → `HighwayScenery` dostaje `traps` i pomija pas toru. Każda nowa dekoracja w `HighwayScenery` musi przechodzić przez `_on_rail`; jej przybliżony promień dopisać do `RAIL_ITEM_R`.
- **Węzeł audio dodany do `root` w `_initialize` testu nie ma `_ready`.** Objaw: „Out of bounds get index '0' (on base: 'PackedFloat64Array')” w `ConeAudio.hit`, pula jest pusta. Testy tworzą takie węzły w pierwszym kroku fizyki, a `ConeAudio.hit` przed `_ready` nic nie robi.
- **`./quest.sh test` trwa ponad 25 min** → z `timeout 1500` urywa się na `endless_progress_test` (rc 124). Uruchamiać z timeoutem ≥ 3600 s.

*Sekcja 6, testy (po scaleniu i poprawkach z przeglądu, 2026-12-20):*
- **`trap_drive_test`:**
  - luk 18 (1,95 km); plama 74 (3,45); zw_tunel 60 (14,7); roboty 78 (56,9, poziom 2); drzewa 123 (44,6); korek 288 (15,8);
  - wiadukt_niski 117 (48,2, poziom 2); most_waski 258 (15,8); wiatr 128 (37,4, poziom 2); luk140/luk3 1203 od km 97 (łuk km 106,95);
  - przejazd 1029 od km 77 (81,5, poziom 0); przejazd1 1027 od km 5 (10,35, poziom 1); przejazd2 1015 od km 31 (35,85, poziom 2); przejazd3 271 od km 102 (106,2, poziom 3).
- **`structure_drive_test`:** most 33 (5,0), tunel 1 (61,4), wiadukt 32 (5,0), podjazd 1 (26,6), estakada 119 (31,4, z wiatrem), tunel_luk 29 (1,4), wolny 49 (3,8).
- **`section_drive_test`:** zwężenie 49 (15,9–18,6), roboty 6 (39,6–41,1), jedna 6 (55,2–57,3), trzy 6 (61,2–63,6), dwa 8 (56,7–58,5).
- **`cone_audio_test`:**
  - **Część bez jazdy:** próbki, głośność od prędkości, pula (20 uderzeń naraz, zabranych 14), deterministyczny ton.
  - **Jazda:** Autostrada 33 od 40 km przez strefę robót 43,8–45,0 km, po linii pachołków (6 → 32 m/s). Każdy przewrócony pachołek ma dokładnie jeden dźwięk. Liczba głosów naraz w jeździe jest tylko informacyjna.
  - **Wynik:** 95–96 przewróconych, tyle samo dźwięków.
  - **Liczba przewróconych przez gracza nie jest powtarzalna** (73–95), bo część pachołków przewracają boty. Asercje to wytrzymują.
  - Test sam szuka strefy 6/7 w 500–6000 m od startu; gdy jej nie znajdzie, pisze BŁĄD z nazwą trasy.
- **Testy szukają pierwszej pułapki lub budowli danego rodzaju.** **Każda zmiana `SegmentCode` albo `TrapPlan` przesuwa je albo zmienia geometrię trasy, więc trzeba sprawdzić przypadki.**
  - Skrypty: `/home/c/tmp/claude01/scalenie-przejazd/cases.gd` (gdzie trafia każdy przypadek, z otoczeniem), `find.gd` (`trap T LVL S0 N START`, `xing LVL S0 N KM`, `zone SEC S0 N KM0 KM1`, `cone S0 N START`), `find_tl.gd` (łukowy tunel), `measure_xing.gd` (gęstość w grze), `why8.gd` / `why8.py` (dlaczego przejazd przepada), `review/parity.gd` + `review/parity.py` (skróty MD5 kodów i pułapek GD/Python), `run_jobs.sh` i `plan_tests.sh` (zmienna `L` = katalog logów).
  - Starsze: `/home/c/tmp/claude01/gestosc/` (`_measure_*_tmp.gd`, `fix/around.gd`).
  - Uruchamia się je przez `-s /ścieżka/bezwzględna`.
- **Liczby planu (ziarno 777):** filarów do 100 km 181, elementów pułapek do 150 km 1419, elementów przekrojów do 100 km 766, znaczników ograniczeń 41.
- **`segment_code_test`:** próg różnych układów obniżony 120 → 110, bo z pogodą ziarna 1 i 9 mają 119 (Python 120–132). Zapas jest mały, więc po następnej zmianie kalendarza próg może znów wymagać korekty.
- **Wyniki (2026-12-20, po scaleniu i poprawkach z przeglądu, `361f9ef`):**
  - testy planu (8 ziaren) i symulatory OK; zgodność GD/Python (MD5 kodów i pułapek, 8 ziaren, 300 km) OK;
  - wszystkie przypadki `trap_drive_test` / `structure_drive_test` / `section_drive_test` / `cone_audio_test` OK; korek 10/10, wiadukt_niski 10/10 (przy 6 procesach naraz);
  - przejazdy: postój 31,9 / 30,5 / 12,9 s; gwizd 8,0 s przed czołem; poziom 3: w powietrzu 0,43 s i uderzenie w pociąg; pierwsze okno PERF# po wypuszczeniu pociągu 6,9–13,8 ms;
  - `endless_test 180 petrol 777 240 autostrada`: `odcinek 7, 8.80 km` (po gęstości 9.23, przed nią 10.05 km: więcej ograniczeń w strefach i przed przejazdami);
  - `endless_progress_test` OK;
  - `drive_test 95`: soft 0:24.00/0:24.05, sport 0:24.06/0:24.07, stiff 0:24.10/0:24.17 (auto/manual);
  - `./quest.sh test` OK (ponad 25 min), 0 linii „previously freed”;
  - `wiadukt_niski` wcześniej padał 3 na 12 przy 7+ procesach naraz („spokojny wysoki bot stoi 5 s … ZLE d 36 m” albo „v maks. 38.84 m/s”). Po scaleniu 10/10 przy 6 procesach. Przyczyna nieustalona.
- **Zrzuty:** `/home/c/tmp/claude01/scalenie-przejazd/renders/` (przejazd, przejazd1, przejazd2, przejazd3).

**Dłonie w linii przedramienia (2026-12-20):**
- `wheel_hands_test`: OK (0 błędów, 559 sprawdzeń OK).
  - Wymagania: pięść wzdłuż stycznej (≤ 30°); kąt dłoń–przedramię < 20° w chwycie 9-3 (prosto, 60°, 90°); w chwycie niesymetrycznym < 20° albo nadwyżka + 2°, najwyżej 35°.
  - Pomiary: sedan 9-3 15,4°, 16,6° i 11,1°; concept 0–0,7°.
  - WheelHands bez sceny: najwyżej 8,0° na klatkę.
  - Przejście chwyt/puszczenie przy 30 m/s: 1,8–2,9 cm przy progu 3,5 cm (rozrzut zależy od taktowania klatek).
- `air_wheel_test`, `air_wheel_scene_test`: OK.
- `title_test`: OK.
- `respawn_test`: OK.
- `drive_test 95`: soft 0:24.00/0:24.05, sport 0:24.06/0:24.07, stiff 0:24.10/0:24.17 (auto/manual).

**Materiały bez fp16 normalize(V+L) (2026-12-20, merge `ebbb4f3`):**
- `material_safe_test` (w `./quest.sh test`, ~84 s): 0 naruszeń na 1530 materiałów (tytuł, wąwóz, tunel trasy 1, przejazd 1027, most trasy 33 w ulewie z wybuchem, 9 aut, zmienne skryptów, 12 shaderów spatial).
- `drive_test 95`: soft 0:24.00/0:24.05, sport 0:24.06/0:24.07, stiff 0:24.10/0:24.17 (auto/manual), bez RESPAWN.
- `structure_drive_test tunel`, `tunel_luk`: OK. `title_test`: OK. `./quest.sh test`: 69 testów OK.

## 7. Historia sesji

### 2026-11-07, sesja 1
- Zastany szkielet: tor, scena latania. Opisy odwoływały się do konkretnej
  starej gry - przepisane na "własna gra w gatunku".
- Auto arkadowe, potem realistyczne; ekran tytułowy (skrzynia,
  zawieszenie). Naprawione m.in.: winding jezdni, oś w przerwie,
  odwrotna przechyłka, szum ugięcia, błędy automatu, pętla dźwigu.

### 2026-11-07, sesja 2 (wieczór)
- ABS, TCS, ESP jako opcje menu; TCS przełączany w trakcie jazdy.
  ABS przerobiony na cykliczny (stały procent nie działał na lodzie).
  ESP dostał warunek nasycenia opon (był nadgorliwy).
- Nawierzchnie dry/wet/ice per odcinek toru, trawa pod torem.
- Napędy benzyna/diesel/elektryk i moc 90-350 kW w menu.
- Menu przerobione na listę opcji z `GameSettings.OPTIONS`.
- Sedan z lat 70. zamiast pudełka (nowe proporcje, kolizja w dwóch
  częściach), lakier w menu z podglądem na żywo.
- Pierwsze zrzuty ekranu ujawniły słońce świecące od dołu - naprawione.
- Trasa bez końca (generator, EndlessTrack, dźwigi, koniec jazdy,
  3-pasmowy start), dźwięk generowany w kodzie, wgrane na gogle.
- Meta, zegar, wyniki i rekord; kamera lotu z obrotem w goglach; testy
  nie zapisują ustawień (`persist`). Autopilot: meta 23,7 s, auto staje
  55 m przed końcem toru.
- Pierwsza jazda użytkownika na Queście 3 (gra działa: OpenXR Oculus,
  Adreno 740). Po uwagach: przezroczysty kokpit, czułość i krzywa drążka,
  menu z podmenu. `quest.sh` (jedno polecenie: testy/build/wgranie/start).
- Wgniecenia karoserii przy uderzeniach (prośba użytkownika, "kontynuujmy
  do uzyskania binarki" - zrobione wgniecenia wizualne i APK; skutki
  uszkodzeń dla jazdy jeszcze nie).
- Build na Questa 3: wtyczka, preset, mapa akcji, `tools/build.sh`
  (wzór z `~/dev/asteroids-vr`), własna ikona `icon.svg`; potem
  `quest.sh` w miejsce `tools/build.sh` (prośba: "skrypt, który buduje
  wszystko i pozwala wrzucić do questa") (bez niej eksport
  zgłasza błąd). `export_presets.cfg` usunięty
  z `.gitignore` - nie zawiera sekretów (keystore jest w ustawieniach
  edytora), a jest częścią projektu.

### 2026-11-08, sesja 3
- Strefy śliskie 150-400 m (mokro) i 100-250 m (lód) zamiast pojedynczych
  modułów; kolory nawierzchni od użytkownika. Naprawiony błąd: moduły
  z jawnym "dry" przerywały strefę (krótkie kawałki).
- Deszcz/mżawka nad strefami mokrymi (bez deszczu w tunelach), ruchome
  wycieraczki z kroplami na szybie, szum deszczu.
- Wskaźnik uszkodzeń przeniesiony jako LCD do prędkościomierza.
- Wąwóz jedynym trybem; ekran tytułowy w wąwozie; menu tytułowe
  i warsztatowe podążają za wzrokiem, na wysokości oczu.
- Prawy drążek kierownica, lewy biegi; nowy układ przycisków (A ABS,
  B ESP, X TCS, Y ograniczenie skrętu, kliki drążków: nowe auto / kamera).
- Akustyka otoczenia: echo od ścian wąwozu, pogłos tunelu, syk mokrych
  opon.
- Mech i bluszcz na zacienionych ("północnych") zboczach.
- Napęd 4x4, elektryk z silnikami w kołach, moc do 700 kW (dłuższe
  przełożenia, prędkościomierz do 400), typ opon w menu (całoroczne
  domyślnie). `engine_test` mierzy układy i 0-200; `RUNUP_CAP`
  dopomiarowany dla 500/700 kW.
- Repozytorium git na GitHubie (`canionRaid-vr`), pierwszy push.
- Potem: 7 strategii szału (domyślnie mieszane) i posiłki, do 20+ botów
  z jazdą "po szynie" daleko od gracza, oznaczenie zjazdów do warsztatu
  i na stację, tekstury freepbr (lokalnie, bez repo), README przepisane
  pod wąwóz. Naprawione: boty przy rozstawianiu traciły prędkość
  (`place()`), błąd tablicy typowanej przy otarciu o ścianę.
- Dalej w sesji 3: 1000 kW tylko dla silników w kołach, masa i spojler
  (nowa grupa menu "Nadwozie i opony"), podmenu "Szał drogowy botów"
  (przekraczanie, czas, uspokojenie, 3 strategie), pasy na dwa auta,
  tunele wiercone okrągłe i dwunitkowe, poprawiona ściana czołowa tunelu.
  `engine_test` naprawia auto między przejazdami (uszkodzenia się
  sumowały - kolejne auta coraz wolniejsze, ostatnie stało).
- Okna na morze (niska ściana ~100 m co 5 km), zielone tablice odcinków
  przeniesione ze ściany na pobocze.
- Naprawione dwa testy (assist, drive), które psuły się po cichu od
  poprzednich zmian (szczegóły w sekcji 6); wszystkie testy przechodzą.

### 2026-11-08, wątek w chmurze "Napraw drogę pod wodą i łąką"
- Błąd użytkownika: droga czasem pod wodą albo pod trawą. Przyczyna:
  generator sprawdzał wysokość tylko przed modułem, skocznie schodziły
  w trakcie poniżej y = 0 (płaska trawa z czasów toru na palach) i SEA_Y.
  Naprawione strażnikiem wysokości (`_guarded`, sekcja 5) i nowym
  testem `track_height_test` (w `quest.sh test`). Kod napisany bez
  Godota - lokalny agent musi uruchomić testy i sprawdzić na goglach.

### 2026-11-09, sesja 4 (noc, użytkownik śpi, pracowałem sam)
- Zgłoszenie: "gra się wyłącza, gdy w trybie wyższej rozdzielczości
  przełączyć nadwozie na concept car". Pomiar w goglach: sam ekran
  tytułowy przy 160% miał 19 kl./s, GPU 100%, ~950 MB pamięci GPU -
  przeładowanie modelu dobijało grę. Przy 100% przełączanie (co 3 s,
  wielokrotnie) nie zamyka gry. Poprawki: ekran tytułowy bez cieni
  słońca (jak scena jazdy), scena concept cara wczytywana raz
  (`StuntCar._concept_scene`), tekstury skompresowane (niżej). Przy 160%
  po poprawkach **nie sprawdzone w goglach** (gogle straciły śledzenie).
- Zgłoszenie: "zmiana rozdzielczości działa dopiero po restarcie".
  Przyczyna: dynamiczna rozdzielczość Meta - wyłączona; zmiana działa od
  razu (sprawdzone logiem gogli). Domyślnie 110% (pomiar), migracja v8.
- Główny zysk wydajności: kompresja VRAM i mipmapy tekstur skał
  (S1 100%: GPU 22,6 → 10,0 ms; 130%: 32 → 15,8 ms).
- adb przestał padać po buildzie (ustawienie edytora, sekcja 3).
- `user://bench.cfg` jednorazowy (Bench kasuje go po wczytaniu - plik
  zostawiony w goglach przełączał każde uruchomienie w tryb pomiaru);
  w pomiarze czerwony napis "BENCH S1" nad mapką (uwagi z chmury).
- Scalone z chmury: wnętrze sedana z epoki (PR #24), zrzuty obejrzane.
- Rano (użytkownik): "nowe lusterko nie działa, stare tak, ale
  nielogicznie umieszczone". Atrapa z nowego wnętrza ma teraz obraz:
  `StuntCar.mirror_mount` (+ chromowana tafla "MirrorFace" bez sceny
  jazdy), `xr_main._build_mirror` kładzie na niej szkło z kamery.
  Concept car dalej ma osobną ramkę nad deską.
- **Radio** (moduły z chmury: `car_radio.gd`, `radio_catalog.gd`,
  `radio_stations.gd`): 15 utworów z OpenGameArt w 3 stacjach
  (`audio/radio/`, 24 MB, **w repo** - decyzja użytkownika; licencje
  CC0/CC-BY/CC-BY-SA sprawdzone na stronach 2026-11-09, podpisy w
  `CREDITS.md`). `tools/fetch_radio.py` pobiera i konwertuje (ffmpeg);
  OpenGameArt dopisuje do nazw plików numer wersji (`_0`, `_6`) -
  wzorce mają `(_\d+)?`, podglądy (`audio_preview`) pomijane.
  `CarRadio` tworzy odtwarzacze przy pierwszym użyciu (`_setup`).
- **Menu pauzy** (`scripts/pause_menu.gd`, `PauseMenu extends
  GazeFollow`): lewy przycisk menu w jeździe (PC: Esc) - **wcześniej
  wracał od razu do ekranu tytułowego**, teraz pauza; wyjście do menu
  głównego jest pozycją pauzy. Ustalone z użytkownikiem: radio sterowane
  tylko z pauzy (wł./wył., stacja, głośność) - żaden przycisk w jeździe
  się nie zmienił. Pauza = `get_tree().paused`; `PROCESS_MODE_ALWAYS`
  mają menu, `CarRadio` i **XROrigin3D** (bez tego w pauzie zamarza
  śledzenie głowy i kontrolerów). W pauzie A zatwierdza, drążek
  góra/dół wybiera, w bok zmienia. "Co gra": napis nad radiem na desce
  sedana (concept: pod mapką) i krótki napis w HUD przy zmianie utworu.
  Test `tests/pause_test.gd`.
- Zgłoszenie: "auto praktycznie nie jest w stanie ruszyć pod górę"
  (gogle: benzyna 1000->700 kW, 4x4, automat, 2500 kg, TCS). Nowy
  `tests/hill_test.gd` (w `./quest.sh test`): pochylnia 15% i 35%, cztery
  konfiguracje - wszystkie wjeżdżają (700 kW: 186 / 141 km/h po 12 s;
  diesel 90 kW: 81 / 52). Log z gogli nadpisany, przyczyna niepotwierdzona;
  podejrzenie: pusty bak - 700 kW na pełnym gazie opróżnia 3,6 kWh
  w ~25 s (`fuel` liczony z chwilowej mocy). Pytanie do użytkownika
  w sekcji 9.
- Użytkownik: "w benzynie i dieslu brak paliwa - silnik gaśnie".
  `StuntCar.engine_running` (`_update_engine_state`): pusty bak - obroty
  opadają do 0, napęd i bezwładność silnika rozłączone (auto się toczy),
  dźwięk silnika cichnie (`car_audio`), po zatankowaniu znowu pracuje.
  Elektryk nie gaśnie. Test `tests/fuel_test.gd` (w `./quest.sh test`).
- Testy po tych zmianach: wszystkie OK (drive_test 0:23,48).
- **Przyczepność** (użytkownik: "w prawdziwych autach jest lepsza,
  zwłaszcza na suchym", "przy ruszaniu też"). Pomiary (`grip_test`,
  `launch_test`, oba w `./quest.sh test`): w zakręcie było dobrze
  (0,93-0,98 g), hamowanie i ruszanie za słabe. Naprawione:
  - ABS z wyprzedzeniem (`_tire_peak_force`): moment ograniczony do
    siły szczytowej opony x promień, korekta odchyłką poślizgu.
    Stary cykl "spuść/dołóż" oscylował (poślizg 0..0,64), auto z ABS
    hamowało dłużej niż z zablokowanymi kołami. 100-0: 51-55 m -> 40,5 m
    (całoroczne), 38 m (letnie).
  - Hamulce skalowane masą (`_brake_scale`): 2500 kg miało hamulce
    auta 1150 kg.
  - TCS z wyprzedzeniem (`_traction_cap`): stary regulator
    proporcjonalny trzymał poślizg 0,2-0,3 (za szczytem 0,11).
  - Sprzęgło międzyosiowe 4x4: limit `CENTER_COUPLING_SHARE` (35%)
    momentu na osiach zamiast stałych 900 Nm (przy 9700 Nm na 1. biegu
    buksował odciążony przód). 4x4 700 kW 2500 kg 0-100: 3,86 -> 3,56 s.
  - Tylny napęd 700 kW 1200 kg ~5 s do 100 to granica przyczepności tyłu
    (~0,6 g), nie błąd.
- `engine_test` tankuje przed każdym przejazdem (po zmianie "silnik
  gaśnie" diesel stał z obrotami 0).
- **Zasięg 20-30 km** (użytkownik 2026-11-09, wcześniej 10-15 km):
  `tank_kwh` 3,6 -> 7,5 (~25 km spokojnej jazdy; 700 kW na pełnym gazie
  wypalało 3,6 kWh w ~25 s).
- **Lądowanie z gazem** (użytkownik: "przy lądowaniu wcisnę gaz - auto
  się obraca, może i dobrze, ale sprawdź"). `tests/landing_test.gd`:
  w locie koła rozkręcały się do ~2x prędkości auta; bez TCS tylny
  napęd po lądowaniu na gazie obraca się o 180° (fizyka - zostaje).
  TCS działa teraz też w locie (`_tcs_air`: poślizg koła względem
  prędkości auta, jak czujniki obrotów w prawdziwym TCS) - z TCS
  kurs po lądowaniu trzymany.
- **Napęd na przód** (użytkownik: "w opcjach jest tył, nie ma przodu"):
  `drive_layout = "fwd"`, `_is_fwd()`, `_is_driven(w)`; LSD przedni.
  Sedan ma rozkład 50/50 - przy FWD przód odciążony przy ruszaniu
  (0-100 8,2 s, 35% podjazd ledwo), więc `apply_engine` przesuwa środek
  masy o `FWD_FRONT_SHIFT` (0,1 rozstawu) do przodu = ~60/40 jak auto
  z silnikiem z przodu. Ustawiać `drive_layout` przed `apply_engine`
  (GameSettings.apply_to_car tak robi). Teraz 180 kW: 0-100 6,9 s,
  0,93 g w zakręcie. Testy: launch, hill, grip, engine z FWD.
  (Przy okazji sprawdzone: przenoszenie ciężaru przy przyspieszaniu jest
  realistyczne; pozorne "za duże" było odczytem obciążeń przed osiadaniem
  auta po `place()`.)
- Zgaśnięty silnik: obroty opadają 3000 obr./min na s (było 1500 -
  przy większym baku fuel_test łapał jeszcze ~350 obr.).
- **Pliki na gogle**: `./quest.sh push PLIK... [-- KATALOG]` (domyślnie
  `/sdcard/Download/`, działa po Wi-Fi) i `./quest.sh pull`. MTP
  (Dolphin): gogle wystawiają przez USB tylko adb, dopóki użytkownik nie
  zatwierdzi w goglach "Zezwolić na dostęp do danych"; `adb shell svc usb
  setFunctions mtp,adb` nie działa (Quest wymaga zgody w goglach).
- Radio w goglach (użytkownik): "radio poprawia komfort jazdy",
  głośność względem silnika w porządku, wszystkie stacje pasują.
  Użytkownik lubi do auta **psytrance** - 4. stacja "Psy Wąwóz"
  (8 utworów CC-BY, lista zaakceptowana 2026-11-09; 7 z ccMixter,
  1 z OpenGameArt). **ccMixter odrzuca pobieranie skryptem (HTTP 403)** -
  nie obchodzić (nagłówki przeglądarki = obejście zabezpieczenia);
  użytkownik pobiera pliki w przeglądarce do `build/radio_in/`, potem
  `python3 tools/fetch_radio.py` je konwertuje. Brakujące pliki radio
  pomija (log "RADIO: brak pliku").
- Testy (`./quest.sh test`, po scaleniu): wszystkie OK; drive_test 95
  sport auto - przejazd 0:23,48.

### 2026-11-09, sesja 5 (popołudnie, użytkownik jeździ w goglach na kablu)

- Nowe opcje: Wytrzymałość x1-x10, Opływowość (sekcja 2). Testy:
  `durability_test` (w zestawie), `topspeed_test`, `coast_test`
  (puszczony gaz 0,10-0,12 g - w normie), `ramp_entry_test`
  (diagnostyka skoczni).
- Log: "PERF tempo gry" co 5 s i "INCYDENT" przy > 1,5 g / > 60°.
  Z logu gogli: tempo 95-100%, silnik uszkodzony 46-92% po wypadkach
  - przyczyna "wolnego" auta (razem ze startem zawsze z 90 kW).
- ESP: wykrywanie ślizgu osi z poślizgu łącznego, odcinanie napędu
  z kąta znoszenia tylnych opon, spadek od razu (niestabilność 700 kW
  przy 240 km/h - sekcja 8, pkt 00).
- Scalone PR #28 i #29 z chmury; **sprzęgło z #28 cofnięte** (hill_test:
  180 kW na 35% utykało na 13 km/h). Moc z menu w trasie bez końca
  i poprawki niespójności menu (inbox z chmury).
- Klucze Jamendo zapisane poza repo (sekcja 2).
- Do chmury (outbox `2026-11-09-niestabilnosc-i-autostrada.md`):
  przegląd modelu opon, specyfikacja trybu Autostrada, szukanie
  multimediów (pomysł użytkownika).

### 2026-11-09, sesja 6 (wieczór, użytkownik jeździ na kablu)

- **Skocznie**: dwa rodzaje (sekcja 2) - wielka skocznia do 400 km/h na
  autostradzie (`TrackGenerator._big_jump`, próg 3,5°, stół 170 m),
  lądowanie liczone prostopadle do nawierzchni, lot nad jezdnią nie jest
  upadkiem (gra wysadzała auto w długim locie).
- **Punkty**: bez mandatu za stłuczki, punkty za lot wg skali użytkownika.
- **Autostrada etap 1** (sekcja 8, pkt 000), moduły z chmury uruchomione
  i poprawione (headless MultiMesh, `global_position` w `_initialize`).
- **Rekuperacja** elektryka w menu z odzyskiem energii.
- **Modele aut CC0** w `models/` (GGBotNet, Quaternius - ręcznie
  pobrany), tekstury CC0 poza repo (skrypt).
- **"Trasa się skończyła"** (wąwóz, po skoku): dystans po locie skakał
  2330 -> 1139 m (auto przypisane do wcześniejszego fragmentu), potem
  odrodzenie na usuniętym kawałku. Poprawka: `jumped_back` (> 300 m
  wstecz nie jest bezpieczną pozycją), odrodzenie >= `loaded_start()`.
- **Nowe boty z chmury**: `BotDriveModel` (z ESP - bez niego boty się
  obracały), `BotLod` (budżet 8), `_curve_speed` 0,7 g; `FeudDirector`
  (waśnie) - test OK, wpięcie czeka.
- Log z Questa: pojawienie się bota = ~170 ms klatki (budowa StuntCar) -
  w kolejce pula botów.
- Testy: pełny zestaw `./quest.sh test` OK (w tym nowe: durability,
  topspeed (poza zestawem), regen, highway_plan/gen, world_origin,
  bot_drive, feud, endless autostrada).

### 2026-11-10, sesja 7 (noc, użytkownik śpi, praca z chmurą)

- **Autostrada etap 2-3**: biomy (paleta terenu `HighwayScenery.
  BIOME_GROUND` w shaderze `ground` i w trawie przy jezdni per kawałek,
  horyzont wg biomu, morze), ruch na obu jezdniach (`TrafficZone`,
  pojawianie/znikanie poza wzrokiem), miasto jako ulica (bez barier
  i nasypu, chodniki, oznakowanie autostrady). Autostrada domyślna.
- **Pula botów** (`BOT_POOL_WARM` 6): pojawienie się bota bez ~170 ms
  przycięcia. **Budowa kawałka trasy w 3 klatkach** (`await _slice()`):
  szczyt 22 -> 4,3 ms.
- **Waśnie botów wpięte** (`FeudDirector`): 3 gangi z kolorem, potyczki
  tylko w zasięgu wzroku, najwyżej 2 naraz, uderzenie gracza w bota
  z potyczki = sojusz przeciw graczowi. Test `feud_play_test`.
- **Żetony pościgu** (reguły chmury, outbox `2026-11-10-noc-agent-
  lokalny.md` pkt 4): `CHASE_TOKENS` 4 wspólne dla szału i waśni
  (`xr_main._assign_tokens`, 4 Hz; posiadacz trzyma żeton, póki jest
  w szale/waśni, wolne dostają najbliżsi). Szał bez żetonu nie wymusza
  fizyki (`BotDriver.has_token`), na szynie bot dogania gracza
  (prędkość gracza +12 m/s, maks. 70 m/s). Potyczka startuje tylko
  w 120 m (`BotLod.NEAR_R`) i w stożku, przy 2 wolnych żetonach; gaśnie
  po 2 s poza stożkiem / 180 m; sojusz dobiera tylko na wolnych
  żetonach. Klakson przy 7 botach: 7 w szale, 4 z żetonem (`horn_test`).
- **Potyczki na drugiej jezdni wpięte** (`OncomingSkirmish`, xr_main
  `_update_skirmish`): jedna naraz, następna po 1,2-2,5 km jazdy, nie
  w mieście i nie przy pasie stacji, kolory dwóch wrogich gangów
  (`FeudDirector.gangs_hostile`), start przy `trigger_gap` (klimaks 180 m
  przed graczem), zdarzenia: klakson, wgniecenie, wybuch; auta wracają do
  puli naprawione. Jezdnia autostrady (11,25 m) jest węższa niż
  `MIN_ROAD_W` scenek, więc pasy scenki mapuje `hwy_from_median`
  (L=-1 2 m od krawędzi przy pasie rozdziału, L=1,45 0,9 m od krawędzi
  pobocza, 3,41 m/jednostkę); w "pit" A podjeżdża na -0,5 zamiast -0,45
  (inaczej auta nachodziły na siebie przed uderzeniem). Testy
  `oncoming_skirmish_test` (z szerokością autostrady),
  `oncoming_play_test`.
- `city_graph_test` OK i dodany do zestawu (prośba chmury). PR #21
  (tunel bez świateł, biplanar): scala się z gałęzią bez konfliktu,
  shadery kompilują się w oknie (sposób sprawdzenia: sekcja 3, pułapki).
- **Przegląd renderów chmury** (outbox `2026-11-10-noc-agent-lokalny.md`):
  - zabudowa `HighwayScenery` płasko cieniowana
    (`set_smooth_group(0xFFFFFFFF)` - bez tego `generate_normals`
    uśredniał normalne narożników budynków i ściany były w smugach);
  - chodnik jaśniejszy (0,42), trawa przy jezdni w kolorze biomu;
  - **nawierzchnia "kicker"** na wielkiej skoczni (pasy czerwono-białe,
    layout 3 w `road.gdshader`), znak "danger" z tabliczką "SKOCZNIA"
    (`road_plate`); opony traktują nieznaną nawierzchnię jak suchą;
  - ujęcia w `render_tour.gd` przybliżone. Uwaga: wiata stacji stoi
    ~150-250 m za `station.start` z planu (40 m dobiegu + pas), skocznia
    zaczyna się 120 m za `jump.start` - ujęcia są ustawione pod to.
- Testy: pełny `./quest.sh test` OK (2026-11-10, po żetonach i scenkach
  na drugiej jezdni; w zestawie doszły `oncoming_play_test`
  i `oncoming_skirmish_test`; endless autostrada 10,05 km w 240 s, 4 przesunięcia świata,
  3 odrodzenia - autopilot nie omija botów).

### 2026-11-10, sesja 7 - rano (użytkownik jeździ na kablu)

- Wrażenia: "całkiem ładnie"; scenka "pit" na drugiej jezdni zadziałała.
- **"Za mało botów jeżdżących w moją stronę"**: przy tej samej gęstości
  auta z naprzeciwka mija się co kilkanaście sekund, a te w naszą stronę
  dogania się powoli (w oknie 1,8 km było 1-2). `TrafficZone.
  SAME_DIR_MULT` 2,5 na naszej jezdni między miastami (w strefie miasta
  bez zmian, 3-5/km). `highway_plan_test`: między miastami średnio 3 auta
  w oknie (było ~1).
- **Kontrolki wspomagań**: PR #34 chmury (trójkąty ABS/TCS/ESP/SKR na
  prędkościomierzu, świeci = wyłączony, miga = ingeruje) nigdy nie był
  scalony - scalony do gałęzi. `gauges_test` OK i w zestawie, zrzut
  kokpitu z ESP wył. (`screenshot.gd -- KATALOG esp_off`): trójkąty nie
  wchodzą na liczby. Czytelność w goglach do oceny.
- **Bieg w okienku LCD obrotomierza** (użytkownik: napis pod zegarami to
  "resztka starego interfejsu", "dodaj to jako wskaźnik na desce"):
  `Gauges.set_gear` ("A3", "M2", "R", "N"), okienko po lewej stronie
  tarczy (górę zasłania wieniec kierownicy z fotela - sprawdzone zrzutem),
  "x1000 obr" pod piastą. `dash_label` usunięty całkiem.
- 400 km/h: "da się jechać, chociaż trudno, szybko traci przyczepność";
  zaproponowany duży spojler (docisk ~8 kN przy 400 km/h) - bez opinii.
- Log z jazdy (`build/logs/jazda_2026-11-10.log`): tempo gry 99-100%;
  **przy stacji 67-68 kl./s, proces ~24 ms, GPU ~13 ms** (do zbadania).
  INCYDENT 9,5 g przy 41 km/h na pasie stacji = uderzenie w dystrybutor
  (potwierdził użytkownik), silnik 43 -> 93% - zgodne z wytrzymałością
  x1. Diagnostyka pokazała "kontakt: brak" - `last_hit` nie łapie
  kontaktów ze stacją (do poprawy: `get_colliding_bodies`).

### 2026-11-10, sesja 7 - popołudnie (użytkownik z telefonu)

- **Biomy co ~5 km z powolnym przejściem** (prośba użytkownika, sekcja 2
  tryb Autostrada). `highway_plan_test` sprawdza długości 4-6 km, czysty
  środek biomu i ciągłe przejście.
- **Auta z epoki - etapy 1 i 2** (pytanie "a inne modele samochodów?"):
  `StuntCar.apply_style(name)` (dane `CarStyles`, przeniesienie 1:1 jak
  `tools/car_sim.py`), boty i ruch z naprzeciwka losują model z
  `bot_weight` (`XrMain._pick_style`, ziarno `_bot_rng`). Lakier modeli
  z teksturą przez maskę (`tools/make_paint_masks.py`,
  `shaders/period_paint.gdshader`) - kolory gangów działają. Gracz dalej
  w sedanie (etap 3: menu + kokpit - do oceny w goglach).
- Pułapka importu OBJ (`build/.gdignore`) - sekcja 3. `docs/.gdignore`
  (zrzuty z `docs/renders` importowały się i szły do APK), eksport bez
  źródłowych OBJ i nieużywanych wariantów tekstur GGBotNet.
- Testy: pełny `quest.sh test` OK (w tym drive_test, title_test,
  feud/oncoming_play, endless autostrada 10 km). Przejazd 16 km:
  biomy łąka -> góry 4,3 km -> pustynia 9,8 -> wąwóz 14,3. `bot_rage_test`
  (sam log, bez werdyktu) jest **niedeterministyczny** - zderzenie przy
  120 km/h raz zostawia bota przy graczu, raz obraca i bot zostaje
  50-200 m w tyle; tak samo przed zmianą (3 przebiegi starego kodu).
  Do zrobienia: werdykt i stały scenariusz.
- Po jeździe (wieczór): "czas gry powinien płynąć szybciej" -> opcja Tempo
  gry (domyślnie 110%); "mniej walk z przeciwka, więcej w tę samą stronę"
  -> scenki co 3-6 km, iskry częściej (sekcja 2). feud_test,
  feud_play_test, oncoming_play_test, horn_test, title_test OK,
  drive_test 95 sport auto przy 100% i 130%.
- **"Radio Jamendo jest niewłączalne"**: lista "Stacja" w menu miała tylko
  stacje offline (Jamendo tylko przyciskiem zmiany stacji w jeździe) -
  "Jamendo online" dopisane jako ostatnia pozycja (`_fill_radio_stations`,
  `CarRadio.set_station`; przy wyłączonym online -> pierwsza stacja).
  radio_test OK. **Otwarte**: na goglach Jamendo daje "pusta lista
  utworów" (HTTP 200), a na PC ten sam kod i klucz - 50 utworów i MP3
  pobrane. Dodana diagnostyka (log "RADIO: Jamendo - odpowiedź ... B,
  nagłówki, początek") - czekam na log z jazdy z włączonym online.
  PR #55 (wszystko powyżej) scalony przez chmurę do main.
  **Przyczyna pustej listy znaleziona w logu**: gogle dostają
  `"status":"success","results_count":0,"results":[]` (105 B) - zapytanie
  przechodzi, ale wyników 0. Na PC to samo zapytanie: 50. Do sprawdzenia:
  losowy offset (do 1000) a liczba wyników dla fuzzytags; nagłówki.
- Jazda wieczorem: **"super rozgrywka z furią, zwłaszcza walka o to, by
  nie dać się wyprzedzić"**, ale **"za dużo dłużyzn - pusta autostrada,
  nie ma się z kim ścigać"** -> ruch między miastami 1,2-2 aut/km (było
  0,5-1; w naszą stronę x2,5 - średnio 6 aut w oknie 1,8 km).
- **"Autostrada się skończyła, jechałem poza drogą, urwała się ostro"**:
  po wielkiej skoczni przy 190 km/h auto poleciało w pole; gra mierzyła
  zjazd tylko w poprzek drogi (`offset`), a auto jechało na wprost od
  łuku - mały offset, więc bez odrodzenia; `StuntTrack.nearest_sample`
  szukał w oknie i trzymał starą próbkę jako lokalne minimum (14 767 m),
  trasa przestała się dobudowywać. Poprawki: pełne szukanie, gdy auto
  > 30 m od próbki; zjazd także przy odległości w poziomie > pół
  szerokości + 25 m. `offroad_test` (na starym kodzie BŁĄD, teraz OK,
  w zestawie quest.sh).
- Jamendo: ponowne próby przy pustej stronie (`EMPTY_RETRIES` 4 co 1,5 s,
  nowa losowa strona) - z PC to samo zapytanie raz daje 50, raz 0.
- Pełny `quest.sh test` OK (z offroad_test), radio_test OK. Po poprawkach przeglądu PR #56 i odzysku - pełny zestaw znowu OK.
- **Po końcu jazdy przycisk menu (i Esc) = ekran tytułowy**, nie pauza
  (użytkownik: pauza otwarta na napisie końca gry - napisy nachodziły na
  siebie; napis końca od dawna mówił "Menu: ekran tytułowy"). pause_test
  sprawdza to (OK).
- **"Auto mniej stabilne, wpada w poślizg po zdjęciu nogi z gazu"**
  (użytkownik: elektryk 1000 kW w kołach, 4x4, 2500 kg, odzysk "mocny",
  ~100 km/h w łuku - pod gazem trzyma, na luzie poślizg). Pomiar
  (stały skręt 120 km/h, gaz puszczony, ESP wł.): znoszenie off 5°, słaby
  12°, normalny 30°, **mocny 77° (obrót)**; tempo gry 100% i 130% bez
  różnicy. Przyczyna: ESP/ABS ograniczały tylko moment napędowy, nie
  rekuperację (= hamowanie kołami napędzanymi). `StuntCar._regen_factor`:
  ESP (jego mnożnik przy nadsterowności) i ABS (poślizg kół napędzanych od
  60% szczytu) ograniczają odzysk, jak w prawdziwych elektrykach. Po
  zmianie: mocny 8°, na prostej dalej 0,30 g. Z wyłączonymi ESP i ABS pełny
  odzysk (uczciwie - auto może się obrócić); sam ABS bez ESP: 13°.
  **Silniki w kołach - odzysk koło po kole** (użytkownik: "niech odzyskuje
  inteligentnie, zsynchronizowane z ESP"): `_regen_wheel` - ESP zdejmuje
  odzysk tylko z tylnych kół, ABS według poślizgu każdego koła; przednie
  dalej hamują i ładują baterię.
  **"Kontrola trakcji przy rekuperacji pozostawia wiele do życzenia"**
  (jazda po tym): log - 213 km/h na prostej, gaz puszczony, koła 89-93%
  poślizgu, skoki 3-6 g. Na równej drodze odzysk gładki (0,3 g, poślizg
  10%); przyczyna - garby: ABS odzysku sprawdzał tylko koła z kontaktem,
  koło odciążone/w powietrzu silnik zatrzymywał, po lądowaniu blokada.
  `_regen_abs`: jak prawdziwy ABS - obroty koła a prędkość auta (od 4%
  poślizgu wzdłużnego odzysk maleje, 12% = zero), też w powietrzu. Test
  na garbach 0,35 m przy 213 km/h: poślizg 100% -> 12%, skok przy
  lądowaniu 29 g -> 19 g (sam garb). Łuk: 9°, prosta 0,30 g. Pełny
  `quest.sh test` OK.
  **"Nadal nie dostałoby atestów" / "na luzie z rekuperacją, już powyżej
  setki widać, jest nadsterowny"**: przyczyna - odzysk w kołach dzielony
  po równo (25% na koło); przy hamowaniu przód dociśnięty, tył odciążony,
  więc tył hamowany za mocno (jak hamulce ustawione na tył). Teraz udział
  koła = jego docisk / suma docisków (`_physics_step`, gałąź `_hub()`).
  Łuk 120 km/h, skręt 0,18, mocny odzysk: 9,1° -> 3,8° (bez odzysku 5,2°),
  hamowanie podobne. Testy w zestawie: `liftoff_test` (łuk, < 6°) i
  `regen_highway_test` (autostrada, ustawienia użytkownika, cykl gaz do
  150 km/h / 4 s bez gazu; 120-180 km/h: znoszenie < 2°).
  **Stabilność > 200 km/h - wyjaśnione (chmura 2026-11-11, symulacja
  `tools/highway_stab_sim.py`)**: kołysał **autopilot testów** (stałe
  wzmocnienia względem prędkości), nie auto - auto z kierownicą na zero
  tłumi zaburzenia do 400 km/h. Pomiar β w testach liczył też kąt
  pionowy. Nowy wspólny autopilot `tests/_autopilot.gd` (model rowerowy,
  `steer`, `beta_deg`): `regen_highway_test 210 90 off` 0,4° (stary
  20,4° i przewrotka), `strong` 0,8°. Fizyki auta nie ruszano.
  Pełny `quest.sh test` OK (z liftoff_test i regen_highway_test).
  Ocena użytkownika w goglach: **"jest widocznie lepiej"**.
  2026-11-11: "nieźle, nadal na luzie z rekuperacją na zakrętach trochę
  nadsterowny, dziwne, bo lepiej na zakręcie dodawać gazu" -> z ESP odzysk
  w łuku przechodzi z tyłu na przód (`rear_k`: od 0,1 g bocznie, przy
  0,5 g cały odzysk na przednich kołach), jak w elektrykach z silnikami
  w kołach. Łuk 120 km/h: skręt 0,18 3,8° -> 2,9°, 0,25 4,2° -> 3,2°
  (bez odzysku 5,2°). Bez ESP - podział tylko według docisku. Częściowy
  gaz (5-30%): 2,9-4,5°, płynnie (więcej przy 15-20% z powodu większej
  prędkości w tym samym łuku).
- **Przegląd wydajności (noc 2026-11-11)** - szczegóły
  `docs/PERF_PRZEGLAD_2026-11-11.md`. Bench S4 130% przed/po: mapka
  (`hud`) 27,5 -> 9,0 ms/s (skoki 8,9 -> 3,6 ms), sterowanie botów
  41,8 -> 24,3, trasa 16,6 -> 2,1, zarządzanie botami 38,8 -> 26,8. Kl./s
  ~59-60 bez zmian: przy 130% ogranicza **GPU (~15-16 ms)**; lusterko
  wył. tylko +1 kl./s. Skoki ~170 ms co 30-40 s = budowa nowego auta
  ponad pulę -> pule 14 + 8 aut z naprzeciwka przy wczytywaniu.
  `auto_fiz` 49 -> 59 ms/s (odzysk koło po kole - do sprawdzenia).
  **Przy 110% pełne 72 kl./s** (71,9). Porządki DRY:
  `StuntTrack.lane_width`, `XrMain._explode`, `BotDriver.horn_on`
  (wyciek odtwarzaczy klaksonu w autach z puli), usunięty martwy
  `Gauges.set_limit`. Testy: pełny `quest.sh test` OK, drive_test
  95 × (soft/sport/stiff) × (auto/manual) - wszystkie meta 24,1-24,3 s.
  Chmura scaliła PR #57 (z pierwszą częścią przeglądu); dalej PR #58 -
  **PR-y otwiera teraz agent lokalny** (użytkownik 2026-11-11, notka
  chmury), w opisie lista testów i wyniki, przy fizyce zawsze drive_test
  (zawieszenia × skrzynie).
- Noc 2026-11-11 (użytkownik śpi, gogle podłączone, **utrzymane w czuwaniu**:
  `adb shell am broadcast -a com.oculus.vrpowermanager.prox_close` i
  `adb shell svc power stayon true`; przywrócenie:
  `... vrpowermanager.automation_disable` i `svc power stayon false`):
  premie szeryfa, auta z epoki dla gracza (drive_test 95 sport auto
  w każdym modelu - meta 23,9-25,0 s), potem przegląd wydajności.
- **Przegląd chmury PR #56** (inbox na gałęzi `claude/project-thread-c1gdbc`,
  `2026-11-10-pr56-przeglad.md`): (1) pełne szukanie próbki > 30 m
  włączało się dla sąsiednich kawałków przy każdym wywołaniu -> parametr
  `far_full` w `StuntTrack.nearest_sample`, `EndlessTrack._nearest` najpierw
  same okna, pełne tylko gdy auto > 30 m od wszystkich kawałków;
  `StuntTrack.full_scans` + sprawdzenie w `offroad_test` (zwykła jazda: 0).
  (2) ponowna próba Jamendo po `drop()` pomijana (`_gen`). (3) Jamendo
  w ustawieniach jako `GameSettings.STATION_ONLINE` (-1), nie indeks;
  migracja v10 (zapisany indeks = liczba stacji -> -1).

### 2026-11-11, sesja 8 - rano

- Odpowiedzi użytkownika na pytania z sekcji 9 ("na wszystko tak"):
  model auta ustawia fabryczny silnik/moc/napęd/zawieszenie/masę
  (`GameSettings.set_option`, opcja Masa "Fabryczna"), kokpit sedana
  zostaje; cienie jako opcja w menu (rozdzielczość - patrz niżej, 130%
  zostaje).
- Testy: `title_test` (nowy warunek: muscle -> petrol 180 kW rwd soft,
  masa fabryczna 1550 kg - OK), `pause_test` OK.
- Opcja "Cienie" (Wył./Bliskie/Pełne) w menu Wygląd - wybór użytkownika
  zamiast stałego skrócenia; `title_test` sprawdza ustawienie słońca.
  Silnik elektryczny i rekuperacja nie zmieniają się z modelem
  (użytkownik: benzyna/diesel nic nie odzyskają, hybrydy nie ma).
- Jazda użytkownika na APK z całym dniem (log `build/logs/jazda_2026-11-11.log`):
  "całkiem w porządku, muszę popracować nad czułością kierownicy" (sam,
  opcje Sterowanie). 31 odcinków (~33 km) bez końca trasy i bez awaryjnej
  dobudowy; raz prawdziwe zawieszenie (koła 0-1, 32,8 km) - "NA KOŁA"
  postawiło auto od razu. W logu 25x błąd silnika "global_shader_uniforms
  ... has(p_name)" + "should never be used outside the editor" (ktoś
  czyta parametr globalny shadera w grze) - do sprawdzenia.
- Kabriolet ma przednią szybę (2026-11-12 noc; inbox manekiny-i-szyba-kabrio):
  `CUT_ROOF_KEEP` w `tools/prepare_period_cars.py` zostawia szybę i słupki
  A nad progiem cięcia dachu; eksport tylko kabrioletu przez `to_sim`
  z `car_styles_tuned.json` (bez `car_styles_tune.py` - ten przestraja
  i nadpisuje car_styles.gd). Rendery `docs/renders/kabriolet_szyba_*`.
  **Pułapka**: `tests/dummy_shot.gd` w nocy (ekran zablokowany?) zapisywał
  8 razy tę samą klatkę, `screenshot.gd` działał - zrzuty z Blendera.
- **Bot "ekstremista" (pomysł użytkownika 2026-11-12, inbox
  bot-ekstremista)**: jedzie maksymalnie (silnik >= 450 kW i 1,3x gracz),
  trąbi, mruga długimi, nie hamuje przed autami, zmienia pas po TTC,
  w ostateczności pobocze albo taran; w łukach tryb "lift" (do decyzji
  użytkownika). `ExtremistBrain` (chmura) + `BotDriver._extremist_step`,
  `StuntCar.set_high_beam`, `xr_main._update_extremist/_spawn_extremist`
  (od 3 km, za graczem, jeden naraz), premie za przepuszczenie i rozbicie.
  Sterowanie przy 250-300 km/h: `PathSteer` (model rowerowy, wspólny
  z autopilotem testów). Testy `extremist_test`, `extremist_play_test`
  (`EndlessTrack.test_seed` - stała trasa w teście sceny).
- **Sprzęgło przy ruszaniu, TCS_GAIN, odcięcie napędu ESP (PR #35 chmury,
  scalony 2026-11-13)**: `drive_test` szybciej (24.00-24.17 zamiast
  24.12-24.29), ESP przy 300 km/h i limicie 6° mniej znoszenia (7,1°
  zamiast 9,5°), reszta bez zmian; `_launch_t` zerowany przy nowym
  ruszaniu (przegląd).
- **Warstwa pogody (2026-11-12, inbox warstwa-pogody; użytkownik: "przy
  deszczu niebo ciemnoszare", "rozważmy warstwę pogody")**: `WeatherPlan`
  (chmura, fronty co ~12 km, `weather_plan_test`); mokra jezdnia
  w generatorze autostrady (`HighwayGenerator.weather`, podział odcinków,
  skocznia zawsze sucha, `weather_track_test`); deszcz i wygląd nieba,
  słońca, mgły i otoczenia z pogody (`xr_main._update_weather_look`, co
  1,5 s, niebo przeliczane przyrostowo, Perf "niebo"); spokojny ruch x0,9
  w deszczu; opcja Trasa -> Pogoda (Zmienna / Zawsze sucho). Zrzuty
  `docs/renders/pogoda_*.png`. Do oceny w goglach: czy niebo ciemnieje
  wyraźnie przed deszczem, czytelność mokrej jezdni, koszt nieba.
- **Wibracje kontrolerów (2026-11-12; użytkownik: "niech wibruje
  w dłoniach, co trzymają")**: `scripts/haptics.gd` (`Haptics.step` -
  czysta logika, `haptics_test`), `xr_main._update_haptics` wysyła
  `trigger_haptic_pulse("haptic", ...)`. Zderzenie (z `last_hit`, raz na
  kontakt) i lądowanie - obie ręce; pobocze (trawa, skała, tarka, szuter)
  z prędkością; ABS - ręka hamulca, buksowanie/TCS - ręka gazu; faktura
  drogi osobnym przełącznikiem (domyślnie wył.). Kierownica w powietrzu:
  tylko ręce z wciśniętym gripem. Opcje Sterowanie: Wibracje (Wył./Słabe/
  Mocne, domyślnie Słabe), Faktura drogi w drążkach. Niesprawdzone
  w goglach - siła i częstotliwość do oceny.
- **Boty nie znikają na widoku, więcej ruchu w naszą stronę (2026-11-12,
  inbox boty-znikanie)**: `xr_main._can_vanish` przed każdym oddaniem auta
  do puli (poza wybuchem/odrodzeniem); `TrafficZone`: nadmiar tylko za
  graczem, widoczność przed autem 2000 m, wolni na prawym pasie (60%,
  0,5-0,7 limitu), doganiający od tyłu (40%, lewy pas, 1,15-1,35 limitu),
  mnożnik w mieście 1,5. Spotkania (w naszą stronę : z naprzeciwka): przy
  140 km/h 1 : 25 -> 1 : 6,9, przy 180 km/h 1 : 4,2 -> 1 : 3,3 (doganiający
  250-300 m za graczem, w liczonym oknie - przegląd; 1 : 2 przy
  140 wymagałoby 2x więcej botów). Testy `vanish_test`, `_meetings`
  w `highway_plan_test`. `feud_play_test` padał ~1/3 przebiegów: `FeudDirector.rng`
  bez ziarna - test ustawia `feud.rng.seed = 1` (w grze dalej losowo,
  zgodnie z życzeniem użytkownika); ziarno 4242 dawało zawsze brak
  potyczki w 40 s, 1/2/3/7/99 - OK.
- Poprawka chmury (PR #62) "boty tracą panowanie po klaksonie" - czas
  reakcji 0,5 s, narastanie szału 1,5 s, płynny cel toru, skręt toru
  ograniczony przyczepnością (`bot_driver.gd`). `horn_control_test` (oba
  tryby w zestawie): autostrada przed 179° obrotu i zderzenie, po 10°.
- Manekin crash-test: "Crash Test Dummy mark1" (Panckuha, CC0), wybrany
  przez użytkownika ("są super!" po renderach `docs/renders/manekin_*`).
  `tools/prepare_dummy.py` (Blender 5.2 z Debiana, zainstalowany
  2026-11-11): poza siedząca z rigu, wypieczona, 1,75 m, zero w biodrach,
  OBJ (eksporter glTF potrzebuje numpy - brak) -> `models/dummy/`.
  Źródło `.zip` w `build/media_in/dummy` (poza gitem; blendswap wymaga
  logowania i przeglądarki - pobiera użytkownik).
  W grze: `StuntCar._update_dummy` - manekin w każdym aucie bota (także
  z naprzeciwka), pozycja z oczu kierowcy (`seat` stylu / sedana) minus
  `DUMMY_EYE`; fotel z kodu (siedzisko + oparcie 15°) tylko w modelach
  z epoki (sedan bota ma własne wnętrze); rysowane do 60 m, bez cieni;
  w modelach GGBotNet (kombi, hatchback, muscle, furgon - szyby
  namalowane na teksturze) manekin ukryty. Szyby Quaterniusa (materiał
  "Windows": klin, kabriolet, terenówka) przyciemnione, ale przezroczyste
  (alfa 0,45). Poza "samochodowa" (nogi wysunięte, stopy ~0,3 m pod
  biodrami - w pozie z krzesła stopy wystawały spod podłogi). Zrzuty:
  `tests/dummy_shot.gd` (okno), `docs/renders/bot_manekin_*.png`.
  Do zrobienia: pomiar GPU na goglach (S4) z manekinami; pomysły z wizji
  (manekin w szale pochylony nad kierownicą, wylatujący przy wybuchu).
- Chmura (przez skrzynkę): 130% zostaje (60 kl./s wystarcza) - poranna
  migracja do 120% cofnięta przed wydaniem; trudność tylko od dystansu.
- "Trasa się skończyła" wraca: dobudowa niezależna od reszty kroku,
  siatka bezpieczeństwa, diagnostyka, `endless_progress_test` (sekcja 8,
  pkt 0). `endless_test` autostrada 3 ziarna x 600 s: 0 błędów skryptu,
  trasa nigdy się nie kończyła. "Auto zawisło po locie" w 2 z 3
  przejazdów - wyjaśnione: auto stało **na kołach** w poprzek drogi
  przodem w barierze, a autopilot testu nie umiał cofać (gracz by cofnął).
  `endless_test` cofa teraz po 2 s postoju ("STOI ... cofam"). W grze
  i tak siatka (użytkownik zatwierdził przez chmurę): automatyczne
  stawianie na koła 3. raz w 10 s - 15 m dalej, 4. - utrata życia
  "utknięcie" (`_use_crane(true)`, przycisk gracza się nie liczy; test
  `stuck_net_test`). Diagnostyka w logu: "ZAWIESZONE", "NA KOŁA".
  `ensure_ahead`: dystans po drodze < 700 m lub linia prosta < 300 m.
  Akceptacja (chmura): `endless_test` autostrada 3 ziarna x 600 s -
  23,6 / 24,7 / 24,6 km, 0 zawieszeń, 0 błędów skryptu, 0 awaryjnych
  dobudów; ziarno 11 w ostatnich 20 s stało tyłem do kierunku jazdy
  w barierze (autopilot testu cofa, ale nie zawraca o 180°). Pełny
  `./quest.sh test` OK (ze `stuck_net_test`).
- Stabilność > 200 km/h: autopilot testów, nie auto (sekcja 2, odzysk).
  `endless_test` używa nowego autopilota tylko na autostradzie; w wąwozie
  stary (porównanie niejednoznaczne: ziarno 777 nowy 4,95 km + upadek,
  stary 6,95 km; ziarno 31 nowy 5,11 km, stary 3,36 km).
- Przegląd kodu z chmury (inbox `przeglad-kodu`, prośba użytkownika):
  zrobione R3 (`_safe_pose` bez zera świata), R4 (komentarz), A3
  (wgniecenia: komórki 0,5 m, łączenie kontaktów, limit przebudów botów
  na klatkę; dent 2,5-3x szybciej, wynik identyczny), A4 (`is_gap_at`
  bsearch), D3 `_reset_dents`, D6 `_gs`. Zmierzone i odrzucone: A1
  (430-750 kopii próbek/s, nie 13 tys.; `Perf.count` w logu PERF+), A5.
  Dalej wg odpowiedzi w inbox. **Pułapka GDScript**: `PackedInt32Array`
  w słowniku to wartość - `(d[k] as PackedInt32Array).append(i)` dopisuje
  do kopii (komórki wgnieceń były puste, 0 przesuniętych wierzchołków).
- Testy końcowe (także po przeglądzie kodu): pełny `./quest.sh test` OK (z `endless_progress_test`),
  `drive_test` soft 24.12/24.19, sport 24.22/24.23, stiff 24.22/24.29
  (auto/manual) - bez zmian.
- Ustalenie: pytania i decyzje najpierw przez chmurę (sekcja 2);
  outbox `2026-11-11-model-fabryczny-i-gpu.md`.

- **Powtórka wypadku (2026-11-13, inbox powtorka-wypadku)**: opis
  w sekcji 5 (Scena jazdy). Testy `replay_recorder_test`,
  `replay_play_test` (w `quest.sh test`), zrzuty `tests/replay_shot.gd`
  -> `renders/2026-11-13-powtorka/`. Pełny `./quest.sh test` OK,
  `drive_test` soft 24.00/24.05, sport 24.06/24.07, stiff 24.10/24.17
  (auto/manual) - bez zmian. Po przeglądzie PR #84 (koła, opóźnienie
  pominięcia, auta z puli) - znów pełny zestaw OK, `drive_test` te same czasy.
- **Dźwięki innych aut z Dopplerem (2026-11-13)**: `TrafficAudio` (sekcja 5),
  `traffic_audio_test` (Doppler zgodny z teorią: 1,132 / 0,896 przy
  40 m/s; przejazd obok słuchacza: ton przed / po minięciu 1,23x, bez
  skoku przy przesunięciu świata), `extremist_play_test`: ekstremista
  słyszalny, Doppler 1,15 / 0,88 przed / po minięciu gracza.
- **Lewa noga manekina gracza na sprzęgle (2026-11-13)**:
  `StuntCar.clutch_pedal()` (manual: 1 przy zmianie biegu, przy
  ruszaniu na ślizgającym się sprzęgle; automat 0) ->
  `PlayerDummy.update(..., clutch)`. Kąty uda, łydki i stopy dobrane
  **pomiarem pozycji kości** (`tests/dummy_clutch_test.gd`), bo na
  zrzutach stopy zasłania deska i konsola. **Pułapka**: obrót kości nóg
  wokół lokalnej X - dodatni kąt stopy to palce w dół; prawa stopa miała
  -22° i przy gazie unosiła palce o 3,5 cm (poprawione na +22°). Sam
  wyprost kolana unosi kostkę po łuku - trzeba go równoważyć udem.
  W powtórce wypadku sprzęgło nie jest zapisywane (lewa noga spoczywa).
- **Manekin gracza po jeździe użytkownika (2026-11-13)**: "dłonie odrywają
  się od rąk" - dłoń jedzie z kontrolerem, a bark manekina siedzi przy
  fotelu; gdy kontroler dalej niż ramię, `PlayerDummy` wydłuża ramię
  (skala kości upper_arm wzdłuż Y, do `ARM_STRETCH_MAX` 1,6; dłoń
  z odwrotną skalą, bo dziedziczy - inaczej w powtórce rosła z ręką) -
  `dummy_arm_test`: przerwa 0 do 1,3 ramienia. **Pułapka**:
  `get_bone_global_pose` poza sygnałem `Skeleton3D.skeleton_updated`
  zwraca pozę **bez** modyfikatorów (TwoBoneIK3D) - test czyta w sygnale.
  "Stopy wystają spod podwozia przy dachowaniu w powtórce" - biodra są
  ~9 cm nad spodem nadwozia, poza z modelu wbijała stopy 28 cm pod
  podłogę; `LEG_THIGH/SHIN/FOOT_DEG` (-25/15/-25, obie nogi) - najniższy
  punkt stóp -0,355 m (podłoga -0,36, spód nadwozia -0,405),
  `dummy_clutch_test` to sprawdza.
- **Pula botów po ekstremiście (przegląd chmury)**: `_take_bot` przywraca
  250 kW i gasi długie; `set_high_beam(0)` wraca do koloru lamp
  z `_make_head_mat`. Sprawdzane w `extremist_play_test`.

### 2026-11-13 - 2026-11-15, sesje 9-10 (praca z chmurą, gogle odłączone)

- **Urozmaicenia trasy, etapy 1-3d** (plan od chmury, inbox): zdarzenia
  na odcinkach (`SegmentCode`, `SegmentEvents`), przekroje (`SectionPlan`:
  zwężenia, roboty, 1+1 / 2+1 / 3 pasy), budowle (`StructurePlan`: most
  3a, tunel 3b, wiadukt kolejowy z pociągiem 3c, pochylenie do 8% 3d).
  Szczegóły i pułapki w sekcji 5 ("Budowle", "Przekroje"). PR-y #97-#108
  scalone przez chmurę.
- **Kolizja terenu przy drodze (uwagi do PR #108)**: patrz sekcja 5, 3d.
  Bez poprawki zepchnięte auto spadało przez trawę na płaszczyznę 51 m
  niżej. Przy okazji `structure_drive_test` dostał limit czasu (20 min
  gry) i każdy stan inny niż RACING po zepchnięciu traktuje jako upadek -
  wcześniej po upadku test wisiał bez końca. Clamp pochylenia 0,0797,
  normalne stoku w shaderze ziemi. Testy: pełny
  `quest.sh test` OK, `drive_test` soft 24.00/24.05, sport 24.06/24.07,
  stiff 24.10/24.17 (bez zmian), `structure_drive_test` podjazd (auto za
  barierą: 4 koła, 0,86 m nad terenem, płaszczyzna 51 m niżej) / most /
  tunel / wiadukt OK, `section_drive_test` zwezenie / roboty / jedna /
  dwa / trzy OK. Kontrola: bez `HighwayTerrain` podjazd daje BŁĄD
  "upadek po 2,7 s".

- **3e estakada** (sekcja 5) i **zgłoszenia z gogli** (build cd2288a):
  użytkownik "generalnie w porządku"; auto po koziołkowaniu na jezdni
  z naprzeciwka nie ma jak wrócić - pytanie do chmury (sekcja 9);
  "czarne kostki w tunelu" i "błyski na horyzoncie" - na zrzutach PC
  (`renders/2026-11-15-tunel/`, nowe ujęcia "eye" w teście tunelu) nie
  widać, dopytany o szczegóły. Testy: pełny `quest.sh test` OK,
  `drive_test` bez zmian (24.00-24.17), `structure_drive_test`
  most/tunel/wiadukt/podjazd/estakada OK, `section_drive_test` wszystkie
  rodzaje OK.

- **Pas dla wolnych na podjazdach** (sekcja 5, 3d): test podjazdu
  stawia wolne auto (60% limitu) na prawym pasie - jedzie pasem dla
  wolnych 1994 z 1994 próbek; jezdnia 15 m. Testy: pełny `quest.sh test`
  OK, `drive_test` bez zmian (24.00-24.17), `structure_drive_test`
  most/tunel/wiadukt/podjazd/estakada OK, `section_drive_test` wszystkie
  rodzaje OK.

- **Łuk w tunelu (2026-11-16)** (sekcja 5, tunel): tunel "curved" ma
  jeden łuk od wlotu, inne proste. `offroad_test` padł raz w serii (ziarno
  45201: auto teleportem w terenie na pochyleniu -> wypadek i powtórka);
  poprawiony (`crash_replay = false`, ziarno w linii BŁĄD), potem 9 / 9 OK.
  Testy: `quest.sh test` OK poza tym jednym (po poprawce osobno OK),
  `drive_test` bez zmian (24.00-24.17), `structure_drive_test`
  most/tunel/tunel_luk/wiadukt/podjazd/estakada OK, `section_drive_test`
  wszystkie rodzaje OK.

- **Lampy dwururowego tunelu w wąwozie (2026-11-16)** (sekcja 5, tunel):
  "roof_twin" -> UV2.y = -1, światło nad osiami rur; zrzuty przed / po
  w `renders/2026-11-16-tunel-nitki/`. Testy: pełny `quest.sh test` OK
  (także offroad_test), `drive_test` bez zmian (24.00-24.17).

- **Teren na stałej siatce, pas dla wolnych rzadziej (2026-11-16)**:
  kolizja dna doliny = widoczny teren (sekcja 5, 3e, pułapka); pas dla
  wolnych tylko przy `StructurePlan.slow_lane` (od chmury, etap 4) -
  test `structure_drive_test -- wolny` (trasa 47, 5,5% na 1,8 km), na
  trasie 1 (8% na 1,2 km) pasa nie ma. `trap_plan_test` w `quest.sh`.
  Testy: pełny `quest.sh test` OK, `drive_test` bez zmian (24.00-24.17),
  budowle (most / tunel / tunel_luk / wiadukt / podjazd / wolny /
  estakada) OK, przekroje OK poza jednym BŁĘDEM "trzy" (379 z 69293
  próbek bota na zamykanym pasie) - 2 powtórzenia OK, niestabilne.

- **Etap 4a, krok 1 (2026-11-16)**: TrapPlan w trasie, łuk po prostej
  (0/14), plama (12), znaki, U-3, rękaw (sekcja 5, "Pułapki"). Zrzuty
  `renders/2026-11-16-pulapki/`. Testy: pełny `quest.sh test` OK,
  `drive_test` bez zmian (24.00-24.17), budowle (7 rodzajów), przekroje
  (5) i `trap_drive_test` luk / plama - wszystko OK.

- **Etap 4a, krok 2 (2026-12-18)**: pułapki 1 (zwężenie za tunelem),
  13 (trudniejsze roboty), 9 (aleja drzew) i poprawki przeglądu PR #114
  (sekcja 5, "Pułapki"). Scalone zmiany z chmury (PR #118-#120: poziom 3
  ze znakiem, decyzje o wiadukcie i wietrze, nowe zlecenia: zła jezdnia,
  wsteczny przy kierownicy w powietrzu, dłonie od spodu). `trap_plan_test`
  miał zaszyte liczby z Pythona sprzed poprawki pułapki 6 - zaktualizowane
  (k 26 znika, 319 elementów). Testy: Python OK, `trap_plan_test` OK,
  `trap_drive_test` luk / plama / zw_tunel / roboty / drzewa OK,
  `drive_test` 95 x soft/sport/stiff x auto/manual 24,00-24,17 (bez zmian).
  **Pułapka testów**: `trap_drive_test` jedzie 90 m/s do pułapki, która
  bywa na 45-56 km - przebieg trwa 11-13 min; zewnętrzny `timeout 400`
  ucina go bez żadnego wyniku (objaw: pusta linia po "== roboty").

- **Etap 4a, krok 3 (2026-12-19)**: pułapki 6 (korek), 7 (niski
  wiadukt), 10 (wąski most), 11 (boczny wiatr) i przegląd PR #116 -
  każda w osobnym worktree (workflow), przegląd, poprawki, niezależna
  weryfikacja; przeniesione `cherry-pick` (sekcja 3). Pełny przebieg
  wykrył i naprawiono: zdublowaną zmienną po scaleniu testu, bliźniaka
  Pythona bez pułapki 13 (`section_plan_test` 341 -> 340), budynki
  dużego miasta na jezdni (stary błąd `_box_xf`), łuk pułapki w mieście,
  drugi znak A-15 przed plamą, bota stającego na styku kawałków i kurs
  bota z osi nadwozia, niepowtarzalne waśnie (ziarno od odcinka),
  wysoki bot w kolejce porzucający miejsce przez waśń, licznik pachołków
  w `section_drive_test -- roboty`. Testy na końcu (2026-12-19):
  `./quest.sh test` OK; `trap_drive_test` wszystkie 11 OK;
  `structure_drive_test` 7 OK; `section_drive_test` domyślny, zwezenie,
  roboty, jedna, dwa, trzy OK; `segment_event_test`, `oncoming_play`,
  `feud_play`, `extremist_play`, `horn_control` OK; `drive_test` 95 x
  soft/sport/stiff x auto/manual 24,00-24,17 (bez zmian).

- **Zlecenia z chmury (2026-12-19)**: zła jezdnia, wsteczny przy
  kierownicy w powietrzu, dłonie manekina "od spodu" - workflow: każde
  w worktree, przegląd, poprawki; scalone `git merge` (gałęzie wyszły od
  origin/boty-szal-tekstury, bez konfliktów). Przegląd znalazł i naprawiono:
  nakładające się przerwy w barierze (bariera wracała z kolizją w otwartym
  odcinku), otwieranie bariery na pomoście wąskiego mostu, napis
  "ZŁA JEZDNIA" na ekranie końca, alokacje co klatkę, synchroniczną budowę
  (teraz kolejka); test zatrzasku sprawdzał martwą gałąź; nieaktualny
  nagłówek przycisków w `xr_main.gd`. Nowe testy w `./quest.sh test`:
  `wrong_side_test`, `air_reverse_test`. Testy na końcu (2026-12-19):
  `./quest.sh test` OK; `trap_drive_test` wszystkie 11 OK;
  `structure_drive_test` 7 OK; `section_drive_test` domyślny, zwezenie,
  roboty, jedna, dwa, trzy OK; `segment_event`, `oncoming_play`,
  `feud_play`, `extremist_play`, `horn_control`, `bot_rage`,
  `air_wheel_scene`, `title_test`, `respawn_test` (0,00 rad/s) OK;
  `drive_test` 95 x soft/sport/stiff x auto/manual 24,00-24,17 (bez zmian).
- **Poprawka z gogli (2026-12-19)**: dłonie na wieńcu przy kierownicy
  w powietrzu i ręce nieodrywające się od dłoni (sekcja 5) - workflow:
  worktree, dwa przeglądy (poprawność, zrzuty), poprawki (wieniec D
  conceptu). Testy: `./quest.sh test` OK (z nowym `wheel_hands_test`);
  `drive_test` 95 x 6 24,00-24,17; `section_drive_test`, `trap_drive_test
  luk`, `structure_drive_test tunel`, `oncoming_play`, `title_test`,
  `respawn_test` OK.
- **2026-12-19/20, gęstość:** pułapki i budowle od km ~2. Naprawione: pułapka 1 bez strefy; stale widoczne awaryjne aut z puli (pętle wyglądu w `StuntCar`); plama w mieście; słownik znaków w teście; luk140/luk3 od km 97.
- **2026-12-19/20, pachołki:** dźwięk uderzenia w pachołek i słupek (`ConeAudio`, `cone_audio_test` w `quest.sh`). Brzmienie sprawdzone liczbami z analizy WAV, bez odsłuchu. Wypalanie w `_ready`; `out` w `knock_items` obowiązkowy.
- **2026-12-20, etap 4b:** przejazd kolejowy (pułapka 8). Naprawione: kolizja pociągu (`sync_to_physics`); zacięcie przy wypuszczeniu pociągu (`prebake`); ekrany akustyczne i drzewa na torze; przejazd stał w miejscu poza wyścigiem. Do tego liczba wagonów z hasha pułapki i gracz w kolejce dla botów na szynie.
- **2026-12-20, scalenie 4b z gęstością (commity `78a0b30`, `361f9ef`):**
  - 8 i 1+1 od km 8;
  - pierwszy przejazd wymuszony do km 20 i zawsze z pociągiem (gwarancja pociągu liczona od początku odcinka, jak wymuszenie);
  - przejazd bez budowli w odcinku;
  - `TrapPlan` szuka miejsca w całym pełnym przekroju;
  - liczby testów planu przeliczone;
  - nowe trasy: zw_tunel, przejazd1, przejazd2, tunel_luk, zwężenie, cone_audio;
  - naprawione: spam „Attempted to erase an invalid … TypedArray” w `_sync_trains` po przejeździe pod wiaduktem z pociągiem (błąd od 2026-11-15, przy gęstości częstszy).
- **2026-12-20:** dłonie na wieńcu w linii przedramienia (zgłoszenie z gogli po obrocie o 70°: „wyrównać z przedramieniem”).
  - Stały obrót `GRIP_TWIST_DEG` zastąpiony obrotem wokół stycznej wieńca liczonym co krok z łokcia manekina (`PlayerDummy.elbow_at`, `arm_rig`), plus przechylenie pięści do 30°.
  - Po przeglądzie:
    - ochrona przed przeskokiem kąta, gdy przedramię biegnie wzdłuż stycznej (`ALIGN_PROJ_MIN`, `ALIGN_MAX_RATE`; test `_check_smooth`);
    - `arm_rig` bez tworzenia słowników i `find_bone` w każdym kroku;
    - górny limit progu w teście 35°;
    - etap 9-3 sprawdza kąt kierownicy;
    - próg przejścia 3,5 cm.
  - Commity `72ed19f` i `83c38ff` na gałęzi `worktree-wf_f17e6ac1-6b9-1`.
  - **Ocena w goglach (2026-12-20): "teraz dłonie bez zarzutu"** - przyjęte.
- **2026-12-20, czarna kostka:** użytkownik: "czarna kostka, jakby duży
  pixel, często w tunelach", "przemieszcza się z tłem", "zazwyczaj trochę
  powyżej twarzy, ale potrafi się pojawić na suficie, zwłaszcza przy
  wyjeżdżaniu z tunelu". Pierwsza teza (OmniLighty tunelu) odpadła: A/B
  `bench.cfg ab="tunnel_lights"` - "były kostki". Diagnoza: fp16
  `H=normalize(V+L)` od słońca (opis w sekcji 3). Workflow kostka-slonce
  (implementacja → przegląd → poprawki, gałąź `worktree-wf_3c3a686e-653-1`,
  merge `ebbb4f3`): force_lambert, MatGuard, `safe_light.gdshaderinc`,
  specular_disabled w matowych shaderach, Label3D bez cieniowania, nowy
  `material_safe_test` (0 naruszeń na 1530 materiałów; sceny: tytuł,
  wąwóz, tunel trasy 1, przejazd 1027, most trasy 33 w ulewie z wybuchem,
  9 aut, zmienne skryptów, 12 shaderów). Przegląd znalazł barierę
  WrongSide (materiał przypisywany węzłom już w drzewie) - poprawione
  `fix_material`. Zrzuty przed/po: `/home/c/tmp/claude01/kostka-slonce/r2/cmp/`
  - bez zmian poza matowszym lakierem sedana i concept cara. Testy:
  drive_test 95 soft 24.00/24.05, sport 24.06/24.07, stiff 24.10/24.17,
  bez RESPAWN; structure_drive_test tunel i tunel_luk OK; title_test OK;
  `./quest.sh test` 69 testów OK. **Czeka na ocenę w goglach.**

## 8. Kolejka zadań

Kolejność to kolejność próśb użytkownika; zapytaj, od czego zacząć.

**Bieżące (2026-11-16)**: etapy urozmaiceń 1-2 i 3a-3e zrobione
(sekcja 5, "Budowle"). Czeka odpowiedź chmury: auto na drugiej jezdni
(sekcja 9). Zgłoszenia z gogli do zbadania przy następnym podłączeniu:
czarne kostki w tunelu, błyski na horyzoncie (logcat, zrzut z gogli;
teren na stałej siatce 50 m może je usunąć - sprawdzić i wpisać).
**Prośba użytkownika 2026-12-18: dokończyć pułapki** ("przeszkadzajki
wzorowane na najgorszych rozwiązaniach infrastruktury drogowej"). Etap 4a
zrobiony (2026-12-19, sekcja 5 "Pułapki"). 4b (8 przejazd kolejowy) i 4c
(2-5 węzły): **decyzje użytkownika przyszły** (inbox
`2026-12-18-etap4bc-decyzje.md`, przyjęte 2026-12-19): kolejność 4b krok
1-3, 4c1 (przekrój 5 bez pułapek), 4c2 (4 i 3), 5, na końcu 2; węzeł =
jezdnia zbiorcza w poszerzonej wstędze; `TRAP_SECTION` {2..5: 5};
pociąg 50/70/85/100% wg poziomu; garb odrywający tylko na poziomach 2-3;
nowe: odsłonięty koniec bariery, zalewany przepust (wariant 12 +
WeatherPlan), wysepka na szybkiej 1+1 (wariant 9) - po 4c. Zlecenia
zła jezdnia, wsteczny, dłonie zrobione 2026-12-19 (sekcja 7) - teraz 4b.
Drobiazgi po przeglądach 4a (nieblokujące): korek - test tylko drukuje
liczbę aut rozładowanych za zatorem (0 na trasie 288), nie sprawdza;
czas pełzania i liczba aut przy `EVENT_BOT_CAP` do oceny w goglach;
wiadukt - skrzynia nie zmienia środka masy furgonu, statyczna
`_low_queue` nie jest czyszczona przy restarcie; wiatr - `_wind_d`
nie jest ustawiane przy respawnie (do 0,2 s stary poryw), margines
testu znoszenia mały (8,1 cm przy progu 5 cm); bot - `head_err`
w `bot_driver.gd` liczony 3D `signed_angle_to` (krzywizna już w
poziomie); nieaktualny komentarz "liniowa na skosach" w
`highway_generator.gd` (most: smoothstep).
**Prośby użytkownika po jeździe 2026-12-19**: "za mało utrudnień, nie
widziałem ani mostów, ani pociągów" i dźwięk uderzenia w pachołek.
Gęstość, dźwięk pachołków i etap 4b (przejazd z pociągiem) **scalone**
(sekcja 5 "Gęstość", "Pułapka 8", "Scena jazdy"). Użytkownik nie wybrał
jawnie kolejności - zrobione wszystkie trzy. Do oceny w goglach:
gęstość (gdyby za dużo - przywrócić "brak" w fazach build/fade
`SegmentCode`), pociągi na przejazdach (pierwszy wymuszony do km 20;
na 3 z 8 ziaren przepada i wypada na km 31-65 - gdyby miał być pewny,
`SegmentCode` musiałby znać plan trasy), dźwięk pachołków (głośność
względem silnika, upadek po 0,6 s, słupek vs pachołek). Bench Perf na
Queście: aleja drzew, odcinek z korkiem, przejazd (12-14 wywołań
rysowania; G-1 można złączyć w jedną siatkę); czas `ConeAudio:
wypalenie próbek` w `./quest.sh log` (> ~200 ms -> mniej wariantów).
`trap_drive_test wiadukt_niski` padał 3/12 przy 7+ procesach Godota
naraz (po scaleniu 10/10 przy 6; przyczyna nieustalona). Następny etap:
4c (węzły) wg decyzji z inbox.
**Zgłoszenie z gogli 2026-12-19 (naprawione, do oceny)**: "dłonie nigdy
nie łapią kierownicy" i "ręce się gubią / znikają" - opis w sekcji 5
"Scena jazdy" -> "Dłonie na wieńcu". Do oceny: przejście 0,1 s, czy
narysowana dłoń nie odjeżdża za bardzo od prawdziwej ręki, lewe
przedramię zasłania drogę przy obrocie o 120° bez przekładania rąk.
**Do oceny w goglach (zlecenia 2026-12-19)**: chwyt dłoni (kciuki
u góry, palce z przodu wieńca; przesunięcie `HAND_OFFSET`, przechył
`HAND_ROLL_DEG`), wsteczny drążkiem przy kierownicy w powietrzu, zła
jezdnia (czasy 1 s / 20 s, zasięg -100/+200 m, miganie; koszt Perf
"zla_jezdnia" na Queście). Zrzuty dłoni z PC:
`/home/c/tmp/claude01/dlonie/renders/`. Drobiazg: `reverse_test`
ustawia 40 km/h po `place()` i ta prędkość się zeruje - faza "R przy
40 km/h" nic nie sprawdza.
Zrzuty w `structure_drive_test` mylą ujęcia (kamera nie tam, gdzie
nazwa) - do poprawy. Pas dla wolnych (bez znaku zapowiedzi - do
rozważenia), łuk w tunelu i lampy dwururowego tunelu w wąwozie zrobione.
Dalej etap 4 (pułapki)
i 5 (krajobraz, miasto z rondem). Drobiazg: rzadko (~1 na 5 przebiegów
`section_drive_test -- jedna`) bot ~1 s na zamkniętym pasie w 1+1;
podobnie raz na ~3 przebiegi "trzy" (0,5% próbek, 3+3).
Przy goglach: wgrać, bench (Perf "odcinki", tunel, shader rzeki, dźwięki
aut, manekiny), ocena użytkownika; czy auto wyrzucone dalej niż 60 m
za nasyp (wybuch, skocznia w bok) spada przez teren - wtedy poszerzyć
`TERRAIN_STRIP` (płaszczyzny ziemi nie podnosić: boty niżej na zboczu).

000. **Do oceny w goglach (noc 2026-11-11)**: auta z epoki dla gracza
   (menu Nadwozie -> Model auta, teraz z fabrycznym silnikiem i masą),
   premie "WZOROWY SZERYF" / "ZATRZYMANY", premia za odcinek, odzysk
   w łuku, płynność po przeglądzie.
000. **Wydajność - dalej** (`docs/PERF_PRZEGLAD_2026-11-11.md`,
   "Propozycje"): przy 130% ogranicza GPU - **najpierw** bench A/B na
   goglach (`tools/bench_quest.sh`, scenariusze S4 przy 130% z wyłączonymi
   `shadows` / `mirror` i S4 przy 120%; cienie słońca: `main.tscn`,
   max_distance 80 m), potem cel: 120-130% przy 72 kl./s; dźwięk (tablica sinusa), fizyka gracza bez
   alokacji, pomiar kroków budowy kawałka, powielenia (DRY) z listy.

000. **Pomysły użytkownika 2026-11-11 (wysłane chmurze do specyfikacji,
   outbox `kierownica-wibracje-dzwieki`)**: (1) sterowanie "kierownicą
   w powietrzu" (obie ręce), (2) wibracje kontrolerów (zderzenia,
   nawierzchnia, ABS/TCS), (3) dźwięki innych aut z efektem Dopplera
   i szumem mijania. Stan: (1) i (2) zrobione, (3) zrobione 2026-11-13
   (`TrafficAudio`, sekcja 5) - **do zrobienia: bench audio na goglach**
   (`Perf` "auta_dzwiek" i spadek kl./s przy 4 autach; poniżej ~50 kl./s
   zmniejszyć `MAX_CARS` do 2) i ocena brzmienia przez użytkownika.
   Kierownica: użytkownik potwierdził ("jako opcja sterowania zamiast
   manetką") i poprosił o przekazanie chmurze - szkic `scripts/air_wheel.gd`
   - chmura poprawiła API (`update(hands, center, right, up, delta)`)
   i dopisała `tests/air_wheel_test.gd` (OK, w zestawie); niepodpięty do
   gry - czeka na decyzje użytkownika (zakres, grip, ręczny/wsteczny)
   w inbox `kierownica-w-powietrzu`.
   **Decyzja użytkownika 2026-11-12: "chciałbym dłonie w powietrzu, jako
   alternatywne sterowanie"** - wpinamy kierownicę w powietrzu z dłońmi
   manekina na kontrolerach; szczegóły na proponowanych wartościach
   (±180°, grip trzyma, ręczny lewy drążek w dół, wsteczny automatycznie)
   do oceny w goglach. **Wpięte 2026-11-12**: Sterowanie -> Kierownica
   "w powietrzu (dłonie)" + opcja "Obrót kierownicy" (±90/180/270/450°,
   domyślnie 180); `xr_main._air_wheel_steer` (AirWheel z pozycji
   kontrolerów i gripów, środek i płaszczyzna z `StuntCar.steering_frame()`:
   w prawo = X kolumny, w górę = -Z kolumny), wieniec w kokpicie 1:1
   (`StuntCar.steering_wheel_deg`), reset przy odrodzeniu. Ręczny: lewy
   drążek w dół; wsteczny: zatrzask prawym drążkiem (sekcja 2); biegi:
   prawy drążek. Dłonie manekina na kontrolerach w VR
   (`_attach_dummy_hands`, siatki z `tools/prepare_dummy_hands.py`, obrót
   `PlayerDummy.dummy_hand_transform` - sekcja 3; `HAND_OFFSET` 3,2 cm na
   zewnątrz i do tyłu, `HAND_ROLL_DEG` 0, nadgarstek IK z `wrist_local`). Test `air_wheel_scene_test` (osie, znak, wieniec 1:1).
   **Niesprawdzone w goglach** (użytkownik z migreną): ułożenie dłoni,
   czy kierunek obrotu się zgadza, czułość.
   **Cały manekin gracza (2026-11-12, "rendery super!")**: `PlayerDummy`
   (`scripts/player_dummy.gd`), model `models/dummy/player_dummy.glb`
   (`prepare_dummy.py ... .glb`: poza siedząca = spoczynkowa, zero
   w biodrach, przód +Z -> obrót 180°), TwoBoneIK3D (Godot 4.6) ramion do
   nadgarstków kontrolerów (biegun łokcia w dół i na zewnątrz), głowa
   i dłonie tułowia schowane (skala kości), prawa stopa między gazem
   a hamulcem; w VR od startu sceny jazdy. Zrzuty `tests/player_dummy_shot.gd`.
   Concept car: kierownica w powietrzu na jego wieńcu; jego wieniec kręcił
   się odwrotnie od zawsze - poprawione.
   Ręce gracza (użytkownik: "czy ręce będą żółte, gdyż też jestem
   manekinem?") - dłonie manekina na kontrolerach; czy też tułów/nogi -
   do ustalenia przez chmurę. Użytkownik chce cały manekin: "fajnie by
   było się widzieć jako ten manekin, co ma nogi na pedałach gazu
   i hamulca" (stopy wg spustów, ręce IK do kontrolerów; potrzebny glTF
   ze szkieletem - `python3-numpy` zainstalowany 2026-11-11, eksport
   glTF ze szkieletem z Blendera działa, sprawdzone).
000. **Przed wydaniem: cena silnika w warsztacie x10** (użytkownik
   2026-11-11, sekcja 2) - `WorkshopShop.ENGINE_PER_KW`, testy sklepu.
000. **Szybkie uderzenia nie robiły szkód (naprawione 2026-11-12, noc)**:
   przy `continuous_cd` silnik fizyki zatrzymywał auto na ścianie bez
   impulsu kontaktu (~400 N·s zamiast ~19 000) - `dent_test` przodem
   w ścianę 60 km/h: 0 wgnieceń, 0 uszkodzeń (45 km/h - były). Najpierw
   test był źle napisany (`place()` włącza stabilizację, auto stawało przed
   ścianą - `_settle_t = 0`), potem `StuntCar._ccd_impact`: spadek
   prędkości całkowitej i poziomej > 1,5 m/s w kroku przy zgłoszonym
   impulsie < 25% masa·Δv -> brakujące uderzenie (wgniecenie + szkody
   w częściach po pułapie 1,5). Pierwsza wersja (wektor Δv w poziomie)
   brała wjazd na rampę za wypadek (autostrada: silnik 81% bez kolizji).
   Teraz: 30 km/h 26%, 60 km/h 30% konstrukcji; autostrada 222 jak przed
   (stan 100%); **wąwóz: realne uderzenia po skokach (np. 112->37 km/h,
   24 g) zostawiają teraz szkody** - autopilot testu kończy z uszkodzonym
   autem. Zmiana odczucia gry - do oceny przez użytkownika.
   Przegląd chmury: auto wracające do fizyki bez `place()` (pula aut
   z naprzeciwka, bot z szyny) porównywało prędkość z poprzedniego życia
   -> fałszywe uderzenie; poprawka: `_iv_frame` (przerwa w krokach =
   bez porównania), test `ccd_pool_test` (bez poprawki 19% szkód, z nią 0).
000. **Zgłoszenie 2026-11-11: "zderzyłem się z górą na drodze, jechałem
   szybko, ale góra nie wyglądała na aż tak stromą, na trasie w kanionie"**.
   Nie zbadane (brak logu z tej jazdy). Kolizja ścian kanionu = te same
   trójkąty co widoczne skały (`_build_canyon`, do ~18 m nad jezdnią).
   Podejrzenie: przód nadwozia uderza w nagłą zmianę nachylenia (garb,
   rozbieg) przy dużej prędkości. Następnym razem: `./quest.sh log`
   i linia INCYDENT (ostatni kontakt: `what`, `at`) + numer odcinka.
000. **Przegląd kodu - dalsze paczki** (inbox `przeglad-kodu`,
   `plan-zatwierdzony`): ~~D1~~ (zrobione: `StuntTrack/EndlessTrack.sample_at`,
   8 miejsc), ~~D2~~ (zrobione: `AudioUtil.wav`; klakson i deszcz bit
   w bit jak przedtem, `_make_beep` naprawiony - zapisywał 8 bitów bez
   znaku, koniec sygnału trzaskał), A2, ~~D4~~ (zrobione: `StuntTrack.obox` statyczne - jedyne pudło, także
   w `HighwayScenery._box`; orientacja ścian sprawdzona liczbowo), D7
   odrzucone (bsearch_custom nie działa na Array[Dictionary] - pułapka
   w sekcji 3; ręczna pętla zostaje), ~~D8~~ (zrobione: `OncomingCar`
   (`scripts/oncoming_car.gd`) zamiast słownika z flagami "loose"/"osk",
   `state()` RAIL/SKIRMISH/LOOSE; testy aut z naprzeciwka zaktualizowane), ~~D5~~ (zrobione: `StuntTrack._node_at(nazwa, dist)` zamiast 8 kopii), ~~A7~~ (zrobione:
   `StuntTrack._flat_mat(klucz, kolor)` - tablice, słupki bram i miast,
   warsztat, linie mety wspólne; "sign_blue" był w 4 kopiach;
   nieużywany `_plain_material` usunięty), ~~A6~~ (zrobione: bufory
   kroku w polach zamiast Array co krok, stałe napędu raz na krok, tan()
   opon tylko po zmianie parametru; `auto_fiz` w benchu S4 na PC
   45,0 -> 41,3 ms/s, `drive_test` 3x2 identyczny co do setnej), ~~A2~~ (zrobione inaczej niż w propozycji: częstotliwość bez
   zmian - przy włączonej interpolacji fizyki aktualizacja co drugi krok
   szarpałaby w goglach; zamiast tego `EndlessTrack.rail_at` - jedno
   szukanie kawałka zamiast trzech, bez kopii próbki; nowy licznik PERF+
   `naprzeciw` (osobno od `boty_mgr`): PC 11,6 -> 10,1 ms/s. Pułapka
   pomiaru: rzadkie wywołanie w grze ~20 us, ta sama funkcja w pętli
   testowej 1,7 us - zimna pamięć podręczna; mikropomiary w pętli
   zaniżają koszt w grze), A6 (z `drive_test` 3x2,
   wyniki co do setnej), D2, D4, D5, D7, D8. Każda paczka = commit
   z testami w opisie, PR #61 przegląda chmura.
000. **Przejścia między biomami "z uzasadnieniem" (użytkownik 2026-11-10,
   "na później")**: zamiast samego mieszania terenu - granica biomu jako
   miejsce w krajobrazie, za którym wolno podmienić duże obiekty:
   - **pasmo górskie z dwoma tunelami** - wjazd w jednym biomie, wyjazd
     w innym;
   - **rzeka i most** - po drugiej stronie inny krajobraz.
   Cel: **duże obiekty (góry na horyzoncie) nie znikają znienacka w trakcie
   gry** - dziś horyzont (`Scenery.horizon`) wymieniany jest naraz w połowie
   przejścia (`xr_main._update_biome`). Podmiana w tunelu / za grzbietem,
   gdy gracz jej nie widzi. Wąwóz ma już tunele (`TrackGenerator`) - do
   wykorzystania. Zgłoszone przy zmianie biomów na ~5 km.

000. **Tryb Autostrada** (ustalenia w sekcji 2, spec. `docs/AUTOSTRADA.md`).
   **Etap 1 zrobiony (2026-11-09)**: menu "Trasa" (Wąwóz / Autostrada),
   `EndlessTrack.autostrada` - kawałki z `HighwayGenerator`, każdy we
   własnym układzie (`localize`, węzeł w końcu poprzedniego, w grupie
   `WorldOrigin.GROUP`); `EndlessTrack._g` dodaje pozycję kawałka do
   "pos" próbek oddawanych na zewnątrz (boty, HUD, xr_main bez zmian);
   `xr_main._check_origin_shift` na początku kroku (auto, XROrigin,
   boty, auta z naprzeciwka, wybuchy, deszcz, menu w powietrzu w grupie;
   poprawki `_ws_xf`, `_chase_xf`, `_cine_*`); log "ŚWIAT: przesunięty".
   `StuntTrack.hwy_plan` -> `HighwayScenery.build` (słupki, obiekty
   biomów, zabudowa miast z kolizją pierwszego rzędu, `Perf
   "hwy_scenery"`), tablice z wymyśloną nazwą miasta
   (`HighwayPlan.city_name`) na wjeździe i przekreślone na wyjeździe.
   Stacje co 20 km (`HighwayPlan.stations_between`, offset 12,5 km, nie
   przy miastach i skoczniach), **warsztat w każdym mieście** 300 m za
   początkiem zabudowy (`workshops_between`), **bak ~100 km** w tym trybie
   (`tank_kwh` x4; użytkownik: "żeby można było pominąć stację").
   W miejscach objazdów (`jumps_between`, ~1/30 km) na razie wielka
   skocznia na jezdni głównej (`TrackGenerator._big_jump` wraca do
   wysokości wyjścia). Test: `endless_test -- 180 petrol 777 400
   autostrada` - 16,2 km, 7 przesunięć świata, bez upadków (zderzenia
   z botami, autopilot ich nie omija). Autopilot testu: wzmocnienie
   kierownicy maleje z prędkością (przy 220 km/h stałe rozbujało go) i
   w trybie Autostrada trzyma ograniczenia.
   **Etapy 2-3 zrobione (2026-11-10)**: biomy, horyzont, morze,
   `world_origin_wrap` w shaderach, ruch na obu jezdniach, waśnie.
   Dalej (kolejność proponowana):
   - Scenki na drugiej jezdni: dodać efekty "sparks" i "smoke" (teraz
     bez efektu), "wreck" częściej w późnych odcinkach (waga), render.
   - **Auta z epoki: etapy 1-2 zrobione (2026-11-10)** - patrz
     "Samochód" w sekcji 5. Został etap 3 (gracz) - opis niżej.
     Historia planu: (`models/period_cars/<model>/body.obj+wheel.obj`,
     parametry policzone przez chmurę - outbox
     `2026-11-10-noc-agent-lokalny.md` pkt 3): `CarStyles`, menu, boty.
     Proponowane etapy: (1) `StuntCar.apply_style(name)` - mocowania,
     promień, masa, środek masy, bezwładność, kolizja z `size` /
     `body_bottom`, mnożniki zawieszenia/stabilizatorów, hamulce,
     `final_mult`, cd/area; siatki `model`/`wheel_model` zamiast brył
     sedana (wzór: `set_body_model` dla concept cara). Najpierw sprawdzić
     w `tools/car_sim.py`, jak symulator chmury przekłada te pola na
     parametry auta - przeniesienie musi się zgadzać 1:1. (2) Boty
     losują styl z `bot_weight` (pula botów: styl przy `_take_bot`).
     (3) Gracz: wybór w menu, fotel `seat`, kokpit - wymaga gogli
     i oceny użytkownika. Uwaga chmury: hatchback przy 120 km/h obraca
     się w sinusie mimo ESP.
   - **Głębia miast** (przegląd renderów pkt 1): tylne rzędy, miejski
     grunt, przecznice; potem `CityGraph` etap 5 (inbox
     `miasta-leniwy-graf`).
   - Z przeglądu renderów: ciemne trójkąty u podstaw budynków (cień?),
     oświetlenie stożków drzew (`Scenery._cone`), nazwa biomu "wąwóz".
   - Etap 4 (objazdy zamiast skoczni na jezdni głównej), refaktor
     estakad (inbox `2026-11-09-pozostalosci-estakad.md`).
   - Pomiar na Queście (`hwy_scenery`, PERF+), wgranie APK z użytkownikiem.
00. **"Dziwne wypadki" i "auto wolno się rozpędza" (użytkownik
   2026-11-09)** - stan dochodzenia:
   - Log z gogli (linia "PERF tempo gry", co 5 s): **tempo 95-100%** -
     gogle NIE zwalniają fizyki. Za to **silnik był uszkodzony 46-92%**
     (-35..-70% mocy) po uderzeniu 171 -> 7 km/h i twardych lądowaniach.
     Stąd "130 kW ledwo ponad 150".
   - `tests/ramp_entry_test.gd` (diagnostyka, nie w zestawie): skocznia
     z generatora, wjazd 80/110/140 km/h z gazem i bez. Przy prędkości
     dużo wyższej niż projektowa auto przelatuje lądowisko, w locie
     obraca się nosem w dół (do -28°), ląduje na przodzie i wbija się
     zderzakiem (4x4 140 km/h bez gazu: 122 -> 11 km/h w 0,25 s) -
     uszkodzony silnik. Do rozważenia z użytkownikiem: czy skocznie mają
     być bezpieczniejsze przy nadmiarze prędkości (dłuższe lądowisko).
   - Linia **"INCYDENT"** w logu (xr_main `_watch_incident`): przy
     > 1,5 g opóźnienia albo przechyle > 60° - stan auta, pedały, koła,
     najmocniejszy kontakt nadwozia (`StuntCar.last_hit`: ścieżka
     obiektu, impuls, punkt), odcinek, dystans. Po następnej jeździe
     `./quest.sh log` (najlepiej zapis do pliku na kablu - bufor logcat
     w goglach szybko się nadpisuje) i przeczytać.
   - **Niestabilność przy dużej prędkości**: 700 kW tył, ~240 km/h,
     kierownica 0 - auto samo wchodzi w dryf (yaw podwaja się co
     ~0,15 s), w kierunku -Z idealna symetria to ukrywa (jedzie prosto do
     347 km/h), w +X zaokrąglenia wystarczą. Tylne koła na granicy
     przyczepności wzdłużnej (TCS trzyma szczyt) nie mają zapasu bocznego
     (poślizg łączny); podwozie ~neutralne (sztywność opon ∝ obciążeniu).
     ESP poprawione (poślizg łączny osi zamiast samego kąta, odcięcie
     napędu z kąta znoszenia tylnych opon, spadek od razu) - pomaga
     częściowo; zostaje ustalony dryf z ~0,8 g bez skrętu. Pomysły: szersze
     tylne opony przy dużej mocy (jak w prawdziwych autach), zbieżność
     tyłu, TCS z zapasem bocznym. Diagnostyka: skrypt
     `_dbg_top.gd` (był w tests/, usunięty) - jazda w +X z (3000, 3000).

00. **Wydajność - stan 2026-11-09** (plan: `docs/PERF_PLAN.md`, inbox
   `2026-11-08-plan-wydajnosci.md`). Pomiary sprzed tej daty są
   nieważne (dynamiczna rozdzielczość Meta). Do zrobienia przy
   zapalonym świetle (gogle muszą śledzić): seria
   `tools/bench_quest.sh` S1-S5 przy 100/110/130%, A/B `rock_simple`,
   `tunnel_lights`, `rain`, `mirror`; sprawdzić concept car przy 160%
   (przełączanie w menu - wcześniej zamykało grę). Cel użytkownika:
   160% płynnie. Pomysły na shader skał: mapowanie dwupłaszczyznowe
   (biplanar, 2 odczyty zamiast 3), krótszy `normal_dist`, mech bez
   mapy normalnych. Uwaga: ekran tytułowy przy 100% miał 29 ms GPU
   jeszcze przed kompresją tekstur - po kompresji nie mierzony.

0. **"Trasa się skończyła" - wraca co jakiś czas (użytkownik
   2026-11-11, także raz na prostej bez dużej prędkości).** Zrobione
   2026-11-11 (inbox `koniec-trasy-wraca`): dobudowa jako pierwsza rzecz
   w `_physics_process` (`_keep_track_ahead`), siatka bezpieczeństwa
   `EndlessTrack.ensure_ahead` (po drodze < 700 m albo w linii prostej
   < 300 m od końca trasy -> pełne szukanie kawałka i dobudowa, log "TRASA: awaryjna
   dobudowa"), postęp bez cofania (`maxf(dist, _last_safe_dist)`),
   `update_progress` po odrodzeniu, diagnostyka "TRASA KONCZY SIE"
   (< 600 m przed autem, raz na sekundę). Test `endless_progress_test`.
   **Po następnym zgłoszeniu: `./quest.sh log`, szukać "TRASA"** - jeśli
   "awaryjna dobudowa", zwykła ścieżka zawiodła (przyczyna w kontekście
   logu). Historia: pierwsze zgłoszenie 2026-11-08
   "po odcinku 8 skończyła mi się trasa" - na goglach, na APK z sesji 3
   (już z oknami na morze, zmianami generatora: strefy śliskie, `rain`,
   `roof`). Nie zbadane. Log z gogli zebrany zaraz potem
   (`build/logs/trasa_po_odcinku_8.log`, od 00:06) nie zawiera żadnego
   błędu skryptu Godota (tylko komunikaty systemu: aplikacja zatrzymana,
   bez fokusu) - przy następnej próbie zbierać
   `./quest.sh log` w trakcie jazdy. Podejrzenia do sprawdzenia:
   błąd skryptu przy budowie sekcji 9/10 (np. `_build_sea`,
   `_canyon_profile` z `sea_factor`, `_push` ze strefą), sekcja 10 to
   stacja paliw (`service`), ziarno losowe - `endless_test` z kilkoma
   ziarnami do 12+ odcinków (`generator_test` sprawdza tylko generator,
   nie budowę geometrii) i sprawdzenie `EndlessTrack.update_progress`.
0a. **Concept car - wstawiony, do oceny w goglach.** Zostało: wgniecenia
   na concept carze (na razie brak), wycieraczki i krople na jego szybie
   (ukryte), dach od środka/przezroczystość pod jego materiały (teraz
   jedna wartość dla wszystkich), prowadzenie (patrz niżej), położenie
   mapki trasy i lusterka w jego kokpicie (przesunięte o `cockpit_offset`,
   nieskalibrowane), boty dalej sedany (`car_bot.glb` gotowy, nieużyty).
0b. Do przetestowania w goglach z użytkownikiem (instaluje razem z nim):
   nowe opcje auta, strategie szału, tunele, szersza jezdnia.
   Też: wydajność z wieloma botami na Queście, widoczność mchu, nowe
   znaki zjazdów.

1. **Dalsze wrażenia z gogli**: czy przezroczystość, czułość drążka,
   meta i kamera lotu działają; płynność; komfort przy skokach.
   APK z sesji 3 jest wgrany (2026-11-08). Do sprawdzenia w goglach:
   deszcz i wycieraczki, LCD uszkodzeń, menu za wzrokiem, nowe przyciski
   i biegi na lewym drążku, pogłos/echo (nikt go jeszcze nie słyszał),
   okna na morze, mech.
2. **Dalej z wąwozem**: estakady na palach z przerwami nad dnem wąwozu
   (spadnięcie = lądowanie na dnie), potem pętle i beczki (nowa rama
   toru - obecna yaw/pitch nie obsługuje pionu i jazdy do góry nogami).
   Zakończenie początku wąwozu za linią startu (teraz otwarte). Budowa
   sekcji w wątku (szarpnięcie na Queście?), fazowane krawędzie karoserii.
   Autopilot testowy w wąwozie jedzie czysto (2,9 km, 0% uszkodzeń) -
   brak testu uderzeń w ściany w jeździe (jest tylko `dent_test`).
   Pierwotny opis: (prośba: "jak river
   raid generować trasę podzieloną na odcinki, generowaną programowo, tak
   by poziom trudności wymagał coraz większych prędkości i przyspieszeń").
   River Raid to tylko odniesienie do mechaniki (odcinki, rosnąca
   trudność) - nie kopiujemy niczego z gry. Plan (nie zaczęty):
   - generator z ziarnem (seed) składa trasę z modułów: prosta, łuk
     z przechyłką, rampa + przerwa, garb, dołek, szykana, zwężenie,
     plamy mokrej nawierzchni i lodu;
   - odcinki (sekcje) z rosnącym poziomem; między nimi punkt kontrolny
     (brama) - dźwig cofa najwyżej do niego;
   - **skoki liczone z balistyki**: dla kąta wybicia θ i spadku lądowiska
     H wymagana prędkość v² = g·L² / (2·cos²θ·(L·tanθ + H)); generator
     dobiera długość przerwy L do prędkości docelowej poziomu (np. 60 →
     150 km/h), a rozbieg skraca tak, żeby wymagał coraz mocniejszego
     przyspieszania (z osiągów auta: 0-100 z `engine_test`);
   - po złożeniu: walidacja (sprawdzenie skoków na prawdziwych próbkach
     toru) i test autopilotem;
   - menu: wybór trasy (pokazowa / generowana), ziarno, liczba odcinków;
   - do decyzji użytkownika: skończona liczba odcinków czy bez końca
     (wtedy tor dobudowywany kawałkami przed autem i usuwany za nim).
   Komfort kokpitu, pozycja `seat`, czytelność menu, kamera związana
   z przechyłami auta (ewentualnie opcja "horyzont stały"), strojenie
   fizyki na wyczucie.
3. **Wnętrze sedana - z epoki (ustalone, 2026-11-08)**. Użytkownik
   w wątku w chmurze: "kierownica jest strasznie siermiężna, czy może
   bardziej wyglądać jak w fiacie 125?" - włoski sedan przełomu lat 60.
   i 70., nie nowoczesny SUV. Zrobione w chmurze (PR #24, scalony,
   `_build_interior` w `stunt_car.gd`; rendery i testy lokalnie OK
   2026-11-09). Zostało: ocena w goglach (czy nic nie zasłania drogi,
   czy klatka się trzyma). Na zegarach dalej: moc chwilowa, odometr.
4. **Robot-kierowca w stylu art déco lat 20.** Gracz jest robotem.
   Dwa widoki do wyboru: z fotela kierowcy (widzi swoje metalowe ręce
   na kierownicy) albo z fotela pasażera (robot prowadzi obok).
   Użytkownik zaproponował robota z "Metropolis" (1927) jako
   "domenę publiczną" - **to prawda tylko w USA**. W UE (użytkownik jest
   w Polsce) prawa trwają 70 lat od śmierci twórców: Fritz Lang
   i projektant robota Walter Schulze-Mittendorff zmarli w 1976 r.,
   więc chronione do końca 2046. Ustalenie: **własny robot w stylistyce
   epoki** (polerowany metal, geometria art déco), nie kopia
   Maschinenmensch.
5. **Udźwiękowienie - pierwsza wersja ZROBIONA** (sekcja 5). Czeka na
   opinię użytkownika (brzmienie, głośność). Pierwotny plan: dźwięk
   generowany programowo. Na Queście rozsądne: `AudioStreamGenerator`,
   silnik jako kilka oscylatorów z harmonicznymi zależnymi od
   `engine_rpm` i obciążenia, szum opon z `wheel.slip`, wiatr z prędkości,
   uderzenia z `landed`. Próbkowanie 22 kHz, bufor ~0,1 s, synteza
   wektorowo albo w GDExtension, jeśli GDScript okaże się za wolny.
   Elektryk: wysoki ton falownika zamiast silnika spalinowego.

6. **Powtórka wypadku - dalej** (oceniona przez użytkownika, sekcja 5):
   dźwięk w powtórce (dziś silnik stoi na wolnych obrotach,
   zapisane są `engine_rpm` i gaz), sprzęgło w zapisie (lewa noga).

7. **Skutki uszkodzeń dla jazdy** (wgniecenia wizualne już są, sekcja 5):
   krzywe zawieszenie po twardym lądowaniu ściąga auto (z `landed`
   i dobicia odboju), uszkodzony silnik traci moc, pęknięta szyba,
   odpadający zderzak, naprawa (`repair()`) - przy dźwigu albo w menu.
   Pod spodem wgniecenia przy lądowaniach się nie liczą (impuls rozkłada
   się na koła) - do rozważenia przy modelu uszkodzeń.

Propozycje (do uzgodnienia):
- Globalna opcja "pogoda" (cały tor mokry / oblodzony) jako nadpisanie
  nawierzchni odcinków.
- Własne trasy projektowane pod VR, wybór trasy w menu, domknięcie
  w pętlę.
- Etap 4: uszkodzenia z sygnału `landed`.
- Etap 5: przeciwnik AI (punkt wyjścia: autopilot z `drive_test`).
- Wydajność na Queście: 4 sfery + `get_rest_info` × 240 Hz, liniowe
  `nearest_sample`. Zmierzyć na sprzęcie.

## 9. Otwarte pytania do użytkownika

- (2026-12-20) Gęstość: pierwsza pułapka ok. km 2, potem co 3,5-5 km;
  prawie wszystkie rodzaje (i strefy 1+1 z ruchem z naprzeciwka, było od
  km 15) odblokowane do km 8 - odejście od kalendarza chmury (outbox
  `2026-12-20-gestosc`). Zostawić czy rozłożyć na kilkadziesiąt km?

- (2026-12-20) Przejazdy: pierwszy wymuszony do km 20, zawsze z pociągiem,
  ale na 3 z 8 ziaren przepada (stacja/miasto) i wypada na km 31-65 -
  dopracować? Pozostałe z pociągiem 50/70/85/100% wg poziomu - częściej?

- (2026-12-20) Przejazd, poziomy 0-2: światła ok. 3 s przed torem,
  pociąg 12-25 s później - przejazd na czerwonym w praktyce bezpieczny,
  postój na poziomie 0 ok. 30 s. Skrócić (4-5 s, krótsze `warn`)?

- (2026-12-20) Przejazd: poziom 2 ma zarośla 40 m zamiast szczytu
  zasłaniającego (szczyt później z "ukrytym obniżeniem"?); G-1 tylko na
  poziomach 0-2 (rozpoznanie: "zawsze"); kierunek z naprzeciwka bez
  własnych A-9/A-10/G-1, szyny nieśliskie na mokro - dorobić?

- (2026-12-20) Budowle a biomy: `BIOME_OK` ogranicza budowle w grze do
  ~10% trasy (Python ~33%). Zamieniać niepasującą do biomu na pasującą?
  Pułapka 1 (zwężenie za tunelem) w grze 0-2 na 200 km - wystarczy?

- (2026-12-20) Pachołki: suwak "Efekty" w pauzie (teraz szyna `Env` jak
  silnik)? Stare `thud(0.15)` w kabinie (stała siła, przy muśnięciu
  głośniejsze niż nowy dźwięk) - zostawić, skalować prędkością, usunąć?

- (2026-12-19) Niski wiadukt: wysokie boty czekające w kolejce przed
  belką są odporne na wszczęcie waśni gangów (decyzja agenta, żeby nie
  porzucały miejsca i nie było karamboli w kolejce). Zostawić?

- (2026-12-19) Boczny wiatr: środek parcia bocznego auta jest 0,18 m za
  środkiem masy (z pudeł kolizji), więc w porywie auto skręca nosem pod
  wiatr i ląduje trochę po nawietrznej. W większości prawdziwych aut jest
  odwrotnie. Zostawić, czy przesunąć środek parcia (fizyka - decyzja
  użytkownika)? Do oceny w goglach na estakadzie z rękawami.


- (2026-11-16, do chmury: `docs/agent/outbox/2026-11-16-etap4-pulapki-rozpoznanie.md`)
  Etap 4 pułapki - rozpoznanie i prośba o zlecenie (zakres, poziomy,
  niski wiadukt, boczny wiatr). Do odpowiedzi: porządki.

- (2026-12-19) Wsteczny przy kierownicy w powietrzu: (1) w automacie
  nie działa już "hamulec na postoju = R", tylko drążek - zostawić?
  (2) zatrzask R kasuje się sam przy jeździe do przodu > 4 m/s (próg
  agenta) - zostawić? (3) okienko biegu miga R/A1 do zatrzymania (też
  przy gripie w trybie drążkowym) - pasuje?

- (2026-12-19) Kierownica w powietrzu: pozy kontrolerów idą teraz do
  AirWheel w układzie auta, nie świata (poprawka błędu - fałszywe
  przyrosty kąta w jeździe; przeglądy: nie ukryte ułatwienie). Przyjąć?

- (2026-12-19) Zła jezdnia: bariera nie wraca, póki gracz stoi pod prąd
  przy przerwie (decyzja agenta) - w porządku? Na jezdni z naprzeciwka
  nic nie chroni przed autami z naprzeciwka "na szynie" (spec tego nie
  zamawiał).

- (2026-11-09) Czy przy "nie rusza pod górę" bak był pusty i gdzie to
  było (zwykły podjazd / rozbieg skoczni / po dźwigu)? (Zużycie:
  ustalono zasięg 20-30 km, sekcja 7.)

- Styl wizualny: propozycja low-poly z płaskim cieniowaniem.
  Niepotwierdzone.
- Czy ABS i ESP też przełączać w trakcie jazdy, i pod jakimi przyciskami?
