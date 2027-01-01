# Architektur – Sand und Eisen (Kampf-Prototyp)

Godot 4.7.2, GDScript (streng typisiert), 3D als stilisiertes PBR (docs/stil.md). Ziel der Phase: beweisen, dass der Arena-Kampf Spaß macht.

## Systemkarte

```
                         ┌───────────────────────── Spiel (scripts/, scenes/) ─────────────────────────┐
 Eingabe / Bot ──► SeArena (arena.gd: verdrahtet, Spieler-Steuerung, Ende) ──► SeHud, SeCameraRig, Sfx, Telemetry
                     │  Signale ▲                    │                        │
                     ▼          │                    ▼                        ▼
   SeEnemyDirector (flow)  SeHitFlow (flow)     SeFighter (Kämpfer)      SeArenaView (nur Bild:
   Token + SeBrain         Schlag/Wurf/          hält SeWeapon,          SeWorld, SeFx,
   wants_throw/pickup      Verletzungen          SeWounds                 liegende Teile, Körperteile)
                     │                    │          │                        ▲ hört auf Signale
 ════════════════════╪════════════════════╪══════════╪═══ addons/ (übernehmbar, ohne Spielcode) ═══════════
                     ▼                    ▼          ▼
   se_brain          se_throw        se_pickup     se_gore           se_crowd
   SeBrain,SeTokens  SeThrows        SePickups     SeGore,SeWounds   SeCrowd, SeCrowdStage
        │               │  └──────┬──────┘  │          │                 │
        │               └────────►se_weapons◄──────────┘                 │
        │                         SeWeapons, SeWeapon, SeCombat          │
        └──────────────────────►  se_shared (SeData, SeTestCase, SeTestRunner) ◄──────┘
```

| System | Ordner | Einstieg | Werte | Tests |
|---|---|---|---|---|
| Gemeinsam | `addons/se_shared` | `SeData` | – | (Läufer) |
| Waffen/Haltbarkeit | `addons/se_weapons` | `SeWeapons` (+ `SeWeapon`, `SeCombat`) | `weapons.json`, `combat.json` | `tests/test_weapons.gd` |
| Aufheben | `addons/se_pickup` | `SePickups` (Knoten) | `pickup.json` | `tests/test_pickups.gd` |
| Werfen | `addons/se_throw` | `SeThrows` (Knoten) | `throw.json` | `tests/test_throws.gd` |
| Verletzungen | `addons/se_gore` | `SeGore` (+ `SeWounds`) | `gore.json` | `tests/test_gore_rules.gd` |
| Gunst der Menge | `addons/se_crowd` | `SeCrowdStage` (Knoten, + `SeCrowd`) | `crowd.json` | `tests/test_crowd.gd` |
| Packen/Finisher | `addons/se_grab` | `SeGrab` | `grab.json` | `tests/test_grab.gd` |
| KI | `addons/se_brain` | `SeBrain` (+ `SeTokens`) | `brain.json` | `tests/test_brain.gd` |

Jedes Addon hat ein `README.md` (Schnittstelle, Werte, Signale). Übernehmen in ein anderes Spiel: docs/systeme.md.

## Abhängigkeitsregeln (geprüft von `tests/test_dependencies.gd`)

1. `addons/<system>` nutzt nur sich selbst und: `se_shared` (alle), `se_weapons` (nur `se_gore`, `se_pickup`, `se_throw`).
   Keine Klasse aus `scripts/`, keine Szenen (`.tscn`), keine Autoloads (`/root/…`), keine Dateien außerhalb der erlaubten Addons.
2. Regeln und Abläufe des Spiels (`scripts/core`, `scripts/flow`) nutzen keine Optik (`scripts/gfx`, `world.gd`, `hud.gd`,
   `camera_rig.gd`, `arena_view.gd`). Bild entsteht nur in `SeArenaView`, der auf Signale hört.
3. Systeme reden über Signale (Ablauf → Arena) und Callables (Arena → System: Aussehen `make_node`, Ziele `targets`,
   Filter `can_hold`/`can_hit`, Spielfeld `bounds`). Niemand greift in die Innereien eines anderen.
4. Zahlen stehen in den JSON-Dateien des jeweiligen Systems; `config/rules.json` hält nur Spielwerte (Arena, Kämpfer,
   Ausweichen, Spielgefühl). Eigene Werte für ein System: `SeData.redirect(standard, eigen)`.
5. Ein Zufallsgenerator (`SeArena.rng`) wird an alle Systeme gereicht – feste Seeds spielen exakt gleich (Rauchtests).

## Spiel (scripts/)

