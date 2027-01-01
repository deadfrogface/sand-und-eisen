# Kernsysteme – zum Wiederverwenden

Jedes System liegt als eigener Ordner unter `addons/` – mit Einstieg, eigenen Werten (JSON), Tests und `README.md`.
Die Regeln sind **reine Rechnung ohne Szene**, die Knoten (`SePickups`, `SeThrows`, `SeCrowdStage`) melden über Signale;
Aussehen, Ziele und Filter gibt das Spiel als Callables hinein. Eigene Umsetzung, kein Code oder Inhalt aus anderen Spielen.

## In ein eigenes Spiel übernehmen

1. `addons/se_shared` und die gewünschten Systeme kopieren. Abhängigkeiten: `se_gore`, `se_pickup`, `se_throw` brauchen
   `se_weapons`; alle brauchen `se_shared`. `se_crowd` und `se_brain` stehen allein.
2. Werte anpassen: JSON im Addon ändern oder eigene Datei unterschieben: `SeData.redirect(SeGore.CONFIG, "res://config/gore.json")`.
3. Verdrahten wie in `scripts/arena.gd` → `_wire()`: Knoten anlegen, `rng` setzen, Callables (`make_node`, `bounds`,
   `targets`, `can_hit`) setzen, Signale verbinden.
4. Tests: `addons/<system>/tests/test_*.gd` laufen mit `SeTestRunner.run(tree, ["res://tests"])` (findet `addons/*/tests` selbst).
5. Spielbezogenes (Kämpfer, Treffer-Ablauf, Gegner-Regie, Bild) bleibt im Spiel: `scripts/fighter.gd`, `scripts/flow/`, `scripts/arena_view.gd` als Vorlage.

## 1. Waffen mit Haltbarkeit (`addons/se_weapons`: `SeWeapons`, `SeWeapon`, `SeCombat`, `weapons.json`, `combat.json`)
- Jede Waffe hat `durability`; jeder Schlag kostet `cost` (schwer doppelt), Blocken nutzt Schild bzw. Waffe ab. Bei 0 bricht sie.
- `SeCombat.resolve(waffe, art, abwehr)` liefert Schaden, Taumeln, Rückstoß, Block/Parade und wer wie viel Abnutzung bekommt.
- Fäuste sind unzerstörbar (Rückfallebene). Neue Waffe = ein Eintrag in `weapons.json`.

## 2. Aufheben (`addons/se_pickup`: `SePickups`, `pickup.json`; im Spiel `arena.gd`: `try_pickup`, `_take_pickup`)
- Alles, was fällt (zerbrochen nicht), bleibt als Pickup liegen: Waffen Besiegter, aus der Hand geschlagene Waffen,
  Geschenke der Menge, **abgetrennte Glieder**. Pickups können mit Flugbahn ankommen (`from`, `fly`, `arc`).
- Aufheben tauscht: das Alte fällt daneben. `SeFighter.can_hold(id)` filtert, was jemand halten kann (z. B. ohne linken Arm kein Schild), `wants(id)`, was sich lohnt (kein zweiter Schild).
- Gegner ohne Waffe holen sich die nächste (`SeBrain.FETCH`, `SeEnemyDirector` → Signal `wants_pickup`), der Bot-Spieler greift mit abgenutzter Waffe gern ein Glied (Show).

## 3. Gunst der Menge (`addons/se_crowd`: `SeCrowd`, `SeCrowdStage`, `crowd.json`)
- Ereignisse geben Punkte (`gains`), **dieselbe Aktion hintereinander bringt jedes Mal nur die Hälfte** (`repeatFactor`, `memory`):
  Abwechslung lohnt. Nichtstun kostet (`idleAfter`, `idleDecay`).
- Ab `giftAt` wirft die Menge eine Waffe zu und die Gunst sinkt um diesen Betrag. Stimmung 0..3 treibt Jubel und Publikum.
- Zerstückelung zahlt ein: `sever`, `behead`, mit einem Glied treffen `limbHit`, damit töten `limbKill`; eigener Verlust `lostLimb` kostet.

## 4. Zerstückelung (`addons/se_gore`: `SeGore`, `SeWounds`, `gore.json`)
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

Ablauf im Spiel (`SeHitFlow.hit` → `SeHitFlow.sever`): Treffer auswerten → Körperteil (`SeGore.pick_part`, Kopf erst durch den Helm) → `SeGore.trauma(...)` → `SeFighter.sever(teil)` (Regeln, Folgen)
→ Aussehen `SeArenaView.detach_piece` → `SeBody.detach(teil)` löst den echten Körperteil mit Rüstung ab, am Körper bleibt ein Stumpf → der Teil fliegt
und bleibt als Waffe liegen → Effekte `SeFx.sever` (Spritzer, pulsierendes Nachbluten, Flecken) → Menge, Meldung, Protokoll.
Verblutete Gegner zählen als besiegt (`SeArena._enemy_down`).

**Hinweis Altersfreigabe:** Mit Zerstückelung ist USK/PEGI 18 zu erwarten. `gore.enabled = false` schaltet alles ab (Regeln wie Aussehen).


