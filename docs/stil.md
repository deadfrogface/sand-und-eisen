# Stil: stilisiertes PBR (seit 0.7)

Echte Materialien statt Malerei: Sand, Stein und Holz mit Materialkarten (Farbe, Normale, AO/Rauheit), ein echter
Himmel als HDRI liefert Umgebungslicht und Spiegelungen, Metall glänzt physikalisch. Formen bleiben bewusst einfach und
kräftig (Kampfspiel-Silhouetten), Farben warm. Warum: Der Tusche-Look (bis 0.6) wirkte flach wie ein Flash-Spiel,
die detaillierte Tripo-Figur passte nicht dazu. Bis 0.6 galten Toon-Licht und Tuschekontur – beides ist entfernt.

## Regeln
- **Arena** (Stein, Sand, Holz): Materialkarten aus `assets/textures/` (Poly Haven, CC0), dreiseitig in Weltkoordinaten
  projiziert (`shaders/stone.gdshader`), Sand zweimal gemischt (`shaders/sand.gdshader`). Große Rauschflecken brechen die Wiederholung.
- **Figuren, Waffen, Rüstung, Requisiten**: `shaders/prop.gdshader` über `SeLook.mat()`. Metall bekommt gehämmerte Dellen,
  Patina und Kratzer im Shader; Figuren mit Textur nutzen Farbe, Normale und Rauheit der Tripo-Karten.
- **Farben** aus `SeLook` (`scripts/gfx/look.gd`). Steinfarben tönen die Karte nur relativ zu `SeLook.STONE`.
- **Himmel**: `assets/sky/kiara_7_late-afternoon_2k.hdr` (Poly Haven, CC0) als Panorama, Umgebungslicht und Spiegelungen
  aus dem Himmel. Sonne mit 4 Schattenstufen und Lichtbahnen im Volumen-Staub, AgX, SSAO + SSIL (nur Stufe „hoch“).
- **Stoff** (`shaders/cloth.gdshader`): Segel lassen Licht durch, Banner haben Falten und Saum.
- **Publikum**: Zuschauer-Figuren (`scripts/gfx/people.gd`, 4 Varianten × 4 Haltungen) werden in zwei Bildbögen gebacken
  (`godot --path . -s res://tools/bake_crowd.gd` → `assets/crowd/`: Teile-Maske + Normale). Im Spiel ist jeder Zuschauer eine
  Karte, die sich zur Kamera dreht (`shaders/crowd.gdshader`): Farben je Person, Licht über die gebackene Normale, Jubeln = Haltung wechseln.
  Nach Änderungen an `people.gd` neu backen.
- **Blut**: dunkelrote Spritzer, Flecken bleiben im Sand (höchstens 36). Nie Gedärm.
- **Bildschirm**: `shaders/post.gdshader` (leichte S-Kurve, Vignette, feines Korn, Rand rot bei wenig Leben).

## Bausteine
| Datei | Inhalt |
|---|---|
| `shaders/noise.gdshaderinc` | Rauschfunktionen für alle Materialien |
| `shaders/prop.gdshader` | Figuren, Waffen, Requisiten (Abnutzung `wear`, Aufblitzen `flash`, Glühen `rim`) |
| `shaders/stone.gdshader` | Mauerwerk/Holz mit Karten, optional bemaltes Band mit Mäander |
| `shaders/sand.gdshader` | Arena-Sand: Karten, Rechenrippen, Flecken, dunkler Rand |
| `shaders/cloth.gdshader` | Sonnensegel, Banner (weht) |
| `shaders/crowd.gdshader` | Publikum als Karten aus `assets/crowd/` (hüpfen, Haltung je Stimmung) |
| `scripts/gfx/people.gd` | Zuschauer-Figuren zum Backen (`tools/bake_crowd.gd`) |
| `scripts/gfx/quality.gd` | Grafikstufen niedrig/mittel/hoch (F10) |
| `shaders/fire.gdshader` | Flammenzungen der Feuerschalen |
| `scripts/gfx/rig.gd` | Tripo-Figur auf Mixamo-Skelett mit Animationen |
| `scripts/gfx/gear.gd` | Helm, Schild, Gladius, Keule: Tripo-Modelle aus `assets/gear/`, sonst Code-Formen (Galea, Secutor, Murmillo, Thraex) |
| `scripts/gfx/fx.gd` | Spritzer, Funken, Splitter, Staub, Flecken, Schwungspuren |