```
config/rounds.json    Durchlauf: Gegnertypen, Runden, Gaben, Ruhm, Koop-Werte (SeRun, SeRescue)
config/rules.json     Spielwerte: Arena-Radius, Spieler, Gegner, Ausweichen, Spielgefühl (Hitstop, Shake, Input-Puffer)
scripts/core/         se_config.gd (lädt rules.json), se_input_buffer.gd (Folgeaktionen), motion.gd (SeMotion, Antritt und Sprung)
scripts/flow/         hit_flow.gd (SeHitFlow: Schläge, Würfe, Verletzungen → Signale),
                      enemy_director.gd (SeEnemyDirector: Token, SeBrain, Bewegung → Signale),
                      grab_flow.gd (SeGrabFlow: Griffe, Losreißen, Finisher über SeHitFlow, Gegner werfen → Signale),
                      run.gd (SeRun: Runden, Auswahl und Wirkung der Gaben, Ruhm, Bestwert in user://ruhm.cfg, allein und Koop getrennt),
                      rescue.gd (SeRescue: dem gefallenen Partner aufhelfen)
scripts/
  arena.gd            SeArena: hängt die Systeme ein (_wire), Plätze (`seats`), Besiegt, Ende.
                      step(delta) ist ohne Fenster lauffähig (Rauchtest).
  seat.gd             SeSeat: ein Spieler – Gerät, Kämpfer, Kamera, Puffer, Ziel; Eingabe oder Bot
  arena_view.gd       SeArenaView: nur Bild
  fighter.gd          SeFighter: Zustände, Bewegung ohne Physik, hält Waffe/Schild, Verletzungen über SeWounds;
                      Aussehen über scripts/gfx/rig.gd (Mixamo-Figur), Rückfall body.gd
  camera_rig.gd       Wandabstand, Zielwechsel, Schulterblick        hud.gd   Anzeige + Stil-Shader
  world.gd            Arena-Bauwerk, Publikum, Licht       input_map.gd  Tastatur, Maus, Controller
  score.gd            SeScore, zwei synchrone Musikspuren, Lautstärke nach Gunst, user://musik.cfg
  sfx.gd              Klänge (Autoload „Sfx“)  telemetry.gd  Spieltest-Protokoll (Autoload „Telemetry“)
scripts/gfx/          nur Aussehen: look.gd, mesh_kit.gd, rig.gd (SeRig, erbt SeBody), body.gd, gear.gd, fx.gd,
                      people.gd (Zuschauer zum Backen), quality.gd (Grafikstufen), entrance.gd (SeEntrance),
                      gift_menu.gd (SeGiftMenu, Auswahl der Gaben), split_view.gd (SeSplitView, zwei Bildhälften), combat_display.gd (SeCombatDisplay, Ziel-, Richtungs- und Statusanzeigen)
assets/audio/         arena_theme.ogg und arena_pulse.ogg (LFS), je 16 Takte bei 96 BPM
assets/textures/      Sand-, Stein-, Holzkarten (Poly Haven, CC0, LFS) · assets/sky/ Abend-HDRI (CC0)
assets/characters/    gladiator.glb (LFS) + clips.json (Zustand → Clip, Trefferfenster, Lage der Ausrüstung)
assets/gear/          helmet/shield/sword/club.glb (Tripo, LFS) – SeGear.model() nimmt sie statt der Code-Formen
tools/blender/        tripo_rig.py (Tripo-Netz aufs Mixamo-Skelett), mixamo_pack.py (Figur + Clips → GLB), prop_pack.py (Requisit → Maß/Lage von SeGear)
shaders/              noise.gdshaderinc (Rauschen) + prop/stone/sand/cloth/crowd/fire, post.gdshaderinc (Farbkurve) + post (ganzes Bild) / post_half (Koop-Hälfte)
tests/                run_tests.gd (→ SeTestRunner: tests/ und addons/*/tests), Rauchtests der Arena, Abhängigkeiten
tools/shots.gd        Prüfbilder im Selbstspiel nach tools/.out/
tools/movement_shots.gd  Feste Posen und Anzeigen für den Bildvergleich
tools/controls_smoke.gd  Hauptszene mit simulierten Eingaben vom Titel bis zum zweiten Kampf
scripts/pause_menu.gd Pausenmenü (SePauseMenu): Weiter, Neu starten, Grafik, Musik, Steuerung, Beenden
tools/run_smoke.gd    Hauptszene: alle Runden, Gabenmenü, Endbild (Prüfbilder 30–34)
tools/coop_smoke.gd   Hauptszene zu zweit: Anmelden, Aufhelfen, Gaben, Controller abziehen (Prüfbilder 40–48)
tools/strike_strip.gd Bildfolge je Schlag (40–45)
tools/balance_sim.gd  Siegquote mit SeHumanBot (Reaktionszeit einstellbar), Einzelkampf oder ganzer Durchlauf, `--coop=1` zu zweit
tools/bench.gd        Bildrate messen (Stufen, Effekte einzeln aus, --scan je Material)
tools/bake_crowd.gd   Zuschauer → assets/crowd/ (Maske + Normale); bake_noise.gd → assets/textures/noise.png
```

