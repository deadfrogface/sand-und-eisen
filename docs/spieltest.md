# Spieltest mit 5 Leuten (Entscheidung: weiter oder nicht)

Erst wenn dieser Test gut ausgeht, kommen weitere Modi oder Wagenrennen dazu. Den lokalen Koop hat der Nutzer vorgezogen (0.11.0).

**Ablauf je Person (ca. 15 Minuten):** Spiel starten, nichts erklären außer der Steuerung auf dem Bildschirm. 3 Kämpfe spielen lassen.
Danach `%APPDATA%\Godot\app_userdata\Sand und Eisen\playtest.csv` sichern.

**Beobachten (nicht helfen):**
- Fühlen sich Treffer an? (Hitstop, Wackeln, Ton) – Gesicht beobachten.
- Wird geblockt, pariert, ausgewichen – oder nur geklickt?
- Werden Waffen aufgehoben, wenn die eigene bricht? Wird das Geschenk der Menge bemerkt?
- Wo stirbt die Person, wie lange dauert ein Kampf? (CSV)

**Fragen danach (1–5):**
1. Hat der Kampf Spaß gemacht?
2. Wolltest du nach dem Ende sofort nochmal?
3. War klar, warum du getroffen wurdest?
4. Hat das Brechen der Waffen den Kampf besser gemacht?
5. Was hat am meisten genervt?

**Weiter, wenn:** mindestens 3 von 5 bei Frage 1 und 2 eine 4 oder 5 geben.

## Zusatzrunde für Bewegung und Kamera in 0.9.0

Erst nach den drei unbeeinflussten Kämpfen einsetzen. Pro Person Eingabegerät, Grafikstufe und die erste Stelle mit einem unerwarteten Ergebnis festhalten.

1. Langsam anlaufen, beschleunigen, abrupt wenden und anhalten. Rutschen die Füße oder dreht sich die Figur zu spät?
2. Gegner fixieren, mit erhobenem Schild seitlich und rückwärts gehen. An der Wand das Ziel wechseln und einen Schildstoß versuchen. Bleiben Angreifer und Schild sichtbar?
3. Im Lauf springen und kurz vor der Landung schlagen. Kommt genau ein Angriff? Ist der Unterschied zum Ausweichen klar?
4. Musik ausschalten, Kampf beenden, direkt neu starten. Bleibt die Auswahl erhalten? Beginnt der zweite Kampf ohne Titel?

Unter Linux liegt das lokale Protokoll regulär in `~/.local/share/godot/app_userdata/Sand und Eisen/playtest.csv`.

## Zusatzrunde für den Durchlauf in 0.10.0

- Bis zu welcher Runde kommt die Testperson beim ersten Versuch? Woran scheitert sie?
- Sind Angriffe der Gegner rechtzeitig zu sehen? Fühlt sich ein Treffer selbst verschuldet an?
- Wird die Dreier-Kombo ohne Erklärung gefunden?
- Startet die Testperson nach einer Niederlage von sich aus neu?

## Zusatzrunde zu zweit in 0.11.0

- Klappt das Anmelden mit zwei Geräten ohne Erklärung?
- Findet jeder sofort seine Bildhälfte und seine Figur wieder?
- Wird dem gefallenen Partner aufgeholfen? Ist die Dauer im Gedränge fair?
- Sind die Runden zu leicht? Werte: `config/rounds.json` → `coop`.
