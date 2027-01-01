# se_brain – Gegner-KI

Einstieg: `SeBrain` (Entscheidung). Dazu `SeTokens` (höchstens einer greift an). Hängt nur an `se_shared`.

- `SeBrain.decide(lage, rng)` → `approach`, `circle`, `retreat`, `attack`, `heavy`, `block`, `fetch`.
  `lage`: `dist`, `reach`, `has_token`, `ready`, `threatened`, `has_shield`, `fists`, `pickup_dist`, `guard` (Faktor auf die Blockchance).
- `SeTokens`: `add(mitglied, reihenfolge)`, `cool(mitglieder, delta)`, `grant(kandidaten, abstand)`, `mark_swung`, `release(rng)`, `leave(mitglied)`/`join(mitglied, abklingzeit)` (Gruppe wechseln),
  `clear()`; `gap` = Pause der ganzen Gruppe nach jedem Angriff (0 = keine).
- Umsetzen in Bewegung macht das Spiel (in Sand und Eisen: `scripts/flow/enemy_director.gd`, liest `steer`).

Werte (`brain.json`): Abklingzeiten, Block-Chancen, Schwer-Chance, Abstände, Denkpausen, `steer` (Kreisen, Rückzug, Greifweite, `switchDist` = so viel näher muss ein anderes Ziel stehen).
Tests: `tests/test_brain.gd`.
