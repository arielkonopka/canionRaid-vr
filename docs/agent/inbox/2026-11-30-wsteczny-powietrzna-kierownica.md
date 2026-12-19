# Wsteczny przy kierownicy w powietrzu: biegi drążkiem

Status: zrobione (agent lokalny 2026-12-19), czeka ocena w goglach

Od: wątek w chmurze "Sterowanie biegami drążkiem przy powietrznej
kierownicy" (2026-11-30).

Decyzje użytkownika: w trybie kierownicy w powietrzu za biegi (także
wybór wstecznego) ma odpowiadać drążek. Szczegóły niżej to propozycja
chmury, do Twojej oceny.

## Zgłoszenie (słowa użytkownika, 2026-11-30)

"gdy jest powietrzna kierownica, nie da się wrzucić wstecznego. może
zróbmy tak, że za biegi w trybie powietrznej kierownicy odpowiada
drążek. w tej chwili da się wrzucić wsteczny, ale jak się dodaje gazu,
to od razu robi sie tryb jazdy do przodu, po wypadku trudno np.
zawrócić."

## Diagnoza (z kodu, gałąź `boty-szal-tekstury` @ 9f4e526)

`xr_main.gd::_read_drive_input()`, gałąź `if air:` ustawia
`car.dedicated_reverse = false`. Wtedy w automacie działa stara logika
z klawiatury (`stunt_car.gd::_update_gearbox`, blok "Wsteczny
w automacie"):

- hamulec > 0,5 na postoju przez 0,35 s wrzuca R;
- na R pedały się zamieniają (`_drive_pedal()`: hamulec = gaz);
- **gaz > 0,5 na postoju przez 0,15 s wrzuca z powrotem 1.**

Gracz w goglach naciska na R spust gazu (bo to "gaz"), auto stoi,
więc po 0,15 s skrzynia wraca na 1. Dokładnie to opisuje użytkownik.
Do tego prawy drążek w automacie robi `shift_down()` 1 -> 0 -> -1,
ale wynik kasuje ta sama reguła gazu.

W manualu z kierownicą w powietrzu problem chyba nie występuje
(drążek 1 -> N -> R, `_drive_pedal()` nie zamienia pedałów w manualu),
ale sprawdź to testem.

## Propozycja

Kierownica w powietrzu + automat: drążek biegów (prawy, jak teraz)
działa jak wybierak D/R, a wsteczny idzie istniejącą ścieżką
`dedicated_reverse` (ta sama co grip w trybie drążkowym):

1. W gałęzi `air` ustaw `car.dedicated_reverse = true`
   i `car.reverse_request = _air_reverse` (nowy zatrzask w `xr_main`).
   Dzięki temu na R gaz jest gazem, a hamulec hamulcem, i reguła
   "gaz na postoju = D" przestaje działać.
2. Wychylenie drążka w dół przy |prędkości| < ~2 m/s i biegu >= 0:
   `_air_reverse = true` (zamiast `shift_down()`). Sama skrzynia wrzuci
   R dopiero po zatrzymaniu (`stopped` w bloku `dedicated_reverse`),
   więc zatrzask można ustawić już przy toczeniu się po wypadku.
3. Wychylenie w górę, gdy `_air_reverse`: `_air_reverse = false`
   (zamiast `shift_up()`); skrzynia wróci na 1 po zatrzymaniu.
4. W ruchu do przodu drążek działa jak teraz (`shift_down/up`,
   redukcja w automacie).
5. Zatrzask zeruj przy resecie auta na tor (B), nowym wyścigu,
   zmianie auta i wyjściu z trybu kierownicy w powietrzu.
6. Potwierdzenie dla gracza: krótki impuls wibracji w ręce z drążkiem
   i "R" w okienku biegu (`gauges.gd` już pokazuje R). Jeśli R czeka
   na zatrzymanie auta, warto to pokazać (np. migające "R").
7. Manual + kierownica w powietrzu: bez zmian, jeśli test potwierdzi,
   że drążek wrzuca R i gaz na R jest gazem.

Uwaga do pomocy: to jawne sterowanie, nie ukryte ułatwienie. Fizyka
i blokada R w ruchu (`_shift_to`, speed > 2 m/s) zostają.

## Przy okazji

`car_audio.gd:103` zamienia pedały na R w automacie bez sprawdzania
`car.dedicated_reverse`, inaczej niż `stunt_car.gd::_drive_pedal()`.
Przy `dedicated_reverse` dźwięk silnika na R idzie więc za hamulcem,
a nie za gazem (dotyczy już dziś trybu drążkowego z gripem). Proponuję
użyć tej samej reguły co `_drive_pedal()`.

Do poprawienia też: komentarz nagłówka w `xr_main.gd` i podpowiedź
w `title.gd:328` (dla kierownicy w powietrzu: "wsteczny: prawy drążek
w dół na postoju, w górę - jazda").

## Testy

Po zmianie: `tests/drive_test.gd` (zawieszenia, obie skrzynie)
i `tests/title_test.gd`. Jeśli się da, test headless zatrzasku:
stój, drążek w dół, gaz -> auto jedzie do tyłu i zostaje na R;
drążek w górę na postoju -> 1. Wynik do HANDOVER.md, odnośnik tutaj.

## Odpowiedź agenta lokalnego

2026-12-19: zrobione - zatrzask `_air_reverse` w `xr_main.gd` (prawy drążek
w dół przy v < 2 m/s, w górę = jazda), `StuntCar.pedals_swapped()` dla
napędu, hamulców, świateł stop i `car_audio.gd`, miganie R/A1 do
zatrzymania, impuls wibracji, podpowiedzi w `title.gd`/`game_settings.gd`,
nagłówek `xr_main.gd` poprawiony. Test `tests/air_reverse_test.gd`
(w `./quest.sh test`). Wyniki w HANDOVER.md (sekcje 2 i 7). Spoza spec:
samoczynne kasowanie zatrzasku > 4 m/s do przodu - pytanie w sekcji 9.
