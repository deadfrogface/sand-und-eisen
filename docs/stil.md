# Stil: „Tusche und Bronze“

Ein einheitlicher Look für alles in 3D: **gemalte Figuren mit Tuschekontur**, mittlerer Detailgrad
(eher Kampfspiel-Figuren mit klarer Silhouette als Realismus). Warum: Realismus wie in UE5 ist für ein kleines Studio nicht
in gleichbleibender Qualität machbar. Lowpoly wirkt bei brutalen Arena-Kämpfen zu harmlos. Ein starker gezeichneter Stil
bleibt einheitlich und ist im Code erzeugbar (keine gekauften Modelle).

## Regeln
- **Jedes** 3D-Teil nutzt einen Shader mit `shaders/toon.gdshaderinc`: drei Lichtstufen mit Pinselrauschen in den Übergängen,
  harte Glanzkante für Metall, warmes Randlicht. Keine `StandardMaterial3D` für Figuren, Waffen oder Architektur.
  Ausnahme: Partikel, Spuren und Flecken in `scripts/gfx/fx.gd`.
- **Kontur**: `shaders/outline.gdshader` als zweiter Durchgang, Breite in Bildschirmpixeln:
  Figuren 2.2, Requisiten 1.4–1.8, Architektur 1.2–1.6, Publikum 1.3.
- **Farben** nur aus `SeLook` (`scripts/gfx/look.gd`): Bronze, Eisen, Leder, Holz, Leinen, Haut, Blutrot, Tusche, Sand, Stein.
  Schatten bekommen einen warmen Rotbraun-Ton (`shadow_tint`), das Umgebungslicht ist gedeckte Malve als kühler Gegenpol.
- **Formen** entstehen im Code (`SeMesh`): Drehkörper (Körper, Helme, Säulen, Schilde), Röhren entlang Kurven (Kämme, Gliedmaßen,
  Bögen), Ringe mit harten Kanten (Mauern, Stufen). Flächen zeigen immer nach außen bzw. zur Arena (Test `tests/test_gfx.gd`).
- **Blut ist Tusche**: dunkelrote Spritzer mit harter Kante, Flecken bleiben im Sand (höchstens 36). Nie realistisch und nie Gedärm.
- **Bildschirm**: `shaders/post.gdshader` (warme Abendfarbe, leichte S-Kurve, Vignette, Papierfaser, Korn).
  HUD mit Serifenschrift, Bronzerahmen und schrägen Balken wie Pinselstriche.

## Bausteine
| Datei | Inhalt |
|---|---|
| `shaders/toon.gdshader` | Figuren, Waffen, Requisiten (Abnutzung `wear`, Aufblitzen `flash`) |
| `shaders/stone.gdshader` | Mauerwerk in Weltkoordinaten, optional bemaltes Band mit Mäander |
| `shaders/sand.gdshader` | Arena-Sand: Rechenrippen, Flecken, Kiesel, zertrampelter Rand |
| `shaders/cloth.gdshader` | Sonnensegel, Banner (weht) |
| `shaders/crowd*.gdshader*` | Publikum: Bewegung im Shader (hüpfen, Arme hoch) je nach Stimmung |
| `shaders/fire.gdshader` | Flammenzungen der Feuerschalen |
| `scripts/gfx/body.gd` | Gladiator-Körper mit Gelenken und Posen je Zustand |
| `scripts/gfx/gear.gd` | Gladius, Keule, Parmula, Helme (Galea, Secutor, Murmillo, Thraex) |
| `scripts/gfx/fx.gd` | Spritzer, Funken, Splitter, Staub, Flecken, Schwungspuren |

## Prüfen
`godot --path . --resolution 1280x720 res://tools/shots.tscn` erzeugt Kampfbilder und drei Kamerafahrten
(Übersicht, Tor, Ränge) in `tools/.out/`. Neue Teile erst einbauen, wenn sie auf diesen Bildern zum Rest passen.

## Figuren aus Tripo + Mixamo (seit 0.6)
Die Kämpfer sind eine Tripo-Figur (KI-Rohbasis, **braucht menschliche Nacharbeit**, Steam-KI-Angabe nötig) auf dem
Mixamo-Skelett, mit Mixamo-Animationen („Sword and Shield Pack“). Helm, Schild, Waffen, Armschutz und Beinschienen
bleiben eigene Teile aus `SeGear`/`SeMesh` und hängen an Knochen. Der Toon-Shader nimmt die Textur (`use_tex`), zieht sie
in Stufen und entsättigt leicht (`tex_sat`). Kontur wie bisher.

Neu bauen (Blender 5.3, `C:\Program Files\Blender Foundation\Blender 5.3\blender.exe`):
1. `blender -b --factory-startup -P tools/blender/tripo_rig.py -- --mesh <tripo.fbx> --skel <mixamo-figur.fbx> --out figur.blend`
2. `blender -b --factory-startup -P tools/blender/mixamo_pack.py -- --char figur.blend --anims <ordner mit idle.fbx, walk.fbx …> --out assets/characters/gladiator.glb --tex 2048`
3. Zuordnung und Trefferfenster in `assets/characters/clips.json`, Prüfbilder: `godot --path . --resolution 960x720 res://tools/rig_shots.tscn`.
Rohdateien (Mixamo-FBX, Tripo-Export) liegen nicht im Repo.

## Licht
Sonne mit 4 Schattenstufen und Lichtbahnen im Volumen-Staub, schwaches malvenfarbenes Gegenlicht, SSAO + SSIL, AgX.
Sand mit Relief (Rechenrillen, Trittdellen) über die Normale.
