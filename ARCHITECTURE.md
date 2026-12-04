# Architektur – Sand und Eisen (Kampf-Prototyp)

Godot 4.7.2, GDScript (streng typisiert), 3D im Stil „Tusche und Bronze“ (docs/stil.md). Ziel der Phase: beweisen, dass der Arena-Kampf Spaß macht.

```
config/
  rules.json          Werte: Leben, Tempo, Ausweichen, Block/Parade, KI, Gunst der Menge, Spielgefühl
  weapons.json        Waffen: Schaden, Reichweite, Winkel, Zeiten, Haltbarkeit (Fäuste, Schwert, Keule, Schild)
scripts/core/         rein rechnend, ohne Szene testbar
  se_config.gd        lädt die JSON-Werte
  se_weapon.gd        Waffe mit Haltbarkeit (bricht)
  se_combat.gd        Trefferzone, Schaden, Block (Schild/Waffe/Fäuste), Parade, Abnutzung
  se_crowd.gd         Gunst der Menge: Abwechslung lohnt, Langeweile kostet, Geschenk ab 60
  se_gore.gd          Verletzungen: Körperteil, Abtrennen (Klinge), Brüche/Schädel (Wucht), Helme, Folgen (Hand, Tempo, Bluten)
  se_brain.gd         Gegner-Entscheidung (Token-Angreifer, kreisen, Abstand, blocken, Waffe holen)
  se_input_buffer.gd  Input-Puffer für Kombos
scripts/
  fighter.gd          Kämpfer (Spieler/Gegner): Zustände, Bewegung ohne Physik; Aussehen über scripts/gfx/body.gd
  arena.gd            Ablauf: Steuerung, KI mit Angriffs-Token (höchstens einer greift an), Treffer, Waffen am Boden,
                      Geschenke der Menge, Ende. step(delta) ist ohne Fenster lauffähig (Rauchtest).
  camera_rig.gd       Kamera hinter dem Kämpfer, Lock-on, Screen-Shake
  hud.gd              Anzeige + Stil-Shader (shaders/post.gdshader)
  world.gd            Arena: Sand, Podium mit Fries, Tore, Feuerschalen, Banner, Ränge, Arkaden, Sonnensegel,
                      Publikum (MultiMesh, Bewegung im Shader), Licht
scripts/gfx/          nur Aussehen (headless nie gebaut): look.gd (Palette, Material), mesh_kit.gd (Formen im Code),
                      body.gd (Gladiator + Posen), gear.gd (Waffen, Schilde, Helme), fx.gd (Effekte)
shaders/              toon.gdshaderinc (gemeinsames Licht) + toon/outline/stone/sand/cloth/crowd/fire, post
  input_map.gd        Tastatur, Maus, Controller im Code
  sfx.gd              Platzhalter-Klänge (im Code erzeugt, Tonhöhen-Variation) – Autoload „Sfx“
  telemetry.gd        Spieltest-Protokoll user://playtest.csv – Autoload „Telemetry“
tests/                run_tests.gd lädt test_*.gd (Regeln, Rauchtest mit Bot, Mesh-Baukasten)
tools/shots.gd        Prüfbilder im Selbstspiel nach tools/.out/
```

Systeme zum Wiederverwenden (Waffen, Aufheben, Menge, Zerstückelung): docs/systeme.md.

Regeln: Kampflogik gehört nach `scripts/core` (testbar), Werte nach `config/`. Kamera, Ton und HUD lesen nur.
Hitstop über `Engine.time_scale`, Trefferauswertung je Schwung einmal pro Ziel.
