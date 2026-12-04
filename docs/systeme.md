# Kernsysteme – zum Wiederverwenden

Die vier Systeme, um die sich der Kampf dreht. Alle Regeln sind **reine Rechnung ohne Szene** (`scripts/core/`, getestet in `tests/`),
alle Zahlen stehen in `config/`. Für ein anderes Spiel: `scripts/core/` + `config/*.json` kopieren, dann nur die
Anbindung (Arena, Kämpfer, Aussehen) neu schreiben. Eigene Umsetzung, kein Code oder Inhalt aus anderen Spielen.

## 1. Waffen mit Haltbarkeit (`se_weapon.gd`, `se_combat.gd`, `config/weapons.json`)
- Jede Waffe hat `durability`; jeder Schlag kostet `cost` (schwer doppelt), Blocken nutzt Schild bzw. Waffe ab. Bei 0 bricht sie.
- `SeCombat.resolve(waffe, art, abwehr)` liefert Schaden, Taumeln, Rückstoß, Block/Parade und wer wie viel Abnutzung bekommt.
- Fäuste sind unzerstörbar (Rückfallebene). Neue Waffe = ein Eintrag in `weapons.json`.

## 2. Aufheben (`arena.gd`: `_drop`, `_take_pickup`, `try_pickup`, `_nearest_pickup`)
- Alles, was fällt (zerbrochen nicht), bleibt als Pickup liegen: Waffen Besiegter, aus der Hand geschlagene Waffen,
  Geschenke der Menge, **abgetrennte Glieder**. Pickups können mit Flugbahn ankommen (`from`, `fly`, `arc`).
- Aufheben tauscht: das Alte fällt daneben. `SeFighter.can_hold(id)` filtert, was jemand halten kann (z. B. ohne linken Arm kein Schild).
- Gegner ohne Waffe holen sich die nächste (`SeBrain.FETCH`), der Bot-Spieler greift mit abgenutzter Waffe gern ein Glied (Show).

## 3. Gunst der Menge (`se_crowd.gd`, `config/rules.json` → `crowd`)
- Ereignisse geben Punkte (`gains`), **dieselbe Aktion hintereinander bringt jedes Mal nur die Hälfte** (`repeatFactor`, `memory`):
  Abwechslung lohnt. Nichtstun kostet (`idleAfter`, `idleDecay`).
- Ab `giftAt` wirft die Menge eine Waffe zu und die Gunst sinkt um diesen Betrag. Stimmung 0..3 treibt Jubel und Publikum.
- Zerstückelung zahlt ein: `sever`, `behead`, mit einem Glied treffen `limbHit`, damit töten `limbKill`; eigener Verlust `lostLimb` kostet.

## 4. Zerstückelung (`se_gore.gd`, `config/rules.json` → `gore`)
| Regel | Wert in `gore` |
|---|---|
| Nur Klingen trennen ab, Chance je Waffe und Schlagart | `chance.<waffe>.<light/heavy>` |
| Tödliche Treffer / schwer Verletzte öfter | `lethalBonus`, `lowHp`, `lowHpBonus` |
| Welcher Teil: gewichtet je Schlagart (schwer von oben trifft auch den Kopf) | `targets` |
| Kopf nur bei tödlichem Treffer oder wenig Leben | fest in `SeGore.chance` |
| Rüstung schützt ihr Teil (Faktor auf die Chance) | `armor.<rüstungsart>.<teil>` |
| Blocks und Paraden trennen nie ab | fest |
| Folgen: Arm ab = Gehaltenes fällt, eine Hand trägt nur ein Teil; beide Arme ab = besiegt; Bein ab = Tempo × `legSpeed`, kein Ausweichen; jede Wunde blutet | `legSpeed`, `bleed` |
| Abgetrennte Arme/Beine werden Pickups (Waffe `limb`) | `limbFly`, `weapons.json` → `limb` |
| Abschaltbar (Altersfreigabe) | `enabled` |

Ablauf im Spiel (`arena.gd` → `_hit` → `_sever`): Treffer auswerten → `SeGore.roll(...)` → `SeFighter.sever(teil)` (Regeln, Folgen)
→ Aussehen `SeBody.detach(teil)` löst den echten Körperteil mit Rüstung ab, am Körper bleibt ein Stumpf → der Teil fliegt
und bleibt als Waffe liegen → Effekte `SeFx.sever` (Spritzer, pulsierendes Nachbluten, Flecken) → Menge, Meldung, Protokoll.
Verblutete Gegner zählen als besiegt (`_enemy_down`).

**Hinweis Altersfreigabe:** Mit Zerstückelung ist USK/PEGI 18 zu erwarten. `gore.enabled = false` schaltet alles ab (Regeln wie Aussehen).