## Herkunft der Karten (alle CC0, Poly Haven)
`dense_sand`, `old_sandstone_02`, `white_sandstone_bricks`, `weathered_planks` (je 2k: diff, nor_gl, arm) und
`kiara_7_late-afternoon` (HDRI 2k). Neue Karten: `https://api.polyhaven.com/files/<id>`.

## Leistung (seit 0.7.1, Ziel 60 Bilder/s auf Laptop-Grafik)
Grafikstufen in `SeQuality` (F10 oder Pausenmenü). Eingebaute Grafik startet auf „mittel“.
- **hoch**: Forward+, SSAO, SSIL, Volumen-Staub, Glanz, MSAA, 4 Schattenstufen, weiche Schatten, Sand doppelt gemischt.
- **mittel**: Mobile-Renderer (auf Laptop-Grafik ~20 % schneller), 75 % Auflösung mit bilinearer Skalierung, FXAA, 2 Schattenstufen mit
  einfachem Filter, Schattenbild 4096, Sand einfach (`se_detail` = 0).
- **niedrig**: wie mittel, 67 % Auflösung, harte Schatten (2048), ohne Bildschirm-Shader.
Der Renderer steht beim Start fest: Wechsel zwischen hoch und mittel/niedrig wirkt ganz erst nach Neustart
(`SeQuality.ensure_renderer` startet beim Spielbeginn neu, wenn er nicht passt).
Regeln: Texturen mit Mipmaps und VRAM-Kompression; Rauschen als Textur (`se_noise`); Effekte aus dem Pool in `SeFx`
(nie je Treffer neue Partikel/Materialien bauen) und beim Laden vorwärmen (`prewarm`); keine Datei je Ereignis öffnen;
Bildschirm-Textur ohne Mipmaps; große Mengen gleicher Dinge als Karten.
Messen: `godot --path . --resolution 1280x720 res://tools/bench.tscn -- [--q=0|1|2] [--empty] [--cpu] [--scan]`
(gibt Mittel, p50/p99 und Ruckler über 20 ms aus). Vorher andere Programme mit Grafiklast schließen (Browser mit 3D/Video):
sie verfälschen die Werte stark.

## Prüfen
`godot --path . --resolution 1280x720 res://tools/shots.tscn` erzeugt Kampfbilder und drei Kamerafahrten
(Übersicht, Tor, Ränge) in `tools/.out/`. Neue Teile erst einbauen, wenn sie auf diesen Bildern zum Rest passen.

## Figuren aus Tripo + Mixamo (seit 0.6)
Die Kämpfer sind eine Tripo-Figur (KI-Rohbasis, **braucht menschliche Nacharbeit**, Steam-KI-Angabe nötig) auf dem
Mixamo-Skelett, mit Mixamo-Animationen („Sword and Shield Pack“). Helm, Schild, Waffen, Armschutz und Beinschienen
bleiben eigene Teile aus `SeGear`/`SeMesh` und hängen an Knochen.

Neu bauen (Blender 5.3, `C:\Program Files\Blender Foundation\Blender 5.3\blender.exe`):
1. `blender -b --factory-startup -P tools/blender/tripo_rig.py -- --mesh <tripo.fbx> --skel <mixamo-figur.fbx> --out figur.blend`
2. `blender -b --factory-startup -P tools/blender/mixamo_pack.py -- --char figur.blend --anims <ordner mit idle.fbx, walk.fbx …> --out assets/characters/gladiator.glb --tex 2048`
   (`--maps pbr` ist Standard: Farbe, Normale, Rauheit)