Ablauf je Schritt (`SeArena.step`): Menge tickt → Spieler/Bot → `SeEnemyDirector.step` → Kämpfer bewegen → `SeGrabFlow.step` → Verbluten →
Abstand halten → `SeHitFlow.resolve` → `SePickups.step` → `SeThrows.step` → Ende prüfen.
Hitstop über `Engine.time_scale`, Trefferauswertung je Schwung einmal pro Ziel.

## Durchlauf

`SeArena.phase`: `FIGHT` → `BREATHER` (Atempause, Heilung) → `GIFT` (Auswahl, Simulation steht) → nächste Runde. Nach der letzten Runde
oder dem Tod steht `result`. Das Bild hört auf `round_started`, `round_won` und `gift_wanted`. `duel = true` schaltet auf den Einzelkampf aus
`rules.json` (Tests, Prüfbilder).

Gegner und Spieler nutzen dieselben Waffenzeiten; Unterschiede stehen je Typ in den Daten (`SeFighter.configure`): `tell` (kürzestes Ausholen),
`calm` (Erholung), `poise` (kein Dauertaumeln), `mercy` (Schutz des Spielers), `combo`, `lunge`. `SeTokens.gap` hält nach jedem Angriff
eine Pause der ganzen Gruppe. Kombos: `SeFighter.can_chain` öffnet ein Fenster in der Erholung, der dritte Schlag ist der Abschluss.
Schlagclips zeigt `SeRig` nur im Ausschnitt um den Treffer (`clips.json` → `hit`), nahe am aufgenommenen Tempo.

## Zu zweit an einem Gerät

Ein Spieler ist ein `SeSeat`; allein gibt es einen Platz, im Koop zwei. `SeInput.party` merkt sich die Geräte aus der Anmeldung am Titel,
`SeInput.setup(device)` legt je Gerät eigene Aktionen an. Allein gelten alle Geräte zugleich (`ANY`). Verschwindet ein Controller, pausiert der Kampf,
der nächste eingesteckte übernimmt den Platz.

`SeSplitView` zeigt zwei SubViewports mit derselben `World3D`; das Hauptbild zeichnet dann kein 3D. Jede Hälfte trägt `post_half.gdshader` direkt und
rendert mit `SHARPNESS` etwas gröber. `SeCombatDisplay` gibt es je Platz, Gunst und Ruhm stehen einmal in der Mitte.

Gegner wählen den nächsten Spieler (`steer.switchDist` gegen Flattern), `SeEnemyDirector` führt je Spieler eine `SeTokens`-Gruppe. Partner treffen sich nicht
(`SeHitFlow.ours`). Wer fällt, bleibt liegen, bis der Partner aufhilft (`SeRescue`) oder die Runde gewonnen ist. Verloren ist erst, wenn beide liegen.

Unbewaffnete suchen nur, was sich lohnt (`SeFighter.wants`: kein zweiter Schild). Liegt nichts Brauchbares nah, kämpfen auch sie mit den Fäusten.

## Vom Titel zum nächsten Kampf

Die Hauptszene `scenes/main.tscn` baut die Arena einmal auf. Beim ersten Start zeigt `SeEntrance` dieselben Figuren aus einer zweiten Kamera.
Währenddessen ruht die Simulation. `entered` schaltet die Spielkamera, das HUD und die Eingabe frei. Nach dem Ergebnis steht die Kampfzeit,
`SeFighter.finish_pose` spielt die letzten Posen aus. Beim erneuten Laden bleibt `SeEntrance.seen` bis zum Prozessende gesetzt.

`SeMotion` führt Geschwindigkeit, Flughöhe und Landung getrennt von der Bodenposition. Angriffe prüfen weiterhin den Abstand auf dem Sand.
`SeFighter.phase()` gibt der Animation und der Angriffswarnung denselben Zeitbezug. `swung`, `landed` und `SeRig.step_contact` lösen über
`SeArenaView.watch` Geräusche und Staub aus. `SeCombatDisplay` liest den Zustand und erhält die Trefferrichtung über `struck` und `throw_struck`.
`SeScore` läuft mit der Arena und pausiert mit ihr. Die Pause selbst verarbeitet weiter Eingaben.

Beim Beenden über das Menü oder das Fenster stoppt `SePauseMenu.quit_game` die Musik und die Effektspieler vor der Abblende.
Dadurch kann der Audiomixer die laufenden Streams freigeben. `tools/controls_smoke.gd` löst nach dem Neustart das Schließen des Fensters aus.

Bei Fokusverlust im laufenden Kampf leert das Pausenmenü den Eingabepuffer und wartet auf eine bewusste Fortsetzung.
`SeCameraRig` setzt den Anfangswinkel in `_ready` und speichert die Wahl für das Kamerawackeln in `user://kamera.cfg`.
