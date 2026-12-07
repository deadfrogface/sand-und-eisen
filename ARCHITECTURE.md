# Architektur – Sand und Eisen (Kampf-Prototyp)

Godot 4.7.2, GDScript (streng typisiert), 3D als stilisiertes PBR (docs/stil.md). Ziel der Phase: beweisen, dass der Arena-Kampf Spaß macht.

## Systemkarte

```
                         ┌───────────────────────── Spiel (scripts/, scenes/) ─────────────────────────┐
 Eingabe / Bot ──► SeArena (arena.gd: verdrahtet, Spieler-Steuerung, Ende) ──► SeHud, SeCameraRig, Sfx, Telemetry
                     │  Signale ▲                    │                        │
                     ▼          │                    ▼                        ▼
   SeEnemyDirector (flow)  SeHitFlow (flow)     SeFighter (Kämpfer)      SeArenaView (nur Bild:
   Token + SeBrain         Schlag/Wurf/          hält SeWeapon,          SeWorld, SeFx, Marke,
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
config/rules.json     Spielwerte: Arena-Radius, Spieler, Gegner, Ausweichen, Spielgefühl (Hitstop, Shake, Input-Puffer)
scripts/core/         se_config.gd (lädt rules.json), se_input_buffer.gd (Kombos)
scripts/flow/         hit_flow.gd (SeHitFlow: Schläge, Würfe, Verletzungen → Signale),
                      enemy_director.gd (SeEnemyDirector: Token, SeBrain, Bewegung → Signale),
                      grab_flow.gd (SeGrabFlow: Griffe, Losreißen, Finisher über SeHitFlow, Gegner werfen → Signale)
scripts/
  arena.gd            SeArena: hängt die Systeme ein (_wire), Spieler (Eingabe/Bot), Besiegt, Ende.
                      step(delta) ist ohne Fenster lauffähig (Rauchtest).
  arena_view.gd       SeArenaView: nur Bild
  fighter.gd          SeFighter: Zustände, Bewegung ohne Physik, hält Waffe/Schild, Verletzungen über SeWounds;
                      Aussehen über scripts/gfx/rig.gd (Mixamo-Figur), Rückfall body.gd
  camera_rig.gd       Kamera, Lock-on, Screen-Shake        hud.gd   Anzeige + Stil-Shader
  world.gd            Arena-Bauwerk, Publikum, Licht       input_map.gd  Tastatur, Maus, Controller
  sfx.gd              Platzhalter-Klänge (Autoload „Sfx“)  telemetry.gd  Spieltest-Protokoll (Autoload „Telemetry“)
scripts/gfx/          nur Aussehen: look.gd, mesh_kit.gd, rig.gd (SeRig, erbt SeBody), body.gd, gear.gd, fx.gd,
                      people.gd (Zuschauer zum Backen), quality.gd (Grafikstufen)
assets/textures/      Sand-, Stein-, Holzkarten (Poly Haven, CC0, LFS) · assets/sky/ Abend-HDRI (CC0)
assets/characters/    gladiator.glb (LFS) + clips.json (Zustand → Clip, Trefferfenster, Lage der Ausrüstung)
assets/gear/          helmet/shield/sword/club.glb (Tripo, LFS) – SeGear.model() nimmt sie statt der Code-Formen
tools/blender/        tripo_rig.py (Tripo-Netz aufs Mixamo-Skelett), mixamo_pack.py (Figur + Clips → GLB), prop_pack.py (Requisit → Maß/Lage von SeGear)
shaders/              noise.gdshaderinc (Rauschen) + prop/stone/sand/cloth/crowd/fire, post (PBR)
tests/                run_tests.gd (→ SeTestRunner: tests/ und addons/*/tests), Rauchtests der Arena, Abhängigkeiten
tools/shots.gd        Prüfbilder im Selbstspiel nach tools/.out/
scripts/pause_menu.gd Pausenmenü (SePauseMenu): Weiter, Neu starten, Grafik, Steuerung, Beenden
tools/bench.gd        Bildrate messen (Stufen, Effekte einzeln aus, --scan je Material)
tools/bake_crowd.gd   Zuschauer → assets/crowd/ (Maske + Normale); bake_noise.gd → assets/textures/noise.png
```

Ablauf je Schritt (`SeArena.step`): Menge tickt → Spieler/Bot → `SeEnemyDirector.step` → Kämpfer bewegen → `SeGrabFlow.step` → Verbluten →
Abstand halten → `SeHitFlow.resolve` → `SePickups.step` → `SeThrows.step` → Ende prüfen.
Hitstop über `Engine.time_scale`, Trefferauswertung je Schwung einmal pro Ziel.
