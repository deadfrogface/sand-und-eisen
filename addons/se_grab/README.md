# se_grab – Packen und Finisher

Reine Regel (`SeGrab`, statisch, keine Szene). Hängt nur an `se_shared`.

- `SeGrab.can_grab(a, t)`: `a` = {pos, facing, hands, free}, `t` = {pos, alive, staggered, hp_ratio, legs_broken}.
  Nur von vorn (`front` Grad) und nah (`range`), nur wenn `t` wankt, höchstens `lowHp` Leben hat oder ein Bein gebrochen ist.
- `SeGrab.escape_chance(hp_ratio, legs_broken, delta)`: Chance, sich in `delta` Sekunden loszureißen.
- `SeGrab.can_finish(hp_ratio)`: Finisher ab `finisherHp`.
- `SeGrab.finisher(profil, hat_kopf)`: `behead` (Klinge), `crush` (Wucht), `neck` (ohne Waffe), `""` ohne Kopf.

Werte (`grab.json`): `range`, `front`, `lowHp`, `holdTime`, `holderSlow`, `heldOffset`, `escapeBase`, `escapeMin`, `escapeHeldBroken`,
`finisherHp`, `finisherTime`, `strikeDamage`, `strikeTime`, `throwSpeed`, `throwDamage`, `throwHitDamage`,
`throwStagger`, `throwRadius`, `cooldown`, `escapedStagger`, `kinds` (Profil → Finisher).
Den Ablauf im Spiel (Halten, Losreißen, Finisher, Werfen) macht Sand und Eisen in `scripts/flow/grab_flow.gd`.
Tests: `tests/test_grab.gd`.
