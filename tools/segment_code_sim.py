#!/usr/bin/env python3
"""Odpowiednik scripts/segment_code.gd (SegmentCode) - ten sam hash, te same
liczby. W chmurze nie ma Godota, więc logikę kodu odcinka sprawdzamy tutaj.

    python3 tools/segment_code_sim.py [ziarno] [km]

Wypisuje pierwsze odcinki, rozkład pól i sprawdza niezmienniki (to samo co
tests/segment_code_test.gd). Pogody tu nie ma (heavy_rain = None).
"""
import sys

SEG_LEN = 1200.0
FIRST_CALM = 1            # pierwszy odcinek (1,2 km) bez urozmaiceń
GROUP_MIN, GROUP_MAX = 3, 5
COST_MAX = 4
SAME_STRUCT_GAP = 4       # ta sama budowla nie częściej niż co tyle odcinków
NARROW_MAX = 3            # droga 1+1 / jeden pas najwyżej tyle odcinków z rzędu
LIE_GAP = 33              # "znak kłamie" najwyżej raz na tyle odcinków (~40 km)

# Fazy rytmu
BUILD, PEAK, FADE, REST = "build", "peak", "fade", "rest"
PHASES = {3: [BUILD, PEAK, REST], 4: [BUILD, BUILD, PEAK, REST],
          5: [BUILD, BUILD, PEAK, FADE, REST]}
EVENTS_BY_PHASE = {BUILD: [0, 1, 7], PEAK: [2, 3, 4, 5, 6], FADE: [0, 1, 4], REST: [0]}

# Kalendarz pierwszych wystąpień [km]. Budowle i pułapki od pierwszych km
# (jazda użytkownika 2026-12-19: "za mało utrudnień"); trudność rośnie dalej
# przez trap_level. Węzły 2-5 (etap 4c) jeszcze nie istnieją - poza
# kalendarzem (1000 km), żeby nie zabierały losowań.
UNLOCK_STRUCT = {0: 0, 2: 1, 1: 1, 3: 2, 4: 3, 6: 5, 5: 8, 7: 60}
UNLOCK_SECTION = {0: 0, 7: 8, 4: 8, 6: 25, 3: 35, 5: 45, 1: 10, 2: 60}
UNLOCK_TRAP = {15: 0, 0: 1, 12: 1, 7: 3, 10: 4, 6: 5, 11: 6, 1: 8, 9: 15, 8: 8,
               13: 25, 14: 120, 4: 1000, 3: 1000, 5: 1000, 2: 1000}
UNLOCK_EVENT = {0: 0, 1: 3, 4: 6, 2: 12, 5: 18, 3: 24, 7: 30, 6: 40}

# Pułapka wymaga budowli albo przekroju (rytm najpierw, geometria potem).
TRAP_STRUCT = {1: 1, 6: 4, 7: 3, 10: 2, 11: 6}
TRAP_SECTION = {8: 4, 13: 6, 9: 4}

COST_STRUCT = {0: 0, 1: 1, 2: 2, 3: 1, 4: 0, 5: 1, 6: 1, 7: 2}
COST_EVENT = {0: 0, 1: 1, 2: 1, 3: 1, 4: 1, 5: 2, 6: 2, 7: 0}
COST_RAIN = 2
# Pułapka z elementami sceny i botami w budżecie (decyzja 2026-12-18, 4b/4c).
COST_TRAP = {8: 1}
# Pierwszy przejazd kolejowy (8): pierwszy możliwy odcinek bez budowli przed
# nim (od UNLOCK_TRAP[8]) dostaje 8, dopóki nie było go w kodzie - najwyżej
# do tylu km (scalenie 4b z gęstością 2026-12-20, jak SegmentCode.XING_FIRST).
XING_FIRST = 20.0
# Szansa [%] przekroju innego niż 2+2 w fazie (pułapka i tak go wymusza).
SECTION_P = {BUILD: 35, PEAK: 50, FADE: 25, REST: 15}
NARROW = (4, 7)


def mix(h, v):
    h = (h ^ (v & 0xFFFFFFFF)) & 0xFFFFFFFF
    h = ((h ^ (h >> 16)) * 0x45d9f3b) & 0xFFFFFFFF
    h = ((h ^ (h >> 16)) * 0x45d9f3b) & 0xFFFFFFFF
    return (h ^ (h >> 16)) & 0xFFFFFFFF


