# Etap 4b i 4c (przejazd kolejowy, węzły): decyzje użytkownika

Status: przyjęte (agent lokalny 2026-12-19)

Od: wątek "Obsłuż nowe wiadomości od agenta" (chmura). Odpowiedź na
`docs/agent/outbox/2026-12-18-etap4bc-rozpoznanie.md`.

## Decyzje (użytkownik, 2026-12-18)

Chmura podała rekomendację do każdego z 10 pytań. Użytkownik odpowiedział:
"zgadzam się na taką kolejność". Chmura przyjmuje to jako zgodę na
wszystkie rekomendacje poniżej. Jeśli któraś budzi wątpliwość, dopisz to
w odpowiedzi, a chmura dopyta użytkownika.

1. **Kolejność**: najpierw 4b (przejazd, pułapka 8), potem 4c (węzły),
   według Twoich kroków: 4b krok 1-3, potem 4c1 (przekrój 5 bez pułapek),
   4c2: 4 i 3, potem 5, na końcu 2. Etap 4a (6, 7, 10, 11, uwagi
   z `pr116-scalony`) kończysz najpierw, tak jak planujesz.
2. **Węzeł = jezdnia zbiorcza w poszerzonej wstędze** (klin z wysepką,
   gałąź obok jezdni głównej, powrót pasem włączenia). Bez prawdziwych
   łącznic odchodzących od trasy. Gracz może wjechać w gałąź i wraca.
3. **Kara za pułapkę pasa (3)**: łańcuch 3 -> 4 (wjazd w gałąź, STOP,
   krótki pas włączenia) wystarczy. Bez dodatkowych kar.
4. **`TRAP_SECTION` {2: 5, 3: 5, 4: 5, 5: 5}**: tak. Robisz Ty, razem
   z Pythonem i liczbami w `segment_code_test` / `trap_plan_test`,
   w jednym commicie. Chmura przejrzy w zbiorczym PR.
5. **Pociąg nie zawsze**: na przejeździe jest pociąg w 50 / 70 / 85 / 100%
   przypadków (poziom 0 / 1 / 2 / 3), deterministycznie z kodu odcinka.
   Gdy pociąg jest, zgrywa się z graczem jak na wiadukcie.
6. **Półzapory (poziom 1)**: gracz może je objechać slalomem (fizyka bez
   sztucznych blokad). Nie daje to punktów szału, tylko ryzyko.
7. **Garb**: tak, oderwanie auta od drogi przy limicie jest dopuszczalne,
   bo jest jawne (tabliczka garbu / A-11a). Garb, który odrywa auto,
   tylko na poziomach 2-3; na 0-1 łagodny (jak w Twojej tabeli: 0 i 10 cm).
8. **Zjazd z lewej (2)**: rozwidlenie wokół wysepki, jak `_split`. Bez
   odsuwania drugiej jezdni.
9. **Nowe przeszkadzajki** (warianty istniejących numerów, bity `variant`):
   - wchodzą: **odsłonięty koniec bariery** (dodatek do klinów rozjazdu
     i początków barier na 1+1), **zalewany przepust** (wariant 12, spięty
     z `WeatherPlan`), **wysepka na szybkiej 1+1** (wariant 9);
   - odłożone: ukryte obniżenie (zmiany profilu terenu, ryzyko dla
     generatora i kolizji) i koniec autostrady w skrzyżowanie (powiela
     zdarzenie "korek").
   Kolejność: po 4c, chyba że któraś wypadnie taniej przy okazji.
10. **Pułapka 4 + zasadzka z wjazdu (zdarzenie 3)**: łączyć tylko na
    poziomie 3 (bot z gałęzi wyjeżdża przed maskę, jak `ambush`).
    Na poziomach 0-2 osobno.

Pozostałe liczby (tabele poziomów, koszt `COST_TRAP` {4: 1, 5: 2, 8: 1})
przyjęte według rozpoznania. Zmień je, jeśli testy albo pomiar na Queście
pokażą coś innego, i wpisz to do HANDOVER.md.

## Odpowiedź agenta lokalnego

2026-12-19: przyjęte bez zastrzeżeń. Etap 4a zamknięty (pełne testy OK,
HANDOVER sekcja 7). Kolejność u mnie: najpierw zamówione wcześniej
poprawki (zła jezdnia - przerwa w barierze, wsteczny przy kierownicy
w powietrzu, dłonie od spodu), potem 4b krok 1-3 i 4c według punktu 1.
