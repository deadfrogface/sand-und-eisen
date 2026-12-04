# Sand und Eisen

Brutale Arena-Kämpfe mit brechenden Waffen und einem Publikum, das du für dich gewinnen musst – allein, zu zweit im Koop oder gegeneinander.

## Bewertung (DFF Studios, Claude, 2026-12-03)

| | |
|---|---|
| Gesamt | 38 / 100 |
| Fertigstellung | 25 % |
| Gewinnchance | 45 % |
| Aufwand | ca. 60 Wochen |
| Preis | 14,99–19,99 € (Steam) |

Die Nische ist echt: Shadow of Rome hat bis heute treue Fans und keinen Nachfolger, und lokaler Koop war der größte Wunsch. Aber es ist ein 3D-Nahkampfspiel – Animationen, Treffergefühl, Gegner-KI und Kamera sind genau das, woran kleine Teams scheitern, und Spaß am Kampf entscheidet alles (siehe Hicks). Erst ein Arena-Prototyp von 3–4 Wochen beweisen, dass der Kampf Spaß macht; die Figuren-Pipeline aus 3d-brawler (Blender-Skripte, Godot C#) ist nutzbar.

**Risiken**

- Kampfgefühl: 3D-Nahkampf ist das Schwerste überhaupt für ein kleines Team
- Animationen und Treffer-Reaktionen ohne Animator
- Nicht zu nah am Vorbild: kein Name, keine Figuren, keine Begriffe wie SALVO von Capcom
- Umfang: Wagenrennen und Koop verdoppeln die Arbeit

## Prototyp spielen

Godot 4.7.2 öffnen, Projekt importieren, F5. Steuerung: WASD laufen, Maus Kamera, Links leicht, Rechts schwer,
Shift blocken (+ Links: Schildstoß), Leertaste ausweichen, Tab Ziel fixieren, E Waffe aufheben, R nochmal. Controller geht auch.

Tests: `godot --headless --path . -s res://tests/run_tests.gd` · Prüfbilder: `godot --path . --resolution 1280x720 res://tools/shots.tscn`
Spieltest: [docs/spieltest.md](docs/spieltest.md) · Aufbau: [ARCHITECTURE.md](ARCHITECTURE.md)

## Erste Schritte

- Eine Arena, ein Kämpfer, drei Waffen (Schwert, Keule, Schild) mit Haltbarkeit
- Gegner-KI für 1 gegen 3
- Gunst-der-Menge-Leiste mit Waffenwurf
- Lock-on-Kamera
- Fun-Test mit 5 Leuten – erst danach weiter

## Ursprüngliche Idee

> 3D-Gladiatoren-Action im Geist von Shadow of Rome (PS2, 2005) – eigener Name, eigene Figuren, eigene Geschichte. Ohne Schleich-Teil, nur Arena: Waffen nutzen sich ab und brechen, Waffen klauen/entreißen, Rüstungsteile mit Funktion, Gunst der Menge (Publikum wirft Waffen, Belohnungen), viele Arena-Modi (Deathmatch, Battle Royale, Team, Belagerung, Geiselrettung, Tierjagd, Bosse), später Wagenrennen. Was Spieler sich damals wünschten: lokaler Koop und Versus, mehrere spielbare Kämpfer, gute Lock-on-Kamera, freischaltbare Waffen ohne Grind, Haltbarkeit abschaltbar, optional lateinische Sprachausgabe mit Untertiteln. Quelle: Dossier „Shadow of Rome.pdf“ (Downloads, 57 S.).