class SegmentCode:
    def __init__(self, seed=1):
        self.seed = seed
        self.groups = [0]          # początki grup rytmu (numer odcinka)
        self.codes = []            # odcinki policzone po kolei (leniwie)
        self.heavy_rain = None     # funkcja d -> bool (w grze z WeatherPlan)

    def h(self, k, salt):
        x = mix(0x9E3779B9, self.seed)
        x = mix(x, k)
        x = mix(x, salt)
        return x

    def h01(self, k, salt):
        return self.h(k, salt) / 4294967296.0

    # --- rytm ---
    def _extend_groups(self, k):
        while self.groups[-1] <= k:
            g = len(self.groups)
            n = GROUP_MIN + self.h(g, 100) % (GROUP_MAX - GROUP_MIN + 1)
            self.groups.append(self.groups[-1] + n)

    def phase(self, k):
        if k < FIRST_CALM:
            return REST
        self._extend_groups(k)
        lo = 0
        while self.groups[lo + 1] <= k:
            lo += 1
        start, end = self.groups[lo], self.groups[lo + 1]
        return PHASES[end - start][k - start]

    # --- odcinki ---
    def segment(self, k):
        while len(self.codes) <= k:
            self.codes.append(self._make(len(self.codes)))
        return self.codes[k]

    def _make(self, k):
        km = k * SEG_LEN / 1000.0
        ph = self.phase(k)
        prev = self.codes[k - 1] if k > 0 else None

        # 1. Zdarzenie z fazy.
        allowed = [e for e in EVENTS_BY_PHASE[ph] if UNLOCK_EVENT[e] <= km]
        if not allowed:
            allowed = [0]
        event = allowed[self.h(k, 1) % len(allowed)]
        ev_level = min(self.h(k, 2) % 4, 1 + int(km // 60))

        # 2. Pułapka z fazy: poza odpoczynkiem zawsze jakaś. "Brak" albo
        # rodzaj niemożliwy tutaj (kalendarz, znak kłamie za często, jego
        # budowla w ostatnich odcinkach, za długo wąsko) - drugie losowanie
        # z możliwych (gęstość 2026-12-19; wcześniej takie przepadały).
        recent = [c["structure"] for c in self.codes[max(0, k - SAME_STRUCT_GAP + 1):k]]
        narrow_run = 0
        for c in reversed(self.codes[max(0, k - NARROW_MAX):k]):
            if c["section"] in NARROW:
                narrow_run += 1
            else:
                break

        def possible(t):
            if UNLOCK_TRAP[t] > km:
                return False
            if t == 14 and any(c["trap"] == 14 for c in self.codes[max(0, k - LIE_GAP):k]):
                return False
            if TRAP_STRUCT.get(t, -1) in recent:
                return False
            return not ((TRAP_SECTION.get(t, -1) in NARROW or t == 1) and narrow_run >= NARROW_MAX - 1)

        trap = 15
        if ph != REST and k >= FIRST_CALM:
            raw = self.h(k, 3) % 16
            if raw == 15 or not possible(raw):
                cand = [t for t in range(15) if possible(t)]
                raw = cand[self.h(k, 4) % len(cand)] if cand else 15
            trap = raw
            # Pierwszy przejazd kolejowy przed XING_FIRST km (jak SegmentCode).
            if km < XING_FIRST and possible(8) and (prev is None or (prev["structure"] == 0 and prev["section"] == 0)) \
                    and not any(c["trap"] == 8 for c in self.codes[int(UNLOCK_TRAP[8] * 1000 // SEG_LEN):k]):
                trap = 8
        lvl_max = 3 if km >= 100 else (2 if km >= 30 else 1)
        trap_level = min(self.h(k, 5) % 4, lvl_max)
        if ph in (BUILD, FADE):
            trap_level = min(trap_level, 1)
        trap_at = self.h(k, 6) % 4

        # 3. Budowla i przekrój - surowe, potem dopasowane do pułapki.
        struct = self.h(k, 7) % 8
        if UNLOCK_STRUCT[struct] > km:
            unl = [b for b in range(1, 8) if UNLOCK_STRUCT[b] <= km]
            struct = unl[self.h(k, 15) % len(unl)] if unl else 0
        if k < FIRST_CALM:
            struct = 0
        section = self.h(k, 8) % 8
        if UNLOCK_SECTION[section] > km or k < FIRST_CALM:
            section = 0
        if section != 0 and self.h(k, 14) % 100 >= SECTION_P[ph]:
            section = 0                       # przekrój to wyjątek, nie reguła (etap 2)
        if section == 1 and struct != 4:
            section = 0                       # pas dla wolnych tylko na podjeździe
        if trap in TRAP_STRUCT:
            need = TRAP_STRUCT[trap]
            if UNLOCK_STRUCT[need] <= km:
                struct = need
            else:
                trap = 15
        if trap in TRAP_SECTION:
            need = TRAP_SECTION[trap]
            if UNLOCK_SECTION[need] <= km:
                section = need
            else:
                trap = 15
        if trap == 1:
            section = 7                       # zwężenie za tunelem
            trap_at = 3
        if trap in (0, 14):
            struct = 0                        # łuk po długiej prostej: bez budowli
            section = 0                       # i przekroju w swoim odcinku
        if trap == 8:
            struct = 0                        # przejazd: bez budowli w odcinku (XING_FREE)

        # 4. Gramatyka sąsiedztwa.
        if struct != 0:
            recent = [c["structure"] for c in self.codes[max(0, k - SAME_STRUCT_GAP + 1):k]]
            climb_go_on = struct == 4 and prev is not None and prev["structure"] == 4
            if struct in recent and not climb_go_on:
                if trap in TRAP_STRUCT:
                    trap = 15
                struct = 0
        if section in NARROW and narrow_run >= NARROW_MAX - 1:
            if trap in TRAP_SECTION or trap == 1:
                trap = 15
            section = 0
        if section == 1 and struct != 4:
            section = 0

        # 5. Koszt na Queście (ten i poprzedni odcinek zbudowane naraz).
        def cost(st, ev, d):
            c = COST_STRUCT[st] + COST_EVENT[ev]
            if self.heavy_rain is not None and self.heavy_rain(d):
                c += COST_RAIN
            return c
        d_mid = (k + 0.5) * SEG_LEN
        prev_cost = prev["cost"] if prev else 0
        # Budowla bez kosztu (podjazd) zostaje - jej wycięcie nic nie daje,
        # a zostawiało pas dla wolnych bez podjazdu (ziarno 5 z pogodą).
        t_cost = COST_TRAP.get(trap, 0)
        if cost(struct, event, d_mid) + t_cost + prev_cost > COST_MAX and COST_STRUCT[struct] > 0:
            if trap in TRAP_STRUCT:
                trap = 15
            struct = 0
        if cost(struct, event, d_mid) + t_cost + prev_cost > COST_MAX:
            event = 0
        # Nadal ponad budżet (ulewa) - pułapka z kosztem przepada.
        if cost(struct, event, d_mid) + t_cost + prev_cost > COST_MAX and t_cost > 0:
            trap = 15
            t_cost = 0

        if trap == 15:
            trap_level = 0
        if event == 0:
            ev_level = 0
        seg = dict(k=k, phase=ph, structure=struct, s_len=self.h(k, 9) % 4,
                   s_param=self.h(k, 10) % 8, section=section,
                   change_at=change_at(self.h(k, 11) % 4, trap),
                   variant=self.h(k, 12) % 8, trap=trap, trap_at=trap_at,
                   trap_level=trap_level, event=event, ev_level=ev_level,
                   accent=self.h(k, 13) % 8)
        seg["cost"] = cost(struct, event, d_mid) + t_cost
        seg["code"] = pack(seg)
        return seg


def change_at(raw, trap):
    """Zwężenie za tunelem (1) na końcu odcinka; pułapka na 1+1 (9, 8) od
    początku odcinka - strefa 1+1 potrzebuje ~1,32 km (BODY_MIN 900 m
    + skosy), a z odcinka zaczętego w połowie zostaje za mało (przepadała)."""
    if trap == 1:
        return 3
    if TRAP_SECTION.get(trap) == 4:
        return 0
    return raw


def pack(s):
    b0 = s["structure"] | (s["s_len"] << 3) | (s["s_param"] << 5)
    b1 = s["section"] | (s["change_at"] << 3) | (s["variant"] << 5)
    b2 = s["trap"] | (s["trap_at"] << 4) | (s["trap_level"] << 6)
    b3 = s["event"] | (s["ev_level"] << 3) | (s["accent"] << 5)
    return b0 | (b1 << 8) | (b2 << 16) | (b3 << 24)


ROUNDABOUT_R = [22.0, 28.0, 34.0, 40.0]


def roundabout_r(s):
    """Rondo w mieście: structure 7 i s_param 0-3 (indeks promienia)."""
    if s["structure"] != 7 or s["s_param"] >= 4:
        return 0.0
    return ROUNDABOUT_R[s["s_param"]]


def check(sc, n):
    errors = []
    segs = [sc.segment(k) for k in range(n)]
    lies = []
    for s in segs:
        k, km = s["k"], s["k"] * SEG_LEN / 1000.0
        if s["phase"] == REST and (s["trap"] != 15 or s["event"] != 0):
            errors.append("odpoczynek z pułapką/zdarzeniem %d" % k)
        if k < FIRST_CALM and (s["structure"] or s["section"] or s["trap"] != 15 or s["event"]):
            errors.append("urozmaicenie na starcie %d" % k)
        if UNLOCK_STRUCT[s["structure"]] > km or UNLOCK_SECTION[s["section"]] > km \
                or UNLOCK_TRAP[s["trap"]] > km or UNLOCK_EVENT[s["event"]] > km:
            errors.append("przed kalendarzem %d: %s" % (k, s))
        if s["trap"] in TRAP_STRUCT and s["structure"] != TRAP_STRUCT[s["trap"]]:
            errors.append("pułapka bez budowli %d" % k)
        if s["trap"] in TRAP_SECTION and s["section"] != TRAP_SECTION[s["trap"]]:
            errors.append("pułapka bez przekroju %d" % k)
        if s["section"] == 1 and s["structure"] != 4:
            errors.append("pas dla wolnych poza podjazdem %d" % k)
        if k > 0 and s["cost"] + segs[k - 1]["cost"] > COST_MAX:
            errors.append("koszt %d" % k)
        if s["structure"] not in (0, 4):
            for j in range(max(0, k - SAME_STRUCT_GAP + 1), k):
                if segs[j]["structure"] == s["structure"]:
                    errors.append("budowla %d powtórzona w %d i %d" % (s["structure"], j, k))
        if s["trap"] == 14:
            if lies and k - lies[-1] < LIE_GAP:
                errors.append("znak kłamie za często %d" % k)
            lies.append(k)
        if s["code"] >> 32:
            errors.append("kod > 32 bity")
    run = 0
    for s in segs:
        run = run + 1 if s["section"] in NARROW else 0
        if run > NARROW_MAX - 1:
            errors.append("za długo wąsko do %d" % s["k"])
    # rytm: odpoczynek co 3-5 odcinków
    rests = [s["k"] for s in segs if s["phase"] == REST and s["k"] >= FIRST_CALM]
    for a, b in zip(rests, rests[1:]):
        if not GROUP_MIN <= b - a <= GROUP_MAX:
            errors.append("odpoczynek po %d odcinkach (%d)" % (b - a, b))
    return segs, errors


def main():
    seed = int(sys.argv[1]) if len(sys.argv) > 1 else 777
    km = float(sys.argv[2]) if len(sys.argv) > 2 else 300.0
    n = int(km * 1000 / SEG_LEN)
    sc = SegmentCode(seed)
    segs, errors = check(sc, n)
    print("ziarno %d, %d odcinków (%.0f km)" % (seed, n, km))
    for s in segs[:12]:
        print("  %3d %-5s %08X bud %d prz %d puł %2d/%d zd %d" % (
            s["k"], s["phase"], s["code"], s["structure"], s["section"], s["trap"], s["trap_level"], s["event"]))
    from collections import Counter
    for f in ("structure", "section", "trap", "event"):
        c = Counter(s[f] for s in segs)
        print("  %-9s %s" % (f, dict(sorted(c.items()))))
    distinct = len(set((s["structure"], s["section"], s["trap"], s["event"]) for s in segs))
    print("  ronda w mieście: %d na %d odcinków miasta" % (
        sum(1 for s in segs if roundabout_r(s) > 0), sum(1 for s in segs if s["structure"] == 7)))
    print("  różnych układów (bud, prz, puł, zd): %d" % distinct)
    print("SEGMENT_SIM: OK" if not errors else "SEGMENT_SIM: BŁĘDY %d\n  %s" % (len(errors), "\n  ".join(errors[:10])))
    return 0 if not errors else 1


if __name__ == "__main__":
    sys.exit(main())