## 5. Wucht: Brüche, Schädel, Helme (`addons/se_gore`, `gore.json` → `blunt`, `helmet`)
Jede Waffe hat ein Profil (`weapons.json` → `profile`): `blade` (Schwert) trennt ab, `blunt` (Keule, Schild, Glieder, Köpfe) bricht.
| Regel | Wert |
|---|---|
| Arm/Bein brechen, Chance je Schlagart | `blunt.break.<light/heavy>`, tödlich `+lethalBonus` |
| Rüstung zählt gegen Brüche nur zur Hälfte (Armschiene: Arm bleibt dran, bricht aber) | `blunt.armorAgainstBreak` |
| Schädel einschlagen: nur schwer, nur ohne Helm, nur tödlich oder bei wenig Leben | `blunt.crush.heavy` |
| Helm: Haltbarkeit je Rüstungsart, nimmt Kopftreffern Schaden weg, bis er zerbricht | `helmet.<art>`, `helmetReduce` |
| Wucht nutzt Helme stärker ab (ein schwerer Keulenschlag sprengt einen Helm) | `bluntHelmetWear` |
| Folgen: gebrochener Arm = Hand nutzlos (Gehaltenes fällt, hängt schlaff), Bein = Tempo × `brokenLegSpeed`, kein Ausweichen, Hinken; Brüche bluten nicht | `brokenLegSpeed` |
| Menge | `gains.fracture`, `crush`, `helmetBreak` |

Ablauf: `SeHitFlow.hit` → bei Kopftreffer `SeFighter.helmet_absorb` (→ `SeWounds`; zerbricht er: Signal `helmet_shattered`, Helm fällt vom Modell) → `SeGore.trauma`
→ `SeHitFlow.fracture` (`SeFighter.injure(teil, BREAK)`, Bild `SeFx.bone`) oder `SeHitFlow.crush` (Kopf flach, `SeFx.crush`, tot).
Abgeschlagene Köpfe (Klinge) liegen als Gegenstand `head` im Sand: schwache Schlagwaffe, guter Wurf.

## 6. Werfen (`addons/se_throw`: `SeThrows`, `throw.json`; im Spiel `arena.gd`: `throw_item`, Treffer `SeHitFlow.throw_hit`)
- Taste G / Steuerkreuz hoch: wirft die Waffe (sonst den Schild). Ziel: fixierter Gegner, sonst der nächste vorn im Bogen `arc` bis `range`,
  sonst **in die Ränge** (ballistische Bahn, Schwerkraft `gravity`).
- Treffer: `weapons.json` → `throwDmg`, `throwStagger`; geblockt nur `blockedFactor` (ein Fünftel), `SeThrows.resolve_hit`. Danach liegt das Teil im Sand (verliert Haltbarkeit).
- Gegner mit Glied/Kopf werfen mit `aiChance` aus `aiRange` Metern.

## 7. Menge anfeuern und Fänge (`SeCrowdStage`: `appeal`, `catch_item`; Signale `appealed`, `gift_thrown`, `caught`)
- Taste Q / Zurück: kurze, ungeschützte Pose (`appealTime`), Abklingzeit `appealCooldown`.
  Volle Gunst (`giftAt`): eine Waffe fliegt herunter, danach zählt die Menge `boostTime` Sekunden lang ×`boost`.
  Ab `smallGiftAt`: vielleicht Brot (heilt `heal`) oder eine Keule. Darunter: nichts. Geschenke gibt es nur noch auf Anfeuern.
- In die Ränge geworfen: Gunst je Teil (`catch`: Kopf viel, Glied mittel, Waffen kaum), Wiederholung halbiert,
  mit Chance `catchReward` wirft die Menge etwas zurück (`rewards`).

## 8. KI (`addons/se_brain`: `SeBrain`, `SeTokens`, `brain.json`)
- `SeBrain.decide(lage, rng)`: mit Token angreifen (manchmal schwer), sonst Abstand halten und kreisen; bedroht: blocken; ohne Waffe: holen.
- `SeTokens`: höchstens einer greift an, danach Abklingzeit `attackCooldown`. Umsetzen in Bewegung: `SeEnemyDirector` (Lenkwerte `steer`).

## 9. Packen und Finisher (`addons/se_grab`: `SeGrab`, `grab.json`; im Spiel `scripts/flow/grab_flow.gd`: `SeGrabFlow`)
- Taste F / rechter Stick drücken: packt den nächsten Gegner vorn (`range`, `front`), aber nur wenn er wankt, höchstens `lowHp` Leben hat
  oder ein Bein gebrochen ist. Beide hängen fest (Kämpfer-Zustände `grab`/`held`), der Halter läuft langsam (`holderSlow`).
- Im Griff: Links/Rechts = Finisher, wenn der Gehaltene höchstens `finisherHp` Leben hat – Klinge schlägt den Kopf ab, Wucht zertrümmert
  den Schädel (auch durch den Helm), ohne Waffe bricht das Genick (`kinds`). Sonst ein Schlag (`strikeDamage`, Pause `strikeTime`).
- G = den Gehaltenen nach vorn schleudern (`throwSpeed`): trifft andere (`throwHitDamage`, `throwStagger`), landet selbst mit `throwDamage`.
- Losreißen: je Sekunde `escapeBase` × Lebensanteil (mindestens `escapeMin`), gebrochenes Bein × `escapeHeldBroken`; der Halter wankt dann kurz.
  Wird der Halter getroffen und wankt, löst sich der Griff. Nach jedem Griff `cooldown` Sekunden Pause.
- Menge: `gains.finisher`, `grabThrow`, `grabThrowHit` (dazu `behead`/`crush` aus den Verletzungen).
- Regel ohne Spielcode: `SeGrab.can_grab(a, t)`, `escape_chance(hp, bein_gebrochen, delta)`, `can_finish(hp)`, `finisher(profil, hat_kopf)`.
