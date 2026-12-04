# se_crowd – Gunst der Menge

Einstieg: `SeCrowdStage` (Knoten mit Signalen). Regel: `SeCrowd` (rein rechnend). Hängt nur an `se_shared`.

- `SeCrowd`: `event(art)` (Abwechslung zählt, Wiederholung halbiert), `tick(delta)` (Langeweile kostet), `appeal(rng)`,
  `catch_item(id, rng)`, `mood()` 0..3, `can_gift()`.
- `SeCrowdStage`: `event`, `tick`, `can_appeal`, `appeal`, `catch_item`; Signale `cheered`, `appealed(gift)`,
  `appeal_ignored`, `caught(id, excited)`, `gift_thrown(id)`. Das Spiel verbindet sie mit Ton, Meldungen und dem
  Herunterwerfen (in Sand und Eisen: `SeArena._wire`).

Werte (`crowd.json`): `gains` je Ereignis, `repeatFactor`/`memory`, `idleAfter`/`idleDecay`, `giftAt`/`gifts`,
`boost`/`boostTime`, `appealCooldown`/`appealTime`, `smallGiftAt`/`smallGifts`, `catch`/`catchReward`/`rewards`, `excitedBy`.
Die Ereignis-Namen sind frei: ein anderes Spiel trägt eigene in `gains` ein.
Tests: `tests/test_crowd.gd`.