3. Zuordnung und Trefferfenster in `assets/characters/clips.json`, Prüfbilder: `godot --path . --resolution 960x720 res://tools/rig_shots.tscn`.
Rohdateien (Mixamo-FBX, Tripo-Export) liegen nicht im Repo.

## Ausrüstung aus Tripo (seit 0.7)
Helm, Schild, Gladius und Keule (seit 0.7.1 auch Secutor- und Thraex-Helm, eckiger Schild, Statue, Waffenständer) sind Tripo-Modelle (KI-Rohbasis, **braucht menschliche Nacharbeit**, Steam-KI-Angabe).
Tripo-Export als GLB (ohne Rig), dann auf Maß und Lage von `SeGear` bringen (Flächen auf 8000, Texturen 1024):
`blender -b --factory-startup -P tools/blender/prop_pack.py -- --in <tripo.glb> --out assets/gear/<helmet|shield|sword|club>.glb --kind <helmet|shield|weapon> --size <m>`
(`--rot x,y,z` dreht das Netz, `--flip 1` wendet; Requisiten mit `--kind prop`, Höhe als `--size`). Prüfbilder: `godot --path . --resolution 960x720 res://tools/gear_shots.tscn`.
Sitz am Kopf (Maßstab, Lage) in `assets/characters/clips.json` → `gear.helm`, je Art `gear.helm_<art>`; prüfen mit `rig_shots.tscn -- --helme`.

## Arena 0.9.0

- Gegner tragen Ocker, Petrol oder Violett. Die Maske in `prop.gdshader` färbt nur rote Textilflächen der Gegner um.
- Die Startkamera fährt um den spielbaren Gladiator. Schrift, Schwert, Helm und Lorbeer im Bild werden im Spiel gezeichnet.
- Die Musik „Puls der Ränge“ besteht aus einer Grundspur und zusätzlichen Trommeln. Beide Schleifen wurden für dieses Projekt synthetisiert, ohne Sprachaufnahmen oder Samples. Die Gunst steuert den Anteil der Trommeln.
- TODO(Text) Die neuen Hinweise und Menüpunkte in `lang/strings.csv` sind Entwürfe. Texte, Musik und bearbeitete Tripo-Modelle vor Veröffentlichung menschlich prüfen und nacharbeiten.

## Arena 0.10.0

- Der Tag vergeht über die Runden: Nachmittag bis Dämmerung mit Fackelschein (`SeWorld.set_dusk`).
- Blut fliegt als feine Strähnen in Schlagrichtung, Flecken liegen nur auf dem Sand (eigene Sichtebene).
- Rote Blüten nach einer gewonnenen Runde, Zeitlupe nach dem letzten Gegner.
- TODO(Text) Namen und Beschreibungen der Gaben, Rundenansage und Ruhm in `lang/strings.csv` sind Entwürfe.

## Zu zweit 0.11.0

- Spieler 1 bleibt rot, Spieler 2 trägt Lorbeergrün (`SeLook.LAUREL`) an Schurz, Schild, Helmzeichen und Partnerpfeil.
- Jede Bildhälfte hat eigene Vignette und eigenen roten Rand. Leistung bei 1920 × 1080, Stufe „mittel“, Laptop-Grafik: allein und zu zweit
  rund 76 Bilder/s (`bench.tscn -- --q=1 [--coop]`).
- Anzeigen: Feststehendes einmal zeichnen (`_art`), Bewegliches nur mit Rechtecken und Linien. Vielecke und leere Rahmen sind im Mobile-Renderer teuer.
- TODO(Text) Anmeldung, „Aufhelfen“ und die Koop-Meldungen in `lang/strings.csv` sind Entwürfe.
