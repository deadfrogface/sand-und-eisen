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

## Kampf-Prototyp 0.11.0 spielen

Im entpackten Testpaket `SandUndEisen.exe` (Windows) oder `./SandUndEisen.x86_64` (Linux) starten. Die gleichnamige PCK-Datei muss daneben liegen.
Für die Entwicklung zuerst `git lfs pull` ausführen, dann das Projekt in Godot 4.7.2 importieren und F5 drücken.

| Aktion | Tastatur und Maus | Controller (PlayStation) |
|---|---|---|
| Kampf beginnen | Enter oder Linksklick | ✕ |
| Gehen und Rennen | WASD, zum Gehen Strg halten | Linker Stick, je nach Ausschlag |
| Springen und Ausweichen | C und Leertaste | L3 und ○ |
| Kamera, Ziel fixieren, Ziel wechseln | Maus, Tab oder Mittelklick, Mausrad | Rechter Stick, R3, Stick seitlich antippen |
| Leicht und schwer schlagen | Linke und rechte Maustaste oder J und K | R1 und R2 |
| Blocken und Schildstoß | Shift halten, dazu Linksklick | L1 halten, dazu R1 |
| Aufheben, packen, werfen | E, F, G | ✕, □, △ |
| Menge anfeuern | Q | L2 |
| Pause, Grafik, Musik und Steuerung | Esc | Options |
| Nach dem Kampf direkt neu starten | R | ✕ |

**Zu zweit:** Am Titel „Zu zweit“ wählen, dann drückt Spieler 2 auf seinem Gerät Enter oder ✕ (Tastatur und Controller oder zwei Controller).
Liegt dein Partner am Boden, halte neben ihm E oder ✕. Verloren ist erst, wenn beide liegen.

![Zu zweit im geteilten Bild](docs/bilder/koop-0.11.png)

Mit Esc oder Options kannst du das Kamerawackeln dauerhaft abschalten. Beim Fensterwechsel pausiert der Kampf, bis du „Weiter“ wählst.

Beim Springen bleibst du verwundbar. Der Bogen über einem angreifenden Gegner zeigt das Ausholen. Die Raute auf der Gunstleiste markiert, ab wann du ein Geschenk anfordern kannst.

## Prüfen und exportieren

```sh
godot --headless --import
godot --headless --rendering-method forward_plus -s res://tests/run_tests.gd
XDG_DATA_HOME="$(mktemp -d)" godot --headless --fixed-fps 60 --language de -s res://tools/controls_smoke.gd
godot --language de --resolution 1280x720 --fixed-fps 60 -s res://tools/coop_smoke.gd
godot --language de --resolution 1280x720 -s res://tools/movement_shots.gd
mkdir -p build/windows build/linux
godot --headless --export-release Windows
godot --headless --export-release Linux
```

Der Eingabetest verwendet unter Linux ein eigenes Datenverzeichnis, damit Spieltestdaten und Einstellungen getrennt bleiben. Für die Exporte werden die Exportvorlagen für Godot 4.7.2 gebraucht.

[Spieltest mit fünf Personen](docs/spieltest.md) · [Aufbau](ARCHITECTURE.md) · [Grafik und Herkunft der Modelle](docs/stil.md)

## Erste Schritte

- Eine Arena, ein Kämpfer, drei Waffen (Schwert, Keule, Schild) mit Haltbarkeit
- Gegner-KI für 1 gegen 3
- Gunst-der-Menge-Leiste mit Waffenwurf
- Lock-on-Kamera
- Fun-Test mit 5 Leuten – erst danach weiter

## Ursprüngliche Idee

> 3D-Gladiatoren-Action im Geist von Shadow of Rome (PS2, 2005) – eigener Name, eigene Figuren, eigene Geschichte. Ohne Schleich-Teil, nur Arena: Waffen nutzen sich ab und brechen, Waffen klauen/entreißen, Rüstungsteile mit Funktion, Gunst der Menge (Publikum wirft Waffen, Belohnungen), viele Arena-Modi (Deathmatch, Battle Royale, Team, Belagerung, Geiselrettung, Tierjagd, Bosse), später Wagenrennen. Was Spieler sich damals wünschten: lokaler Koop und Versus, mehrere spielbare Kämpfer, gute Lock-on-Kamera, freischaltbare Waffen ohne Grind, Haltbarkeit abschaltbar, optional lateinische Sprachausgabe mit Untertiteln. Quelle: Dossier „Shadow of Rome.pdf“ (Downloads, 57 S.).
